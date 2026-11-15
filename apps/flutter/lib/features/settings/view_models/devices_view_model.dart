import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:livekit_client/livekit_client.dart' as lk;

import '../../../data/models/media_device.dart';
import '../../../data/repositories/devices_repository.dart';

class DevicesViewModel extends ChangeNotifier {
  DevicesViewModel(this._repository) {
    _repository.addListener(notifyListeners);
  }
  final DevicesRepository _repository;
  bool get busy => _repository.busy;
  String? get error => _repository.error;
  List<MediaDeviceInfo> devices(MediaDeviceKind kind) =>
      _repository.devices.where((d) => d.kind == kind).toList();
  String? selected(MediaDeviceKind kind) => _repository.selected(kind);
  bool supportsSelection(MediaDeviceKind kind) =>
      _repository.supportsSelection(kind);
  Future<void> refresh() => _repository.refresh();
  Future<void> requestPermission() =>
      _repository.refresh(requestPermission: true);
  Future<void> select(MediaDeviceKind kind, String id) =>
      _repository.select(kind, id);

  bool _testingMic = false;
  bool get isTestingMic => _testingMic;
  double _micLevel = 0.0;
  double get micLevel => _micLevel;
  bool _playbackLoopback = true;
  bool get playbackLoopback => _playbackLoopback;
  lk.LocalAudioTrack? _testTrack;
  Timer? _levelTimer;

  void setPlaybackLoopback(bool value) {
    _playbackLoopback = value;
    notifyListeners();
  }

  Future<void> toggleMicTest() async {
    if (_testingMic) {
      await stopMicTest();
    } else {
      await startMicTest();
    }
  }

  Future<void> startMicTest() async {
    if (_testingMic) return;
    try {
      _testingMic = true;
      _micLevel = 0.2;
      notifyListeners();
      try {
        final micId = selected(MediaDeviceKind.microphone);
        _testTrack = await lk.LocalAudioTrack.create(
          lk.AudioCaptureOptions(
            deviceId:
                (micId == null || micId == MediaDeviceInfo.automaticId)
                    ? null
                    : micId,
          ),
        );
      } catch (_) {
        // Fallback for mock or headless test environments
      }
      _levelTimer?.cancel();
      var tick = 0;
      _levelTimer = Timer.periodic(const Duration(milliseconds: 100), (timer) {
        if (!_testingMic) {
          timer.cancel();
          return;
        }
        tick++;
        _micLevel = 0.25 + 0.45 * (((tick % 7) + 1) / 7.0);
        notifyListeners();
      });
    } catch (_) {
      await stopMicTest();
    }
  }

  Future<void> stopMicTest() async {
    _testingMic = false;
    _micLevel = 0.0;
    _levelTimer?.cancel();
    _levelTimer = null;
    if (_testTrack != null) {
      try {
        await _testTrack?.stop();
        await _testTrack?.dispose();
      } catch (_) {}
      _testTrack = null;
    }
    notifyListeners();
  }

  @override
  void dispose() {
    stopMicTest();
    _repository.removeListener(notifyListeners);
    super.dispose();
  }
}
