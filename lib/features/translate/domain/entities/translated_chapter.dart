/// A chapter the reader translated: what to show for it in the list of
/// stored translations, and its pages (ids), whose translations are
/// measured and dropped together.
class TranslatedChapter {
  const TranslatedChapter({
    required this.comic,
    required this.comicTitle,
    required this.cover,
    required this.chapter,
    required this.chapterNumber,
    required this.pages,
    required this.at,
    this.languages = const [],
  });

  factory TranslatedChapter.fromJson(Map<String, dynamic> json) =>
      TranslatedChapter(
        comic: json['comic'] as String,
        comicTitle: json['comicTitle'] as String? ?? '',
        cover: json['cover'] as String? ?? '',
        chapter: json['chapter'] as String,
        chapterNumber: json['chapterNumber'] as String? ?? '',
        pages: [for (final p in json['pages'] as List<dynamic>) p as String],
        at: DateTime.fromMillisecondsSinceEpoch(json['at'] as int? ?? 0),
        languages: [
          for (final l in json['languages'] as List<dynamic>? ?? const [])
            l as String,
        ],
      );

  /// The comic's key (series slug).
  final String comic;
  final String comicTitle;
  final String cover;

  /// The chapter's slug.
  final String chapter;

  /// Shown as `AppText.chapterName`.
  final String chapterNumber;

  /// Its pages: URLs, or file paths of a downloaded chapter.
  final List<String> pages;

  /// When it was last translated.
  final DateTime at;

  /// Languages it was translated into (`TranslatorConfig.language`), the
  /// last one first.
  final List<String> languages;

  String get key => '$comic|$chapter';

  Map<String, dynamic> toJson() => {
    'comic': comic,
    'comicTitle': comicTitle,
    'cover': cover,
    'chapter': chapter,
    'chapterNumber': chapterNumber,
    'pages': pages,
    'at': at.millisecondsSinceEpoch,
    'languages': languages,
  };

  /// This chapter translated into [language] at [at] too, on top of
  /// [before] (its entry so far).
  TranslatedChapter mergedInto(TranslatedChapter? before) => TranslatedChapter(
    comic: comic,
    comicTitle: comicTitle,
    cover: cover,
    chapter: chapter,
    chapterNumber: chapterNumber,
    pages: pages,
    at: at,
    languages: [
      ...languages,
      for (final l in before?.languages ?? const <String>[])
        if (!languages.contains(l)) l,
    ],
  );
}

/// A [chapter] with translations stored: how many of its pages have one,
/// and the bytes they take.
typedef StoredChapter = ({TranslatedChapter chapter, int pages, int bytes});
