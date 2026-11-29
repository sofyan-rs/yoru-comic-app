import 'dart:math';

import 'package:injectable/injectable.dart';
import 'package:yoru/features/translate/domain/entities/glossary.dart';
import 'package:yoru/features/translate/domain/repositories/glossary_repository.dart';

/// Reads and edits a comic's glossary (in one target language). An entry
/// the reader adds or changes is locked: the model never replaces it.
@injectable
class ManageGlossary {
  const ManageGlossary(this._repository);

  final GlossaryRepository _repository;

  List<GlossaryEntry> get(String comic, String language) =>
      _repository.get(comic, language);

  Stream<List<GlossaryEntry>> watch(String comic, String language) =>
      _repository.watch(comic, language);

  /// Puts [entry] in place of [replacing] (an entry of the glossary), or
  /// adds it; an entry with its source already there is replaced too.
  Future<void> put(
    String comic,
    String language,
    GlossaryEntry entry, {
    GlossaryEntry? replacing,
  }) {
    final locked = entry.copyWith(
      source: entry.source.trim(),
      target: entry.target.trim(),
      note: entry.note.trim(),
      locked: true,
    );
    final same = locked.source.toLowerCase();
    final entries = [
      for (final e in _repository.get(comic, language))
        if (e != replacing && e.source.toLowerCase() != same) e,
    ];
    // Where it was, so editing does not move it to the end.
    final at = replacing == null
        ? -1
        : _repository.get(comic, language).indexOf(replacing);
    entries.insert(at < 0 ? entries.length : min(at, entries.length), locked);
    return _repository.save(comic, language, entries);
  }

  Future<void> remove(String comic, String language, GlossaryEntry entry) =>
      _repository.save(comic, language, [
        for (final e in _repository.get(comic, language))
          if (e != entry) e,
      ]);
}
