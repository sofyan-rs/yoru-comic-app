import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';

import 'package:yoru/core/di/injection.dart';
import 'package:yoru/core/network/image_cache.dart';
import 'package:yoru/features/translate/domain/entities/chapter_progress.dart';
import 'package:yoru/features/translate/domain/entities/translator_config.dart';
import 'package:yoru/features/translate/domain/usecases/translate_page.dart';

/// Comics (by key) whose pages the reader translates, turned on from its
/// menu. It follows the reader from chapter to chapter of the comic (the
/// next or previous one, a chapter from its list) and is turned off when
/// the reader is left.
final translatedComics = <String>{};

/// Comics (by key) the reader translates into another language than the
/// settings' (a chapter opened from Library › Translations in a language
/// it was stored in). Forgotten with [translatedComics].
final translateLanguageFor = <String, String>{};

/// Pages after the one on screen translated too, so they are ready (or
/// nearly) when the reader gets there: with the page on screen, at most
/// four pages are translated at a time, not the whole chapter.
const translateAheadPages = 3;

/// Pages (ids) the reader wants translated now: the one on screen, the one
/// before it and [translateAheadPages] after. A page outside it shows a
/// stored translation but asks for none.
final translateWindow = ValueNotifier<Set<String>>(const {});

/// Sets [translateWindow] around [page] of [pages] (URLs, or file paths
/// when [isFile]) and starts translating the page and the next ones, in
/// order, each with the one before as its context. Pages already
/// translated are read from the cache; a page whose translation is running
/// joins that run, so `TranslatedPage` shares it.
void translateAhead({
  required List<String> pages,
  required int page,
  required bool isFile,
  required Map<String, String> headers,
  required TranslatorConfig? config,
}) {
  if (config == null || pages.isEmpty) return;
  final from = page.clamp(0, pages.length - 1);
  final to = min(pages.length, from + 1 + translateAheadPages);
  translateWindow.value = {
    for (var i = max(0, from - 1); i < to; i++) pages[i],
  };
  final translate = getIt<TranslatePage>();
  Future<Uint8List> read(String id) =>
      readPage(id, isFile: isFile, headers: headers);
  // The page on screen alone, so it shows soon; the ones after it in one
  // request, which sends the instructions and context once.
  unawaited(
    translate((
      pageId: pages[from],
      readImage: () => read(pages[from]),
      config: config,
      previousPageId: from > 0 ? pages[from - 1] : null,
      readPrevious: config.joinPages && from > 0
          ? () => read(pages[from - 1])
          : null,
    )),
  );
  if (to > from + 1) {
    translate.together([
      for (var i = from + 1; i < to; i++)
        (
          pageId: pages[i],
          readImage: () => read(pages[i]),
          previousPageId: pages[i - 1],
          readPrevious: config.joinPages ? () => read(pages[i - 1]) : null,
        ),
    ], config);
  }
}

/// Comics (by key) whose chapter translation the reader agreed to once
/// (`translateMode: chapter`): their next chapters start without asking,
/// unless asked for each one. Forgotten with [translatedComics].
final confirmedComics = <String>{};

/// The chapter being translated as a whole, or last translated: its run
/// and what it translates with. Shown by `ChapterTranslationPill`.
final activeChapter = ValueNotifier<ChapterRun?>(null);
TranslatorConfig? _activeConfig;

/// Translates the whole chapter [pages] (URLs, or file paths when
/// [isFile]) from [page] on (see `TranslationRepository.translateChapter`).
/// The same chapter with the same config keeps its run (finished or not)
/// and goes on from [page]; another one stops the run before. Every page
/// of the chapter is then in [translateWindow]: a page on screen joins the
/// run and shows its translation as soon as it is in.
void translateChapter({
  required List<String> pages,
  required int page,
  required bool isFile,
  required Map<String, String> headers,
  required TranslatorConfig config,
  bool again = false,
}) {
  if (pages.isEmpty) return;
  final active = activeChapter.value;
  if (!again &&
      active != null &&
      !active.progress.cancelled &&
      _activeConfig == config &&
      listEquals(active.pages, pages)) {
    active.focus(page);
    translateWindow.value = pages.toSet();
    return;
  }
  active?.cancel();
  Future<Uint8List> read(String id) =>
      readPage(id, isFile: isFile, headers: headers);
  _activeConfig = config;
  activeChapter.value = getIt<TranslatePage>().chapter(
    [
      for (final (i, id) in pages.indexed)
        (
          pageId: id,
          readImage: () => read(id),
          previousPageId: i > 0 ? pages[i - 1] : null,
          readPrevious: config.joinPages && i > 0
              ? () => read(pages[i - 1])
              : null,
        ),
    ],
    from: page.clamp(0, pages.length - 1),
    config: config,
  );
  // After the run took its pages, so they join it instead of starting
  // their own.
  translateWindow.value = pages.toSet();
}

/// Stops translating the chapter: pages not started stay as they are.
void stopChapterTranslation() {
  activeChapter.value?.cancel();
  translateWindow.value = const {};
}

/// How many of [pages] have no stored translation for [config].
Future<int> untranslatedPages(
  List<String> pages,
  TranslatorConfig config,
) async {
  final translate = getIt<TranslatePage>();
  var missing = 0;
  for (final page in pages) {
    if (await translate.cached(page, config) == null) missing++;
  }
  return missing;
}

/// Rough tokens a server spends on [pages] pages of a chapter: their text
/// in and out, the instructions, and the glossary.
int estimatedChapterTokens(int pages) => pages * 400;

/// Pages (ids) whose stored translation was just dropped: a
/// `TranslatedPage` showing one of them starts over.
final translatedAgain = StreamController<Set<String>>.broadcast();

/// Translates [pageIds] again with [config] (another try with the same
/// model; a new model or language translates anew by itself): drops their
/// stored translations, keeping the text read off them, and tells the
/// pages, which translate again when they are near the reader.
Future<void> translateAgain(
  Iterable<String> pageIds,
  TranslatorConfig config,
) async {
  final ids = pageIds.toSet();
  await getIt<TranslatePage>().forget(ids, config);
  translatedAgain.add(ids);
}

/// The bytes of a page: the file, or the copy the image cache keeps.
Future<Uint8List> readPage(
  String page, {
  required bool isFile,
  required Map<String, String> headers,
}) async => isFile
    ? File(page).readAsBytes()
    : (await comicImageCache.getSingleFile(
        page,
        key: page,
        headers: headers,
      )).readAsBytes();
