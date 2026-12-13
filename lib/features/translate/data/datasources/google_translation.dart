import 'package:dio/dio.dart';
import 'package:injectable/injectable.dart';
import 'package:yoru/core/di/register_module.dart';
import 'package:yoru/core/error/exceptions.dart';
import 'package:yoru/features/translate/domain/entities/translator_config.dart';

/// Google Translate's free web endpoint (the one its Chrome extension
/// uses): no key, no download, every platform. Plainer than an AI model: it
/// cannot fix misread text or follow notes, and Google may throttle it.
@lazySingleton
class GoogleTranslation {
  GoogleTranslation(@Named(filesDio) this._dio);

  final Dio _dio;

  static const _url = 'https://clients5.google.com/translate_a/t';

  /// Texts go together in requests of about this many characters, short of
  /// what a URL holds.
  static const _batchChars = 1500;

  /// [texts] translated from the comic's language into [config]'s.
  Future<List<String>> translate(
    List<String> texts, {
    required TranslatorConfig config,
  }) async {
    final target = googleTarget(config.language);
    if (target == null) {
      throw ServerException(
        'Google Translate cannot translate into ${config.language}',
      );
    }
    final source = googleSource(config.sourceLanguage);
    final out = List<String>.filled(texts.length, '');
    final batch = <int>[];
    var chars = 0;
    Future<void> send() async {
      if (batch.isEmpty) return;
      final asked = [...batch];
      batch.clear();
      chars = 0;
      final answer = await _ask(
        [for (final i in asked) texts[i]],
        source,
        target,
      );
      for (var k = 0; k < asked.length && k < answer.length; k++) {
        out[asked[k]] = answer[k];
      }
    }

    for (var i = 0; i < texts.length; i++) {
      final text = texts[i].trim();
      if (text.isEmpty) continue;
      if (chars > 0 && chars + text.length > _batchChars) await send();
      batch.add(i);
      chars += text.length;
    }
    await send();
    return out;
  }

  Future<List<String>> _ask(
    List<String> texts,
    String source,
    String target,
  ) async {
    try {
      final response = await _dio.get<Object?>(
        _url,
        queryParameters: {
          'client': 'dict-chrome-ex',
          'sl': source,
          'tl': target,
          'q': texts,
        },
        options: Options(
          responseType: ResponseType.json,
          listFormat: ListFormat.multi,
        ),
      );
      return parseGoogleTranslations(response.data);
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      throw ServerException(
        status == 429
            ? 'Google Translate: too many requests, try again later'
            : 'Google Translate: ${e.message ?? e.type.name}',
        statusCode: status,
      );
    }
  }
}

/// The translations in Google's answer, one for each text asked: plain
/// strings (`["Hai", …]`), or with the language it found (`[["Hai",
/// "en"], …]`) when asked to detect it.
List<String> parseGoogleTranslations(Object? data) {
  if (data is! List) {
    throw const ServerException('Google Translate: unexpected answer');
  }
  return [
    for (final item in data)
      switch (item) {
        final String text => text.trim(),
        [final String text, ...] => text.trim(),
        _ => '',
      },
  ];
}

/// Google's code for the comic's language as its source gives it (`ja`,
/// `pt-br`…), or `auto` when not known.
String googleSource(String code) {
  final lower = code.toLowerCase().replaceAll('_', '-');
  if (lower.isEmpty || lower == 'all') return 'auto';
  if (lower == 'zh-hk' || lower == 'zh-tw') return 'zh-TW';
  final base = lower.split('-').first;
  return switch (base) {
    'zh' => 'zh-CN',
    'jp' => 'ja',
    'kr' => 'ko',
    _ => base,
  };
}

/// Google's code for a target language by its English name (as
/// `translateLanguages` names them), or null when not known.
String? googleTarget(String name) => _targets[name.trim().toLowerCase()];

const _targets = {
  'english': 'en',
  'indonesian': 'id',
  'malay': 'ms',
  'javanese': 'jw',
  'sundanese': 'su',
  'filipino': 'tl',
  'vietnamese': 'vi',
  'thai': 'th',
  'spanish': 'es',
  'portuguese': 'pt',
  'french': 'fr',
  'german': 'de',
  'italian': 'it',
  'russian': 'ru',
  'turkish': 'tr',
  'arabic': 'ar',
  'hindi': 'hi',
  'chinese (simplified)': 'zh-CN',
  'chinese': 'zh-CN',
  'chinese (traditional)': 'zh-TW',
  'japanese': 'ja',
  'korean': 'ko',
};
