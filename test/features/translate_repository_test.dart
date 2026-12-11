import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:yoru/core/error/failures.dart';
import 'package:yoru/core/network/network_info.dart';
import 'package:yoru/features/translate/data/datasources/llm_translator.dart';
import 'package:yoru/features/translate/data/datasources/translation_cache.dart';
import 'package:yoru/features/translate/data/ocr/paddle_ocr.dart';
import 'package:yoru/features/translate/data/ocr/text_grouping.dart';
import 'package:yoru/features/translate/data/repositories/translation_repository_impl.dart';
import 'package:yoru/features/translate/domain/entities/chapter_progress.dart';
import 'package:yoru/features/translate/domain/entities/glossary.dart';
import 'package:yoru/features/translate/domain/entities/page_translation.dart';
import 'package:yoru/features/translate/domain/entities/translator_config.dart';
import 'package:yoru/features/translate/domain/repositories/glossary_repository.dart';
import 'package:yoru/features/translate/domain/usecases/manage_glossary.dart';

class _Online implements NetworkInfo {
  @override
  Future<bool> get isConnected async => true;
}

class _Ocr implements PageOcr {
  @override
  Future<OcrPage> read(
    Uint8List bytes,
    OcrScript script, {
    OcrModel model = OcrModel.standard,
    Uint8List? above,
  }) async => (
    width: 600,
    height: 900,
    lines: [
      const OcrLine(rect: ui.Rect.fromLTWH(10, 10, 50, 20), text: 'HELLO'),
      // With the page above read on top: a line the seam cuts, and one
      // wholly above it (the page above's own).
      if (above != null) ...[
        const OcrLine(rect: ui.Rect.fromLTRB(200, -12, 400, 14), text: 'CUT'),
        const OcrLine(rect: ui.Rect.fromLTRB(450, -80, 560, -56), text: 'UP'),
      ],
    ],
    regions: const <OcrRegion>[],
  );
}

class _Llm implements LlmTranslator {
  _Llm({this.terms = const []});

  /// What [findTerms] finds.
  final List<GlossaryEntry> terms;
  final contexts = <List<String>>[];
  final sent = <List<String>>[];
  final glossaries = <List<GlossaryEntry>>[];
  final termRequests = <List<String>>[];

  @override
  Future<List<String>> translate(
    List<String> texts, {
    required TranslatorConfig config,
    List<String> context = const [],
    List<GlossaryEntry> glossary = const [],
  }) async {
    contexts.add(context);
    sent.add(texts);
    glossaries.add(glossary);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    return [for (final t in texts) 'T:$t'];
  }

  @override
  Future<List<GlossaryEntry>> findTerms(
    List<String> texts, {
    required TranslatorConfig config,
    List<GlossaryEntry> known = const [],
  }) async {
    termRequests.add(texts);
    return terms;
  }
}

/// A chapter's pages: page n (its image a single byte n) reads
/// "MINA SAYS n".
class _ChapterOcr implements PageOcr {
  @override
  Future<OcrPage> read(
    Uint8List bytes,
    OcrScript script, {
    OcrModel model = OcrModel.standard,
    Uint8List? above,
  }) async => (
    width: 600,
    height: 900,
    lines: [
      OcrLine(
        rect: const ui.Rect.fromLTWH(10, 10, 200, 20),
        text: 'MINA SAYS ${bytes.first}',
      ),
    ],
    regions: const <OcrRegion>[],
  );
}

class _Glossary implements GlossaryRepository {
  final _store = <String, List<GlossaryEntry>>{};

  @override
  List<GlossaryEntry> get(String comic, String language) =>
      _store['$comic|$language'] ?? const [];

  @override
  Future<void> save(
    String comic,
    String language,
    List<GlossaryEntry> entries,
  ) async => _store['$comic|$language'] = entries;

  @override
  Stream<List<GlossaryEntry>> watch(String comic, String language) =>
      const Stream.empty();
}

class _Cache implements TranslationCache {
  final _store = <String, PageTranslation>{};

  @override
  Future<PageTranslation?> get(String page, String key) async => _store[key];

  @override
  Future<void> put(
    String page,
    String key,
    PageTranslation translation,
  ) async => _store[key] = translation;

  @override
  Future<void> remove(String page, String key) async => _store.remove(key);

  @override
  Future<int> pageBytes(String page) async => 0;

  @override
  Future<void> removePage(String page) async {}

  @override
  Future<int> size() async => 0;

  @override
  Future<void> clear() async => _store.clear();
}

void main() {
  const config = TranslatorConfig(
    baseUrl: 'https://api.example.com/v1',
    apiKey: '',
    model: 'm',
    language: 'Indonesian',
  );

  test('pages asked together each get the one before as context, '
      'without waiting long', () async {
    final llm = _Llm();
    final repository = TranslationRepositoryImpl(
      _Online(),
      _Ocr(),
      llm,
      _Cache(),
      _Glossary(),
    );
    Future<Uint8List> read() async => Uint8List(0);

    final watch = Stopwatch()..start();
    final results = await Future.wait([
      for (var i = 3; i >= 0; i--)
        repository.translate(
          pageId: 'p$i',
          readImage: read,
          config: config,
          previousPageId: i > 0 ? 'p${i - 1}' : null,
        ),
    ]).timeout(const Duration(seconds: 10));
    expect(watch.elapsed, lessThan(const Duration(seconds: 5)));
    expect(results.every((r) => r.isRight()), isTrue);
    // All but the first page read on from the one before.
    expect(llm.contexts.where((c) => c.isNotEmpty), hasLength(3));
  });

  test(
    'a forgotten page is translated again, its text not read again',
    () async {
      final llm = _Llm();
      final repository = TranslationRepositoryImpl(
        _Online(),
        _Ocr(),
        llm,
        _Cache(),
        _Glossary(),
      );
      var reads = 0;
      Future<Uint8List> read() async {
        reads++;
        return Uint8List(0);
      }

      await repository.translate(pageId: 'p', readImage: read, config: config);
      expect(await repository.cached('p', config), isNotNull);
      await repository.forget(['p'], config);
      expect(await repository.cached('p', config), isNull);
      await repository.translate(pageId: 'p', readImage: read, config: config);
      expect(llm.contexts, hasLength(2));
      expect(reads, 1);
    },
  );

  test(
    'pages after the one on screen go in one request, each text once',
    () async {
      final llm = _Llm();
      final repository = TranslationRepositoryImpl(
        _Online(),
        _Ocr(),
        llm,
        _Cache(),
        _Glossary(),
      );
      Future<Uint8List> read() async => Uint8List(0);

      repository.translateTogether([
        for (var i = 1; i <= 3; i++)
          (
            pageId: 'p$i',
            readImage: read,
            previousPageId: 'p${i - 1}',
            readPrevious: null,
          ),
      ], config);
      // A page asked for on its own joins the run.
      final joined = await repository.translate(
        pageId: 'p2',
        readImage: read,
        config: config,
      );
      expect(joined.isRight(), isTrue);
      for (var i = 1; i <= 3; i++) {
        expect(
          (await repository.cached('p$i', config))?.blocks.single.text,
          'T:HELLO',
        );
      }
      // One request; HELLO on all three pages sent once.
      expect(llm.sent, [
        ['HELLO'],
      ]);
    },
  );

  test(
    'a balloon cut by the seam is read whole and kept by the lower page',
    () async {
      final repository = TranslationRepositoryImpl(
        _Online(),
        _Ocr(),
        _Llm(),
        _Cache(),
        _Glossary(),
      );
      Future<Uint8List> read() async => Uint8List(0);
      final joined = config.joined(true);

      await repository.translate(
        pageId: 'p2',
        readImage: read,
        config: joined,
        previousPageId: 'p1',
        readPrevious: read,
      );
      final page = (await repository.cached('p2', joined))!;
      expect(page.blocks.map((b) => b.text), ['T:CUT', 'T:HELLO']);
      expect(page.blocks.first.top, lessThan(0));

      // Not joined (pages one at a time): the page alone.
      await repository.translate(pageId: 'p2', readImage: read, config: config);
      expect(
        (await repository.cached('p2', config))!.blocks.map((b) => b.text),
        ['T:HELLO'],
      );
    },
  );

  group('translateChapter', () {
    const chapter = TranslatorConfig(
      baseUrl: 'https://api.example.com/v1',
      apiKey: '',
      model: 'm',
      language: 'Indonesian',
      comicKey: 'comic',
    );
    final pages = [
      for (var i = 0; i < 10; i++)
        (
          pageId: 'p$i',
          readImage: () async => Uint8List.fromList([i]),
          previousPageId: i > 0 ? 'p${i - 1}' : null,
          readPrevious: null,
        ),
    ];

    Future<ChapterProgress> end(ChapterRun run) async {
      if (!run.progress.finished) {
        await run.changes.last.timeout(const Duration(seconds: 10));
      }
      return run.progress;
    }

    test('goes from the page on screen, the glossary growing on the way, '
        'stored pages counted', () async {
      final llm = _Llm(
        terms: const [GlossaryEntry(source: 'MINA', target: 'Mina')],
      );
      final glossary = _Glossary();
      final repository = TranslationRepositoryImpl(
        _Online(),
        _ChapterOcr(),
        llm,
        _Cache(),
        glossary,
      );
      await repository.translate(
        pageId: 'p0',
        readImage: pages[0].readImage,
        config: chapter,
      );
      llm.sent.clear();
      llm.glossaries.clear();

      final run = repository.translateChapter(pages, from: 5, config: chapter);
      // A page asked for meanwhile joins the run.
      final seven = await repository.translate(
        pageId: 'p7',
        readImage: pages[7].readImage,
        config: chapter,
      );
      expect(seven.isRight(), isTrue);
      final progress = await end(run);

      expect(progress.done, 10);
      expect(progress.failed, 0);
      for (var i = 0; i < 10; i++) {
        expect(
          (await repository.cached('p$i', chapter))?.blocks.single.text,
          'T:MINA SAYS $i',
        );
      }
      // The page on screen alone first, then the three after it, with the
      // glossary as it was (empty); the rest after the glossary grew.
      expect(llm.sent[0], ['MINA SAYS 5']);
      expect(llm.sent[1], [for (var i = 6; i <= 8; i++) 'MINA SAYS $i']);
      expect(llm.glossaries.take(2), everyElement(isEmpty));
      expect(llm.sent.skip(2).expand((t) => t), [
        for (final i in [9, 1, 2, 3, 4]) 'MINA SAYS $i',
      ]);
      for (final g in llm.glossaries.skip(2)) {
        expect(g.map((e) => e.target), ['Mina']);
      }
      expect(llm.termRequests, hasLength(1));
      expect(glossary.get('comic', 'Indonesian').single.target, 'Mina');
      // Each page sent once.
      expect(llm.sent.expand((t) => t), hasLength(9));
    });

    test('stopped, pages not started are left with CancelledFailure', () async {
      final llm = _Llm();
      final repository = TranslationRepositoryImpl(
        _Online(),
        _ChapterOcr(),
        llm,
        _Cache(),
        _Glossary(),
      );
      final run = repository.translateChapter(pages, from: 0, config: chapter);
      run.cancel();
      final last = await repository.translate(
        pageId: 'p9',
        readImage: pages[9].readImage,
        config: chapter,
      );
      expect(last.getLeft().toNullable(), isA<CancelledFailure>());
      expect(run.progress.cancelled, isTrue);
      expect(run.progress.finished, isTrue);
      // Asked for again on its own, the page is translated.
      final again = await repository.translate(
        pageId: 'p9',
        readImage: pages[9].readImage,
        config: chapter,
      );
      expect(again.isRight(), isTrue);
    });

    test('a comic without a key keeps no glossary', () async {
      final llm = _Llm(
        terms: const [GlossaryEntry(source: 'MINA', target: 'Mina')],
      );
      final glossary = _Glossary();
      final repository = TranslationRepositoryImpl(
        _Online(),
        _ChapterOcr(),
        llm,
        _Cache(),
        glossary,
      );
      await end(repository.translateChapter(pages, from: 0, config: config));
      expect(llm.termRequests, isEmpty);
      expect(glossary.get('', 'Indonesian'), isEmpty);
    });
  });

  group('glossary', () {
    test('a term keeps the first translation it was given', () {
      final merged = mergeGlossary(
        const [GlossaryEntry(source: 'ミーナ', target: 'Mina', locked: true)],
        const [
          GlossaryEntry(source: 'ミーナ', target: 'Meena'),
          GlossaryEntry(source: ' ティルミナ ', target: 'Tilmina '),
          GlossaryEntry(source: '', target: 'x'),
        ],
      );
      expect(merged.map((e) => '${e.source}=${e.target}'), [
        'ミーナ=Mina',
        'ティルミナ=Tilmina',
      ]);
    });

    test('a request carries only the terms its texts use', () {
      const glossary = [
        GlossaryEntry(source: 'Mina', target: 'Mina'),
        GlossaryEntry(source: 'World Tree', target: 'Pohon Dunia'),
      ];
      expect(
        glossaryFor(glossary, ['THE WORLDTREE IS SICK']).map((e) => e.source),
        ['World Tree'],
      );
      expect(glossaryFor(glossary, ['HELLO']), isEmpty);
    });

    test('the reader\'s entries are locked and replace by source', () async {
      final store = _Glossary();
      final manage = ManageGlossary(store);
      await store.save('c', 'Indonesian', const [
        GlossaryEntry(source: 'A', target: 'a'),
        GlossaryEntry(source: 'B', target: 'b'),
      ]);
      await manage.put(
        'c',
        'Indonesian',
        const GlossaryEntry(source: 'A', target: 'Ay'),
        replacing: const GlossaryEntry(source: 'A', target: 'a'),
      );
      await manage.put(
        'c',
        'Indonesian',
        const GlossaryEntry(source: 'C ', target: ' c'),
      );
      expect(
        store.get('c', 'Indonesian').map((e) => '${e.source}=${e.target}'),
        ['A=Ay', 'B=b', 'C=c'],
      );
      expect(store.get('c', 'Indonesian').first.locked, isTrue);
      await manage.remove('c', 'Indonesian', store.get('c', 'Indonesian')[1]);
      expect(store.get('c', 'Indonesian'), hasLength(2));
    });
  });
}
