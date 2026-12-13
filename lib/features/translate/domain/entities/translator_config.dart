import 'package:yoru/features/settings/domain/entities/app_settings.dart';

/// Writing the pages are in, which picks the OCR model.
enum OcrScript {
  /// Japanese (also vertical), Chinese and English.
  cjk,
  korean,

  /// English: its own model reads comic lettering better than [latin]'s.
  english,

  /// Other languages in Latin letters, with their accents.
  latin;

  /// How big the detector sees a page (its long side): bigger for Latin
  /// letters, whose small lettering it otherwise misses or cuts (names
  /// misread); Japanese and Chinese read as well at less, faster.
  int get detectSide => this == cjk ? 960 : 1600;

  /// The setting's value as a script; unknown values (and `auto`) are
  /// [cjk].
  static OcrScript parse(String value) =>
      values.firstWhere((s) => s.name == value, orElse: () => cjk);

  /// The script a comic in [language] (an ISO 639-1 code, as sources give
  /// it) is written in: [cjk] for Japanese and Chinese, and when not known
  /// (`all`, a multi-language source); [english] for English; [latin] for
  /// the rest.
  static OcrScript forLanguage(String? language) {
    final code = (language ?? '').toLowerCase();
    if (code.isEmpty || code == 'all') return cjk;
    if (code.startsWith('ja') || code.startsWith('zh')) return cjk;
    if (code.startsWith('ko')) return korean;
    if (code.startsWith('en')) return english;
    return latin;
  }
}

/// Which recognition model reads the lines, beside the script's own.
enum OcrModel {
  /// The script's PaddleOCR v5 model.
  standard,

  /// PP-OCRv6 small fine-tuned on manga lettering: Japanese only, read
  /// with the [OcrScript.cjk] script.
  manga,
}

/// How pages are translated: the app reads the text ([script]), an
/// OpenAI-compatible chat API translates it.
class TranslatorConfig {
  const TranslatorConfig({
    required this.baseUrl,
    required this.apiKey,
    required this.model,
    required this.language,
    this.script = OcrScript.cjk,
    this.notes = '',
    this.comic = '',
    this.comicKey = '',
    this.autoScript = false,
    this.googleTranslate = false,
    this.sourceLanguage = '',
    this.joinPages = false,
  });

  /// The config to translate with, or null when the server or model is
  /// missing.
  static TranslatorConfig? configured(AppSettings s) {
    final config = TranslatorConfig.fromSettings(s);
    return config.isReady ? config : null;
  }

  /// From the settings; an empty language means the app's language.
  factory TranslatorConfig.fromSettings(AppSettings s) => TranslatorConfig(
    baseUrl: normalizeBaseUrl(s.translateBaseUrl),
    apiKey: s.translateApiKey.trim(),
    model: s.translateModel.trim(),
    language: s.translateLanguage.trim().isNotEmpty
        ? s.translateLanguage.trim()
        : switch (s.language) {
            AppLanguage.english => 'English',
            AppLanguage.indonesian => 'Indonesian',
          },
    script: OcrScript.parse(s.translateScript),
    autoScript: s.translateScript == 'auto',
    googleTranslate:
        s.translateEngine == 'google' || s.translateEngine == 'mlkit',
    notes: s.translateNotes.trim(),
  );

  /// This config for pages of the comic titled [title] (keyed [key], for
  /// its glossary), from a source in [sourceLanguage]: with [autoScript],
  /// read as that language is written.
  TranslatorConfig forComic(
    String title, {
    String key = '',
    String? sourceLanguage,
  }) => TranslatorConfig(
    baseUrl: baseUrl,
    apiKey: apiKey,
    model: model,
    language: language,
    script: autoScript ? OcrScript.forLanguage(sourceLanguage) : script,
    notes: notes,
    comic: title,
    comicKey: key,
    googleTranslate: googleTranslate,
    sourceLanguage: sourceLanguage ?? '',
  );

  /// This config translating into [target] instead.
  TranslatorConfig inLanguage(String target) => TranslatorConfig(
    baseUrl: baseUrl,
    apiKey: apiKey,
    model: model,
    language: target,
    script: script,
    notes: notes,
    comic: comic,
    comicKey: comicKey,
    autoScript: autoScript,
    googleTranslate: googleTranslate,
    sourceLanguage: sourceLanguage,
    joinPages: joinPages,
  );

  /// This config with [joinPages] set to [join].
  TranslatorConfig joined(bool join) => TranslatorConfig(
    baseUrl: baseUrl,
    apiKey: apiKey,
    model: model,
    language: language,
    script: script,
    notes: notes,
    comic: comic,
    comicKey: comicKey,
    autoScript: autoScript,
    googleTranslate: googleTranslate,
    sourceLanguage: sourceLanguage,
    joinPages: join,
  );

  /// Pages are shown one under the other (the vertical reader): a balloon
  /// cut where one image ends and the next begins is read across the seam,
  /// and translated by the lower page.
  final bool joinPages;

  /// API root without a trailing slash, e.g. `https://api.openai.com/v1`.
  final String baseUrl;

  /// Empty for servers without a key (Ollama, LM Studio).
  final String apiKey;
  final String model;

  /// Target language, in English.
  final String language;

  /// Writing of the pages.
  final OcrScript script;

  /// The model that reads the lines: [OcrModel.manga] for a comic in
  /// Japanese read as [OcrScript.cjk], which it reads better (vertical
  /// lettering, small kana); else [OcrModel.standard].
  OcrModel get reader =>
      script == OcrScript.cjk && sourceLanguage.toLowerCase().startsWith('ja')
      ? OcrModel.manga
      : OcrModel.standard;

  /// [script] is picked by the comic's language ([forComic]).
  final bool autoScript;

  /// Translated by Google Translate's free endpoint, without an AI model.
  final bool googleTranslate;

  /// The comic's language as its source gives it (`ja`, `en`…); empty when
  /// not known. Google Translate translates from it.
  final String sourceLanguage;

  /// The user's own instructions for the translations.
  final String notes;

  /// Title of the comic, for context; empty when not known.
  final String comic;

  /// Key of the comic, whose glossary is used; empty for none. Not part of
  /// [cacheTag]: the glossary only grows.
  final String comicKey;

  /// Enough is set to make a request: Google Translate, or a server and its
  /// model.
  bool get isReady =>
      googleTranslate || (baseUrl.isNotEmpty && model.isNotEmpty);

  /// Part of the cache key: a page translated by another model, into
  /// another language or with other notes is translated again.
  String get cacheTag =>
      (googleTranslate
          ? 'google:$sourceLanguage|$language|${script.name}'
          : '$baseUrl|$model|$language|${script.name}|$notes') +
      ocrTag +
      (joinPages ? '|join' : '');

  /// Part of the cache keys of what is read and translated: empty for the
  /// standard model, so what it read before stays.
  String get ocrTag => reader == OcrModel.standard ? '' : '|${reader.name}';

  @override
  bool operator ==(Object other) =>
      other is TranslatorConfig &&
      other.baseUrl == baseUrl &&
      other.apiKey == apiKey &&
      other.model == model &&
      other.language == language &&
      other.script == script &&
      other.autoScript == autoScript &&
      other.googleTranslate == googleTranslate &&
      other.sourceLanguage == sourceLanguage &&
      other.notes == notes &&
      other.comic == comic &&
      other.comicKey == comicKey &&
      other.joinPages == joinPages;

  @override
  int get hashCode => Object.hash(
    baseUrl,
    apiKey,
    model,
    language,
    script,
    notes,
    comic,
    comicKey,
    googleTranslate,
    sourceLanguage,
    joinPages,
  );

  /// Trims, drops trailing slashes and a pasted `/chat/completions`, and
  /// adds `https://` when no scheme is given.
  static String normalizeBaseUrl(String url) {
    var u = url.trim();
    if (u.isEmpty) return '';
    if (!u.contains('://')) u = 'https://$u';
    u = u.replaceAll(RegExp(r'/+$'), '');
    const suffix = '/chat/completions';
    if (u.endsWith(suffix)) u = u.substring(0, u.length - suffix.length);
    return u;
  }
}
