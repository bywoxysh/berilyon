import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:berilyon_flutter/data/models/media_device.dart';
import 'package:berilyon_flutter/data/repositories/devices_repository.dart';
import 'package:berilyon_flutter/data/services/media/devices_service.dart';
import 'package:berilyon_flutter/data/services/media/microphone_test.dart';
import 'package:berilyon_flutter/features/settings/view_models/devices_view_model.dart';

class _Devices implements DevicesService {
  @override
  bool supportsSelection(MediaDeviceKind kind) => true;
  @override
  Future<void> requestMicrophonePermission() async {}
  @override
  Future<List<MediaDeviceInfo>> enumerate() async => const [
    MediaDeviceInfo('mic-1', 'Mikrofon', MediaDeviceKind.microphone),
    MediaDeviceInfo('spk-1', 'Kulaklık', MediaDeviceKind.speaker),
  ];
  @override
  Future<void> select(MediaDeviceInfo device) async {}
}

class _Test implements MicrophoneTest {
  Completer<void>? opening, closing;
  Completer<double?>? reading;
  bool fail = false, playback = true;
  int starts = 0, closes = 0;
  final profiles = <bool>[];
  int? appliedRevision;
  double? measured = 0.42;
  String? mic, speaker;
  bool? echo, noise, gain, strong;
  @override
  Future<void> start({
    String? microphoneId,
    String? speakerId,
    required bool echoCancellation,
    required bool noiseSuppression,
    bool strongNoiseSuppression = false,
    int revision = 0,
    required bool autoGainControl,
  }) async {
    starts++;
    profiles.add(strongNoiseSuppression);
    appliedRevision = revision;
    mic = microphoneId;
    speaker = speakerId;
    echo = echoCancellation;
    noise = noiseSuppression;
    strong = strongNoiseSuppression;
    gain = autoGainControl;
    if (opening != null) await opening!.future;
    if (fail) throw StateError('Permission denied');
  }

  @override
  Future<double?> level() async => reading != null ? reading!.future : measured;
  @override
  void setPlayback(bool enabled) {
    playback = enabled;
  }

  @override
  Future<void> close() async {
    closes++;
    if (closing != null) await closing!.future;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  DevicesViewModel model(_Test session) {
    final repo = DevicesRepository(_Devices());
    addTearDown(repo.dispose);
    final vm = DevicesViewModel(repo, microphoneTestFactory: () => session);
    addTearDown(vm.dispose);
    return vm;
  }

  testWidgets(
    'real meter and selected devices; no synthetic level without stats',
    (tester) async {
      final session = _Test(), vm = model(session);
      await vm.refresh();
      await vm.select(MediaDeviceKind.microphone, 'mic-1');
      await vm.select(MediaDeviceKind.speaker, 'spk-1');
      await vm.startMicTest(
        echoCancellation: false,
        noiseSuppression: true,
        strongNoiseSuppression: true,
        autoGainControl: false,
      );
      expect([session.mic, session.speaker], ['mic-1', 'spk-1']);
      expect([session.echo, session.noise, session.gain], [false, true, false]);
      expect(session.strong, isTrue);
      await tester.pump(const Duration(milliseconds: 100));
      expect(vm.micLevel, .42);
      vm.setPlaybackLoopback(false);
      expect(session.playback, isFalse);
      session.measured = null;
      await tester.pump(const Duration(milliseconds: 100));
      expect(vm.micLevel, 0);
      await vm.stopMicTest();
      expect(vm.isTestingMic, isFalse);
      expect(session.closes, 1);
    },
  );
  testWidgets('strength changes restart the same local test session', (
    tester,
  ) async {
    final session = _Test(), vm = model(session);
    await vm.startMicTest(strongNoiseSuppression: false);
    expect(session.strong, isFalse);
    await vm.restartMicTest(strongNoiseSuppression: true);
    expect(session.strong, isTrue);
    expect(session.starts, 2);
    expect(session.closes, 1);
    await vm.stopMicTest();
  });
  testWidgets(
    'balanced strong balanced while close pending keeps last selection',
    (tester) async {
      final session = _Test(), vm = model(session);
      await vm.startMicTest(strongNoiseSuppression: false);
      session.closing = Completer<void>();
      final strong = vm.restartMicTest(strongNoiseSuppression: true);
      expect(vm.isTestingMic, isTrue);
      final balanced = vm.restartMicTest(strongNoiseSuppression: false);
      session.closing!.complete();
      await Future.wait([strong, balanced]);
      expect(session.profiles, [false, false]);
      expect(session.strong, isFalse);
      expect(vm.appliedMicRevision, session.appliedRevision);
      await vm.stopMicTest();
    },
  );
  testWidgets('failed microphone capture can retry same strong profile', (
    tester,
  ) async {
    final session = _Test()..fail = true;
    final vm = model(session);
    await vm.startMicTest(strongNoiseSuppression: true);
    expect(vm.appliedMicRevision, isNull);
    session.fail = false;
    await vm.startMicTest(strongNoiseSuppression: true);
    expect(session.profiles, [true, true]);
    expect(vm.micTestError, isNull);
    expect(vm.appliedMicRevision, session.appliedRevision);
    await vm.stopMicTest();
  });
  testWidgets('active call prevents opening a competing microphone capture', (
    tester,
  ) async {
    final repo = DevicesRepository(_Devices());
    final session = _Test();
    final vm = DevicesViewModel(
      repo,
      microphoneTestFactory: () => session,
      canStartMicTest: () => false,
    );
    await vm.startMicTest();
    expect(session.starts, 0);
    expect(vm.isTestingMic, isFalse);
    expect(vm.micTestError, contains('görüşmeyi sonlandır'));
    vm.dispose();
    repo.dispose();
  });
  testWidgets('capture failure is reported and never looks like success', (
    tester,
  ) async {
    final session = _Test()..fail = true;
    final vm = model(session);
    await vm.startMicTest();
    await tester.pump(const Duration(milliseconds: 400));
    expect(vm.isTestingMic, isFalse);
    expect(vm.micTestError, contains('başlatılamadı'));
    expect(vm.micLevel, 0);
    expect(session.closes, 1);
  });
  testWidgets('stop while permission is pending closes late capture', (
    tester,
  ) async {
    final session = _Test()..opening = Completer<void>();
    final vm = model(session);
    final start = vm.startMicTest();
    await vm.stopMicTest();
    session.opening!.complete();
    await start;
    await tester.pump(const Duration(milliseconds: 300));
    expect(vm.isTestingMic, isFalse);
    expect(vm.micLevel, 0);
    expect(session.closes, 2);
  });
  testWidgets('stop cancels a queued settings restart', (tester) async {
    final session = _Test(), vm = model(session);
    await vm.startMicTest();
    session.closing = Completer<void>();
    final restart = vm.restartMicTest(noiseSuppression: false);
    await vm.stopMicTest();
    session.closing!.complete();
    await restart;
    expect(session.starts, 1);
    expect(vm.isTestingMic, isFalse);
  });
  testWidgets(
    'dispose during permission request never notifies a disposed model',
    (tester) async {
      final repo = DevicesRepository(_Devices());
      final session = _Test()..opening = Completer<void>();
      final vm = DevicesViewModel(repo, microphoneTestFactory: () => session);
      final start = vm.startMicTest();
      vm.dispose();
      session.opening!.complete();
      await start;
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
      expect(session.closes, greaterThanOrEqualTo(1));
      repo.dispose();
    },
  );
  testWidgets('late stats cannot repaint a stopped test', (tester) async {
    final session = _Test()..reading = Completer<double?>();
    final vm = model(session);
    await vm.startMicTest();
    await tester.pump(const Duration(milliseconds: 100));
    await vm.stopMicTest();
    session.reading!.complete(.9);
    await tester.pump();
    expect(vm.micLevel, 0);
    expect(vm.isTestingMic, isFalse);
  });
}
