import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../models/media_device.dart';

/// Resolve auto each time rather than pinning the first device for the session.
class SystemDeviceResolver {
  const SystemDeviceResolver();
  static const _channel = MethodChannel('berilyon/window');

  Future<MediaDeviceInfo?> resolve(
    MediaDeviceKind kind,
    List<MediaDeviceInfo> devices,
  ) async {
    final candidates = devices.where((d) => d.kind == kind).toList();
    if (candidates.isEmpty) return null;
    if (!kIsWeb &&
        defaultTargetPlatform == TargetPlatform.windows &&
        kind != MediaDeviceKind.camera) {
      final ids = await _channel.invokeMapMethod<String, String>(
        'getDefaultAudioDevices',
      );
      final id = ids?[kind.name];
      // Windows endpoint identifiers are case-insensitive, while WebRTC may
      // enumerate them with a different case from IMMDevice::GetId.
      final system = candidates
          .where((d) => d.id.toLowerCase() == id?.toLowerCase())
          .firstOrNull;
      // A missing endpoint must not silently select a different physical device.
      if (system == null) {
        throw StateError('System default audio device unavailable');
      }
      return system;
    }
    return candidates.where((d) => d.id == 'default').firstOrNull ??
        candidates.first;
  }
}
