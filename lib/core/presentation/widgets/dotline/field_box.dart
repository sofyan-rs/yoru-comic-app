import 'package:material_ui/material_ui.dart';
import 'package:yoru/core/theme/dotline_colors.dart';
import 'package:yoru/core/theme/dotline_tokens.dart';

/// The box of a field that is not typed in (a dropdown, a picker), drawn
/// as a `TextField` is by the theme's `InputDecorationTheme`: filled, an
/// outline only when [focused] (its menu open).
class DotFieldBox extends StatelessWidget {
  const DotFieldBox({super.key, required this.child, this.focused = false});

  final Widget child;
  final bool focused;

  /// Space between the outline and the text, on its sides.
  static const inset = 20.0;

  @override
  Widget build(BuildContext context) {
    final c = Dotline.of(context);
    return Container(
      constraints: const BoxConstraints(minHeight: DotSize.touchTarget),
      padding: const EdgeInsets.symmetric(horizontal: inset),
      alignment: Alignment.centerLeft,
      decoration: BoxDecoration(
        color: c.surfaceRaised,
        borderRadius: BorderRadius.circular(DotRadius.l),
        border: Border.all(
          color: focused ? c.lineStrong : Colors.transparent,
          width: DotSize.stroke,
        ),
      ),
      child: child,
    );
  }
}
