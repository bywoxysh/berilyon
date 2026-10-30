import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:qubecord_flutter/data/models/app_preferences.dart';
import 'package:qubecord_flutter/data/repositories/preferences_repository.dart';
import 'package:qubecord_flutter/data/services/preferences_service.dart';
import 'support/fake_preferences.dart';

import 'support/fakes.dart';

void main() {
  test('0.1.1+4 appearance fields migrate without losing selections', () {
    final migrated = AppPreferences.fromJson({
      'version': 1,
      'theme': 'dark',
      'palette': 'midnight',
      'textScale': 1.2,
      'compact': true,
      'showMembers': false,
      'background': 0xff102030,
      'accent': 0xff506070,
    });
    expect(migrated.presetId, 'night');
    expect(migrated.uiScale, 1.2);
    expect(migrated.density, DensityChoice.compact);
    expect(migrated.memberPanel, MemberPanelMode.hidden);
    expect(migrated.appBg, 0xff102030);
    expect(migrated.accent, 0xff506070);
    expect(AppPreferences.fromJson(migrated.toJson()), migrated);
  });

  test(
    'a missing platform preference backend cannot fail app construction',
    () async {
      final repository = PreferencesRepository(
        LocalPreferencesService('https://qubezone.com'),
      );
      addTearDown(repository.dispose);
      await repository.initialize();
      expect(repository.value.theme, AppThemePreference.system);
      expect(repository.error, isNotNull);
    },
  );
  test('theme and accessibility preference survive a new repository', () async {
    final storage = FakePreferences();
    final first = PreferencesRepository(storage);
    addTearDown(first.dispose);
    await first.update(
      const AppPreferences(theme: AppThemePreference.dark, reduceMotion: true),
    );
    final reopened = PreferencesRepository(storage);
    addTearDown(reopened.dispose);
    await reopened.initialize();
    expect(reopened.value.theme, AppThemePreference.dark);
    expect(reopened.value.reduceMotion, isTrue);
    expect(
      jsonDecode(storage.stored!).keys,
      unorderedEquals(['version', 'theme', 'reduceMotion']),
    );
  });
  test('late restore cannot overwrite a user choice', () async {
    final read = Completer<String?>();
    final storage = FakePreferences()..onRead = () => read.future;
    final repository = PreferencesRepository(storage);
    addTearDown(repository.dispose);
    final restoring = repository.initialize();
    await repository.update(
      const AppPreferences(theme: AppThemePreference.light),
    );
    read.complete(
      jsonEncode(const AppPreferences(theme: AppThemePreference.dark).toJson()),
    );
    await restoring;
    expect(repository.value.theme, AppThemePreference.light);
  });
  test(
    'rapid writes are ordered and preserve the last selection on disk',
    () async {
      final firstWrite = Completer<void>();
      var writes = 0;
      final storage = FakePreferences()
        ..onWrite = (_) async {
          if (++writes == 1) await firstWrite.future;
        };
      final repository = PreferencesRepository(storage);
      addTearDown(repository.dispose);
      final dark = repository.update(
        const AppPreferences(theme: AppThemePreference.dark),
      );
      final light = repository.update(
        const AppPreferences(
          theme: AppThemePreference.light,
          reduceMotion: true,
        ),
      );
      await settle();
      expect(writes, 1);
      firstWrite.complete();
      await Future.wait([dark, light]);
      expect(jsonDecode(storage.stored!)['theme'], 'light');
      expect(jsonDecode(storage.stored!)['reduceMotion'], isTrue);
    },
  );
  test(
    'write failure keeps in-memory choice and a later write can recover',
    () async {
      var fail = true;
      final storage = FakePreferences()
        ..onWrite = (_) async {
          if (fail) throw StateError('synthetic storage failure');
        };
      final repository = PreferencesRepository(storage);
      addTearDown(repository.dispose);
      await repository.update(
        const AppPreferences(theme: AppThemePreference.dark),
      );
      expect(repository.value.theme, AppThemePreference.dark);
      expect(repository.error, contains('kaydedilemedi'));
      fail = false;
      await repository.update(repository.value.copyWith(reduceMotion: true));
      expect(repository.error, isNull);
      expect(jsonDecode(storage.stored!)['reduceMotion'], isTrue);
    },
  );
  test('corrupt or oversized preferences cannot break startup', () async {
    for (final raw in ['{bad', 'x' * 2049, '[]']) {
      final repository = PreferencesRepository(FakePreferences()..stored = raw);
      await repository.initialize();
      expect(repository.value.theme, AppThemePreference.system);
      expect(repository.error, isNotNull);
      repository.dispose();
    }
  });
}
