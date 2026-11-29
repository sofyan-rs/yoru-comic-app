import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:hive_ce/hive.dart';
import 'package:injectable/injectable.dart';
import 'package:yoru/core/storage/hive_boxes.dart';
import 'package:yoru/features/translate/domain/entities/glossary.dart';
import 'package:yoru/features/translate/domain/repositories/glossary_repository.dart';

/// Glossaries in Hive (`glossaries`), one JSON list per `comic|language`.
/// Kept in Hive, not the cache: the reader's own entries must not be
/// cleared with it.
@LazySingleton(as: GlossaryRepository)
class GlossaryRepositoryImpl implements GlossaryRepository {
  GlossaryRepositoryImpl(@Named(HiveBoxes.glossaries) this._box);

  final Box<String> _box;

  static String _key(String comic, String language) =>
      '$comic|${language.toLowerCase()}';

  @override
  List<GlossaryEntry> get(String comic, String language) {
    final raw = _box.get(_key(comic, language));
    if (raw == null) return const [];
    try {
      return [
        for (final e in jsonDecode(raw) as List<dynamic>)
          GlossaryEntry.fromJson(e as Map<String, dynamic>),
      ];
    } catch (e) {
      debugPrint('Glossary: unreadable for $comic: $e');
      return const [];
    }
  }

  @override
  Future<void> save(
    String comic,
    String language,
    List<GlossaryEntry> entries,
  ) {
    final key = _key(comic, language);
    if (entries.isEmpty) return _box.delete(key);
    return _box.put(key, jsonEncode([for (final e in entries) e.toJson()]));
  }

  @override
  Stream<List<GlossaryEntry>> watch(String comic, String language) =>
      _box.watch(key: _key(comic, language)).map((_) => get(comic, language));
}
