import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:fpdart/fpdart.dart';
import 'package:injectable/injectable.dart';
import 'package:yoru/core/error/failures.dart';
import 'package:yoru/core/network/network_info.dart';
import 'package:yoru/core/network/remote_call.dart';
import 'package:yoru/features/translate/data/datasources/llm_translator.dart';
import 'package:yoru/features/translate/data/datasources/translation_cache.dart';
import 'package:yoru/features/translate/data/ocr/paddle_ocr.dart';
import 'package:yoru/features/translate/data/ocr/text_grouping.dart';
import 'package:yoru/features/translate/domain/entities/chapter_progress.dart';
import 'package:yoru/features/translate/domain/entities/glossary.dart';
import 'package:yoru/features/translate/domain/entities/page_translation.dart';
import 'package:yoru/features/translate/domain/entities/translator_config.dart';
import 'package:yoru/features/translate/domain/repositories/glossary_repository.dart';
import 'package:yoru/features/translate/domain/repositories/translation_repository.dart';

@LazySingleton(as: TranslationRepository)
class TranslationRepositoryImpl implements TranslationRepository {
  TranslationRepositoryImpl(
    this._networkInfo,
    this._ocr,
    this._llm,
    this._cache,
    this._glossary,
  );

  final NetworkInfo _networkInfo;
  final PageOcr _ocr;
  final LlmTranslator _llm;
  final TranslationCache _cache;
  final GlossaryRepository _glossary;

  /// Model requests at once, across pages, so a local server is not
  /// flooded.
  static const _maxRequests = 3;
  int _running = 0;
  final _waiting = <Completer<void>>[];

  /// Runs in progress by cache key.
  final _inFlight = <String, Future<Either<Failure, PageTranslation>>>{};

  /// Bumped when stored translations should be made again (v5: read by
  /// OCR in the app instead of by the model; v6: texts sent by number; v7:
  /// with the letters' size; v8: a style guide per language; v9: aku/kamu,
  /// never gue/lo).
  static const _version = 'v12';

  /// Bumped when stored OCR text should be read again.
  static const _ocrVersion = 'ocr8';

  /// Translated lines of the page before sent as context, and their
  /// length: enough for names and tone, few tokens.
  static const _contextLines = 3;

  /// Texts sent in one request at most; more go in several.
  static const _maxTexts = 40;
  static const _contextLength = 80;

  /// A chapter is read this many pages at a time, the glossary updated
  /// from them, and they are translated [_batchPages] to a request.
  static const _windowPages = 12;
  static const _batchPages = 4;

  static String _key(String pageId, TranslatorConfig config) =>
      '$_version|$pageId|${config.cacheTag}';

  @override
  Future<PageTranslation?> cached(String pageId, TranslatorConfig config) =>
      _cache.get(pageId, _key(pageId, config));

  @override
  Future<void> forget(Iterable<String> pageIds, TranslatorConfig config) =>
      Future.wait([
        for (final id in pageIds) _cache.remove(id, _key(id, config)),
      ]);

  @override
  Future<Either<Failure, PageTranslation>> translate({
    required String pageId,
    required Future<Uint8List> Function() readImage,
    required TranslatorConfig config,
    String? previousPageId,
    Future<Uint8List> Function()? readPrevious,
  }) {
    final key = _key(pageId, config);
    return _inFlight[key] ??
        _track(
          key,
          pageId,
          _run(key, pageId, readImage, config, previousPageId, readPrevious),
        );
  }

  /// [run] as the run of [pageId] under [key], until it ends: announced on
  /// [completed] when it succeeds.
  Future<Either<Failure, PageTranslation>> _track(
    String key,
    String pageId,
    Future<Either<Failure, PageTranslation>> run,
  ) => _inFlight[key] = run
      .then((result) {
        result.fold(
          (f) => debugPrint('Translate: page failed: ${f.message}'),
          (_) => _completed.add(pageId),
        );
        return result;
      })
      .whenComplete(() {
        // A block, not `=> remove(key)`: that returns this very future,
        // and whenComplete would wait for it forever.
        _inFlight.remove(key);
      });

  /// [pages] not running yet, taken as runs of the caller's (a page asking
  /// for one of them meanwhile joins it); the ones already running are left
  /// to their own run.
  List<_Pending> _reserve(List<PageRequest> pages, TranslatorConfig config) {
    final mine = <_Pending>[];
    for (final page in pages) {
      final key = _key(page.pageId, config);
      if (_inFlight.containsKey(key)) continue;
      final done = Completer<Either<Failure, PageTranslation>>();
      // Taken now, before any wait, so a page asking at once joins it.
      unawaited(_track(key, page.pageId, done.future));
      mine.add((page: page, key: key, done: done));
    }
    return mine;
  }

  @override
  void translateTogether(List<PageRequest> pages, TranslatorConfig config) {
    final mine = _reserve(pages, config);
    if (mine.isNotEmpty) unawaited(_runTogether(mine, config));
  }

  Future<void> _runTogether(
    List<_Pending> pages,
    TranslatorConfig config,
  ) async {
    final todo = <_Pending>[];
    for (final p in pages) {
      if (await _cache.get(p.page.pageId, p.key) case final stored?) {
        p.done.complete(right(stored));
      } else {
        todo.add(p);
      }
    }
    if (todo.isEmpty) return;
    final local = !config.googleTranslate && _isLocal(config.baseUrl);
    final result = await runRemote(_networkInfo, offline: local, () async {
      final watch = Stopwatch()..start();
      final sources = [
        for (final p in todo)
          await _source(
            p.page.pageId,
            p.page.readImage,
            config.script,
            config.reader,
            config.joinPages ? p.page.readPrevious : null,
          ),
      ];
      final read = watch.elapsedMilliseconds;
      final context = await _context(todo.first.page.previousPageId, config);
      await _translatePages(
        [for (final (i, p) in todo.indexed) (pending: p, source: sources[i])],
        config,
        context: context,
        glossary: _glossaryOf(config),
      );
      debugPrint(
        'Translate: ${todo.length} pages together, read in $read ms, '
        'translated in ${watch.elapsedMilliseconds - read} ms',
      );
      return unit;
    });
    _failRest(todo, result);
  }

  /// Completes the pages of [pages] still waiting with [result]'s failure,
  /// or with "no translation" when it succeeded without them.
  static void _failRest(List<_Pending> pages, Either<Failure, Unit> result) {
    for (final p in pages) {
      if (!p.done.isCompleted) {
        p.done.complete(
          result.fold(left, (_) => left(const ServerFailure('No translation'))),
        );
      }
    }
  }

  /// Translates [pages] (their text read) in one go and completes each:
  /// pages without text at once, without a request.
  Future<void> _translatePages(
    List<({_Pending pending, PageTranslation source})> pages,
    TranslatorConfig config, {
    List<String> context = const [],
    List<GlossaryEntry> glossary = const [],
  }) async {
    final withText = <({_Pending pending, PageTranslation source})>[];
    for (final p in pages) {
      if (p.source.blocks.isNotEmpty) {
        withText.add(p);
        continue;
      }
      final empty = PageTranslation(aspect: p.source.aspect, blocks: const []);
      await _cache.put(p.pending.page.pageId, p.pending.key, empty);
      if (!p.pending.done.isCompleted) p.pending.done.complete(right(empty));
    }
    if (withText.isEmpty) return;
    final texts = [
      for (final p in withText)
        for (final b in p.source.blocks) b.text,
    ];
    final translations = await _translateTexts(
      texts,
      config,
      context,
      glossary,
    );
    var at = 0;
    for (final p in withText) {
      final n = p.source.blocks.length;
      final translation = _translated(
        p.source,
        translations.sublist(at, at + n),
      );
      at += n;
      await _cache.put(p.pending.page.pageId, p.pending.key, translation);
      if (!p.pending.done.isCompleted) {
        p.pending.done.complete(right(translation));
      }
    }
  }

  @override
  ChapterRun translateChapter(
    List<PageRequest> pages, {
    required int from,
    required TranslatorConfig config,
  }) {
    final run = _ChapterRun([
      for (final p in pages) p.pageId,
    ], from.clamp(0, max(0, pages.length - 1)));
    final reserved = _reserve(pages, config);
    final mine = {for (final p in reserved) p.page.pageId: p};
    // Pages another run has (the page on screen asked first): counted when
    // they end.
    final others = [
      for (final p in pages)
        if (!mine.containsKey(p.pageId)) _inFlight[_key(p.pageId, config)],
    ].nonNulls.toList();
    run._onCancel = () {
      for (final p in reserved) {
        if (!p.done.isCompleted) {
          p.done.complete(left(const CancelledFailure()));
        }
      }
    };
    unawaited(_runChapter(run, pages, mine, others, config));
    return run;
  }

  Future<void> _runChapter(
    _ChapterRun run,
    List<PageRequest> pages,
    Map<String, _Pending> mine,
    List<Future<Either<Failure, PageTranslation>>> others,
    TranslatorConfig config,
  ) async {
    var done = 0;
    var failed = 0;
    String? error;
    void report() => run._set(
      run.progress.copyWith(done: done, failed: failed, error: error),
    );
    void count(Either<Failure, PageTranslation> result) {
      result.fold((f) {
        if (f is CancelledFailure) return;
        failed++;
        error = f.message;
      }, (_) => done++);
      report();
    }

    final ends = <Future<void>>[
      for (final o in others) o.then(count),
      for (final p in mine.values) p.done.future.then(count),
    ];

    final todo = <int>{};
    for (final (i, page) in pages.indexed) {
      final pending = mine[page.pageId];
      if (pending == null) continue;
      if (await _cache.get(page.pageId, pending.key) case final stored?) {
        pending.done.complete(right(stored));
      } else {
        todo.add(i);
      }
    }

    final local = !config.googleTranslate && _isLocal(config.baseUrl);
    final useGlossary = !config.googleTranslate && config.comicKey.isNotEmpty;
    var glossary = _glossaryOf(config);
    final requests = <Future<void>>[];

    /// Translates [batch] (pages read, with their text) in one request.
    void send(List<({_Pending pending, PageTranslation source})> batch) {
      if (batch.isEmpty) return;
      final terms = glossary;
      requests.add(
        runRemote(_networkInfo, offline: local, () async {
          await _translatePages(batch, config, glossary: terms);
          return unit;
        }).then(
          (result) => _failRest([for (final p in batch) p.pending], result),
        ),
      );
    }

    var first = true;
    while (todo.isNotEmpty && !run.cancelled) {
      final window = run._next(todo, _windowPages);
      todo.removeAll(window);
      final read = <({_Pending pending, PageTranslation source})>[];
      // The first pages go as soon as they are read, with the glossary as
      // it is: the one on screen alone (reading a page takes seconds on a
      // phone), then the next few together. The rest wait for the
      // glossary to grow.
      final quick = first
          ? {1, min(_batchPages, window.length)}
          : const <int>{};
      var sent = 0;
      for (final (n, i) in window.indexed) {
        if (run.cancelled) break;
        final page = pages[i];
        final pending = mine[page.pageId]!;
        final source = await runRemote(
          _networkInfo,
          offline: local,
          () => _source(
            page.pageId,
            page.readImage,
            config.script,
            config.reader,
            config.joinPages ? page.readPrevious : null,
          ),
        );
        source.fold((f) {
          if (!pending.done.isCompleted) pending.done.complete(left(f));
        }, (s) => read.add((pending: pending, source: s)));
        if (quick.contains(n + 1)) {
          send(read.sublist(sent));
          sent = read.length;
        }
      }
      if (run.cancelled) break;
      final rest = read.sublist(sent);
      if (useGlossary) {
        final texts = [
          for (final r in read)
            for (final b in r.source.blocks) b.text,
        ];
        if (texts.isNotEmpty) {
          try {
            final found = await _limited(
              () => _llm.findTerms(texts, config: config, known: glossary),
            );
            // Read again: the reader may have edited it meanwhile.
            glossary = mergeGlossary(_glossaryOf(config), found);
            await _glossary.save(config.comicKey, config.language, glossary);
          } catch (e) {
            debugPrint('Translate: glossary not updated: $e');
          }
        }
      }
      for (var at = 0; at < rest.length; at += _batchPages) {
        send(rest.sublist(at, min(at + _batchPages, rest.length)));
      }
      first = false;
    }
    await Future.wait(requests);
    await Future.wait(ends);
    run._set(run.progress.copyWith(finished: true));
  }

  /// The glossary of [config]'s comic, or none (Google Translate, or a comic not
  /// known).
  List<GlossaryEntry> _glossaryOf(TranslatorConfig config) =>
      config.googleTranslate || config.comicKey.isEmpty
      ? const []
      : _glossary.get(config.comicKey, config.language);

  /// [texts] translated, each text once (a "..." or a cry repeated on a
  /// page is sent one time), at most [_maxTexts] a request, each with the
  /// entries of [glossary] it uses.
  Future<List<String>> _translateTexts(
    List<String> texts,
    TranslatorConfig config,
    List<String> context, [
    List<GlossaryEntry> glossary = const [],
  ]) async {
    final unique = <String>[];
    final index = <String, int>{};
    final slots = [
      for (final t in texts)
        index.putIfAbsent(t, () {
          unique.add(t);
          return unique.length - 1;
        }),
    ];
    final out = <String>[];
    for (var from = 0; from < unique.length; from += _maxTexts) {
      final chunk = unique.sublist(from, min(from + _maxTexts, unique.length));
      out.addAll(
        await _limited(
          () => _llm.translate(
            chunk,
            config: config,
            context: context,
            glossary: glossaryFor(glossary, chunk),
          ),
        ),
      );
    }
    return [for (final i in slots) out[i]];
  }

  /// [source]'s blocks with their [translations] (one each), leaving out
  /// those the model dropped.
  PageTranslation _translated(
    PageTranslation source,
    List<String> translations,
  ) {
    if (!kReleaseMode) {
      for (final (i, b) in source.blocks.indexed) {
        debugPrint('Translate:   ${b.text} -> ${translations[i]}');
      }
    }
    return PageTranslation(
      aspect: source.aspect,
      blocks: [
        for (final (i, b) in source.blocks.indexed)
          if (translations[i].isNotEmpty)
            TextBlock(
              left: b.left,
              top: b.top,
              right: b.right,
              bottom: b.bottom,
              text: translations[i],
              letterSize: b.letterSize,
              dark: b.dark,
              vertical: b.vertical,
              balloon: b.balloon,
              background: b.background,
              flat: b.flat,
            ),
      ],
    );
  }

  final _completed = StreamController<String>.broadcast();

  @override
  Stream<String> get completed => _completed.stream;

  Future<Either<Failure, PageTranslation>> _run(
    String key,
    String pageId,
    Future<Uint8List> Function() readImage,
    TranslatorConfig config,
    String? previousPageId,
    Future<Uint8List> Function()? readPrevious,
  ) async {
    if (await _cache.get(pageId, key) case final stored?) return right(stored);
    final local = !config.googleTranslate && _isLocal(config.baseUrl);
    return runRemote(_networkInfo, offline: local, () async {
      final watch = Stopwatch()..start();
      final source = await _source(
        pageId,
        readImage,
        config.script,
        config.reader,
        config.joinPages ? readPrevious : null,
      );
      final read = watch.elapsedMilliseconds;
      // Nothing to translate: no request, no waiting for the page before.
      if (source.blocks.isEmpty) {
        final empty = PageTranslation(aspect: source.aspect, blocks: const []);
        await _cache.put(pageId, key, empty);
        return empty;
      }
      final context = await _context(previousPageId, config);
      final translations = await _translateTexts(
        [for (final b in source.blocks) b.text],
        config,
        context,
        _glossaryOf(config),
      );
      debugPrint(
        'Translate: ${source.blocks.length} texts read in $read ms, '
        'translated in ${watch.elapsedMilliseconds - read} ms',
      );
      final translation = _translated(source, translations);
      await _cache.put(pageId, key, translation);
      return translation;
    });
  }

  /// The text of [pageId] as the OCR reads it (blocks holding the original
  /// text), stored apart from translations: another language or model
  /// translates it again without reading the page again.
  ///
  /// With [readPrevious], the bottom of the page before is read above it:
  /// a balloon the seam cuts is read whole and kept here (its top above
  /// 0), one wholly above the seam is the page before's own.
  Future<PageTranslation> _source(
    String pageId,
    Future<Uint8List> Function() readImage,
    OcrScript script,
    OcrModel reader, [
    Future<Uint8List> Function()? readPrevious,
  ]) async {
    final key =
        '$_ocrVersion|$pageId|${script.name}'
        '${reader == OcrModel.standard ? '' : '|${reader.name}'}'
        '${readPrevious == null ? '' : '|j'}';
    if (await _cache.get(pageId, key) case final stored?) return stored;
    Uint8List? above;
    if (readPrevious != null) {
      try {
        above = await readPrevious();
      } catch (e) {
        // Not on the device yet: this page alone.
        debugPrint('Translate: page before unreadable: $e');
      }
    }
    final page = await _ocr.read(
      await readImage(),
      script,
      model: reader,
      above: above,
    );
    final source = PageTranslation(
      aspect: page.height / page.width,
      blocks: [
        for (final b in storyBlocks(
          groupLines(page.lines, regions: page.regions),
          pageWidth: page.width.toDouble(),
        ))
          if (b.rect.bottom > 0)
            TextBlock(
              left: b.rect.left / page.width,
              top: b.rect.top / page.height,
              right: b.rect.right / page.width,
              bottom: b.rect.bottom / page.height,
              text: b.text,
              letterSize: b.letterSize / page.width,
              dark: b.dark,
              vertical: b.vertical,
              balloon: switch (b.balloon) {
                final r? => (
                  left: r.left / page.width,
                  top: r.top / page.height,
                  right: r.right / page.width,
                  bottom: r.bottom / page.height,
                ),
                null => null,
              },
              background: b.background?.toARGB32(),
              flat: b.flat,
            ),
      ],
    );
    await _cache.put(pageId, key, source);
    return source;
  }

  /// The last lines of [previousPageId]'s translation, waiting for it while
  /// it runs, so a page reads on from the one before (names, forms of
  /// address, tone).
  Future<List<String>> _context(
    String? previousPageId,
    TranslatorConfig config,
  ) async {
    if (previousPageId == null) return const [];
    final key = _key(previousPageId, config);
    if (_inFlight[key] case final running?) {
      await running
          .timeout(const Duration(seconds: 60))
          .then((_) {}, onError: (Object _) {});
    }
    final previous = await _cache.get(previousPageId, key);
    if (previous == null) return const [];
    final lines = previous.blocks.map((b) => b.text).toList();
    return [
      for (final l in lines.skip(max(0, lines.length - _contextLines)))
        l.length > _contextLength ? '${l.substring(0, _contextLength)}…' : l,
    ];
  }

  Future<T> _limited<T>(Future<T> Function() call) async {
    if (_running >= _maxRequests) {
      final turn = Completer<void>();
      _waiting.add(turn);
      await turn.future;
    }
    _running++;
    try {
      return await call();
    } finally {
      _running--;
      if (_waiting.isNotEmpty) _waiting.removeAt(0).complete();
    }
  }

  /// A server on this device or the local network works without internet.
  static bool _isLocal(String baseUrl) {
    final host = Uri.tryParse(baseUrl)?.host ?? '';
    return host == 'localhost' ||
        host.endsWith('.local') ||
        RegExp(r'^(127\.|10\.|192\.168\.|172\.(1[6-9]|2\d|3[01])\.)')
            .hasMatch(host);
  }
}

/// A page of [TranslationRepositoryImpl.translateTogether] or
/// [TranslationRepositoryImpl.translateChapter] not done yet.
typedef _Pending = ({
  PageRequest page,
  String key,
  Completer<Either<Failure, PageTranslation>> done,
});

class _ChapterRun implements ChapterRun {
  _ChapterRun(this.pages, this._focus)
    : _progress = ChapterProgress(total: pages.length);

  @override
  final List<String> pages;

  int _focus;
  ChapterProgress _progress;
  final _changes = StreamController<ChapterProgress>.broadcast();
  bool cancelled = false;
  void Function()? _onCancel;

  @override
  ChapterProgress get progress => _progress;

  @override
  Stream<ChapterProgress> get changes => _changes.stream;

  void _set(ChapterProgress progress) {
    if (_changes.isClosed || progress == _progress) return;
    _progress = progress;
    _changes.add(progress);
    if (progress.finished) _changes.close();
  }

  @override
  void focus(int page) => _focus = page.clamp(0, max(0, pages.length - 1));

  @override
  void cancel() {
    if (cancelled || _progress.finished) return;
    cancelled = true;
    _onCancel?.call();
    _set(_progress.copyWith(cancelled: true, finished: true));
  }

  /// Up to [count] of [todo] (page indexes) in the order they are read:
  /// from the [focus] page on, then the ones before it.
  List<int> _next(Set<int> todo, int count) {
    final ahead = todo.where((i) => i >= _focus).toList()..sort();
    final behind = todo.where((i) => i < _focus).toList()..sort();
    return [...ahead, ...behind].take(count).toList();
  }
}
