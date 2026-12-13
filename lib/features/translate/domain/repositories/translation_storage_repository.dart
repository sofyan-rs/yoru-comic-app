import 'package:yoru/features/translate/domain/entities/translated_chapter.dart';

/// What translating keeps on the device: the chapters translated, with the
/// translations stored for their pages, and the OCR models.
abstract interface class TranslationStorageRepository {
  /// Notes that [chapter] is being translated (again), into its
  /// languages on top of those it was translated into before.
  Future<void> record(TranslatedChapter chapter);

  /// Chapters with translations stored, the last translated first.
  /// Chapters with none left (the system cleared the cache) are forgotten.
  Future<List<StoredChapter>> chapters();

  /// Drops the translations of [chapter]'s pages, and the chapter.
  Future<void> removeChapter(TranslatedChapter chapter);

  /// Bytes every stored translation takes.
  Future<int> translationsSize();

  /// Drops every stored translation, and the chapters.
  Future<void> clearTranslations();

  /// Bytes the downloaded OCR models take.
  Future<int> ocrModelsSize();

  /// Removes the OCR models; they are downloaded again when needed.
  Future<void> deleteOcrModels();
}
