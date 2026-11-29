import 'package:lucide_icons_flutter/lucide_icons_300.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yoru/core/constants/texts.dart';
import 'package:yoru/core/presentation/widgets/dotline/dotline.dart';
import 'package:yoru/core/theme/dotline_colors.dart';
import 'package:yoru/core/theme/dotline_text.dart';
import 'package:yoru/core/theme/dotline_tokens.dart';
import 'package:yoru/features/translate/presentation/reader_translation.dart';

/// Asks before a server translates a chapter: its [pages] (those not
/// translated yet), the [model] and about how many tokens it takes; and
/// whether the next chapters are asked for too ([askEachChapter]). True
/// when the reader agrees.
Future<bool> showTranslateChapterSheet(
  BuildContext context, {
  required int pages,
  required String model,
  required bool askEachChapter,
}) async {
  final tokens = estimatedChapterTokens(pages);
  final shown = tokens >= 1000
      ? '${(tokens / 1000).toStringAsFixed(tokens < 10000 ? 1 : 0)}k'
      : '$tokens';
  final agreed = await showDotSheet<bool>(
    context: context,
    builder: (context) {
      final c = Dotline.of(context);
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ActionSheetHeader(
            icon: LucideIcons300.languages,
            title: AppText.t.translateChapterConfirm,
          ),
          const SizedBox(height: DotSpace.s4),
          Text(
            AppText.t.translateChapterEstimate(pages, model, shown),
            style: DotlineText.body.copyWith(color: c.ink),
          ),
          const SizedBox(height: DotSpace.s2),
          Text(
            askEachChapter
                ? AppText.t.translateChapterNextAsk
                : AppText.t.translateChapterNextAuto,
            style: DotlineText.bodyS.copyWith(color: c.inkMuted),
          ),
          const SizedBox(height: DotSpace.s5),
          DotButton(
            label: AppText.t.translateChapterStart,
            leading: LucideIcons300.languages,
            onTap: () => Navigator.of(context).pop(true),
          ),
          const SizedBox(height: DotSpace.s3),
          DotButton.outline(
            label: AppText.t.cancel,
            onTap: () => Navigator.of(context).pop(false),
          ),
        ],
      );
    },
  );
  return agreed ?? false;
}
