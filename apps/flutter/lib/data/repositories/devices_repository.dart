import 'package:flutter/foundation.dart';

import '../models/media_device.dart';
import '../services/media/devices_service.dart';

class DevicesRepository extends ChangeNotifier {
  DevicesRepository(this._service);
  final DevicesService _service;
  List<MediaDeviceInfo> devices = const [];
  final _selected = <MediaDeviceKind, String>{};
  bool busy = false;
  bool _alive = true;
  String? error;
  bool supportsSelection(MediaDeviceKind kind) =>
      _service.supportsSelection(kind);
  String selected(MediaDeviceKind kind) =>
      _selected[kind] ?? MediaDeviceInfo.automaticId;

  Future<void> refresh({bool requestPermission = false}) => _run(() async {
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
    }
  });

  Future<void> _run(Future<void> Function() action) async {
    if (!_alive || busy) return;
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
