import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lucide_icons_flutter/lucide_icons_300.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yoru/core/constants/texts.dart';
import 'package:yoru/core/di/injection.dart';
import 'package:yoru/core/presentation/widgets/dotline/dotline.dart';
import 'package:yoru/core/theme/dotline_colors.dart';
import 'package:yoru/core/theme/dotline_text.dart';
import 'package:yoru/core/theme/dotline_tokens.dart';
import 'package:yoru/core/utils/utils.dart';
import 'package:yoru/features/comic_detail/domain/usecases/get_comic_details.dart';
import 'package:yoru/features/comic_detail/presentation/pages/comic_details_screen.dart';
import 'package:yoru/features/reader/presentation/pages/read_chapter_screen.dart';
import 'package:yoru/features/settings/presentation/bloc/settings_cubit.dart';
import 'package:yoru/features/translate/domain/entities/translated_chapter.dart';
import 'package:yoru/features/translate/domain/entities/translator_config.dart';
import 'package:yoru/features/translate/domain/usecases/manage_translation_storage.dart';
import 'package:yoru/features/translate/presentation/pages/translate_settings_screen.dart';
import 'package:yoru/features/translate/presentation/reader_translation.dart';

/// More › Translations: what translating keeps on the device, the
/// translation settings in the top bar (and a way in to set it up when it
/// is not yet): the chapters translated, by comic, each with its pages and bytes, deleted one at a time or all
/// together; and the OCR models.
class TranslationStorageScreen extends StatefulWidget {
  const TranslationStorageScreen({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(context)
      .push<void>(
        MaterialPageRoute(builder: (_) => const TranslationStorageScreen()),
      );

  @override
  State<TranslationStorageScreen> createState() =>
      _TranslationStorageScreenState();
}

typedef _Usage = ({List<StoredChapter> chapters, int translations, int models});

class _TranslationStorageScreenState extends State<TranslationStorageScreen> {
  final _storage = getIt<ManageTranslationStorage>();
  late Future<_Usage> _usage = _load();

  Future<_Usage> _load() async {
    final (chapters, translations, models) = await (
      _storage.chapters(),
      _storage.translationsSize(),
      _storage.ocrModelsSize(),
    ).wait;
    return (chapters: chapters, translations: translations, models: models);
  }

  /// The chapter (key) whose comic is being loaded to read it.
  String? _opening;

  /// Reads [chapter] with translation on: its pages show their stored
  /// translations at once. The comic's details are loaded first (the
  /// reader needs its chapter list); offline, its stored copy.
  Future<void> _read(TranslatedChapter chapter) async {
    if (_opening != null) return;
    // Stored in other languages only: read in one of them, or translate
    // into the settings' (tokens again).
    final current = TranslatorConfig.fromSettings(
      context.read<SettingsCubit>().state,
    ).language;
    String? language;
    if (chapter.languages.isNotEmpty &&
        !chapter.languages.any(
          (l) => l.toLowerCase() == current.toLowerCase(),
        )) {
      language = await showDotSheet<String>(
        context: context,
        builder: (_) =>
            _LanguageSheet(stored: chapter.languages, current: current),
      );
      if (language == null || !mounted) return;
    }
    setState(() => _opening = chapter.key);
    final loaded = await getIt<GetComicDetails>()(chapter.comic);
    if (!mounted) return;
    setState(() => _opening = null);
    loaded.fold(
      (failure) => showSnackBar(context: context, message: failure.message),
      (loaded) async {
        translatedComics.add(chapter.comic);
        if (language != null && language != current) {
          translateLanguageFor[chapter.comic] = language;
        } else {
          translateLanguageFor.remove(chapter.comic);
        }
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => ReadChapterScreen(
              slug: chapter.chapter,
              comicSlug: chapter.comic,
              comicDetails: loaded.details,
              fromSeries: false,
            ),
          ),
        );
        if (mounted) setState(() => _usage = _load());
      },
    );
  }

  /// The translation settings (server, model, language, lettering).
  Future<void> _openSettings() async {
    await TranslateSettingsScreen.open(context);
    if (mounted) setState(() {});
  }

  /// Runs [delete] once the reader agrees, then measures again.
  Future<void> _delete({
    required IconData icon,
    required String title,
    required String message,
    required Future<void> Function() delete,
  }) async {
    final agreed = await showDotSheet<bool>(
      context: context,
      builder: (_) => _ConfirmSheet(icon: icon, title: title, message: message),
    );
    if (agreed != true) return;
    await delete();
    if (!mounted) return;
    setState(() => _usage = _load());
    showSnackBar(context: context, message: AppText.t.translateStorageDeleted);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Column(
        children: [
          DotTopBar(
            title: AppText.t.translateStorage,
            actions: [
              RoundIconButton(
                icon: LucideIcons300.settings,
                semanticLabel: AppText.t.translateSettings,
                onTap: _openSettings,
              ),
            ],
          ),
          Expanded(
            child: FutureBuilder<_Usage>(
              future: _usage,
              builder: (context, snapshot) {
                final usage = snapshot.data;
                if (usage == null) {
                  return const Center(child: CircularProgressIndicator());
                }
                return LayoutBuilder(
                  builder: (context, constraints) => ListView(
                    padding: contentInset(constraints.maxWidth).copyWith(
                      top: DotSpace.s4,
                      bottom:
                          DotSpace.s6 + MediaQuery.paddingOf(context).bottom,
                    ),
                    children: _content(usage),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    ),
  );

  List<Widget> _content(_Usage usage) {
    final t = AppText.t;
    // By comic, in the order of their last translated chapter.
    final comics = <String, List<StoredChapter>>{};
    for (final c in usage.chapters) {
      (comics[c.chapter.comic] ??= []).add(c);
    }
    Widget padded(Widget child) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: DotSpace.s4),
      child: child,
    );

    final configured =
        TranslatorConfig.configured(context.read<SettingsCubit>().state) !=
        null;
    return [
      // Not set up yet: the way in, besides the top bar's button.
      if (!configured) ...[
        padded(
          ListGroup(
            children: [
              ListRow(
                icon: LucideIcons300.settings,
                title: AppText.t.translateSetUp,
                subtitle: AppText.t.translateSetUpHint,
                showChevron: true,
                onTap: _openSettings,
              ),
            ],
          ),
        ),
        const SizedBox(height: DotSpace.s3),
      ],
      padded(
        Row(
          children: [
            Expanded(
              child: StatTile(
                value: '${usage.chapters.length}',
                label: t.translateStorageChapters,
                labelOnTop: true,
              ),
            ),
            const SizedBox(width: DotSpace.s3),
            Expanded(
              child: StatTile(
                value: formatBytes(usage.translations + usage.models),
                label: t.translateStorageSize,
                labelOnTop: true,
              ),
            ),
          ],
        ),
      ),
      if (usage.models > 0) ...[
        const SizedBox(height: DotSpace.s3),
        padded(
          ListGroup(
            children: [
              ListRow(
                icon: LucideIcons300.scanText,
                title: t.translateOcrModels,
                subtitle: t.translateOcrModelsHint,
                value: formatBytes(usage.models),
                trailing: RoundIconButton(
                  icon: LucideIcons300.trash2,
                  semanticLabel: t.translateOcrModels,
                  iconSize: DotSize.iconSmall,
                  onTap: () => _delete(
                    icon: LucideIcons300.scanText,
                    title: t.translateOcrModels,
                    message: t.translateOcrModelsDeleteConfirm,
                    delete: _storage.deleteOcrModels,
                  ),
                ),
                showChevron: false,
              ),
            ],
          ),
        ),
      ],
      const SizedBox(height: DotSpace.s3),
      SectionLabel(
        label: t.translateStorageChapters,
        actionLabel: usage.translations > 0 ? t.translateStorageClearAll : null,
        onAction: usage.translations > 0
            ? () => _delete(
                icon: LucideIcons300.trash2,
                title: t.translateStorageClearAll,
                message: t.translateStorageClearAllConfirm,
                delete: _storage.clearTranslations,
              )
            : null,
      ),
      if (comics.isEmpty)
        Padding(
          padding: const EdgeInsets.only(top: DotSpace.s6),
          child: EmptyState(
            icon: LucideIcons300.languages,
            title: t.translateStorageEmpty,
            message: t.translateStorageEmptyHint,
          ),
        ),
      for (final chapters in comics.values) ...[
        padded(
          ListGroup(
            children: [
              _ComicRow(chapters),
              for (final c in chapters)
                ListRow(
                  title: AppText.chapterName(c.chapter.chapterNumber),
                  subtitle: c.chapter.languages.isEmpty
                      ? t.translateStoragePages(c.pages, formatBytes(c.bytes))
                      : t.translateStorageLanguages(
                          c.pages,
                          formatBytes(c.bytes),
                          c.chapter.languages.join(', '),
                        ),
                  trailing: _opening == c.chapter.key
                      ? const SizedBox.square(
                          dimension: DotSize.touchTarget,
                          child: Center(
                            child: SizedBox.square(
                              dimension: DotSize.iconSmall,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          ),
                        )
                      : RoundIconButton(
                          icon: LucideIcons300.trash2,
                          semanticLabel: t.translateStorageRemove,
                          iconSize: DotSize.iconSmall,
                          onTap: () => _delete(
                            icon: LucideIcons300.trash2,
                            title: t.translateStorageRemove,
                            message:
                                '${c.chapter.comicTitle} · '
                                '${AppText.chapterName(c.chapter.chapterNumber)}\n'
                                '${t.translateStorageRemoveConfirm}',
                            delete: () => _storage.removeChapter(c.chapter),
                          ),
                        ),
                  showChevron: false,
                  onTap: () => _read(c.chapter),
                ),
            ],
          ),
        ),
        const SizedBox(height: DotSpace.s3),
      ],
    ];
  }
}

/// A comic's heading in its group: cover, title, its chapters and bytes.
class _ComicRow extends StatelessWidget {
  const _ComicRow(this.chapters);

  final List<StoredChapter> chapters;

  @override
  Widget build(BuildContext context) {
    final comic = chapters.first.chapter;
    final bytes = chapters.fold(0, (sum, c) => sum + c.bytes);
    return ListRow(
      leading: SizedBox(
        width: 32,
        height: 48,
        child: ComicCover(
          imageUrl: comic.cover,
          radius: DotRadius.s,
          aspectRatio: null,
        ),
      ),
      title: comic.comicTitle,
      subtitle: AppText.t.translateStorageComic(
        chapters.length,
        formatBytes(bytes),
      ),
      showChevron: true,
      onTap: () => ComicDetailsScreen.open(
        context,
        slug: comic.comic,
        title: comic.comicTitle,
        cover: comic.cover,
      ),
    );
  }
}

/// Asks which language a chapter stored in [stored] (not [current], the
/// settings') opens in: pops the language.
class _LanguageSheet extends StatelessWidget {
  const _LanguageSheet({required this.stored, required this.current});

  final List<String> stored;
  final String current;

  @override
  Widget build(BuildContext context) {
    final c = Dotline.of(context);
    final t = AppText.t;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ActionSheetHeader(
          icon: LucideIcons300.languages,
          title: t.translateOpenIn,
        ),
        const SizedBox(height: DotSpace.s4),
        Text(
          t.translateOpenInHint(stored.join(', '), current),
          style: DotlineText.body.copyWith(color: c.inkMuted),
        ),
        const SizedBox(height: DotSpace.s4),
        ListGroup(
          background: c.bg,
          children: [
            for (final language in stored)
              ListRow(
                icon: LucideIcons300.bookOpen,
                title: t.translateReadIn(language),
                onTap: () => Navigator.of(context).pop(language),
              ),
            ListRow(
              icon: LucideIcons300.languages,
              title: t.translateInto(current),
              onTap: () => Navigator.of(context).pop(current),
            ),
          ],
        ),
      ],
    );
  }
}

/// Asks before deleting: pops `true` to delete.
class _ConfirmSheet extends StatelessWidget {
  const _ConfirmSheet({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ActionSheetHeader(icon: icon, title: title),
      const SizedBox(height: DotSpace.s4),
      Text(
        message,
        style: DotlineText.body.copyWith(color: Dotline.of(context).inkMuted),
      ),
      const SizedBox(height: DotSpace.s5),
      DotButton.destructive(
        label: AppText.t.delete,
        onTap: () => Navigator.of(context).pop(true),
      ),
      const SizedBox(height: DotSpace.s3),
      DotButton.outline(
        label: AppText.t.cancel,
        onTap: () => Navigator.of(context).pop(false),
      ),
    ],
  );
}
