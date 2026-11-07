import 'package:flutter/foundation.dart';
import 'package:livekit_client/livekit_client.dart';

import '../../models/media_device.dart';
import 'devices_service.dart';
import 'system_device_resolver.dart';
import 'noise/microphone_control.dart';

class LiveKitDevicesService implements DevicesService {
  Room? _room;
  final _selected = <MediaDeviceKind, MediaDeviceInfo>{};
  final _defaults = const SystemDeviceResolver();
  final _errors = <MediaDeviceKind, String>{};
  String? get error => _errors.isEmpty ? null : _errors.values.join(' ');

  @override
  bool supportsSelection(MediaDeviceKind kind) {
    final desktop =
        !kIsWeb &&
        {
          TargetPlatform.windows,
          TargetPlatform.linux,
          TargetPlatform.macOS,
        }.contains(defaultTargetPlatform);
    return switch (kind) {
      MediaDeviceKind.microphone => kIsWeb || desktop,
      MediaDeviceKind.speaker => desktop,
      MediaDeviceKind.camera => true,
    };
  }

  @override
  Future<List<MediaDeviceInfo>> enumerate() async {
    final devices = await Hardware.instance.enumerateDevices();
    final found = devices.where((d) => d.deviceId.isNotEmpty).expand((d) {
      final kind = switch (d.kind) {
        'audioinput' => MediaDeviceKind.microphone,
        'audiooutput' => MediaDeviceKind.speaker,
        'videoinput' => MediaDeviceKind.camera,
        _ => null,
      };
      return kind == null
          ? <MediaDeviceInfo>[]
          : [MediaDeviceInfo(d.deviceId, d.label, kind)];
    }).toList();
    _selected.removeWhere(
      (kind, device) => !found.any((d) => d.kind == kind && d.id == device.id),
    );
    return found;
  }

  @override
  Future<void> requestMicrophonePermission() async {
    // Request access without publishing audio; always release the temporary track.
    final track = await LocalAudioTrack.create();
    try {
      await track.stop();
    } finally {
      await track.dispose();
    }
  }

  @override
  Future<void> select(MediaDeviceInfo device) async {
    if (!supportsSelection(device.kind)) {
      throw UnsupportedError('Device selection is controlled by the platform.');
    }
    final room = _room;
    final automatic = device.id == MediaDeviceInfo.automaticId;
    if (room != null) {
      final target = automatic
          ? await _defaults.resolve(device.kind, await enumerate())
          : device;
      if (target != null && identical(_room, room)) await _apply(room, target);
    }
    if (automatic) {
      _selected.remove(device.kind);
    } else {
      _selected[device.kind] = device;
    }
  }

  Future<Set<MediaDeviceKind>> attach(Room room) async {
    _room = room;
    final ready = <MediaDeviceKind>{};
    List<MediaDeviceInfo> found;
    try {
      found = await enumerate();
    } catch (_) {
      if (!identical(_room, room)) return ready;
      _errors[MediaDeviceKind.microphone] =
          'Aygıt listesi alınamadı. Bağlantını ve aygıt izinlerini kontrol et.';
      return ready;
    }
    for (final kind in MediaDeviceKind.values) {
      if (!identical(_room, room)) return ready;
      if (!supportsSelection(kind)) {
        ready.add(kind); // The platform manages routing on these targets.
        continue;
      }
      try {
        final device = _selected[kind] ?? await _defaults.resolve(kind, found);
        if (!identical(_room, room)) return ready;
        if (device == null) {
          if (kind != MediaDeviceKind.camera) {
            throw StateError('No audio device');
          }
          _errors.remove(kind);
          continue;
        }
        await _apply(room, device);
        ready.add(kind);
      } catch (_) {
        if (!identical(_room, room)) return ready;
        final name = switch (kind) {
          MediaDeviceKind.microphone => 'Mikrofon',
          MediaDeviceKind.speaker => 'Hoparlör',
          MediaDeviceKind.camera => 'Kamera',
        };
        _errors[kind] =
            '$name seçilemedi. Ses ve kamera ayarlarından aygıtı kontrol et.';
      }
    }
    return ready;
  }

  void detach(Room room) {
    if (identical(_room, room)) {
      _room = null;
      _errors.clear();
    }
  }

  Future<void> _apply(Room room, MediaDeviceInfo device) async {
    final sdkDevice = MediaDevice(
      device.id,
      device.label,
      switch (device.kind) {
        MediaDeviceKind.microphone => 'audioinput',
        MediaDeviceKind.speaker => 'audiooutput',
        MediaDeviceKind.camera => 'videoinput',
      },
      null,
    );
    switch (device.kind) {
      case MediaDeviceKind.microphone:
        await serializeMicrophoneUpdate(room, () async {
          final participant = room.localParticipant;
          final filtered =
              room.roomOptions.defaultAudioCaptureOptions.processor != null;
          final wasEnabled = participant?.isMicrophoneEnabled() ?? false;
          if (filtered && participant != null && wasEnabled) {
            await setFilteredMicrophoneEnabled(participant, false);
          }
          await room.setAudioInputDevice(sdkDevice);
          if (filtered && participant != null && wasEnabled) {
            await setFilteredMicrophoneEnabled(participant, true);
          }
        });
      case MediaDeviceKind.speaker:
        await room.setAudioOutputDevice(sdkDevice);
      case MediaDeviceKind.camera:
        await room.setVideoInputDevice(sdkDevice);
    }
    if (identical(_room, room)) _errors.remove(device.kind);
  }
}
