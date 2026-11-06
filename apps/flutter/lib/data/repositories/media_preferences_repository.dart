import 'dart:convert';

import '../models/media_device.dart';
import '../services/preferences_service.dart';

/// Device routing belongs to this installation; playback levels belong to the
/// listening account and remote person, independently of calls or preview URLs.
class MediaPreferencesRepository {
  MediaPreferencesRepository(this._storage);
  final PreferencesService _storage;
  final _devices = <MediaDeviceKind, MediaDeviceInfo>{};
  final _volumes = <String, Map<String, double>>{};
  Future<void>? _initializing;
  Future<void> _writes = Future.value();
  String? error;

  Future<void> initialize() => _initializing ??= _load();

  Future<void> _load() async {
    try {
      final raw = await _storage.read();
      if (raw == null) return;
      if (raw.length > 1048576) throw const FormatException();
      final data = jsonDecode(raw) as Map<String, dynamic>;
      if (data['version'] != 1) throw const FormatException();
      final devices = data['devices'] as Map<String, dynamic>? ?? {};
      for (final kind in MediaDeviceKind.values) {
        final value = devices[kind.name];
        if (value is Map && value['id'] is String && value['label'] is String) {
          _devices[kind] = MediaDeviceInfo(value['id'], value['label'], kind);
        }
      }
      final accounts = data['volumes'] as Map<String, dynamic>? ?? {};
      for (final entry in accounts.entries) {
        if (entry.value is! Map) continue;
        final levels = <String, double>{};
        for (final level in (entry.value as Map).entries) {
          final value = level.value;
          if (level.key is String &&
              value is num &&
              value.isFinite &&
              value >= 0 &&
              value <= 2) {
            levels[level.key] = value.toDouble();
          }
        }
        _volumes[entry.key] = levels;
      }
    } catch (_) {
      _devices.clear();
      _volumes.clear();
      error =
          'Ses ve aygıt tercihleri okunamadı. Varsayılan ayarlar kullanılıyor.';
    }
  }

  MediaDeviceInfo? device(MediaDeviceKind kind) => _devices[kind];
  Map<String, double> volumes(String account) =>
      Map.unmodifiable(_volumes[account] ?? {});

  Future<void> saveDevice(MediaDeviceInfo device) async {
    await initialize();
    if (device.id == MediaDeviceInfo.automaticId) {
      _devices.remove(device.kind);
    } else {
      _devices[device.kind] = device;
    }
    await _save();
  }

  Future<void> saveVolume(String account, String person, double value) async {
    if (!value.isFinite || value < 0 || value > 2) {
      throw ArgumentError.value(value);
    }
    await initialize();
    final levels = _volumes.putIfAbsent(account, () => {});
    if (value == 1) {
      levels.remove(person);
    } else {
      levels[person] = value;
    }
    await _save();
  }

  Future<void> _save() {
    final encoded = jsonEncode({
      'version': 1,
      'devices': {
        for (final entry in _devices.entries)
          entry.key.name: {'id': entry.value.id, 'label': entry.value.label},
      },
      'volumes': _volumes,
    });
    final operation = _writes.then((_) => _storage.write(encoded));
    _writes = operation.catchError((Object _) {});
    return operation.then<void>(
      (_) {
        error = null;
      },
      onError: (Object e, StackTrace s) {
        error = 'Ses veya aygıt tercihi cihazına kaydedilemedi. Yeniden dene.';
        Error.throwWithStackTrace(e, s);
      },
    );
  }
}
