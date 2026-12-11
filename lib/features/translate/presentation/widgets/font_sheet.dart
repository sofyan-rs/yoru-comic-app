import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lucide_icons_flutter/lucide_icons_300.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yoru/core/constants/texts.dart';
import 'package:yoru/core/presentation/widgets/dotline/dotline.dart';
import 'package:yoru/core/theme/dotline_colors.dart';
import 'package:yoru/core/theme/dotline_tokens.dart';
import 'package:yoru/features/settings/presentation/bloc/settings_cubit.dart';
import 'package:yoru/features/translate/presentation/translate_font.dart';
import 'package:yoru/features/translate/presentation/widgets/translated_page.dart';

/// Field-like row naming the lettering font, in that font; opens
/// [showFontSheet].
class FontField extends StatelessWidget {
  const FontField({super.key, required this.onBuiltin, required this.onImport});

  /// Letters with the bundled font of this setting.
  final ValueChanged<String> onBuiltin;

  /// Picks a font file to letter with.
  final VoidCallback onImport;

  @override
  Widget build(BuildContext context) {
    final c = Dotline.of(context);
    final path = context.select((SettingsCubit s) => s.state.translateFontPath);
    return Pressable(
      scale: 1,
      onTap: () =>
          showFontSheet(context, onBuiltin: onBuiltin, onImport: onImport),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: DotSpace.s3),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: c.line)),
        ),
        child: Row(
          children: [
            Expanded(
              child: _InFont(
                path: path,
                text: translateFontName(path),
                size: 18,
                color: c.ink,
              ),
            ),
            Icon(LucideIcons300.chevronDown, size: 18, color: c.inkMuted),
          ],
        ),
      ),
    );
  }
}

/// Lists the bundled fonts and the imported one, each drawn in itself,
/// above a sample balloon in the font chosen. Choosing keeps the sheet open,
/// so fonts can be compared.
Future<void> showFontSheet(
  BuildContext context, {
  required ValueChanged<String> onBuiltin,
  required VoidCallback onImport,
}) => showDotSheet<void>(
  context: context,
  builder: (_) => _FontSheet(onBuiltin: onBuiltin, onImport: onImport),
);

class _FontSheet extends StatelessWidget {
  const _FontSheet({required this.onBuiltin, required this.onImport});

  final ValueChanged<String> onBuiltin;
  final VoidCallback onImport;

  @override
  Widget build(BuildContext context) {
    final c = Dotline.of(context);
    final (path, uppercase) = context.select(
      (SettingsCubit s) =>
          (s.state.translateFontPath, s.state.translateUppercase),
    );
    final sample = AppText.t.translateFontSample;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ActionSheetHeader(
          icon: LucideIcons300.type,
          title: AppText.t.translateFont,
        ),
        const SizedBox(height: DotSpace.s4),
        // As a translation shows: black on a white balloon.
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: DotSpace.s4,
            vertical: DotSpace.s5,
          ),
          decoration: BoxDecoration(
            color: const Color(0xFFFFFFFF),
            borderRadius: BorderRadius.circular(DotRadius.m),
            border: Border.all(color: c.line),
          ),
          alignment: Alignment.center,
          child: _InFont(
            path: path,
            text: uppercase ? sample.toUpperCase() : sample,
            size: 22,
            color: const Color(0xFF000000),
            lettering: true,
          ),
        ),
        Flexible(
          child: ListView(
            shrinkWrap: true,
            children: [
              const SizedBox(height: DotSpace.s2),
              SectionLabel(
                label: AppText.t.translateFontBundled,
                padding: EdgeInsets.zero,
              ),
              ListGroup(
                background: c.bg,
                children: [
                  for (final (setting, _, name) in builtinTranslateFonts)
                    _FontRow(
                      path: setting,
                      name: name,
                      selected: isTranslateFontSelected(path, setting),
                      onTap: () => onBuiltin(setting),
                    ),
                ],
              ),
              const SizedBox(height: DotSpace.s2),
              SectionLabel(
                label: AppText.t.translateFontImported,
                padding: EdgeInsets.zero,
              ),
              ListGroup(
                background: c.bg,
                children: [
                  if (!isBuiltinTranslateFont(path))
                    _FontRow(
                      path: path,
                      name: translateFontName(path),
                      selected: true,
                      onTap: onImport,
                    ),
                  ListRow(
                    icon: LucideIcons300.upload,
                    title: AppText.t.translateFontImport,
                    subtitle: AppText.t.translateFontHint,
                    showChevron: false,
                    onTap: onImport,
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// A font's row: an "Aa" tile drawn in it, its name, a check if chosen.
class _FontRow extends StatelessWidget {
  const _FontRow({
    required this.path,
    required this.name,
    required this.selected,
    required this.onTap,
  });

  final String path;
  final String name;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = Dotline.of(context);
    return ListRow(
      leading: Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: c.surfaceRaised,
          borderRadius: BorderRadius.circular(DotRadius.s),
        ),
        child: _InFont(path: path, text: 'Aa', size: 18, color: c.ink),
      ),
      title: name,
      showChevron: false,
      trailing: selected ? Icon(LucideIcons300.check, color: c.ink) : null,
      onTap: onTap,
    );
  }
}

/// [text] in the font of [path] (a bundled font's setting or an imported
/// file), registering a file first; the default font until it is ready.
class _InFont extends StatelessWidget {
  const _InFont({
    required this.path,
    required this.text,
    required this.size,
    required this.color,
    this.lettering = false,
  });

  final String path;
  final String text;
  final double size;
  final Color color;

  /// Several lines, centred, as a balloon's lettering.
  final bool lettering;

  @override
  Widget build(BuildContext context) => FutureBuilder<String?>(
    future: translateFontFamily(path),
    builder: (context, family) => Text(
      text,
      style: bubbleTextStyle(size, fontFamily: family.data, color: color),
      textAlign: lettering ? TextAlign.center : TextAlign.start,
      maxLines: lettering ? null : 1,
      overflow: lettering ? null : TextOverflow.ellipsis,
    ),
  );
}
