import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:hive_ce/hive.dart';
import 'package:injectable/injectable.dart';
import 'package:yoru/core/storage/hive_boxes.dart';
import 'package:yoru/features/translate/data/datasources/translation_cache.dart';
import 'package:yoru/features/translate/data/ocr/ocr_models.dart';
import 'package:yoru/features/translate/domain/entities/translated_chapter.dart';
import 'package:yoru/features/translate/domain/repositories/translation_storage_repository.dart';

/// Translated chapters in Hive (`translated_chapters`, keyed by
/// `comic|chapter`); their pages' translations in [TranslationCache].
@LazySingleton(as: TranslationStorageRepository)
class TranslationStorageRepositoryImpl implements TranslationStorageRepository {
  TranslationStorageRepositoryImpl(
    @Named(HiveBoxes.translatedChapters) this._box,
    this._cache,
    this._models,
  );

  final Box<String> _box;
  final TranslationCache _cache;
  final OcrModels _models;

  @override
  Future<void> record(TranslatedChapter chapter) {
    TranslatedChapter? before;
    if (_box.get(chapter.key) case final raw?) {
      try {
        before = TranslatedChapter.fromJson(
          jsonDecode(raw) as Map<String, dynamic>,
        );
      } catch (_) {
        // Unreadable: replaced.
      }
    }
    return _box.put(
      chapter.key,
      jsonEncode(chapter.mergedInto(before).toJson()),
    );
  }

  @override
  Future<List<StoredChapter>> chapters() async {
    final stored = <StoredChapter>[];
    final gone = <String>[];
    for (final key in _box.keys.cast<String>()) {
      final TranslatedChapter chapter;
      try {
        chapter = TranslatedChapter.fromJson(
          jsonDecode(_box.get(key)!) as Map<String, dynamic>,
        );
      } catch (e) {
        debugPrint('TranslationStorage: unreadable $key: $e');
        gone.add(key);
        continue;
      }
      var pages = 0;
      var bytes = 0;
      for (final page in chapter.pages) {
        final b = await _cache.pageBytes(page);
        if (b > 0) pages++;
        bytes += b;
      }
      if (pages == 0) {
        gone.add(key);
      } else {
        stored.add((chapter: chapter, pages: pages, bytes: bytes));
      }
    }
    if (gone.isNotEmpty) await _box.deleteAll(gone);
    return stored..sort((a, b) => b.chapter.at.compareTo(a.chapter.at));
  }

  @override
  Future<void> removeChapter(TranslatedChapter chapter) async {
    await Future.wait([for (final p in chapter.pages) _cache.removePage(p)]);
    await _box.delete(chapter.key);
  }

  @override
  Future<int> translationsSize() => _cache.size();

  @override
  Future<void> clearTranslations() async {
    await _cache.clear();
    await _box.clear();
  }

  @override
  Future<int> ocrModelsSize() => _models.size();

  @override
  Future<void> deleteOcrModels() => _models.delete();
}
