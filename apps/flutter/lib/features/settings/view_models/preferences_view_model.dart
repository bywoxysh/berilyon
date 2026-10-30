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
  @override
  void dispose() {
    _repository.removeListener(notifyListeners);
    super.dispose();
  }
}
