import 'package:shared_preferences/shared_preferences.dart';

import '../../core/migration/legacy_brand.dart';

abstract class PreferencesService {
  Future<String?> read();
  Future<void> write(String value);
}

/// Device appearance preferences only. Session credentials use the secure store.
class LocalPreferencesService implements PreferencesService {
  LocalPreferencesService(String origin)
    : _key = 'berilyon.ui.v1.${Uri.encodeComponent(origin)}';
  LocalPreferencesService.media() : _key = 'berilyon.media.v1';
  final String _key;
  // Resolve the platform adapter inside repository error handling, so an
  // unavailable preference backend cannot prevent the login screen from opening.
  SharedPreferencesAsync get _preferences => SharedPreferencesAsync();
  @override
  Future<String?> read() async {
    final current = await _preferences.getString(_key);
    if (current != null) return current;
    final legacy = legacyStorageKey(_key);
    if (legacy == null) return null;
    final value = await _preferences.getString(legacy);
    if (value != null) {
      await _preferences.setString(_key, value);
      await _preferences.remove(legacy);
    }
    return value;
  }

  @override
  Future<void> write(String value) => _preferences.setString(_key, value);
}
