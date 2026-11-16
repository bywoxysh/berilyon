import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:berilyon_flutter/data/models/app_preferences.dart';
import 'package:berilyon_flutter/data/repositories/preferences_repository.dart';
import 'package:berilyon_flutter/data/services/preferences_service.dart';
import 'support/fake_preferences.dart';
import 'package:berilyon_flutter/features/settings/view_models/preferences_view_model.dart';
import 'package:berilyon_flutter/data/services/media/livekit_media_service.dart';
import 'package:berilyon_flutter/data/services/media/noise/voice_filter.dart';

import 'support/fakes.dart';

void main() {
  test('audio choices survive restart and appearance changes', () async {
    final storage = FakePreferences();
    final repository = PreferencesRepository(storage);
    final model = PreferencesViewModel(repository);
    addTearDown(repository.dispose);
    addTearDown(model.dispose);
    await repository.update(
      const AppPreferences(
        noiseSuppression: false,
        strongNoiseSuppression: true,
        echoCancellation: false,
        autoGainControl: true,
      ),
    );
    await model.reset();
    expect(repository.value.noiseSuppression, isFalse);
    expect(repository.value.strongNoiseSuppression, isTrue);
    expect(repository.value.echoCancellation, isFalse);
    expect(repository.value.autoGainControl, isTrue);
    final exported = jsonDecode(model.exportTheme()) as Map<String, dynamic>;
    expect(
      (exported['preferences'] as Map).containsKey('strongNoiseSuppression'),
      isFalse,
    );
    expect(
      (exported['preferences'] as Map).containsKey('echoCancellation'),
      isFalse,
    );
    expect(
      (exported['preferences'] as Map).containsKey('autoGainControl'),
      isFalse,
    );
    expect(await model.importTheme(model.exportTheme()), isTrue);
    final reopened = PreferencesRepository(storage);
    addTearDown(reopened.dispose);
    await reopened.initialize();
    expect(reopened.value.noiseSuppression, isFalse);
    expect(reopened.value.strongNoiseSuppression, isTrue);
    expect(reopened.value.clearColors().strongNoiseSuppression, isTrue);
    expect(reopened.value.echoCancellation, isFalse);
    expect(reopened.value.clearColors().echoCancellation, isFalse);
    expect(reopened.value.autoGainControl, isTrue);
    expect(reopened.value.clearColors().autoGainControl, isTrue);
  });

  test('legacy preferences use stable gain with noise and echo processing', () {
    final migrated = AppPreferences.fromJson({'version': 1});
    expect(migrated.strongNoiseSuppression, isFalse);
    expect(
      AppPreferences.fromJson({
        'version': 1,
        'strongNoiseSuppression': 'true',
      }).strongNoiseSuppression,
      isFalse,
    );
    final options = LiveKitMediaService.captureOptions(migrated);
    expect(options.autoGainControl, isFalse);
    expect(options.noiseSuppression, !supportsNeuralVoiceFilter);
    expect(options.highPassFilter, !supportsNeuralVoiceFilter);
    expect(options.echoCancellation, isTrue);
    final disabled = LiveKitMediaService.captureOptions(
      migrated.copyWith(noiseSuppression: false, autoGainControl: true),
    );
    expect(disabled.noiseSuppression, isFalse);
    expect(disabled.typingNoiseDetection, isFalse);
    expect(disabled.autoGainControl, isTrue);
    expect(disabled.echoCancellation, isTrue);
  });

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
