import 'dart:async';
import 'package:flutter/foundation.dart';

import '../../../data/models/media_device.dart';
import '../../../data/repositories/devices_repository.dart';
import '../../../data/services/media/microphone_test.dart';

class DevicesViewModel extends ChangeNotifier {
  DevicesViewModel(
    this._repository, {
    MicrophoneTest Function()? microphoneTestFactory,
    bool Function()? canStartMicTest,
  }) : _canStartMicTest = canStartMicTest ?? (() => true),
       _microphoneTestFactory =
           microphoneTestFactory ?? WebRtcMicrophoneTest.new {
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

  bool _alive = true, _testingMic = false, _polling = false;
  int _generation = 0;
  double _micLevel = 0;
  bool _playbackLoopback = true;
  String? _micError;
  MicrophoneTest? _test;
  Timer? _levelTimer;
  final bool Function() _canStartMicTest;
  final MicrophoneTest Function() _microphoneTestFactory;
  bool get isTestingMic => _testingMic;
  double get micLevel => _micLevel;
  bool get playbackLoopback => _playbackLoopback;
  String? get micTestError => _micError;

  void _notify() {
    if (_alive) notifyListeners();
  }

  void setPlaybackLoopback(bool value) {
    _playbackLoopback = value;
    _test?.setPlayback(value);
    _notify();
  }

  Future<void> toggleMicTest({
    bool? echoCancellation,
    bool? noiseSuppression,
    bool? strongNoiseSuppression,
    bool? autoGainControl,
  }) => _testingMic
      ? stopMicTest()
      : startMicTest(
          echoCancellation: echoCancellation,
          noiseSuppression: noiseSuppression,
          strongNoiseSuppression: strongNoiseSuppression,
          autoGainControl: autoGainControl,
        );

  Future<void> restartMicTest({
    bool? echoCancellation,
    bool? noiseSuppression,
    bool? strongNoiseSuppression,
    bool? autoGainControl,
  }) async {
    if (!_alive || !_testingMic) return;
    final generation = ++_generation;
    await _stop();
    // Closing a dialog or pressing Stop during cleanup cancels a queued restart.
    if (!_alive || generation != _generation) return;
    await startMicTest(
      echoCancellation: echoCancellation,
      noiseSuppression: noiseSuppression,
      strongNoiseSuppression: strongNoiseSuppression,
      autoGainControl: autoGainControl,
    );
  }

  Future<void> startMicTest({
    bool? echoCancellation,
    bool? noiseSuppression,
    bool? strongNoiseSuppression,
    bool? autoGainControl,
  }) async {
    if (!_alive || _testingMic) return;
    if (!_canStartMicTest()) {
      _micError = 'Mikrofon testinden önce görüşmeyi sonlandır.';
      _notify();
      return;
    }
    final generation = ++_generation;
    final session = _test = _microphoneTestFactory();
    _testingMic = true;
    _micLevel = 0;
    _micError = null;
    _notify();
    String? device(MediaDeviceKind kind) {
      final id = selected(kind);
      return id == MediaDeviceInfo.automaticId ? null : id;
    }

    try {
      session.setPlayback(_playbackLoopback);
      await session.start(
        microphoneId: device(MediaDeviceKind.microphone),
        speakerId: device(MediaDeviceKind.speaker),
        echoCancellation: echoCancellation ?? true,
        noiseSuppression: noiseSuppression ?? true,
        strongNoiseSuppression: strongNoiseSuppression ?? false,
        autoGainControl: autoGainControl ?? false,
      );
      if (!_alive || generation != _generation) {
        await session.close();
        return;
      }
      _levelTimer = Timer.periodic(const Duration(milliseconds: 100), (_) {
        unawaited(_poll(session, generation));
      });
    } catch (_) {
      if (_alive && generation == _generation) {
        _micError =
            'Mikrofon testi başlatılamadı. Mikrofon iznini, aygıtı ve ses çıkışını kontrol et.';
        await _stop();
      } else {
        await session.close();
      }
    }
  }

  Future<void> _poll(MicrophoneTest session, int generation) async {
    if (_polling || !_alive || generation != _generation) return;
    _polling = true;
    try {
      final level = await session.level();
      if (!_alive || generation != _generation) return;
      _micLevel = level != null && level.isFinite ? level.clamp(0, 1) : 0;
      _notify();
    } catch (_) {
      if (_alive && generation == _generation) {
        _micError =
            'Mikrofon testi sırasında aygıt bağlantısı kesildi. Yeniden deneyebilirsin.';
        await _stop();
      }
    } finally {
      _polling = false;
    }
  }

  Future<void> stopMicTest() async {
    ++_generation;
    await _stop();
  }

  Future<void> _stop() async {
    _testingMic = false;
    _micLevel = 0;
    _levelTimer?.cancel();
    _levelTimer = null;
    final session = _test;
    _test = null;
    _notify();
    if (session != null) await session.close();
  }

  @override
  void dispose() {
    _alive = false;
    unawaited(stopMicTest());
    _repository.removeListener(notifyListeners);
    super.dispose();
  }
}
