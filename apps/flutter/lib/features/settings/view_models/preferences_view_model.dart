import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../../data/models/app_preferences.dart';
import '../../../data/repositories/preferences_repository.dart';

class PreferencesViewModel extends ChangeNotifier {
  PreferencesViewModel(this._repository) {
    _repository.addListener(notifyListeners);
  }
  final PreferencesRepository _repository;
  AppPreferences get value => _repository.value;
  String? get error => _repository.error;

  Future<void> setTheme(AppThemePreference theme) =>
      _repository.update(value.copyWith(theme: theme));

  Future<void> setReduceMotion(bool enabled) =>
      _repository.update(value.copyWith(reduceMotion: enabled));

  Future<void> setDeveloperMode(bool enabled) =>
      _repository.update(value.copyWith(developerMode: enabled));

  Future<void> update(AppPreferences Function(AppPreferences current) change) =>
      _repository.update(change(value));

  Future<void> reset() => _repository.update(
    const AppPreferences().copyWith(
      developerMode: value.developerMode,
      noiseSuppression: value.noiseSuppression,
      strongNoiseSuppression: value.strongNoiseSuppression,
      echoCancellation: value.echoCancellation,
      autoGainControl: value.autoGainControl,
      sounds: value.sounds,
    ),
  );

  String exportTheme() => const JsonEncoder.withIndent('  ').convert({
    'format': 'berilyon-theme',
    'version': 1,
    'preferences': value.toJson()
      ..remove('noiseSuppression')
      ..remove('strongNoiseSuppression')
      ..remove('echoCancellation')
      ..remove('autoGainControl')
      ..remove('developerMode')
      ..remove('sounds'),
  });

  /// Applies a theme file; returns false (and changes nothing) when the file
  /// is not a Berilyon theme.
  Future<bool> importTheme(String raw) async {
    try {
      if (raw.length > 256 * 1024) return false;
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic> ||
          decoded['format'] != 'berilyon-theme' ||
          decoded['version'] != 1 ||
          decoded['preferences'] is! Map<String, dynamic> ||
          (decoded['preferences'] as Map<String, dynamic>)['version'] != 1) {
        return false;
      }
      await _repository.update(
        AppPreferences.fromJson(
          decoded['preferences'] as Map<String, dynamic>,
        ).copyWith(
          developerMode: value.developerMode,
          noiseSuppression: value.noiseSuppression,
          strongNoiseSuppression: value.strongNoiseSuppression,
          echoCancellation: value.echoCancellation,
          autoGainControl: value.autoGainControl,
          sounds: value.sounds,
        ),
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  void dispose() {
    _repository.removeListener(notifyListeners);
    super.dispose();
  }
}
