import 'package:flutter/foundation.dart';
import 'dart:convert';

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
  Future<void> setPalette(AppPalette palette) => _repository.update(
    value.copyWith(
      palette: palette,
      theme: palette == AppPalette.light
          ? AppThemePreference.light
          : AppThemePreference.dark,
      clearColors: true,
    ),
  );
  Future<void> setScale(double scale) =>
      _repository.update(value.copyWith(textScale: scale.clamp(0.8, 1.25)));
  Future<void> setCompact(bool compact) =>
      _repository.update(value.copyWith(compact: compact));
  Future<void> setMembers(bool show) =>
      _repository.update(value.copyWith(showMembers: show));
  Future<void> setColor(int color, {bool background = false}) =>
      _repository.update(
        background
            ? value.copyWith(background: color)
            : value.copyWith(accent: color),
      );
  Future<void> resetAppearance() => _repository.update(const AppPreferences());
  String exportAppearance() =>
      const JsonEncoder.withIndent('  ').convert(value.toJson());
  Future<void> importAppearance(String raw) async {
    if (raw.length > 2048) {
      throw const FormatException('Görünüm dosyası çok büyük.');
    }
    final parsed = jsonDecode(raw);
    if (parsed is! Map<String, dynamic> || parsed['version'] != 1) {
      throw const FormatException(
        'Geçerli bir QubeCord görünüm JSON’u gerekiyor.',
      );
    }
    await _repository.update(AppPreferences.fromJson(parsed));
  }

  @override
  void dispose() {
    _repository.removeListener(notifyListeners);
    super.dispose();
  }
}
