import 'package:yoru/core/constants/texts.dart';
import 'package:yoru/core/presentation/widgets/dotline/field_box.dart';
import 'package:yoru/core/presentation/widgets/dotline/pressable.dart';
import 'package:yoru/core/theme/dotline_colors.dart';
import 'package:yoru/core/theme/dotline_text.dart';
import 'package:yoru/core/theme/dotline_tokens.dart';
import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons_300.dart';

/// Search field, drawn like every other field (the theme's
/// `InputDecorationTheme`), with a search icon before the text.
///
/// With [onTap] and no [controller] it is a button that opens search
/// (Explore); otherwise it is a text input.
class SearchField extends StatelessWidget {
  const SearchField({
    super.key,
    required this.hint,
    this.controller,
    this.focusNode,
    this.autofocus = false,
    this.onChanged,
    this.onSubmitted,
    this.onTap,
    this.onClear,
  });

  final String hint;
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final bool autofocus;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onTap;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final c = Dotline.of(context);
    final icon = Icon(
      LucideIcons300.search,
      size: DotSize.iconSmall,
      color: c.inkMuted,
    );

    if (controller == null && onTap != null) {
      return Pressable(
        onTap: onTap,
        semanticLabel: hint,
        child: SizedBox(
          height: DotSize.touchTarget,
          child: DotFieldBox(
            child: Row(
              children: [
                icon,
                const SizedBox(width: DotSpace.s3),
                Expanded(
                  child: Text(
                    hint,
                    style: DotlineText.body.copyWith(color: c.inkFaint),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    Widget field(bool showClear) => TextField(
      controller: controller,
      focusNode: focusNode,
      autofocus: autofocus,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      textInputAction: TextInputAction.search,
      style: DotlineText.body.copyWith(color: c.ink),
      textAlignVertical: TextAlignVertical.center,
      // The theme's field (fill, radius, focus outline), as high as a
      // RoundIconButton so it sits in a row with one; the icon sits where
      // the text would start, as in DotFieldBox.
      decoration: InputDecoration(
        hintText: hint,
        constraints: const BoxConstraints.tightFor(height: DotSize.touchTarget),
        contentPadding: const EdgeInsetsDirectional.only(
          end: DotFieldBox.inset,
        ),
        prefixIcon: Padding(
          padding: const EdgeInsetsDirectional.only(
            start: DotFieldBox.inset,
            end: DotSpace.s3,
          ),
          child: icon,
        ),
        prefixIconConstraints: const BoxConstraints(),
        suffixIcon: showClear
            ? Semantics(
                button: true,
                label: AppText.t.clear,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onClear,
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(
                      start: DotSpace.s3,
                      end: DotFieldBox.inset - 4,
                    ),
                    child: Icon(
                      LucideIcons300.x,
                      size: DotSize.iconSmall,
                      color: c.inkMuted,
                    ),
                  ),
                ),
              )
            : null,
        suffixIconConstraints: const BoxConstraints(
          minHeight: DotSize.touchTarget,
        ),
      ),
    );

    if (onClear == null || controller == null) return field(false);
    return ListenableBuilder(
      listenable: controller!,
      builder: (context, _) => field(controller!.text.isNotEmpty),
    );
  }
}
