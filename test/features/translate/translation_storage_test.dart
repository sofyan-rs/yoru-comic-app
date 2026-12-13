import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:mocktail/mocktail.dart';
import 'package:yoru/features/translate/data/datasources/translation_cache.dart';
import 'package:yoru/features/translate/data/ocr/ocr_models.dart';
import 'package:yoru/features/translate/data/repositories/translation_storage_repository_impl.dart';
import 'package:yoru/features/translate/domain/entities/page_translation.dart';
import 'package:yoru/features/translate/domain/entities/translated_chapter.dart';

class _Models extends Mock implements OcrModels {}

const _page = PageTranslation(aspect: 1.5, blocks: []);

TranslatedChapter _chapter(String slug, List<String> pages, int at) =>
    TranslatedChapter(
      comic: 'comic',
      comicTitle: 'Comic',
      cover: '',
      chapter: slug,
      chapterNumber: slug,
      pages: pages,
      at: DateTime.fromMillisecondsSinceEpoch(at),
    );

void main() {
  late Directory dir;
  late TranslationCacheImpl cache;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('yoru_translations_');
    cache = TranslationCacheImpl.at(Future.value(dir));
  });

  tearDown(() async {
    await Hive.close();
    await dir.delete(recursive: true);
  });

  group('TranslationCache', () {
    test(
      'keeps a page\'s translations together, to measure and drop',
      () async {
        await cache.put('p1', 'v12|p1|id', _page);
        await cache.put('p1', 'ocr8|p1|cjk', _page);
        await cache.put('p2', 'v12|p2|id', _page);

        expect(await cache.get('p1', 'v12|p1|id'), isNotNull);
        expect(await cache.pageBytes('p1'), greaterThan(0));
        expect(await cache.pageBytes('nothing'), 0);

        final both = await cache.size();
        await cache.removePage('p1');
        expect(await cache.get('p1', 'v12|p1|id'), isNull);
        expect(await cache.get('p1', 'ocr8|p1|cjk'), isNull);
        expect(await cache.get('p2', 'v12|p2|id'), isNotNull);
        expect(await cache.size(), lessThan(both));

        await cache.clear();
        expect(await cache.size(), 0);
      },
    );

    test('moves a file kept before pages had folders into its page', () async {
      const key = 'v12|p1|id';
      final legacy = File(
        '${dir.path}/translations/${sha1.convert(utf8.encode(key))}.json',
      );
      await legacy.parent.create(recursive: true);
      await legacy.writeAsString(jsonEncode(_page));

      expect(await cache.get('p1', key), isNotNull);
      expect(legacy.existsSync(), isFalse);
      expect(await cache.pageBytes('p1'), greaterThan(0));
    });
  });

  group('TranslationStorageRepository', () {
    late TranslationStorageRepositoryImpl storage;

    setUp(() async {
      Hive.init(dir.path);
      storage = TranslationStorageRepositoryImpl(
        await Hive.openBox<String>('translated_chapters'),
        cache,
        _Models(),
      );
    });

    test('lists chapters with translations, last translated first, '
        'and forgets the ones without', () async {
      await storage.record(_chapter('ch1', ['a1', 'a2'], 1));
      await storage.record(_chapter('ch2', ['b1', 'b2', 'b3'], 2));
      await storage.record(_chapter('ch3', ['c1'], 3));
      await cache.put('a1', 'k', _page);
      await cache.put('b1', 'k', _page);
      await cache.put('b2', 'k', _page);

      final chapters = await storage.chapters();
      expect([for (final c in chapters) c.chapter.chapter], ['ch2', 'ch1']);
      expect(chapters.first.pages, 2);
      expect(chapters.first.bytes, greaterThan(0));

      // ch3 had nothing stored: gone, even once c1 is translated.
      await cache.put('c1', 'k', _page);
      expect((await storage.chapters()).length, 3 - 1);
    });

    test('a chapter keeps every language it was translated into, '
        'the last first', () async {
      TranslatedChapter into(String language) => TranslatedChapter(
        comic: 'comic',
        comicTitle: 'Comic',
        cover: '',
        chapter: 'ch1',
        chapterNumber: '1',
        pages: const ['a1'],
        at: DateTime(2026),
        languages: [language],
      );
      await storage.record(into('English'));
      await storage.record(into('Indonesian'));
      await storage.record(into('English'));
      await cache.put('a1', 'k', _page);

      final [stored] = await storage.chapters();
      expect(stored.chapter.languages, ['English', 'Indonesian']);
    });

    test('deleting a chapter drops its pages only', () async {
      final ch1 = _chapter('ch1', ['a1'], 1);
      await storage.record(ch1);
      await storage.record(_chapter('ch2', ['b1'], 2));
      await cache.put('a1', 'k', _page);
      await cache.put('b1', 'k', _page);

      await storage.removeChapter(ch1);
      expect(await cache.pageBytes('a1'), 0);
      expect(await cache.pageBytes('b1'), greaterThan(0));
      expect(
        [for (final c in await storage.chapters()) c.chapter.chapter],
        ['ch2'],
      );

      await storage.clearTranslations();
      expect(await storage.chapters(), isEmpty);
      expect(await storage.translationsSize(), 0);
    });
  });
}
