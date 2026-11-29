import 'package:yoru/features/translate/domain/entities/glossary.dart';

/// The glossary of each comic, per language it is translated into.
abstract interface class GlossaryRepository {
  /// The entries for [comic] (its key) in [language]; empty when none.
  List<GlossaryEntry> get(String comic, String language);

  /// Replaces the entries for [comic] in [language].
  Future<void> save(String comic, String language, List<GlossaryEntry> entries);

  /// [comic]'s glossary in [language] each time it changes.
  Stream<List<GlossaryEntry>> watch(String comic, String language);
}
