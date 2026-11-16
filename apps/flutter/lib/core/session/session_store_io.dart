import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'session_store.dart';
import '../migration/legacy_brand.dart';

class SecureSessionStore implements SessionStore {
  SecureSessionStore(this.origin);
  final String origin;
  final _storage = FlutterSecureStorage(
    mOptions: MacOsOptions(usesDataProtectionKeychain: !Platform.isMacOS),
  );
  String get _key => 'berilyon.session.v1.${Uri.encodeComponent(origin)}';
  @override
  Future<String?> read() async {
    try {
      final current = await _storage.read(key: _key);
      if (current != null) return current;
      final legacy = legacyStorageKey(_key)!;
      final value = await _storage.read(key: legacy);
      if (value != null) {
        await _storage.write(key: _key, value: value);
        await _storage.delete(key: legacy);
      }
      return value;
    } catch (_) {
      throw const SessionStoreFailure();
    }
  }

  @override
  Future<void> write(String value) async {
    try {
      await _storage.write(key: _key, value: value);
    } catch (_) {
      throw const SessionStoreFailure();
    }
  }

  @override
  Future<void> clear() async {
    try {
      await _storage.delete(key: _key);
      await _storage.delete(key: legacyStorageKey(_key)!);
    } catch (_) {
      throw const SessionStoreFailure();
    }
  }
}

SessionStore createSessionStore(String origin) => SecureSessionStore(origin);
