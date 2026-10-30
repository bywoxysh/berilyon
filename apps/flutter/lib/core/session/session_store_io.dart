import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'session_store.dart';

class SecureSessionStore implements SessionStore {
  SecureSessionStore(this.origin);
  final String origin;
  final _storage = FlutterSecureStorage(
    mOptions: MacOsOptions(usesDataProtectionKeychain: !Platform.isMacOS),
  );
  String get _key => 'qubecord.session.v1.${Uri.encodeComponent(origin)}';
  @override
  Future<String?> read() async {
    try {
      return await _storage.read(key: _key);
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
    } catch (_) {
      throw const SessionStoreFailure();
    }
  }
}

SessionStore createSessionStore(String origin) => SecureSessionStore(origin);
