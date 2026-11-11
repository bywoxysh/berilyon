import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:berilyon_flutter/data/models/app_preferences.dart';
import 'package:berilyon_flutter/data/repositories/preferences_repository.dart';
import 'package:berilyon_flutter/features/settings/view_models/preferences_view_model.dart';
import 'package:berilyon_flutter/features/settings/views/settings_dialog.dart';
import 'support/fake_preferences.dart';

void main() {
  test(
    'developer mode defaults off, persists and survives appearance changes',
    () async {
      final storage = FakePreferences();
      final repository = PreferencesRepository(storage);
      final model = PreferencesViewModel(repository);
      addTearDown(model.dispose);
      addTearDown(repository.dispose);
      expect(model.value.developerMode, isFalse);
      expect(AppPreferences.fromJson({'version': 1}).developerMode, isFalse);
      await model.setDeveloperMode(true);
      final restarted = PreferencesRepository(storage);
      addTearDown(restarted.dispose);
      await restarted.initialize();
      expect(restarted.value.developerMode, isTrue);
      expect(restarted.value.clearColors().developerMode, isTrue);
      final exported = jsonDecode(model.exportTheme()) as Map<String, dynamic>;
      expect(
        (exported['preferences'] as Map).containsKey('developerMode'),
        isFalse,
      );
      await model.reset();
      expect(model.value.developerMode, isTrue);
      expect(await model.importTheme(model.exportTheme()), isTrue);
      expect(model.value.developerMode, isTrue);
      await model.setDeveloperMode(false);
      (exported['preferences'] as Map)['developerMode'] = true;
      expect(await model.importTheme(jsonEncode(exported)), isTrue);
      expect(model.value.developerMode, isFalse);
    },
  );

  testWidgets('Application settings toggles and stores developer mode', (
    tester,
  ) async {
    final storage = FakePreferences();
    final repository = PreferencesRepository(storage);
    final model = PreferencesViewModel(repository);
    addTearDown(model.dispose);
    addTearDown(repository.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: SettingsDialog(model: model, initialTab: 4)),
      ),
    );
    final setting = find.widgetWithText(SwitchListTile, 'Geliştirici modu');
    expect(setting, findsOneWidget);
    expect(tester.widget<SwitchListTile>(setting).value, isFalse);
    await tester.tap(setting);
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(setting).value, isTrue);
    final restarted = PreferencesRepository(storage);
    addTearDown(restarted.dispose);
    await restarted.initialize();
    expect(restarted.value.developerMode, isTrue);
    await tester.tap(setting);
    await tester.pumpAndSettle();
    expect(model.value.developerMode, isFalse);
  });
}
