import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:injectable/injectable.dart';
import 'package:path_provider/path_provider.dart';
import 'package:yoru/features/translate/domain/entities/page_translation.dart';

/// Translated pages (and the text read off them) as small JSON files in
/// the app's cache directory, so a page read again costs no request. Kept
/// out of Hive: it is a cache the system may clear.
///
/// Each page has a folder (`translations/<sha1 of page>/`) holding one file
/// per [key] (`<sha1 of key>.json`), so a page's translations in every
/// language and model can be measured and dropped together.
abstract interface class TranslationCache {
  Future<PageTranslation?> get(String page, String key);

  Future<void> put(String page, String key, PageTranslation translation);

  Future<void> remove(String page, String key);

  /// Bytes stored for [page]; 0 when nothing is.
  Future<int> pageBytes(String page);

  /// Drops everything stored for [page].
  Future<void> removePage(String page);

  /// Bytes stored for every page.
  Future<int> size();

  /// Drops everything stored.
  Future<void> clear();
}

@LazySingleton(as: TranslationCache)
class TranslationCacheImpl implements TranslationCache {
  TranslationCacheImpl() : this.at(getApplicationCacheDirectory());

  /// Kept under [root] instead of the app's cache directory.
  @visibleForTesting
  TranslationCacheImpl.at(Future<Directory> root) : _dir = _open(root);

  static Future<Directory> _open(Future<Directory> root) async {
    final dir = Directory('${(await root).path}/translations');
    await dir.create(recursive: true);
    return dir;
  }

  final Future<Directory> _dir;

  static String _hash(String s) => sha1.convert(utf8.encode(s)).toString();

  Future<Directory> _pageDir(String page) async =>
      Directory('${(await _dir).path}/${_hash(page)}');

  Future<File> _file(String page, String key) async =>
      File('${(await _pageDir(page)).path}/${_hash(key)}.json');

  /// Where [key] was kept before pages had folders.
  Future<File> _legacy(String key) async =>
      File('${(await _dir).path}/${_hash(key)}.json');

  @override
  Future<PageTranslation?> get(String page, String key) async {
    try {
      var file = await _file(page, key);
      if (!await file.exists()) {
        final legacy = await _legacy(key);
        if (!await legacy.exists()) return null;
        // Into its page's folder, so it is counted and dropped with it.
        await file.parent.create(recursive: true);
        file = await legacy.rename(file.path);
      }
      return PageTranslation.fromJson(
        jsonDecode(await file.readAsString()) as Map<String, dynamic>,
      );
    } catch (e) {
      debugPrint('TranslationCache: $e');
      return null;
    }
  }

  @override
  Future<void> remove(String page, String key) async {
    try {
      for (final file in [await _file(page, key), await _legacy(key)]) {
        if (await file.exists()) await file.delete();
      }
    } catch (e) {
      debugPrint('TranslationCache: $e');
    }
  }

  @override
  Future<void> put(String page, String key, PageTranslation translation) async {
    try {
      final file = await _file(page, key);
      await file.parent.create(recursive: true);
      await file.writeAsString(jsonEncode(translation));
    } catch (e) {
      debugPrint('TranslationCache: $e');
    }
  }

  @override
  Future<int> pageBytes(String page) async {
    try {
      final dir = await _pageDir(page);
      if (!await dir.exists()) return 0;
      return await _bytes(dir);
    } catch (e) {
      debugPrint('TranslationCache: $e');
      return 0;
    }
  }

  @override
  Future<void> removePage(String page) async {
    try {
      final dir = await _pageDir(page);
      if (await dir.exists()) await dir.delete(recursive: true);
    } catch (e) {
      debugPrint('TranslationCache: $e');
    }
  }

  @override
  Future<int> size() async {
    try {
      return await _bytes(await _dir);
    } catch (e) {
      debugPrint('TranslationCache: $e');
      return 0;
    }
  }

  @override
  Future<void> clear() async {
    try {
      await for (final f in (await _dir).list()) {
        await f.delete(recursive: true);
      }
    } catch (e) {
      debugPrint('TranslationCache: $e');
    }
  }

  static Future<int> _bytes(Directory dir) async {
    var total = 0;
    await for (final f in dir.list(recursive: true)) {
      if (f is File) total += await f.length();
    }
    return total;
  }
}
