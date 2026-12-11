import 'package:injectable/injectable.dart';
import 'package:yoru/features/translate/domain/entities/translated_chapter.dart';
import 'package:yoru/features/translate/domain/repositories/translation_storage_repository.dart';

/// Lists and drops what translating keeps on the device.
@injectable
class ManageTranslationStorage {
  const ManageTranslationStorage(this._repository);

  final TranslationStorageRepository _repository;

  Future<void> record(TranslatedChapter chapter) => _repository.record(chapter);

  Future<List<StoredChapter>> chapters() => _repository.chapters();

  Future<void> removeChapter(TranslatedChapter chapter) =>
      _repository.removeChapter(chapter);

  Future<int> translationsSize() => _repository.translationsSize();

  Future<void> clearTranslations() => _repository.clearTranslations();

  Future<int> ocrModelsSize() => _repository.ocrModelsSize();

  Future<void> deleteOcrModels() => _repository.deleteOcrModels();
}
