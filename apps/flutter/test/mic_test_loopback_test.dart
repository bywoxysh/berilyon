import 'package:flutter_test/flutter_test.dart';
import 'package:berilyon_flutter/data/models/media_device.dart';
import 'package:berilyon_flutter/data/repositories/devices_repository.dart';
import 'package:berilyon_flutter/data/services/media/devices_service.dart';
import 'package:berilyon_flutter/features/settings/view_models/devices_view_model.dart';

class _FakeDevicesService implements DevicesService {
  @override
  bool supportsSelection(MediaDeviceKind kind) => true;

  @override
  Future<void> requestMicrophonePermission() async {}

  @override
  Future<List<MediaDeviceInfo>> enumerate() async => const [
    MediaDeviceInfo('mic-1', 'Mikrofon 1', MediaDeviceKind.microphone),
    MediaDeviceInfo('spk-1', 'Kulaklık 1', MediaDeviceKind.speaker),
  ];

  @override
  Future<void> select(MediaDeviceInfo device) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('DevicesViewModel mic test loopback lifecycle and settings', () async {
    final service = _FakeDevicesService();
    final repo = DevicesRepository(service);
    final model = DevicesViewModel(repo);

    expect(model.isTestingMic, isFalse);
    expect(model.playbackLoopback, isTrue);
    expect(model.micLevel, 0.0);

    // Toggle loopback on/off
    model.setPlaybackLoopback(false);
    expect(model.playbackLoopback, isFalse);
    model.setPlaybackLoopback(true);
    expect(model.playbackLoopback, isTrue);

    // Start mic test with echo cancellation and noise suppression
    await model.startMicTest(
      echoCancellation: true,
      noiseSuppression: true,
      autoGainControl: true,
    );
    expect(model.isTestingMic, isTrue);

    // Restart with updated settings
    await model.restartMicTest(
      echoCancellation: false,
      noiseSuppression: false,
      autoGainControl: false,
    );
    expect(model.isTestingMic, isTrue);

    // Stop mic test
    await model.stopMicTest();
    expect(model.isTestingMic, isFalse);
    expect(model.micLevel, 0.0);

    model.dispose();
    repo.dispose();
  });
}
