import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:berilyon_flutter/data/models/app_preferences.dart';
import 'package:berilyon_flutter/data/repositories/preferences_repository.dart';
import 'package:berilyon_flutter/features/appearance/views/appearance_settings.dart';
import 'package:berilyon_flutter/features/home/views/home_theme.dart';
import 'package:berilyon_flutter/features/settings/view_models/preferences_view_model.dart';
import 'package:berilyon_flutter/ui/core/theme/app_theme.dart';
import 'package:berilyon_flutter/ui/core/theme/berilyon_style.dart';

import 'support/fake_preferences.dart';

PreferencesViewModel _model(FakePreferences storage) {
  final repository = PreferencesRepository(storage);
  final model = PreferencesViewModel(repository);
  addTearDown(() {
    model.dispose();
    repository.dispose();
  });
  return model;
}

Future<void> _pump(WidgetTester tester, PreferencesViewModel model) async {
  tester.view.physicalSize = const Size(900, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ListenableBuilder(
      listenable: model,
      builder: (_, _) => MaterialApp(
        theme: appTheme(Brightness.light, model.value),
        darkTheme: appTheme(Brightness.dark, model.value),
        themeMode: switch (model.value.theme) {
          AppThemePreference.system => ThemeMode.system,
          AppThemePreference.light => ThemeMode.light,
          AppThemePreference.dark => ThemeMode.dark,
        },
        home: Scaffold(
          body: SingleChildScrollView(child: AppearanceSettings(model: model)),
        ),
      ),
    ),
  );
}

void main() {
  test('default preferences keep the stored file minimal', () {
    expect(
      const AppPreferences().toJson().keys,
      unorderedEquals(['version', 'theme', 'reduceMotion']),
    );
    expect(const AppPreferences().isDefault, isTrue);
  });

  test('damaged values fall back to safe defaults instead of throwing', () {
    final prefs = AppPreferences.fromJson({
      'version': 1,
      'uiScale': 99,
      'fontSize': 'big',
      'accent': -5,
      'presetId': 'x' * 100,
      'menuSide': 'nowhere',
      'showAvatars': 'yes',
    });
    expect(prefs.uiScale, 1.3);
    expect(prefs.fontSize, 14);
    expect(prefs.accent, isNull);
    expect(prefs.presetId, 'classic');
    expect(prefs.menuSide, MenuSide.left);
    expect(prefs.showAvatars, isTrue);
  });

  test('a preset that does not match light/dark mode falls back safely', () {
    final dark = BerilyonStyle.from(
      const AppPreferences(theme: AppThemePreference.dark, presetId: 'light'),
      Brightness.light,
    );
    expect(dark.light, isFalse);
    expect(dark.appBg, isNot(const Color(0xfff8fafc)));
  });

  testWidgets('choosing a preset applies and persists it', (tester) async {
    final storage = FakePreferences();
    final model = _model(storage);
    await _pump(tester, model);
    await tester.tap(find.text('Gül'));
    await tester.pumpAndSettle();
    expect(model.value.presetId, 'rose');
    expect(model.value.theme, AppThemePreference.dark);
    final style = BerilyonStyle.of(tester.element(find.byType(AppearanceSettings)));
    expect(style.accent, const Color(0xfff472b6));
    expect(jsonDecode(storage.stored!)['presetId'], 'rose');
  });

  testWidgets('layout and type tabs change the saved preferences', (
    tester,
  ) async {
    final model = _model(FakePreferences());
    await _pump(tester, model);
    await tester.tap(find.text('Düzen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mesaj avatarlarını göster'));
    await tester.pumpAndSettle();
    expect(model.value.showAvatars, isFalse);
    await tester.tap(find.text('Yazı ve ölçek'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Parlak yazı'));
    await tester.pumpAndSettle();
    expect(model.value.glowText, isTrue);
  });

  test('theme file round trips and rejects foreign files', () async {
    final model = _model(FakePreferences());
    await model.update(
      (p) =>
          p.copyWith(presetId: 'ocean', cornerRadius: 24, accent: 0xff112233),
    );
    final file = model.exportTheme();
    await model.reset();
    expect(model.value.isDefault, isTrue);
    expect(await model.importTheme(file), isTrue);
    expect(model.value.presetId, 'ocean');
    expect(model.value.cornerRadius, 24);
    expect(model.value.accent, 0xff112233);
    expect(await model.importTheme('{"format":"other"}'), isFalse);
    expect(await model.importTheme('not json'), isFalse);
    expect(model.value.presetId, 'ocean');
  });

  testWidgets('colour tile opens the anchored picker and applies instantly', (
    tester,
  ) async {
    final model = _model(FakePreferences());
    await _pump(tester, model);
    await tester.tap(find.text('Vurgu rengi'));
    await tester.pumpAndSettle();
    expect(find.text('R'), findsOneWidget);
    expect(find.text('G'), findsOneWidget);
    expect(find.text('B'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '255');
    await tester.pumpAndSettle();
    expect(model.value.accent, isNotNull);
    expect(Color(model.value.accent!).r, 1.0);
  });

  testWidgets('berilyonWorkspaceTheme preserves preset colors instead of purple', (
    tester,
  ) async {
    const oceanPrefs = AppPreferences(
      presetId: 'ocean',
      theme: AppThemePreference.dark,
    );
    late ThemeData resolvedTheme;
    late BerilyonStyle resolvedStyle;
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(Brightness.light, oceanPrefs),
        darkTheme: appTheme(Brightness.dark, oceanPrefs),
        themeMode: ThemeMode.dark,
        home: Builder(
          builder: (context) {
            resolvedTheme = berilyonWorkspaceTheme(context);
            resolvedStyle = BerilyonStyle.of(context);
            return const SizedBox();
          },
        ),
      ),
    );
    // Ocean preset colors: appBg: 0xff081c1c, panel: 0xff0e2727, accent: 0xff2dd4bf
    expect(resolvedStyle.accent, const Color(0xff2dd4bf));
    expect(resolvedStyle.appBg, const Color(0xff081c1c));
    expect(resolvedStyle.panel, const Color(0xff0e2727));
    expect(resolvedTheme.scaffoldBackgroundColor, const Color(0xff081c1c));
    expect(resolvedTheme.colorScheme.surface, const Color(0xff0e2727));
    expect(resolvedTheme.colorScheme.primary, const Color(0xff2dd4bf));
  });
}

