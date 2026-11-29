import 'package:lucide_icons_flutter/lucide_icons_300.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yoru/core/constants/texts.dart';
import 'package:yoru/core/di/injection.dart';
import 'package:yoru/core/presentation/widgets/dotline/dotline.dart';
import 'package:yoru/core/theme/dotline_colors.dart';
import 'package:yoru/core/theme/dotline_text.dart';
import 'package:yoru/core/theme/dotline_tokens.dart';
import 'package:yoru/features/translate/domain/entities/glossary.dart';
import 'package:yoru/features/translate/domain/usecases/manage_glossary.dart';

/// The glossary of a comic ([comic], its key) for one target [language]:
/// the names and terms chapter translation found, and the reader's own.
/// Tapping an entry edits it, the button adds one.
class GlossaryScreen extends StatefulWidget {
  const GlossaryScreen({
    super.key,
    required this.comic,
    required this.title,
    required this.language,
  });

  final String comic;

  /// The comic's title, under the screen's.
  final String title;
  final String language;

  static Future<void> open(
    BuildContext context, {
    required String comic,
    required String title,
    required String language,
  }) => Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (_) =>
          GlossaryScreen(comic: comic, title: title, language: language),
    ),
  );

  @override
  State<GlossaryScreen> createState() => _GlossaryScreenState();
}

class _GlossaryScreenState extends State<GlossaryScreen> {
  final _glossary = getIt<ManageGlossary>();

  Future<void> _edit([GlossaryEntry? entry]) async {
    final edited = await showDotSheet<_Edit>(
      context: context,
      builder: (_) => _EntrySheet(entry: entry),
    );
    if (edited == null) return;
    if (edited.delete) {
      if (entry != null) {
        await _glossary.remove(widget.comic, widget.language, entry);
      }
    } else {
      await _glossary.put(
        widget.comic,
        widget.language,
        edited.entry,
        replacing: entry,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = Dotline.of(context);
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            DotTopBar(
              title: AppText.t.glossary,
              subtitle: widget.title,
              actions: [
                RoundIconButton(
                  icon: LucideIcons300.plus,
                  semanticLabel: AppText.t.glossaryAdd,
                  iconSize: DotSize.iconSmall,
                  onTap: _edit,
                ),
              ],
            ),
            Expanded(
              child: StreamBuilder<List<GlossaryEntry>>(
                stream: _glossary.watch(widget.comic, widget.language),
                initialData: _glossary.get(widget.comic, widget.language),
                builder: (context, snapshot) {
                  final entries = snapshot.data ?? const <GlossaryEntry>[];
                  if (entries.isEmpty) {
                    return EmptyState(
                      icon: LucideIcons300.bookA,
                      title: AppText.t.glossaryEmpty,
                      message: AppText.t.glossaryEmptyMessage,
                      actionLabel: AppText.t.glossaryAdd,
                      onAction: _edit,
                    );
                  }
                  return LayoutBuilder(
                    builder: (context, constraints) => ListView(
                      padding: contentInset(constraints.maxWidth).add(
                        EdgeInsets.fromLTRB(
                          DotSpace.s4,
                          DotSpace.s2,
                          DotSpace.s4,
                          DotSpace.s6 + MediaQuery.paddingOf(context).bottom,
                        ),
                      ),
                      children: [
                        Text(
                          AppText.t.glossaryDescription,
                          style: DotlineText.bodyS.copyWith(color: c.inkMuted),
                        ),
                        const SizedBox(height: DotSpace.s4),
                        ListGroup(
                          children: [
                            for (final e in entries)
                              ListRow(
                                title: e.source,
                                subtitle: [
                                  e.target,
                                  if (e.note.isNotEmpty) e.note,
                                ].join(' · '),
                                trailing: e.locked
                                    ? Tooltip(
                                        message: AppText.t.glossaryYours,
                                        child: Icon(
                                          LucideIcons300.userPen,
                                          size: DotSize.iconSmall,
                                          color: c.inkFaint,
                                        ),
                                      )
                                    : null,
                                onTap: () => _edit(e),
                              ),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// What [_EntrySheet] gives back: the entry as edited, or to delete it.
typedef _Edit = ({GlossaryEntry entry, bool delete});

/// Edits [entry], or a new one: its source, translation and note.
class _EntrySheet extends StatefulWidget {
  const _EntrySheet({this.entry});

  final GlossaryEntry? entry;

  @override
  State<_EntrySheet> createState() => _EntrySheetState();
}

class _EntrySheetState extends State<_EntrySheet> {
  late final _source = TextEditingController(text: widget.entry?.source);
  late final _target = TextEditingController(text: widget.entry?.target);
  late final _note = TextEditingController(text: widget.entry?.note);

  @override
  void initState() {
    super.initState();
    _source.addListener(_changed);
    _target.addListener(_changed);
  }

  void _changed() => setState(() {});

  @override
  void dispose() {
    _source.dispose();
    _target.dispose();
    _note.dispose();
    super.dispose();
  }

  bool get _valid =>
      _source.text.trim().isNotEmpty && _target.text.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final c = Dotline.of(context);
    final style = DotlineText.body.copyWith(color: c.ink);
    Widget label(String text) => Padding(
      padding: const EdgeInsets.only(top: DotSpace.s3, bottom: DotSpace.s2),
      child: Text(
        text.toUpperCase(),
        style: DotlineText.label.copyWith(color: c.inkFaint),
      ),
    );
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ActionSheetHeader(
            icon: LucideIcons300.bookA,
            title: widget.entry == null
                ? AppText.t.glossaryAdd
                : AppText.t.glossaryEdit,
          ),
          label(AppText.t.glossarySource),
          TextField(
            controller: _source,
            style: style,
            autofocus: widget.entry == null,
          ),
          label(AppText.t.glossaryTarget),
          TextField(controller: _target, style: style),
          label(AppText.t.glossaryNote),
          TextField(
            controller: _note,
            style: style,
            decoration: InputDecoration(hintText: AppText.t.glossaryNoteHint),
          ),
          const SizedBox(height: DotSpace.s5),
          DotButton(
            label: AppText.t.save,
            onTap: _valid
                ? () => Navigator.of(context).pop((
                    entry: GlossaryEntry(
                      source: _source.text,
                      target: _target.text,
                      note: _note.text,
                    ),
                    delete: false,
                  ))
                : null,
          ),
          if (widget.entry case final entry?) ...[
            const SizedBox(height: DotSpace.s3),
            DotButton.destructive(
              label: AppText.t.delete,
              onTap: () =>
                  Navigator.of(context).pop((entry: entry, delete: true)),
            ),
          ],
        ],
      ),
    );
  }
}
