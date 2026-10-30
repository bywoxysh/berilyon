import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../models/app_preferences.dart';
import '../services/preferences_service.dart';

class PreferencesRepository extends ChangeNotifier {
  PreferencesRepository(this._service);
  final PreferencesService _service;
  AppPreferences _value = const AppPreferences();
  Future<void> _writes = Future.value();
  int _revision = 0;
  bool _alive = true;
  String? _error;
  AppPreferences get value => _value;
  String? get error => _error;

  Future<void> initialize() async {
    final revision = _revision;
    try {
      final raw = await _service.read();
      if (!_alive || revision != _revision || raw == null) return;
      if (raw.length > 16384) throw const FormatException();
      _value = AppPreferences.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      if (!_alive || revision != _revision) return;
      _error = 'Görünüm tercihleri okunamadı. Varsayılan görünüm kullanılıyor.';
    }
    if (_alive && revision == _revision) notifyListeners();
  }

  Future<void> update(AppPreferences value) {
    if (!_alive) return Future.value();
    final revision = ++_revision;
    _value = value;
    _error = null;
    notifyListeners();
    // Keep the final user selection when rapid changes race a slow platform write.
    final encoded = jsonEncode(value.toJson());
    _writes = _writes.then((_) async {
      try {
        await _service.write(encoded);
      } catch (_) {
        if (_alive && revision == _revision) {
          _error =
              'Tercih cihazına kaydedilemedi. Bu oturumda uygulanmaya devam eder.';
          notifyListeners();
        }
      }
    });
    return _writes;
  }

  @override
  void dispose() {
    _alive = false;
    super.dispose();
  }
}
