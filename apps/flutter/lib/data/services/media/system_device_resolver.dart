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
      try {
        final ids = await _channel.invokeMapMethod<String, String>(
          'getDefaultAudioDevices',
        );
        final id = ids?[kind.name];
        if (id != null && id.isNotEmpty) {
          final idLower = id.toLowerCase();
          final system = candidates
              .where((d) => d.id.toLowerCase() == idLower)
              .firstOrNull ??
              candidates
                  .where((d) =>
                      d.id.toLowerCase().contains(idLower) ||
                      idLower.contains(d.id.toLowerCase()))
                  .firstOrNull;
          return system;
        }
      } catch (_) {
        // Fallback to default candidate below.
      }
      return candidates.where((d) => d.id == 'default').firstOrNull ??
          candidates.firstOrNull;
    }
    return candidates.where((d) => d.id == 'default').firstOrNull ??
        candidates.firstOrNull;
  }
}
