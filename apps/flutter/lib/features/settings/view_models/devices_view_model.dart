import 'package:flutter/foundation.dart';

import '../../../data/models/media_device.dart';
import '../../../data/repositories/devices_repository.dart';

class DevicesViewModel extends ChangeNotifier {
  DevicesViewModel(this._repository) {
    _repository.addListener(notifyListeners);
  }
  final DevicesRepository _repository;
  bool get busy => _repository.busy;
  String? get error => _repository.error;
  List<MediaDeviceInfo> devices(MediaDeviceKind kind) =>
      _repository.devices.where((d) => d.kind == kind).toList();
  String? selected(MediaDeviceKind kind) => _repository.selected(kind);
  bool supportsSelection(MediaDeviceKind kind) =>
      _repository.supportsSelection(kind);
  Future<void> refresh() => _repository.refresh();
  Future<void> requestPermission() =>
      _repository.refresh(requestPermission: true);
  Future<void> select(MediaDeviceKind kind, String id) =>
      _repository.select(kind, id);
  @override
  void dispose() {
    _repository.removeListener(notifyListeners);
    super.dispose();
  }
}
