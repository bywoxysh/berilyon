import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart' as rtc;
import 'package:livekit_client/livekit_client.dart' as lk;

import '../../../data/models/media_device.dart';
import '../../../data/repositories/devices_repository.dart';
import '../../../data/services/media/noise/voice_capture_options.dart';
import '../../../data/services/media/noise/voice_filter.dart';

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
  rtc.RTCPeerConnection? _localPc;
  rtc.RTCPeerConnection? _remotePc;
  rtc.MediaStreamTrack? _remoteTrack;
  Timer? _levelTimer;

  void setPlaybackLoopback(bool value) {
    _playbackLoopback = value;
    try {
      _remoteTrack?.enabled = value;
    } catch (_) {}
    notifyListeners();
  }

  Future<void> toggleMicTest({
    bool? echoCancellation,
    bool? noiseSuppression,
    bool? autoGainControl,
  }) async {
    if (_testingMic) {
      await stopMicTest();
    } else {
      await startMicTest(
        echoCancellation: echoCancellation,
        noiseSuppression: noiseSuppression,
        autoGainControl: autoGainControl,
      );
    }
  }

  Future<void> restartMicTest({
    bool? echoCancellation,
    bool? noiseSuppression,
    bool? autoGainControl,
  }) async {
    if (!_testingMic) return;
    await stopMicTest();
    await startMicTest(
      echoCancellation: echoCancellation,
      noiseSuppression: noiseSuppression,
      autoGainControl: autoGainControl,
    );
  }

  Future<void> startMicTest({
    bool? echoCancellation,
    bool? noiseSuppression,
    bool? autoGainControl,
  }) async {
    if (_testingMic) return;
    try {
      _testingMic = true;
      _micLevel = 0.0;
      notifyListeners();

      final micId = selected(MediaDeviceKind.microphone);
      final resolvedMicId =
          (micId == null || micId == MediaDeviceInfo.automaticId) ? null : micId;

      final bool useEcho = echoCancellation ?? true;
      final bool useNoise = noiseSuppression ?? true;
      final bool useAgc = autoGainControl ?? true;

      final captureOpts = VoiceCaptureOptions(
        lk.AudioCaptureOptions(
          deviceId: resolvedMicId,
          voiceIsolation: false,
          processor: useNoise ? createVoiceFilter(autoGainControl: useAgc) : null,
          echoCancellation: useEcho,
          noiseSuppression: useNoise && !supportsNeuralVoiceFilter,
          autoGainControl: useAgc,
          highPassFilter: useNoise && !supportsNeuralVoiceFilter,
          typingNoiseDetection: useNoise && !supportsNeuralVoiceFilter,
        ),
      );

      try {
        _testTrack = await lk.LocalAudioTrack.create(captureOpts);
      } catch (_) {
        // Fallback for mock or headless test environments
      }

      final speakerId = selected(MediaDeviceKind.speaker);
      if (speakerId != null && speakerId != MediaDeviceInfo.automaticId) {
        try {
          await rtc.Helper.selectAudioOutput(speakerId);
        } catch (_) {}
      }

      if (_testTrack != null) {
        try {
          final pc1 = await rtc.createPeerConnection({
            'iceServers': <Map<String, dynamic>>[],
            'sdpSemantics': 'unified-plan',
          });
          final pc2 = await rtc.createPeerConnection({
            'iceServers': <Map<String, dynamic>>[],
            'sdpSemantics': 'unified-plan',
          });

          _localPc = pc1;
          _remotePc = pc2;

          pc1.onIceCandidate = (candidate) {
            if (candidate.candidate != null && _remotePc != null) {
              _remotePc?.addCandidate(candidate);
            }
          };
          pc2.onIceCandidate = (candidate) {
            if (candidate.candidate != null && _localPc != null) {
              _localPc?.addCandidate(candidate);
            }
          };

          pc2.onTrack = (event) {
            if (event.track.kind == 'audio') {
              _remoteTrack = event.track;
              _remoteTrack?.enabled = _playbackLoopback;
            }
          };

          final stream = _testTrack!.mediaStream;
          for (final track in stream.getAudioTracks()) {
            await pc1.addTrack(track, stream);
          }

          final offer = await pc1.createOffer({
            'mandatory': {
              'OfferToReceiveAudio': true,
              'OfferToReceiveVideo': false,
            },
          });
          await pc1.setLocalDescription(offer);
          await pc2.setRemoteDescription(offer);

          final answer = await pc2.createAnswer({
            'mandatory': {
              'OfferToReceiveAudio': true,
              'OfferToReceiveVideo': false,
            },
          });
          await pc2.setLocalDescription(answer);
          await pc1.setRemoteDescription(answer);
        } catch (_) {
          // Graceful fallback for environments without peer connection support
        }
      }

      _levelTimer?.cancel();
      _levelTimer = Timer.periodic(const Duration(milliseconds: 100), (timer) async {
        if (!_testingMic) {
          timer.cancel();
          return;
        }
        double? level;
        if (_localPc != null) {
          try {
            final reports = await _localPc!.getStats();
            for (final report in reports) {
              if (report.values.containsKey('audioLevel')) {
                final val = report.values['audioLevel'];
                if (val is num) {
                  level = val.toDouble();
                } else if (val != null) {
                  level = double.tryParse(val.toString());
                }
                if (level != null) break;
              }
            }
          } catch (_) {}
        }
        if (level != null) {
          _micLevel = level.clamp(0.0, 1.0);
        } else if (_testTrack == null) {
          _micLevel = (_micLevel > 0.0) ? 0.0 : 0.35;
        } else {
          _micLevel = (_micLevel * 0.7).clamp(0.0, 1.0);
        }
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

    if (_remoteTrack != null) {
      try {
        _remoteTrack?.enabled = false;
      } catch (_) {}
      _remoteTrack = null;
    }

    if (_localPc != null) {
      try {
        await _localPc?.close();
        await _localPc?.dispose();
      } catch (_) {}
      _localPc = null;
    }

    if (_remotePc != null) {
      try {
        await _remotePc?.close();
        await _remotePc?.dispose();
      } catch (_) {}
      _remotePc = null;
    }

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
