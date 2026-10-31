import 'package:flutter/foundation.dart';
import 'package:livekit_client/livekit_client.dart';

import '../../models/media_device.dart';
import 'devices_service.dart';
import 'noise/microphone_control.dart';

class LiveKitDevicesService implements DevicesService {
  Room? _room;
  final _selected = <MediaDeviceKind, MediaDeviceInfo>{};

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
    if (room != null) await _apply(room, device);
    _selected[device.kind] = device;
  }

  Future<void> attach(Room room) async {
    _room = room;
    for (final device in _selected.values.toList()) {
      if (!identical(_room, room)) return;
      await _apply(room, device);
    }
  }

  void detach(Room room) {
    if (identical(_room, room)) _room = null;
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
  }
}
