import 'package:flutter/foundation.dart';

import '../models/media_device.dart';
import '../services/media/devices_service.dart';
import 'media_preferences_repository.dart';

class DevicesRepository extends ChangeNotifier {
  DevicesRepository(this._service, {this.preferences});
  final DevicesService _service;
  final MediaPreferencesRepository? preferences;
  Future<void>? _pending;
  List<MediaDeviceInfo> devices = const [];
  final _selected = <MediaDeviceKind, String>{};
  bool busy = false;
  bool _alive = true;
  String? error;
  bool supportsSelection(MediaDeviceKind kind) =>
      _service.supportsSelection(kind);
  String selected(MediaDeviceKind kind) =>
      _selected[kind] ?? MediaDeviceInfo.automaticId;

  Future<void> prepareForCall() async {
    // Wait for a settings operation already in flight before routing this call.
    await _pending;
    await refresh();
    if (error != null) throw StateError(error!);
  }

  Future<void> refresh({bool requestPermission = false}) => _run(() async {
    await preferences?.initialize();
    if (requestPermission) await _service.requestMicrophonePermission();
    final found = await _service.enumerate();
    if (!_alive) return;
    devices = List.unmodifiable(found);
    final disconnected = _selected.keys
        .where(
          (kind) =>
              !devices.any((d) => d.kind == kind && d.id == _selected[kind]),
        )
        .toList();
    for (final kind in disconnected) {
      await _service.select(MediaDeviceInfo.automatic(kind));
      if (_alive) _selected.remove(kind);
    }
    for (final kind in MediaDeviceKind.values) {
      if (!_alive || !supportsSelection(kind)) continue;
      final saved = preferences?.device(kind);
      if (saved == null) continue;
      final exact = devices
          .where((d) => d.kind == kind && d.id == saved.id)
          .firstOrNull;
      // Virtual mixer IDs can change after a driver update. A unique exact
      // label is a fallback; ambiguous names never select an arbitrary device.
      final named = devices
          .where((d) => d.kind == kind && d.label == saved.label)
          .toList();
      final device =
          exact ??
          (saved.label.isNotEmpty && named.length == 1 ? named.single : null);
      if (device != null && _selected[kind] != device.id) {
        await _service.select(device);
        if (_alive) _selected[kind] = device.id;
      }
    }
  });

  Future<void> select(MediaDeviceKind kind, String id) => _run(() async {
    final device = id == MediaDeviceInfo.automaticId
        ? MediaDeviceInfo.automatic(kind)
        : devices.where((d) => d.kind == kind && d.id == id).firstOrNull;
    if (device == null) throw StateError('Device was disconnected.');
    await _service.select(device);
    if (_alive) {
      if (id == MediaDeviceInfo.automaticId) {
        _selected.remove(kind);
      } else {
        _selected[kind] = id;
      }
      try {
        await preferences?.saveDevice(device);
      } catch (_) {
        error = 'Aygıt seçildi ancak cihazına kaydedilemedi. Yeniden dene.';
      }
    }
  });

  Future<void> _run(Future<void> Function() action) {
    if (!_alive || busy) return _pending ?? Future.value();
    return _pending = _execute(action);
  }

  Future<void> _execute(Future<void> Function() action) async {
    busy = true;
    error = null;
    notifyListeners();
    try {
      await action();
    } catch (_) {
      if (_alive) {
        error =
            'Aygıta erişilemedi. Mikrofon iznini, sistem gizlilik ayarlarını ve aygıt bağlantısını kontrol et.';
      }
    } finally {
      busy = false;
      if (_alive) notifyListeners();
    }
  }

  @override
  void dispose() {
    _alive = false;
    super.dispose();
  }
}
