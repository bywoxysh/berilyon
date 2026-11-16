import 'dart:convert';

import 'session_store.dart';

class SessionCookie {
  SessionCookie(this.origin, this.store);
  final Uri origin;
  final SessionStore store;
  String? _token;
  DateTime? _expires;
  int _revision = 0;
  Future<void> _persistence = Future.value();
  Future<T> _serialize<T>(Future<T> Function() operation) {
    final result = _persistence.then((_) => operation());
    _persistence = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  String? get header {
    if (_expires != null && !_expires!.isAfter(DateTime.now())) return null;
    return _token == null ? null : 'berilyon_session=$_token';
  }

  Future<void> restore() async {
    final revision = _revision;
    try {
      final raw = await _serialize(store.read);
      if (raw == null || revision != _revision) return;
      final value = jsonDecode(raw) as Map<String, dynamic>;
      if (value['origin'] != origin.origin || value['version'] != 1) {
        await clear();
        return;
      }
      final token = value['token'] as String;
      final expires = DateTime.parse(value['expiresAt'] as String);
      if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(token) ||
          !expires.isAfter(DateTime.now())) {
        await clear();
        return;
      }
      _token = token;
      _expires = expires;
    } on FormatException {
      await clear();
    } on TypeError {
      await clear();
    }
  }

  Future<void> capture(String? raw) async {
    if (raw == null) return;
    final parts = raw.split(';').map((v) => v.trim()).toList();
    if (!parts.first.startsWith('berilyon_session=')) return;
    final token = parts.first.substring('berilyon_session='.length);
    final attrs = <String, String>{};
    for (final p in parts.skip(1)) {
      final index = p.indexOf('=');
      attrs[(index < 0 ? p : p.substring(0, index)).toLowerCase()] = index < 0
          ? ''
          : p.substring(index + 1);
    }
    final domain = attrs['domain']
        ?.replaceFirst(RegExp(r'^\.'), '')
        .toLowerCase();
    if (domain != null && domain != origin.host.toLowerCase()) return;
    if (attrs.containsKey('secure') && origin.scheme != 'https') return;
    if ((attrs['path'] ?? '/') != '/') return;
    final age = int.tryParse(attrs['max-age'] ?? '');
    if (token.isEmpty || age != null && age <= 0) {
      await clear();
      return;
    }
    if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(token) || age == null) return;
    final expires = DateTime.now().toUtc().add(Duration(seconds: age));
    final revision = ++_revision;
    await _serialize(
      () => store.write(
        jsonEncode({
          'version': 1,
          'origin': origin.origin,
          'token': token,
          'expiresAt': expires.toIso8601String(),
        }),
      ),
    );
    if (revision != _revision) return;
    _token = token;
    _expires = expires;
  }

  Future<void> clear() async {
    _revision++;
    _token = null;
    _expires = null;
    await _serialize(store.clear);
  }
}
