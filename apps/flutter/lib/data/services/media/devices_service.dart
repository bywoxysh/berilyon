import '../../models/media_device.dart';

abstract class DevicesService {
  bool supportsSelection(MediaDeviceKind kind);
  Future<List<MediaDeviceInfo>> enumerate();
  Future<void> requestMicrophonePermission();
  Future<void> select(MediaDeviceInfo device);
}
