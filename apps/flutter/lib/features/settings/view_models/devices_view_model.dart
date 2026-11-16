import 'dart:async';
import 'package:flutter/foundation.dart';

import '../../../data/models/media_device.dart';
import '../../../data/repositories/devices_repository.dart';
import '../../../data/services/media/microphone_test.dart';
import '../../../data/services/media/noise/voice_filter_diagnostics.dart';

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

  bool _alive = true, _testingMic = false;
  int? _pollingGeneration;
  Future<void> _closing = Future<void>.value(), _opening = Future<void>.value();
  _MicSettings _requested = const _MicSettings();
  int? appliedMicRevision;
  VoiceFilterSnapshot? _lastDiagnostics;
  VoiceFilterSnapshot? get voiceDiagnostics => _test is VoiceFilterMonitor
      ? (_test as VoiceFilterMonitor).diagnostics.value
      : _lastDiagnostics;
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
    _requested = _requested.copyWith(
      echo: echoCancellation,
      noise: noiseSuppression,
      strong: strongNoiseSuppression,
      gain: autoGainControl,
    );
    final generation = ++_generation;
    final opening = _opening;
    _micLevel = 0;
    // Keep the user intent active during close/start. New requests must not
    // disappear just because the old session is temporarily being closed.
    await _closeCapture();
    await _closing;
    await opening;
    if (!_alive || !_testingMic || generation != _generation) return;
    if (!_canStartMicTest()) {
      await stopMicTest();
      return;
    }
    _opening = _open(generation, _requested);
    await _opening;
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
    _requested = _MicSettings(
      echo: echoCancellation ?? true,
      noise: noiseSuppression ?? true,
      strong: strongNoiseSuppression ?? false,
      gain: autoGainControl ?? false,
    );
    _testingMic = true;
    _micError = null;
    final generation = ++_generation;
    if (generation == 1) {
      _opening = _open(generation, _requested);
    } else {
      final previous = _opening;
      _opening = () async {
        await _closing;
        await previous;
        if (!_alive || !_testingMic || generation != _generation) return;
        await _open(generation, _requested);
      }();
    }
    await _opening;
  }

  Future<void> _open(int generation, _MicSettings options) async {
    _lastDiagnostics = null;
    final session = _test = _microphoneTestFactory();
    _micLevel = 0;
    appliedMicRevision = null;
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
        echoCancellation: options.echo,
        noiseSuppression: options.noise,
        strongNoiseSuppression: options.strong,
        autoGainControl: options.gain,
        revision: generation,
      );
      if (!_alive || generation != _generation || !_testingMic) {
        await session.close();
        return;
      }
      appliedMicRevision = generation;
      _notify();
      _levelTimer = Timer.periodic(const Duration(milliseconds: 100), (_) {
        unawaited(_poll(session, generation));
      });
    } catch (_) {
      if (_alive && generation == _generation) {
        _micError =
            'Mikrofon testi başlatılamadı. Mikrofon iznini, aygıtı ve ses çıkışını kontrol et.';
        await stopMicTest();
      } else {
        await session.close();
      }
    }
  }

  Future<void> _poll(MicrophoneTest session, int generation) async {
    if (_pollingGeneration == generation ||
        !_alive ||
        generation != _generation) {
      return;
    }
    _pollingGeneration = generation;
    try {
      final level = await session.level();
      if (!_alive || generation != _generation) return;
      _micLevel = level != null && level.isFinite ? level.clamp(0, 1) : 0;
      _notify();
    } catch (_) {
      if (_alive && generation == _generation) {
        _micError =
            'Mikrofon testi sırasında aygıt bağlantısı kesildi. Yeniden deneyebilirsin.';
        await stopMicTest();
      }
    } finally {
      if (_pollingGeneration == generation) _pollingGeneration = null;
    }
  }

  Future<void> stopMicTest() async {
    ++_generation;
    _testingMic = false;
    appliedMicRevision = null;
    await _closeCapture();
    _notify();
  }

  Future<void> _closeCapture() async {
    _micLevel = 0;
    _levelTimer?.cancel();
    _levelTimer = null;
    final session = _test;
    if (session is VoiceFilterMonitor) {
      _lastDiagnostics = (session as VoiceFilterMonitor).diagnostics.value;
    }
    _test = null;
    _notify();
    if (session != null) {
      final closing = _closing.then((_) => session.close());
      _closing = closing.then<void>(
        (_) {},
        onError: (Object _, StackTrace _) {},
      );
      await closing;
    }
  }

  @override
  void dispose() {
    _alive = false;
    unawaited(stopMicTest());
    _repository.removeListener(notifyListeners);
    super.dispose();
  }
}

class _MicSettings {
  const _MicSettings({
    this.echo = true,
    this.noise = true,
    this.strong = false,
    this.gain = false,
  });
  final bool echo, noise, strong, gain;
  _MicSettings copyWith({bool? echo, bool? noise, bool? strong, bool? gain}) =>
      _MicSettings(
        echo: echo ?? this.echo,
        noise: noise ?? this.noise,
        strong: strong ?? this.strong,
        gain: gain ?? this.gain,
      );
}
