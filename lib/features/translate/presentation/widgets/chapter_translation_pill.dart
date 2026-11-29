import 'dart:async';

import 'package:lucide_icons_flutter/lucide_icons_300.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yoru/core/constants/texts.dart';
import 'package:yoru/core/presentation/widgets/dotline/dotline.dart';
import 'package:yoru/core/theme/dotline_colors.dart';
import 'package:yoru/core/theme/dotline_text.dart';
import 'package:yoru/core/theme/dotline_tokens.dart';
import 'package:yoru/core/utils/utils.dart';
import 'package:yoru/features/translate/domain/entities/chapter_progress.dart';
import 'package:yoru/features/translate/presentation/reader_translation.dart';

/// How far the chapter's translation ([activeChapter]) has got, as a small
/// pill: "Translating 12/38" with [onStop] while it runs; when
/// it ends, "Chapter translated" for a moment, or the pages that failed
/// with [onRetry] on tap until dismissed. Nothing when no chapter is
/// translated, or it was stopped.
class ChapterTranslationPill extends StatefulWidget {
  const ChapterTranslationPill({
    super.key,
    required this.onStop,
    required this.onRetry,
  });

  /// Stops the run (its stop button).
  final VoidCallback onStop;

  /// Translates the pages that failed again.
  final VoidCallback onRetry;

  @override
  State<ChapterTranslationPill> createState() => _ChapterTranslationPillState();
}

class _ChapterTranslationPillState extends State<ChapterTranslationPill> {
  ChapterRun? _run;
  ChapterProgress? _progress;
  StreamSubscription<ChapterProgress>? _changes;

  /// Hidden: the run ended well a moment ago, or the reader dismissed it.
  bool _hidden = false;
  Timer? _hide;

  @override
  void initState() {
    super.initState();
    activeChapter.addListener(_follow);
    _follow();
  }

  @override
  void dispose() {
    activeChapter.removeListener(_follow);
    _changes?.cancel();
    _hide?.cancel();
    super.dispose();
  }

  void _follow() {
    final run = activeChapter.value;
    if (identical(run, _run)) return;
    _changes?.cancel();
    _hide?.cancel();
    _run = run;
    _hidden = false;
    _sawRunning = false;
    _progress = run?.progress;
    _changes = run?.changes.listen(_update);
    if (run != null) _update(run.progress);
    if (mounted) setState(() {});
  }

  /// The run was seen with pages still to do.
  bool _sawRunning = false;

  void _update(ChapterProgress progress) {
    _hide?.cancel();
    if (!progress.finished) _sawRunning = true;
    if (progress.finished && progress.failed == 0) {
      _hide = Timer(const Duration(seconds: 2), () {
        if (mounted) setState(() => _hidden = true);
      });
    }
    if (mounted) setState(() => _progress = progress);
  }

  @override
  Widget build(BuildContext context) {
    final progress = _progress;
    final show =
        progress != null &&
        !_hidden &&
        !progress.cancelled &&
        // A chapter stored already ends at once: nothing to tell.
        (!progress.finished || progress.failed > 0 || _sawRunning);
    return AnimatedSwitcher(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : DotMotion.press,
      child: show ? _pill(context, progress) : const SizedBox.shrink(),
    );
  }

  Widget _pill(BuildContext context, ChapterProgress progress) {
    final c = Dotline.of(context);
    final failed = progress.finished && progress.failed > 0;
    final running = !progress.finished;
    final label = running
        ? AppText.t.translateChapterProgress(
            progress.done + progress.failed,
            progress.total,
          )
        : failed
        ? AppText.t.translateChapterFailed(progress.failed)
        : AppText.t.translateChapterDone;
    final body = Container(
      key: ValueKey((running, failed)),
      padding: const EdgeInsets.fromLTRB(
        DotSpace.s3,
        DotSpace.s1,
        DotSpace.s1,
        DotSpace.s1,
      ),
      decoration: BoxDecoration(
        color: c.surfaceRaised,
        borderRadius: BorderRadius.circular(DotRadius.pill),
        border: Border.all(color: c.line),
        boxShadow: [shadowFloat(Theme.of(context).brightness)],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (running)
            const DotLoader(dots: 3)
          else
            Icon(
              failed ? LucideIcons300.rotateCw : LucideIcons300.check,
              size: DotSize.iconSmall,
              color: failed ? c.accent : c.ink,
            ),
          const SizedBox(width: DotSpace.s2),
          Text(
            label.toUpperCase(),
            style: DotlineText.label.copyWith(color: c.ink),
          ),
          const SizedBox(width: DotSpace.s1),
          if (running || failed)
            RoundIconButton(
              icon: LucideIcons300.x,
              semanticLabel: running
                  ? AppText.t.translateChapterStop
                  : AppText.t.cancel,
              size: DotSize.iconSmall + DotSpace.s3,
              iconSize: DotSize.iconSmall,
              background: Colors.transparent,
              onTap: running
                  ? widget.onStop
                  : () => setState(() => _hidden = true),
            )
          else
            const SizedBox(width: DotSpace.s2),
        ],
      ),
    );
    if (!failed) return body;
    return GestureDetector(
      key: const ValueKey('failed'),
      behavior: HitTestBehavior.opaque,
      onTap: widget.onRetry,
      onLongPress: progress.error == null
          ? null
          : () => showSnackBar(context: context, message: progress.error!),
      child: body,
    );
  }
}
