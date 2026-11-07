import 'package:shared_preferences/shared_preferences.dart';

abstract class PreferencesService {
  Future<String?> read();
  Future<void> write(String value);
}

/// Device appearance preferences only. Session credentials use the secure store.
class LocalPreferencesService implements PreferencesService {
  LocalPreferencesService(String origin)
    : _key = 'qubecord.ui.v1.${Uri.encodeComponent(origin)}';
  LocalPreferencesService.media() : _key = 'qubecord.media.v1';
  final String _key;
  // Resolve the platform adapter inside repository error handling, so an
  // unavailable preference backend cannot prevent the login screen from opening.
  SharedPreferencesAsync get _preferences => SharedPreferencesAsync();
  @override
  Future<String?> read() => _preferences.getString(_key);
  @override
  Future<void> write(String value) => _preferences.setString(_key, value);
}
