import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lucide_icons_flutter/lucide_icons_300.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yoru/core/constants/texts.dart';
import 'package:yoru/core/presentation/widgets/dotline/dotline.dart';
import 'package:yoru/core/theme/dotline_colors.dart';
import 'package:yoru/core/theme/dotline_text.dart';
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
        Row(
          children: [
            Expanded(
              child: Text(
                AppText.t.translateFont,
                style: DotlineText.title.copyWith(color: c.ink),
              ),
            ),
            Pressable(
              semanticLabel: MaterialLocalizations.of(context).closeButtonLabel,
              onTap: () => Navigator.of(context).pop(),
              child: Padding(
                padding: const EdgeInsets.all(DotSpace.s2),
                child: Icon(LucideIcons300.x, color: c.ink),
              ),
            ),
          ],
        ),
        const SizedBox(height: DotSpace.s4),
        // As a translation shows: black on a white balloon.
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: DotSpace.s4,
            vertical: DotSpace.s6,
          ),
          decoration: BoxDecoration(
            color: const Color(0xFFFFFFFF),
            borderRadius: BorderRadius.circular(DotRadius.l),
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
        const SizedBox(height: DotSpace.s2),
        Flexible(
          child: ListView(
            shrinkWrap: true,
            children: [
              _Label(AppText.t.translateFontBundled),
              for (final (setting, _, name) in builtinTranslateFonts)
                _FontRow(
                  path: setting,
                  name: name,
                  selected: path == setting,
                  onTap: () => onBuiltin(setting),
                ),
              _Label(AppText.t.translateFontImported),
              if (!isBuiltinTranslateFont(path))
                _FontRow(
                  path: path,
                  name: translateFontName(path),
                  selected: true,
                  onTap: onImport,
                ),
              _Row(
                leading: Icon(LucideIcons300.upload, size: 18, color: c.ink),
                title: AppText.t.translateFontImport,
                onTap: onImport,
              ),
              const SizedBox(height: DotSpace.s2),
              Text(
                AppText.t.translateFontHint,
                style: DotlineText.bodyS.copyWith(color: c.inkFaint),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      DotSpace.s1,
      DotSpace.s4,
      DotSpace.s1,
      DotSpace.s2,
    ),
    child: Text(
      text,
      style: DotlineText.bodyS.copyWith(color: Dotline.of(context).inkMuted),
    ),
  );
}

/// A font, its name beside a specimen in it.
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
    return _Row(
      selected: selected,
      leading: selected
          ? Icon(LucideIcons300.check, size: 18, color: c.ink)
          : null,
      title: name,
      trailing: _InFont(
        path: path,
        text: 'Aa Bb 123',
        size: 18,
        color: c.inkMuted,
      ),
      onTap: onTap,
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.title,
    required this.onTap,
    this.leading,
    this.trailing,
    this.selected = false,
  });

  final String title;
  final VoidCallback onTap;
  final Widget? leading;
  final Widget? trailing;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final c = Dotline.of(context);
    return Pressable(
      scale: 1,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        padding: const EdgeInsets.symmetric(horizontal: DotSpace.s3),
        decoration: BoxDecoration(
          color: selected ? c.surfaceRaised : null,
          borderRadius: BorderRadius.circular(DotRadius.m),
        ),
        child: Row(
          children: [
            SizedBox(width: 28, child: leading),
            Expanded(
              child: Text(
                title,
                style: DotlineText.body.copyWith(color: c.ink),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (trailing case final t?) ...[
              const SizedBox(width: DotSpace.s3),
              t,
            ],
          ],
        ),
      ),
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
