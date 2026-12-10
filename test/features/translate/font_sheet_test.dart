import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:yoru/core/constants/texts.dart';
import 'package:yoru/core/theme/dotline_theme.dart';
import 'package:yoru/features/settings/domain/entities/app_settings.dart';
import 'package:yoru/features/settings/presentation/bloc/settings_cubit.dart';
import 'package:yoru/features/translate/presentation/translate_font.dart';
import 'package:yoru/features/translate/presentation/widgets/font_sheet.dart';

class _MockSettings extends MockCubit<AppSettings> implements SettingsCubit {}

void main() {
  late _MockSettings settings;

  setUp(() {
    settings = _MockSettings();
    when(() => settings.state).thenReturn(const AppSettings());
  });

  testWidgets('the field opens every bundled font, and picks one', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(600, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final picked = <String>[];
    var imports = 0;
    await tester.pumpWidget(
      BlocProvider<SettingsCubit>.value(
        value: settings,
        child: MaterialApp(
          theme: DotlineThemes.light,
          home: Scaffold(
            body: FontField(onBuiltin: picked.add, onImport: () => imports++),
          ),
        ),
      ),
    );
    expect(find.text('Patrick Hand SC'), findsOneWidget);

    await tester.tap(find.byType(FontField));
    await tester.pumpAndSettle();
    for (final (_, _, name) in builtinTranslateFonts) {
      expect(find.text(name), findsWidgets);
    }
    expect(
      find.text(AppText.t.translateFontSample.toUpperCase()),
      findsOneWidget,
    );

    await tester.tap(find.text('Balsamiq Sans'));
    await tester.tap(find.text(AppText.t.translateFontImport));
    expect(picked, ['builtin:balsamiq']);
    expect(imports, 1);
  });
}
