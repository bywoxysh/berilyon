import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:berilyon_flutter/data/models/media_device.dart';
import 'package:berilyon_flutter/data/services/media/system_device_resolver.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const resolver = SystemDeviceResolver();
  const channel = MethodChannel('berilyon/window');
  const devices = [
    MediaDeviceInfo(
      'first-mic',
      'First microphone',
      MediaDeviceKind.microphone,
    ),
    MediaDeviceInfo(
      'system-mic',
      'System microphone',
      MediaDeviceKind.microphone,
    ),
    MediaDeviceInfo('first-speaker', 'First speaker', MediaDeviceKind.speaker),
    MediaDeviceInfo(
      'system-speaker',
      'System speaker',
      MediaDeviceKind.speaker,
    ),
    MediaDeviceInfo('camera', 'Camera', MediaDeviceKind.camera),
  ];
  var microphone = 'system-mic';
  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    microphone = 'system-mic';
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          expect(call.method, 'getDefaultAudioDevices');
          return {'microphone': microphone, 'speaker': 'system-speaker'};
        });
  });
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });
  test(
    'Windows uses OS defaults rather than first enumerated devices',
    () async {
      expect(
        (await resolver.resolve(MediaDeviceKind.microphone, devices))?.id,
        'system-mic',
      );
      expect(
        (await resolver.resolve(MediaDeviceKind.speaker, devices))?.id,
        'system-speaker',
      );
    },
  );
  test('resolves defaults again after the system selection changes', () async {
    await resolver.resolve(MediaDeviceKind.microphone, devices);
    microphone = 'first-mic';
    expect(
      (await resolver.resolve(MediaDeviceKind.microphone, devices))?.id,
      'first-mic',
    );
  });
  test(
    'Windows endpoint matching tolerates device ID case differences',
    () async {
      microphone = 'SYSTEM-MIC';
      expect(
        (await resolver.resolve(MediaDeviceKind.microphone, devices))?.id,
        'system-mic',
      );
    },
  );
  test('missing OS endpoint does not select an unrelated microphone', () async {
    microphone = 'unplugged';
    final resolved = await resolver.resolve(
      MediaDeviceKind.microphone,
      devices,
    );
    expect(resolved, isNull);
    expect(await resolver.resolve(MediaDeviceKind.microphone, []), isNull);
  });
  test(
    'ambiguous or empty endpoint IDs never select the wrong microphone',
    () async {
      microphone = 'system';
      const ambiguous = [
        MediaDeviceInfo('system-a', 'A', MediaDeviceKind.microphone),
        MediaDeviceInfo('system-b', 'B', MediaDeviceKind.microphone),
        MediaDeviceInfo('', 'Unknown', MediaDeviceKind.microphone),
      ];
      expect(
        await resolver.resolve(MediaDeviceKind.microphone, ambiguous),
        isNull,
      );
      microphone = 'not-enumerated';
      expect(
        (await resolver.resolve(MediaDeviceKind.microphone, [
          ...ambiguous,
          const MediaDeviceInfo(
            'default',
            'System',
            MediaDeviceKind.microphone,
          ),
        ]))?.id,
        'default',
      );
    },
  );
  test(
    'camera uses the first available camera without requiring audio devices',
    () async {
      expect(
        (await resolver.resolve(MediaDeviceKind.camera, devices))?.id,
        'camera',
      );
    },
  );
  test('browser style default alias is preferred on other platforms', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    expect(
      (await resolver.resolve(MediaDeviceKind.microphone, [
        ...devices,
        const MediaDeviceInfo(
          'default',
          'Default microphone',
          MediaDeviceKind.microphone,
        ),
      ]))?.id,
      'default',
    );
  });
}
