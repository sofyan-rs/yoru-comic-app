// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'app_settings.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$AppSettings {

 AppThemeMode get themeMode;/// Language of the app's own text.
 AppLanguage get language; ReadingDirection get readingDirection; PageFit get pageFit; ReaderWidth get readerWidth;/// Sideways directions on a wide, landscape screen: two pages side by
/// side, the first (the cover) alone.
 bool get twoPages;/// Keep the screen awake while a chapter is open.
 bool get keepScreenOn;/// 8px gap between pages.
 bool get pageGap;/// Thin page progress line at the bottom while the controls are hidden.
 bool get progressBar;/// Vertical reader: the next and previous chapters join the page list,
/// so reading runs on from one chapter into the next.
 bool get infiniteScroll;/// Auto-scroll speed level, [autoScrollMin] to [autoScrollMax].
 int get autoScrollSpeed;/// Incognito mode: the reader records no history.
 bool get incognito;/// A comic's cover flies from its card into its details when opened.
 bool get coverAnimation;/// The "lalala pipipi" sound while Home refreshes.
 bool get kururinSound;/// Keeps the Home refresh animation (and sound) going until the song
/// ends, instead of stopping when the refresh finishes.
 bool get lalalaUntilFinish; BookmarkGrouping get bookmarkGrouping; BookmarkSort get bookmarkSort; SortDirection get bookmarkSortDirection;/// DNS over HTTPS: '' (off, the system DNS), a preset id from
/// `dohPresets`, or a custom `https://…/dns-query` URL.
 String get dnsOverHttps;/// Page translation (`features/translate`), turned on in the reader's
/// menu: an OpenAI-compatible API root, e.g. `https://api.openai.com/v1` or a
/// local `http://192.168.1.2:11434/v1` (Ollama).
 String get translateBaseUrl;/// Sent as `Authorization: Bearer`; empty for local servers. Stays on
/// the device: settings are not in backups or sync.
 String get translateApiKey;/// Model id, e.g. `gpt-4o-mini` or `qwen2.5vl:7b`.
 String get translateModel;/// Language to translate into, in English (`Indonesian`); empty for
/// the app's language.
 String get translateLanguage;/// What translates pages: `api` (an OpenAI-compatible server) or
/// `mlkit` (Google's ML Kit translation, offline).
 String get translateEngine;/// The user's own instructions for the translations (forms of address,
/// names, terms), sent with every page.
 String get translateNotes;/// Writing of the pages to translate, which picks the OCR model:
/// `auto` (by the source's language), `cjk` (Japanese, Chinese,
/// English), `korean` or `latin`.
 String get translateScript;/// Recognition model for Japanese pages: `standard` (the script's own)
/// or `manga` (PP-OCRv6 fine-tuned on manga, downloaded when chosen).
 String get translateOcrModel;/// How the original lettering is hidden: `box` (a white or black box)
/// or `fill` (a box in the colour behind the letters, when that is one
/// flat colour, so it blends into the balloon).
 String get translateErase;/// Translations lettered in capitals, as comics usually are.
 bool get translateUppercase;/// A font file the user imported for the translations (stored in the
/// app's support directory); empty for the bundled Comic Neue.
 String get translateFontPath;/// How a server translates the reader's pages: `chapter` (the whole
/// chapter at once, with a glossary of the comic's names and terms) or
/// `page` (the pages near the one on screen, as the reader goes). ML
/// Kit always goes page by page.
 String get translateMode;/// In `chapter` mode, asks before translating each chapter, not only
/// when translation is turned on.
 bool get translateAskEachChapter;
/// Create a copy of AppSettings
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AppSettingsCopyWith<AppSettings> get copyWith => _$AppSettingsCopyWithImpl<AppSettings>(this as AppSettings, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as AppSettings;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AppSettings&&(identical(other.themeMode, _this.themeMode) || other.themeMode == _this.themeMode)&&(identical(other.language, _this.language) || other.language == _this.language)&&(identical(other.readingDirection, _this.readingDirection) || other.readingDirection == _this.readingDirection)&&(identical(other.pageFit, _this.pageFit) || other.pageFit == _this.pageFit)&&(identical(other.readerWidth, _this.readerWidth) || other.readerWidth == _this.readerWidth)&&(identical(other.twoPages, _this.twoPages) || other.twoPages == _this.twoPages)&&(identical(other.keepScreenOn, _this.keepScreenOn) || other.keepScreenOn == _this.keepScreenOn)&&(identical(other.pageGap, _this.pageGap) || other.pageGap == _this.pageGap)&&(identical(other.progressBar, _this.progressBar) || other.progressBar == _this.progressBar)&&(identical(other.infiniteScroll, _this.infiniteScroll) || other.infiniteScroll == _this.infiniteScroll)&&(identical(other.autoScrollSpeed, _this.autoScrollSpeed) || other.autoScrollSpeed == _this.autoScrollSpeed)&&(identical(other.incognito, _this.incognito) || other.incognito == _this.incognito)&&(identical(other.coverAnimation, _this.coverAnimation) || other.coverAnimation == _this.coverAnimation)&&(identical(other.kururinSound, _this.kururinSound) || other.kururinSound == _this.kururinSound)&&(identical(other.lalalaUntilFinish, _this.lalalaUntilFinish) || other.lalalaUntilFinish == _this.lalalaUntilFinish)&&(identical(other.bookmarkGrouping, _this.bookmarkGrouping) || other.bookmarkGrouping == _this.bookmarkGrouping)&&(identical(other.bookmarkSort, _this.bookmarkSort) || other.bookmarkSort == _this.bookmarkSort)&&(identical(other.bookmarkSortDirection, _this.bookmarkSortDirection) || other.bookmarkSortDirection == _this.bookmarkSortDirection)&&(identical(other.dnsOverHttps, _this.dnsOverHttps) || other.dnsOverHttps == _this.dnsOverHttps)&&(identical(other.translateBaseUrl, _this.translateBaseUrl) || other.translateBaseUrl == _this.translateBaseUrl)&&(identical(other.translateApiKey, _this.translateApiKey) || other.translateApiKey == _this.translateApiKey)&&(identical(other.translateModel, _this.translateModel) || other.translateModel == _this.translateModel)&&(identical(other.translateLanguage, _this.translateLanguage) || other.translateLanguage == _this.translateLanguage)&&(identical(other.translateEngine, _this.translateEngine) || other.translateEngine == _this.translateEngine)&&(identical(other.translateNotes, _this.translateNotes) || other.translateNotes == _this.translateNotes)&&(identical(other.translateScript, _this.translateScript) || other.translateScript == _this.translateScript)&&(identical(other.translateOcrModel, _this.translateOcrModel) || other.translateOcrModel == _this.translateOcrModel)&&(identical(other.translateErase, _this.translateErase) || other.translateErase == _this.translateErase)&&(identical(other.translateUppercase, _this.translateUppercase) || other.translateUppercase == _this.translateUppercase)&&(identical(other.translateFontPath, _this.translateFontPath) || other.translateFontPath == _this.translateFontPath)&&(identical(other.translateMode, _this.translateMode) || other.translateMode == _this.translateMode)&&(identical(other.translateAskEachChapter, _this.translateAskEachChapter) || other.translateAskEachChapter == _this.translateAskEachChapter));
}


@override
int get hashCode {
  final _this = this as AppSettings;
  return Object.hashAll([runtimeType,_this.themeMode,_this.language,_this.readingDirection,_this.pageFit,_this.readerWidth,_this.twoPages,_this.keepScreenOn,_this.pageGap,_this.progressBar,_this.infiniteScroll,_this.autoScrollSpeed,_this.incognito,_this.coverAnimation,_this.kururinSound,_this.lalalaUntilFinish,_this.bookmarkGrouping,_this.bookmarkSort,_this.bookmarkSortDirection,_this.dnsOverHttps,_this.translateBaseUrl,_this.translateApiKey,_this.translateModel,_this.translateLanguage,_this.translateEngine,_this.translateNotes,_this.translateScript,_this.translateOcrModel,_this.translateErase,_this.translateUppercase,_this.translateFontPath,_this.translateMode,_this.translateAskEachChapter]);
}

@override
String toString() {
  final _this = this as AppSettings;
  return 'AppSettings(themeMode: ${_this.themeMode}, language: ${_this.language}, readingDirection: ${_this.readingDirection}, pageFit: ${_this.pageFit}, readerWidth: ${_this.readerWidth}, twoPages: ${_this.twoPages}, keepScreenOn: ${_this.keepScreenOn}, pageGap: ${_this.pageGap}, progressBar: ${_this.progressBar}, infiniteScroll: ${_this.infiniteScroll}, autoScrollSpeed: ${_this.autoScrollSpeed}, incognito: ${_this.incognito}, coverAnimation: ${_this.coverAnimation}, kururinSound: ${_this.kururinSound}, lalalaUntilFinish: ${_this.lalalaUntilFinish}, bookmarkGrouping: ${_this.bookmarkGrouping}, bookmarkSort: ${_this.bookmarkSort}, bookmarkSortDirection: ${_this.bookmarkSortDirection}, dnsOverHttps: ${_this.dnsOverHttps}, translateBaseUrl: ${_this.translateBaseUrl}, translateApiKey: ${_this.translateApiKey}, translateModel: ${_this.translateModel}, translateLanguage: ${_this.translateLanguage}, translateEngine: ${_this.translateEngine}, translateNotes: ${_this.translateNotes}, translateScript: ${_this.translateScript}, translateOcrModel: ${_this.translateOcrModel}, translateErase: ${_this.translateErase}, translateUppercase: ${_this.translateUppercase}, translateFontPath: ${_this.translateFontPath}, translateMode: ${_this.translateMode}, translateAskEachChapter: ${_this.translateAskEachChapter})';
}


}

/// @nodoc
abstract mixin class $AppSettingsCopyWith<$Res>  {
  factory $AppSettingsCopyWith(AppSettings value, $Res Function(AppSettings) _then) = _$AppSettingsCopyWithImpl;
@useResult
$Res call({
 AppThemeMode themeMode, AppLanguage language, ReadingDirection readingDirection, PageFit pageFit, ReaderWidth readerWidth, bool twoPages, bool keepScreenOn, bool pageGap, bool progressBar, bool infiniteScroll, int autoScrollSpeed, bool incognito, bool coverAnimation, bool kururinSound, bool lalalaUntilFinish, BookmarkGrouping bookmarkGrouping, BookmarkSort bookmarkSort, SortDirection bookmarkSortDirection, String dnsOverHttps, String translateBaseUrl, String translateApiKey, String translateModel, String translateLanguage, String translateEngine, String translateNotes, String translateScript, String translateOcrModel, String translateErase, bool translateUppercase, String translateFontPath, String translateMode, bool translateAskEachChapter
});




}
/// @nodoc
class _$AppSettingsCopyWithImpl<$Res>
    implements $AppSettingsCopyWith<$Res> {
  _$AppSettingsCopyWithImpl(this._self, this._then);

  final AppSettings _self;
  final $Res Function(AppSettings) _then;

/// Create a copy of AppSettings
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? themeMode = null,Object? language = null,Object? readingDirection = null,Object? pageFit = null,Object? readerWidth = null,Object? twoPages = null,Object? keepScreenOn = null,Object? pageGap = null,Object? progressBar = null,Object? infiniteScroll = null,Object? autoScrollSpeed = null,Object? incognito = null,Object? coverAnimation = null,Object? kururinSound = null,Object? lalalaUntilFinish = null,Object? bookmarkGrouping = null,Object? bookmarkSort = null,Object? bookmarkSortDirection = null,Object? dnsOverHttps = null,Object? translateBaseUrl = null,Object? translateApiKey = null,Object? translateModel = null,Object? translateLanguage = null,Object? translateEngine = null,Object? translateNotes = null,Object? translateScript = null,Object? translateOcrModel = null,Object? translateErase = null,Object? translateUppercase = null,Object? translateFontPath = null,Object? translateMode = null,Object? translateAskEachChapter = null,}) {
  return _then(AppSettings(
themeMode: null == themeMode ? _self.themeMode : themeMode // ignore: cast_nullable_to_non_nullable
as AppThemeMode,language: null == language ? _self.language : language // ignore: cast_nullable_to_non_nullable
as AppLanguage,readingDirection: null == readingDirection ? _self.readingDirection : readingDirection // ignore: cast_nullable_to_non_nullable
as ReadingDirection,pageFit: null == pageFit ? _self.pageFit : pageFit // ignore: cast_nullable_to_non_nullable
as PageFit,readerWidth: null == readerWidth ? _self.readerWidth : readerWidth // ignore: cast_nullable_to_non_nullable
as ReaderWidth,twoPages: null == twoPages ? _self.twoPages : twoPages // ignore: cast_nullable_to_non_nullable
as bool,keepScreenOn: null == keepScreenOn ? _self.keepScreenOn : keepScreenOn // ignore: cast_nullable_to_non_nullable
as bool,pageGap: null == pageGap ? _self.pageGap : pageGap // ignore: cast_nullable_to_non_nullable
as bool,progressBar: null == progressBar ? _self.progressBar : progressBar // ignore: cast_nullable_to_non_nullable
as bool,infiniteScroll: null == infiniteScroll ? _self.infiniteScroll : infiniteScroll // ignore: cast_nullable_to_non_nullable
as bool,autoScrollSpeed: null == autoScrollSpeed ? _self.autoScrollSpeed : autoScrollSpeed // ignore: cast_nullable_to_non_nullable
as int,incognito: null == incognito ? _self.incognito : incognito // ignore: cast_nullable_to_non_nullable
as bool,coverAnimation: null == coverAnimation ? _self.coverAnimation : coverAnimation // ignore: cast_nullable_to_non_nullable
as bool,kururinSound: null == kururinSound ? _self.kururinSound : kururinSound // ignore: cast_nullable_to_non_nullable
as bool,lalalaUntilFinish: null == lalalaUntilFinish ? _self.lalalaUntilFinish : lalalaUntilFinish // ignore: cast_nullable_to_non_nullable
as bool,bookmarkGrouping: null == bookmarkGrouping ? _self.bookmarkGrouping : bookmarkGrouping // ignore: cast_nullable_to_non_nullable
as BookmarkGrouping,bookmarkSort: null == bookmarkSort ? _self.bookmarkSort : bookmarkSort // ignore: cast_nullable_to_non_nullable
as BookmarkSort,bookmarkSortDirection: null == bookmarkSortDirection ? _self.bookmarkSortDirection : bookmarkSortDirection // ignore: cast_nullable_to_non_nullable
as SortDirection,dnsOverHttps: null == dnsOverHttps ? _self.dnsOverHttps : dnsOverHttps // ignore: cast_nullable_to_non_nullable
as String,translateBaseUrl: null == translateBaseUrl ? _self.translateBaseUrl : translateBaseUrl // ignore: cast_nullable_to_non_nullable
as String,translateApiKey: null == translateApiKey ? _self.translateApiKey : translateApiKey // ignore: cast_nullable_to_non_nullable
as String,translateModel: null == translateModel ? _self.translateModel : translateModel // ignore: cast_nullable_to_non_nullable
as String,translateLanguage: null == translateLanguage ? _self.translateLanguage : translateLanguage // ignore: cast_nullable_to_non_nullable
as String,translateEngine: null == translateEngine ? _self.translateEngine : translateEngine // ignore: cast_nullable_to_non_nullable
as String,translateNotes: null == translateNotes ? _self.translateNotes : translateNotes // ignore: cast_nullable_to_non_nullable
as String,translateScript: null == translateScript ? _self.translateScript : translateScript // ignore: cast_nullable_to_non_nullable
as String,translateOcrModel: null == translateOcrModel ? _self.translateOcrModel : translateOcrModel // ignore: cast_nullable_to_non_nullable
as String,translateErase: null == translateErase ? _self.translateErase : translateErase // ignore: cast_nullable_to_non_nullable
as String,translateUppercase: null == translateUppercase ? _self.translateUppercase : translateUppercase // ignore: cast_nullable_to_non_nullable
as bool,translateFontPath: null == translateFontPath ? _self.translateFontPath : translateFontPath // ignore: cast_nullable_to_non_nullable
as String,translateMode: null == translateMode ? _self.translateMode : translateMode // ignore: cast_nullable_to_non_nullable
as String,translateAskEachChapter: null == translateAskEachChapter ? _self.translateAskEachChapter : translateAskEachChapter // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [AppSettings].
extension AppSettingsPatterns on AppSettings {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _AppSettings value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _AppSettings() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _AppSettings value)  $default,){
final _that = this;
switch (_that) {
case _AppSettings():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _AppSettings value)?  $default,){
final _that = this;
switch (_that) {
case _AppSettings() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( AppThemeMode themeMode,  AppLanguage language,  ReadingDirection readingDirection,  PageFit pageFit,  ReaderWidth readerWidth,  bool twoPages,  bool keepScreenOn,  bool pageGap,  bool progressBar,  bool infiniteScroll,  int autoScrollSpeed,  bool incognito,  bool coverAnimation,  bool kururinSound,  bool lalalaUntilFinish,  BookmarkGrouping bookmarkGrouping,  BookmarkSort bookmarkSort,  SortDirection bookmarkSortDirection,  String dnsOverHttps,  String translateBaseUrl,  String translateApiKey,  String translateModel,  String translateLanguage,  String translateEngine,  String translateNotes,  String translateScript,  String translateOcrModel,  String translateErase,  bool translateUppercase,  String translateFontPath,  String translateMode,  bool translateAskEachChapter)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _AppSettings() when $default != null:
return $default(_that.themeMode,_that.language,_that.readingDirection,_that.pageFit,_that.readerWidth,_that.twoPages,_that.keepScreenOn,_that.pageGap,_that.progressBar,_that.infiniteScroll,_that.autoScrollSpeed,_that.incognito,_that.coverAnimation,_that.kururinSound,_that.lalalaUntilFinish,_that.bookmarkGrouping,_that.bookmarkSort,_that.bookmarkSortDirection,_that.dnsOverHttps,_that.translateBaseUrl,_that.translateApiKey,_that.translateModel,_that.translateLanguage,_that.translateEngine,_that.translateNotes,_that.translateScript,_that.translateOcrModel,_that.translateErase,_that.translateUppercase,_that.translateFontPath,_that.translateMode,_that.translateAskEachChapter);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( AppThemeMode themeMode,  AppLanguage language,  ReadingDirection readingDirection,  PageFit pageFit,  ReaderWidth readerWidth,  bool twoPages,  bool keepScreenOn,  bool pageGap,  bool progressBar,  bool infiniteScroll,  int autoScrollSpeed,  bool incognito,  bool coverAnimation,  bool kururinSound,  bool lalalaUntilFinish,  BookmarkGrouping bookmarkGrouping,  BookmarkSort bookmarkSort,  SortDirection bookmarkSortDirection,  String dnsOverHttps,  String translateBaseUrl,  String translateApiKey,  String translateModel,  String translateLanguage,  String translateEngine,  String translateNotes,  String translateScript,  String translateOcrModel,  String translateErase,  bool translateUppercase,  String translateFontPath,  String translateMode,  bool translateAskEachChapter)  $default,) {final _that = this;
switch (_that) {
case _AppSettings():
return $default(_that.themeMode,_that.language,_that.readingDirection,_that.pageFit,_that.readerWidth,_that.twoPages,_that.keepScreenOn,_that.pageGap,_that.progressBar,_that.infiniteScroll,_that.autoScrollSpeed,_that.incognito,_that.coverAnimation,_that.kururinSound,_that.lalalaUntilFinish,_that.bookmarkGrouping,_that.bookmarkSort,_that.bookmarkSortDirection,_that.dnsOverHttps,_that.translateBaseUrl,_that.translateApiKey,_that.translateModel,_that.translateLanguage,_that.translateEngine,_that.translateNotes,_that.translateScript,_that.translateOcrModel,_that.translateErase,_that.translateUppercase,_that.translateFontPath,_that.translateMode,_that.translateAskEachChapter);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( AppThemeMode themeMode,  AppLanguage language,  ReadingDirection readingDirection,  PageFit pageFit,  ReaderWidth readerWidth,  bool twoPages,  bool keepScreenOn,  bool pageGap,  bool progressBar,  bool infiniteScroll,  int autoScrollSpeed,  bool incognito,  bool coverAnimation,  bool kururinSound,  bool lalalaUntilFinish,  BookmarkGrouping bookmarkGrouping,  BookmarkSort bookmarkSort,  SortDirection bookmarkSortDirection,  String dnsOverHttps,  String translateBaseUrl,  String translateApiKey,  String translateModel,  String translateLanguage,  String translateEngine,  String translateNotes,  String translateScript,  String translateOcrModel,  String translateErase,  bool translateUppercase,  String translateFontPath,  String translateMode,  bool translateAskEachChapter)?  $default,) {final _that = this;
switch (_that) {
case _AppSettings() when $default != null:
return $default(_that.themeMode,_that.language,_that.readingDirection,_that.pageFit,_that.readerWidth,_that.twoPages,_that.keepScreenOn,_that.pageGap,_that.progressBar,_that.infiniteScroll,_that.autoScrollSpeed,_that.incognito,_that.coverAnimation,_that.kururinSound,_that.lalalaUntilFinish,_that.bookmarkGrouping,_that.bookmarkSort,_that.bookmarkSortDirection,_that.dnsOverHttps,_that.translateBaseUrl,_that.translateApiKey,_that.translateModel,_that.translateLanguage,_that.translateEngine,_that.translateNotes,_that.translateScript,_that.translateOcrModel,_that.translateErase,_that.translateUppercase,_that.translateFontPath,_that.translateMode,_that.translateAskEachChapter);case _:
  return null;

}
}

}

/// @nodoc


class _AppSettings implements AppSettings {
  const _AppSettings({this.themeMode = AppThemeMode.system, this.language = AppLanguage.english, this.readingDirection = ReadingDirection.vertical, this.pageFit = PageFit.width, this.readerWidth = ReaderWidth.medium, this.twoPages = false, this.keepScreenOn = true, this.pageGap = false, this.progressBar = true, this.infiniteScroll = false, this.autoScrollSpeed = 3, this.incognito = false, this.coverAnimation = false, this.kururinSound = true, this.lalalaUntilFinish = false, this.bookmarkGrouping = BookmarkGrouping.status, this.bookmarkSort = BookmarkSort.updated, this.bookmarkSortDirection = SortDirection.descending, this.dnsOverHttps = '', this.translateBaseUrl = '', this.translateApiKey = '', this.translateModel = '', this.translateLanguage = '', this.translateEngine = 'api', this.translateNotes = '', this.translateScript = 'auto', this.translateOcrModel = 'standard', this.translateErase = 'box', this.translateUppercase = true, this.translateFontPath = '', this.translateMode = 'chapter', this.translateAskEachChapter = false});
  

@override@JsonKey() final  AppThemeMode themeMode;
/// Language of the app's own text.
@override@JsonKey() final  AppLanguage language;
@override@JsonKey() final  ReadingDirection readingDirection;
@override@JsonKey() final  PageFit pageFit;
@override@JsonKey() final  ReaderWidth readerWidth;
/// Sideways directions on a wide, landscape screen: two pages side by
/// side, the first (the cover) alone.
@override@JsonKey() final  bool twoPages;
/// Keep the screen awake while a chapter is open.
@override@JsonKey() final  bool keepScreenOn;
/// 8px gap between pages.
@override@JsonKey() final  bool pageGap;
/// Thin page progress line at the bottom while the controls are hidden.
@override@JsonKey() final  bool progressBar;
/// Vertical reader: the next and previous chapters join the page list,
/// so reading runs on from one chapter into the next.
@override@JsonKey() final  bool infiniteScroll;
/// Auto-scroll speed level, [autoScrollMin] to [autoScrollMax].
@override@JsonKey() final  int autoScrollSpeed;
/// Incognito mode: the reader records no history.
@override@JsonKey() final  bool incognito;
/// A comic's cover flies from its card into its details when opened.
@override@JsonKey() final  bool coverAnimation;
/// The "lalala pipipi" sound while Home refreshes.
@override@JsonKey() final  bool kururinSound;
/// Keeps the Home refresh animation (and sound) going until the song
/// ends, instead of stopping when the refresh finishes.
@override@JsonKey() final  bool lalalaUntilFinish;
@override@JsonKey() final  BookmarkGrouping bookmarkGrouping;
@override@JsonKey() final  BookmarkSort bookmarkSort;
@override@JsonKey() final  SortDirection bookmarkSortDirection;
/// DNS over HTTPS: '' (off, the system DNS), a preset id from
/// `dohPresets`, or a custom `https://…/dns-query` URL.
@override@JsonKey() final  String dnsOverHttps;
/// Page translation (`features/translate`), turned on in the reader's
/// menu: an OpenAI-compatible API root, e.g. `https://api.openai.com/v1` or a
/// local `http://192.168.1.2:11434/v1` (Ollama).
@override@JsonKey() final  String translateBaseUrl;
/// Sent as `Authorization: Bearer`; empty for local servers. Stays on
/// the device: settings are not in backups or sync.
@override@JsonKey() final  String translateApiKey;
/// Model id, e.g. `gpt-4o-mini` or `qwen2.5vl:7b`.
@override@JsonKey() final  String translateModel;
/// Language to translate into, in English (`Indonesian`); empty for
/// the app's language.
@override@JsonKey() final  String translateLanguage;
/// What translates pages: `api` (an OpenAI-compatible server) or
/// `mlkit` (Google's ML Kit translation, offline).
@override@JsonKey() final  String translateEngine;
/// The user's own instructions for the translations (forms of address,
/// names, terms), sent with every page.
@override@JsonKey() final  String translateNotes;
/// Writing of the pages to translate, which picks the OCR model:
/// `auto` (by the source's language), `cjk` (Japanese, Chinese,
/// English), `korean` or `latin`.
@override@JsonKey() final  String translateScript;
/// Recognition model for Japanese pages: `standard` (the script's own)
/// or `manga` (PP-OCRv6 fine-tuned on manga, downloaded when chosen).
@override@JsonKey() final  String translateOcrModel;
/// How the original lettering is hidden: `box` (a white or black box)
/// or `fill` (a box in the colour behind the letters, when that is one
/// flat colour, so it blends into the balloon).
@override@JsonKey() final  String translateErase;
/// Translations lettered in capitals, as comics usually are.
@override@JsonKey() final  bool translateUppercase;
/// A font file the user imported for the translations (stored in the
/// app's support directory); empty for the bundled Comic Neue.
@override@JsonKey() final  String translateFontPath;
/// How a server translates the reader's pages: `chapter` (the whole
/// chapter at once, with a glossary of the comic's names and terms) or
/// `page` (the pages near the one on screen, as the reader goes). ML
/// Kit always goes page by page.
@override@JsonKey() final  String translateMode;
/// In `chapter` mode, asks before translating each chapter, not only
/// when translation is turned on.
@override@JsonKey() final  bool translateAskEachChapter;

/// Create a copy of AppSettings
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AppSettingsCopyWith<_AppSettings> get copyWith => __$AppSettingsCopyWithImpl<_AppSettings>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _AppSettings&&(identical(other.themeMode, themeMode) || other.themeMode == themeMode)&&(identical(other.language, language) || other.language == language)&&(identical(other.readingDirection, readingDirection) || other.readingDirection == readingDirection)&&(identical(other.pageFit, pageFit) || other.pageFit == pageFit)&&(identical(other.readerWidth, readerWidth) || other.readerWidth == readerWidth)&&(identical(other.twoPages, twoPages) || other.twoPages == twoPages)&&(identical(other.keepScreenOn, keepScreenOn) || other.keepScreenOn == keepScreenOn)&&(identical(other.pageGap, pageGap) || other.pageGap == pageGap)&&(identical(other.progressBar, progressBar) || other.progressBar == progressBar)&&(identical(other.infiniteScroll, infiniteScroll) || other.infiniteScroll == infiniteScroll)&&(identical(other.autoScrollSpeed, autoScrollSpeed) || other.autoScrollSpeed == autoScrollSpeed)&&(identical(other.incognito, incognito) || other.incognito == incognito)&&(identical(other.coverAnimation, coverAnimation) || other.coverAnimation == coverAnimation)&&(identical(other.kururinSound, kururinSound) || other.kururinSound == kururinSound)&&(identical(other.lalalaUntilFinish, lalalaUntilFinish) || other.lalalaUntilFinish == lalalaUntilFinish)&&(identical(other.bookmarkGrouping, bookmarkGrouping) || other.bookmarkGrouping == bookmarkGrouping)&&(identical(other.bookmarkSort, bookmarkSort) || other.bookmarkSort == bookmarkSort)&&(identical(other.bookmarkSortDirection, bookmarkSortDirection) || other.bookmarkSortDirection == bookmarkSortDirection)&&(identical(other.dnsOverHttps, dnsOverHttps) || other.dnsOverHttps == dnsOverHttps)&&(identical(other.translateBaseUrl, translateBaseUrl) || other.translateBaseUrl == translateBaseUrl)&&(identical(other.translateApiKey, translateApiKey) || other.translateApiKey == translateApiKey)&&(identical(other.translateModel, translateModel) || other.translateModel == translateModel)&&(identical(other.translateLanguage, translateLanguage) || other.translateLanguage == translateLanguage)&&(identical(other.translateEngine, translateEngine) || other.translateEngine == translateEngine)&&(identical(other.translateNotes, translateNotes) || other.translateNotes == translateNotes)&&(identical(other.translateScript, translateScript) || other.translateScript == translateScript)&&(identical(other.translateOcrModel, translateOcrModel) || other.translateOcrModel == translateOcrModel)&&(identical(other.translateErase, translateErase) || other.translateErase == translateErase)&&(identical(other.translateUppercase, translateUppercase) || other.translateUppercase == translateUppercase)&&(identical(other.translateFontPath, translateFontPath) || other.translateFontPath == translateFontPath)&&(identical(other.translateMode, translateMode) || other.translateMode == translateMode)&&(identical(other.translateAskEachChapter, translateAskEachChapter) || other.translateAskEachChapter == translateAskEachChapter));
}


@override
int get hashCode {
    return Object.hashAll([runtimeType,themeMode,language,readingDirection,pageFit,readerWidth,twoPages,keepScreenOn,pageGap,progressBar,infiniteScroll,autoScrollSpeed,incognito,coverAnimation,kururinSound,lalalaUntilFinish,bookmarkGrouping,bookmarkSort,bookmarkSortDirection,dnsOverHttps,translateBaseUrl,translateApiKey,translateModel,translateLanguage,translateEngine,translateNotes,translateScript,translateOcrModel,translateErase,translateUppercase,translateFontPath,translateMode,translateAskEachChapter]);
}

@override
String toString() {
    return 'AppSettings(themeMode: $themeMode, language: $language, readingDirection: $readingDirection, pageFit: $pageFit, readerWidth: $readerWidth, twoPages: $twoPages, keepScreenOn: $keepScreenOn, pageGap: $pageGap, progressBar: $progressBar, infiniteScroll: $infiniteScroll, autoScrollSpeed: $autoScrollSpeed, incognito: $incognito, coverAnimation: $coverAnimation, kururinSound: $kururinSound, lalalaUntilFinish: $lalalaUntilFinish, bookmarkGrouping: $bookmarkGrouping, bookmarkSort: $bookmarkSort, bookmarkSortDirection: $bookmarkSortDirection, dnsOverHttps: $dnsOverHttps, translateBaseUrl: $translateBaseUrl, translateApiKey: $translateApiKey, translateModel: $translateModel, translateLanguage: $translateLanguage, translateEngine: $translateEngine, translateNotes: $translateNotes, translateScript: $translateScript, translateOcrModel: $translateOcrModel, translateErase: $translateErase, translateUppercase: $translateUppercase, translateFontPath: $translateFontPath, translateMode: $translateMode, translateAskEachChapter: $translateAskEachChapter)';
}


}

/// @nodoc
abstract mixin class _$AppSettingsCopyWith<$Res> implements $AppSettingsCopyWith<$Res> {
  factory _$AppSettingsCopyWith(_AppSettings value, $Res Function(_AppSettings) _then) = __$AppSettingsCopyWithImpl;
@override @useResult
$Res call({
 AppThemeMode themeMode, AppLanguage language, ReadingDirection readingDirection, PageFit pageFit, ReaderWidth readerWidth, bool twoPages, bool keepScreenOn, bool pageGap, bool progressBar, bool infiniteScroll, int autoScrollSpeed, bool incognito, bool coverAnimation, bool kururinSound, bool lalalaUntilFinish, BookmarkGrouping bookmarkGrouping, BookmarkSort bookmarkSort, SortDirection bookmarkSortDirection, String dnsOverHttps, String translateBaseUrl, String translateApiKey, String translateModel, String translateLanguage, String translateEngine, String translateNotes, String translateScript, String translateOcrModel, String translateErase, bool translateUppercase, String translateFontPath, String translateMode, bool translateAskEachChapter
});




}
/// @nodoc
class __$AppSettingsCopyWithImpl<$Res>
    implements _$AppSettingsCopyWith<$Res> {
  __$AppSettingsCopyWithImpl(this._self, this._then);

  final _AppSettings _self;
  final $Res Function(_AppSettings) _then;

/// Create a copy of AppSettings
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? themeMode = null,Object? language = null,Object? readingDirection = null,Object? pageFit = null,Object? readerWidth = null,Object? twoPages = null,Object? keepScreenOn = null,Object? pageGap = null,Object? progressBar = null,Object? infiniteScroll = null,Object? autoScrollSpeed = null,Object? incognito = null,Object? coverAnimation = null,Object? kururinSound = null,Object? lalalaUntilFinish = null,Object? bookmarkGrouping = null,Object? bookmarkSort = null,Object? bookmarkSortDirection = null,Object? dnsOverHttps = null,Object? translateBaseUrl = null,Object? translateApiKey = null,Object? translateModel = null,Object? translateLanguage = null,Object? translateEngine = null,Object? translateNotes = null,Object? translateScript = null,Object? translateOcrModel = null,Object? translateErase = null,Object? translateUppercase = null,Object? translateFontPath = null,Object? translateMode = null,Object? translateAskEachChapter = null,}) {
  return _then(_AppSettings(
themeMode: null == themeMode ? _self.themeMode : themeMode // ignore: cast_nullable_to_non_nullable
as AppThemeMode,language: null == language ? _self.language : language // ignore: cast_nullable_to_non_nullable
as AppLanguage,readingDirection: null == readingDirection ? _self.readingDirection : readingDirection // ignore: cast_nullable_to_non_nullable
as ReadingDirection,pageFit: null == pageFit ? _self.pageFit : pageFit // ignore: cast_nullable_to_non_nullable
as PageFit,readerWidth: null == readerWidth ? _self.readerWidth : readerWidth // ignore: cast_nullable_to_non_nullable
as ReaderWidth,twoPages: null == twoPages ? _self.twoPages : twoPages // ignore: cast_nullable_to_non_nullable
as bool,keepScreenOn: null == keepScreenOn ? _self.keepScreenOn : keepScreenOn // ignore: cast_nullable_to_non_nullable
as bool,pageGap: null == pageGap ? _self.pageGap : pageGap // ignore: cast_nullable_to_non_nullable
as bool,progressBar: null == progressBar ? _self.progressBar : progressBar // ignore: cast_nullable_to_non_nullable
as bool,infiniteScroll: null == infiniteScroll ? _self.infiniteScroll : infiniteScroll // ignore: cast_nullable_to_non_nullable
as bool,autoScrollSpeed: null == autoScrollSpeed ? _self.autoScrollSpeed : autoScrollSpeed // ignore: cast_nullable_to_non_nullable
as int,incognito: null == incognito ? _self.incognito : incognito // ignore: cast_nullable_to_non_nullable
as bool,coverAnimation: null == coverAnimation ? _self.coverAnimation : coverAnimation // ignore: cast_nullable_to_non_nullable
as bool,kururinSound: null == kururinSound ? _self.kururinSound : kururinSound // ignore: cast_nullable_to_non_nullable
as bool,lalalaUntilFinish: null == lalalaUntilFinish ? _self.lalalaUntilFinish : lalalaUntilFinish // ignore: cast_nullable_to_non_nullable
as bool,bookmarkGrouping: null == bookmarkGrouping ? _self.bookmarkGrouping : bookmarkGrouping // ignore: cast_nullable_to_non_nullable
as BookmarkGrouping,bookmarkSort: null == bookmarkSort ? _self.bookmarkSort : bookmarkSort // ignore: cast_nullable_to_non_nullable
as BookmarkSort,bookmarkSortDirection: null == bookmarkSortDirection ? _self.bookmarkSortDirection : bookmarkSortDirection // ignore: cast_nullable_to_non_nullable
as SortDirection,dnsOverHttps: null == dnsOverHttps ? _self.dnsOverHttps : dnsOverHttps // ignore: cast_nullable_to_non_nullable
as String,translateBaseUrl: null == translateBaseUrl ? _self.translateBaseUrl : translateBaseUrl // ignore: cast_nullable_to_non_nullable
as String,translateApiKey: null == translateApiKey ? _self.translateApiKey : translateApiKey // ignore: cast_nullable_to_non_nullable
as String,translateModel: null == translateModel ? _self.translateModel : translateModel // ignore: cast_nullable_to_non_nullable
as String,translateLanguage: null == translateLanguage ? _self.translateLanguage : translateLanguage // ignore: cast_nullable_to_non_nullable
as String,translateEngine: null == translateEngine ? _self.translateEngine : translateEngine // ignore: cast_nullable_to_non_nullable
as String,translateNotes: null == translateNotes ? _self.translateNotes : translateNotes // ignore: cast_nullable_to_non_nullable
as String,translateScript: null == translateScript ? _self.translateScript : translateScript // ignore: cast_nullable_to_non_nullable
as String,translateOcrModel: null == translateOcrModel ? _self.translateOcrModel : translateOcrModel // ignore: cast_nullable_to_non_nullable
as String,translateErase: null == translateErase ? _self.translateErase : translateErase // ignore: cast_nullable_to_non_nullable
as String,translateUppercase: null == translateUppercase ? _self.translateUppercase : translateUppercase // ignore: cast_nullable_to_non_nullable
as bool,translateFontPath: null == translateFontPath ? _self.translateFontPath : translateFontPath // ignore: cast_nullable_to_non_nullable
as String,translateMode: null == translateMode ? _self.translateMode : translateMode // ignore: cast_nullable_to_non_nullable
as String,translateAskEachChapter: null == translateAskEachChapter ? _self.translateAskEachChapter : translateAskEachChapter // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

// dart format on
