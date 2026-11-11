import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:livekit_client/livekit_client.dart';
import 'package:berilyon_flutter/data/models/media_device.dart';
import 'package:berilyon_flutter/data/services/media/livekit_devices_service.dart';

class _Devices extends LiveKitDevicesService {
  @override
  Future<List<MediaDeviceInfo>> enumerate() async => const [
    MediaDeviceInfo('other-mic', 'Other mic', MediaDeviceKind.microphone),
    MediaDeviceInfo('system-mic', 'System mic', MediaDeviceKind.microphone),
    MediaDeviceInfo('speaker', 'Speaker', MediaDeviceKind.speaker),
    MediaDeviceInfo('camera', 'Camera', MediaDeviceKind.camera),
  ];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('berilyon/window');
  const webrtc = MethodChannel('FlutterWebRTC.Method');
  var microphone = 'system-mic';
  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    microphone = 'system-mic';
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          webrtc,
          (call) async =>
              call.method == 'getSources' ? {'sources': <Object>[]} : null,
        );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          channel,
          (_) async => {'microphone': microphone, 'speaker': 'speaker'},
        );
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(webrtc, null);
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });
  test(
    'a call applies system defaults without opening device settings',
    () async {
      final service = _Devices();
      final room = Room();
      addTearDown(room.dispose);
      await service.attach(room);
      expect(
        room.roomOptions.defaultAudioCaptureOptions.deviceId,
        'system-mic',
      );
      expect(room.roomOptions.defaultAudioOutputOptions.deviceId, 'speaker');
      expect(room.roomOptions.defaultCameraCaptureOptions.deviceId, 'camera');
      service.detach(room);
      microphone = 'other-mic';
      final next = Room();
      addTearDown(next.dispose);
      await service.attach(next);
      expect(next.roomOptions.defaultAudioCaptureOptions.deviceId, 'other-mic');
    },
  );
  test(
    'manual choice works and auto restores the current OS default',
    () async {
      final service = _Devices();
      await service.select(
        const MediaDeviceInfo(
          'other-mic',
          'Other mic',
          MediaDeviceKind.microphone,
        ),
      );
      final room = Room();
      addTearDown(room.dispose);
      await service.attach(room);
      expect(room.roomOptions.defaultAudioCaptureOptions.deviceId, 'other-mic');
      await service.select(
        MediaDeviceInfo.automatic(MediaDeviceKind.microphone),
      );
      expect(
        room.roomOptions.defaultAudioCaptureOptions.deviceId,
        'system-mic',
      );
    },
  );
  test(
    'a broken default microphone does not prevent output or camera setup',
    () async {
      final service = _Devices();
      final room = Room();
      addTearDown(room.dispose);
      microphone = 'not-enumerated';
      final ready = await service.attach(room);
      expect(ready.contains(MediaDeviceKind.microphone), isFalse);
      expect(ready.contains(MediaDeviceKind.speaker), isTrue);
      expect(ready.contains(MediaDeviceKind.camera), isTrue);
      expect(room.roomOptions.defaultAudioOutputOptions.deviceId, 'speaker');
      expect(room.roomOptions.defaultCameraCaptureOptions.deviceId, 'camera');
      expect(service.error, contains('Mikrofon'));
      await service.select(
        const MediaDeviceInfo(
          'other-mic',
          'Other mic',
          MediaDeviceKind.microphone,
        ),
      );
      expect(room.roomOptions.defaultAudioCaptureOptions.deviceId, 'other-mic');
      expect(service.error, isNull);
      service.detach(room);
    },
  );
}
