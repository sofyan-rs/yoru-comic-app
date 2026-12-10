import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:yoru/core/l10n/app_language.dart';

export 'package:yoru/core/l10n/app_language.dart';

part 'app_settings.freezed.dart';

/// App theme. Plain Dart so the domain layer stays free of Flutter.
enum AppThemeMode { system, light, dark }

/// How chapter pages are laid out in the reader.
enum ReadingDirection {
  /// One long vertical strip.
  vertical,

  /// One page at a time, swipe from right to left (manga).
  rightToLeft,

  /// One page at a time, swipe from left to right.
  leftToRight,
}

/// How a page is scaled in the reader.
enum PageFit { width, height }

/// Widest a page fitted to width grows on a wide screen. Phones are
/// narrower than all but [full] anyway.
enum ReaderWidth { narrow, medium, wide, full }

/// What the tabs on the Bookmarks screen split bookmarks by.
enum BookmarkGrouping {
  /// All / Updated / Completed.
  status,

  /// One tab per source.
  source,

  /// One tab per user category, plus Uncategorized.
  category,
}

/// What the Bookmarks list is ordered by.
enum BookmarkSort {
  /// `Bookmark.updatedDate`: when added or new chapters were found. The
  /// order bookmarks had before sorting was added.
  updated,

  /// Title, case ignored.
  title,

  /// Number of chapters.
  chapters,

  /// Release date of the newest chapter.
  latestChapter,

  /// When the comic was bookmarked.
  added,

  /// When a chapter of the comic was last read.
  lastRead,

  /// Chapters not read yet, the count badge.
  unread,
}

enum SortDirection { ascending, descending }

/// Auto-scroll speed levels; each level scrolls [autoScrollStep] px/s.
const autoScrollMin = 1;
const autoScrollMax = 10;
const autoScrollStep = 40.0;

@freezed
abstract class AppSettings with _$AppSettings {
  const factory AppSettings({
    @Default(AppThemeMode.system) AppThemeMode themeMode,

    /// Language of the app's own text.
    @Default(AppLanguage.english) AppLanguage language,
    @Default(ReadingDirection.vertical) ReadingDirection readingDirection,
    @Default(PageFit.width) PageFit pageFit,
    @Default(ReaderWidth.medium) ReaderWidth readerWidth,

    /// Sideways directions on a wide, landscape screen: two pages side by
    /// side, the first (the cover) alone.
    @Default(false) bool twoPages,

    /// Keep the screen awake while a chapter is open.
    @Default(true) bool keepScreenOn,

    /// 8px gap between pages.
    @Default(false) bool pageGap,

    /// Thin page progress line at the bottom while the controls are hidden.
    @Default(true) bool progressBar,

    /// Vertical reader: the next and previous chapters join the page list,
    /// so reading runs on from one chapter into the next.
    @Default(false) bool infiniteScroll,

    /// Auto-scroll speed level, [autoScrollMin] to [autoScrollMax].
    @Default(3) int autoScrollSpeed,

    /// Incognito mode: the reader records no history.
    @Default(false) bool incognito,

    /// A comic's cover flies from its card into its details when opened.
    @Default(false) bool coverAnimation,

    /// The "lalala pipipi" sound while Home refreshes.
    @Default(true) bool kururinSound,

    /// Keeps the Home refresh animation (and sound) going until the song
    /// ends, instead of stopping when the refresh finishes.
    @Default(false) bool lalalaUntilFinish,
    @Default(BookmarkGrouping.status) BookmarkGrouping bookmarkGrouping,
    @Default(BookmarkSort.updated) BookmarkSort bookmarkSort,
    @Default(SortDirection.descending) SortDirection bookmarkSortDirection,

    /// DNS over HTTPS: '' (off, the system DNS), a preset id from
    /// `dohPresets`, or a custom `https://…/dns-query` URL.
    @Default('') String dnsOverHttps,

    /// Page translation (`features/translate`), turned on in the reader's
    /// menu: an OpenAI-compatible API root, e.g. `https://api.openai.com/v1` or a
    /// local `http://192.168.1.2:11434/v1` (Ollama).
    @Default('') String translateBaseUrl,

    /// Sent as `Authorization: Bearer`; empty for local servers. Stays on
    /// the device: settings are not in backups or sync.
    @Default('') String translateApiKey,

    /// Model id, e.g. `gpt-4o-mini` or `qwen2.5vl:7b`.
    @Default('') String translateModel,

    /// Language to translate into, in English (`Indonesian`); empty for
    /// the app's language.
    @Default('') String translateLanguage,

    /// What translates pages: `api` (an OpenAI-compatible server) or
    /// `mlkit` (Google's ML Kit translation, offline).
    @Default('api') String translateEngine,

    /// The user's own instructions for the translations (forms of address,
    /// names, terms), sent with every page.
    @Default('') String translateNotes,

    /// Writing of the pages to translate, which picks the OCR model:
    /// `auto` (by the source's language), `cjk` (Japanese, Chinese,
    /// English), `korean` or `latin`.
    @Default('auto') String translateScript,

    /// Recognition model for Japanese pages: `standard` (the script's own)
    /// or `manga` (PP-OCRv6 fine-tuned on manga, downloaded when chosen).
    @Default('standard') String translateOcrModel,

    /// How the original lettering is hidden: `box` (a white or black box)
    /// or `fill` (a box in the colour behind the letters, when that is one
    /// flat colour, so it blends into the balloon).
    @Default('box') String translateErase,

    /// Translations lettered in capitals, as comics usually are.
    @Default(true) bool translateUppercase,

    /// A font file the user imported for the translations (stored in the
    /// app's support directory); empty for the bundled Comic Neue.
    @Default('') String translateFontPath,

    /// How a server translates the reader's pages: `chapter` (the whole
    /// chapter at once, with a glossary of the comic's names and terms) or
    /// `page` (the pages near the one on screen, as the reader goes). ML
    /// Kit always goes page by page.
    @Default('chapter') String translateMode,

    /// In `chapter` mode, asks before translating each chapter, not only
    /// when translation is turned on.
    @Default(false) bool translateAskEachChapter,
  }) = _AppSettings;
}
