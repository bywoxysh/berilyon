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
          final exact = candidates
              .where((d) => d.id.toLowerCase() == idLower)
              .firstOrNull;
          if (exact != null) return exact;
          final matches = candidates
              .where(
                (d) =>
                    d.id.isNotEmpty &&
                    (d.id.toLowerCase().contains(idLower) ||
                        idLower.contains(d.id.toLowerCase())),
              )
              .toList();
          // A short/empty/ambiguous device ID must never pick the wrong mic.
          if (matches.length == 1) return matches.single;
          return candidates.where((d) => d.id == 'default').firstOrNull;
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
