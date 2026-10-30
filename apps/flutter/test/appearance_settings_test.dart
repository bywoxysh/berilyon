import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qubecord_flutter/data/models/app_preferences.dart';
import 'package:qubecord_flutter/data/repositories/preferences_repository.dart';
import 'package:qubecord_flutter/features/settings/view_models/preferences_view_model.dart';
import 'package:qubecord_flutter/features/appearance/views/appearance_settings.dart';
import 'package:qubecord_flutter/ui/core/theme/app_theme.dart';
import 'support/fake_preferences.dart';

void main() {
  test('every palette survives reopen and produces its own surface', () async {
    for (final palette in AppPalette.values) {
      final storage = FakePreferences();
      final repo = PreferencesRepository(storage);
      final model = PreferencesViewModel(repo);
      await model.setPalette(palette);
      await model.setScale(1.2);
      await model.setMembers(false);
      await model.setCompact(true);
      final reopened = PreferencesRepository(storage);
      await reopened.initialize();
      expect(reopened.value.palette, palette);
      expect(reopened.value.textScale, 1.2);
      expect(reopened.value.showMembers, false);
      expect(reopened.value.compact, true);
      final theme = appTheme(palette == AppPalette.light ? Brightness.light : Brightness.dark,
          preferences: reopened.value);
      expect(theme.scaffoldBackgroundColor, paletteColors(palette).background);
      model.dispose(); repo.dispose(); reopened.dispose();
    }
  });

  test('backup restores custom colors and reset clears them', () async {
    final repo = PreferencesRepository(FakePreferences());
    final model = PreferencesViewModel(repo);
    await model.setPalette(AppPalette.ocean);
    await model.setColor(0xffbb2266);
    await model.setColor(0xfff0f0f0, background: true);
    final backup = model.exportAppearance();
    await model.resetAppearance();
    expect(model.value.accent, isNull);
    await model.importAppearance(backup);
    expect(model.value.palette, AppPalette.ocean);
    expect(model.value.accent, 0xffbb2266);
    expect(appTheme(Brightness.dark, preferences: model.value).brightness, Brightness.light);
    await expectLater(model.importAppearance('{"version":999}'), throwsFormatException);
    model.dispose(); repo.dispose();
  });

  testWidgets('palette chip updates repository and is selected after rebuilding', (tester) async {
    final repo = PreferencesRepository(FakePreferences());
    final model = PreferencesViewModel(repo);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body:
      SingleChildScrollView(child: AppearanceSettings(model: model)))));
    await tester.tap(find.text('Okyanus'));
    await tester.pumpAndSettle();
    expect(model.value.palette, AppPalette.ocean);
    expect(tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Okyanus')).selected, true);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    model.dispose(); repo.dispose();
  });
}
