import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart' as rtc;
import 'package:livekit_client/livekit_client.dart' as lk;

import 'noise/voice_capture_options.dart';
import 'noise/voice_filter.dart';
import 'noise/voice_filter_diagnostics.dart';

/// One local microphone/loopback session. Never contacts the application API.
abstract class MicrophoneTest {
  Future<void> start({
    String? microphoneId,
    String? speakerId,
    required bool echoCancellation,
    required bool noiseSuppression,
    bool strongNoiseSuppression = false,
    int revision = 0,
    required bool autoGainControl,
  });
  Future<double?> level();
  void setPlayback(bool enabled);
  Future<void> close();
}

class WebRtcMicrophoneTest implements MicrophoneTest, VoiceFilterMonitor {
  @override
  final ValueNotifier<VoiceFilterSnapshot> diagnostics = ValueNotifier(
    const VoiceFilterSnapshot(),
  );
  VoiceFilterMonitor? _monitor;
  void _filterChanged() {
    if (_closed || _monitor == null) return;
    diagnostics.value = _monitor!.diagnostics.value;
    if (diagnostics.value.error case final error?) {
      _failure = StateError(error);
      // Stop capture immediately; the view model reports the error on its next
      // meter tick. Do not leave a silent/broken microphone running.
      unawaited(_release());
    }
  }

  WebRtcMicrophoneTest({
    Future<lk.LocalAudioTrack> Function(lk.AudioCaptureOptions)? createTrack,
    Future<rtc.RTCPeerConnection> Function(Map<String, dynamic>)?
    createPeerConnection,
  }) : _createTrack = createTrack ?? lk.LocalAudioTrack.create,
       _createPeerConnection = createPeerConnection ?? rtc.createPeerConnection;

  final Future<lk.LocalAudioTrack> Function(lk.AudioCaptureOptions)
  _createTrack;
  final Future<rtc.RTCPeerConnection> Function(Map<String, dynamic>)
  _createPeerConnection;
  lk.LocalAudioTrack? _track;
  rtc.RTCPeerConnection? _sender, _receiver;
  rtc.MediaStreamTrack? _remoteTrack;
  rtc.RTCVideoRenderer? _renderer;
  bool _closed = false, _playback = true;
  final _pending = <rtc.RTCPeerConnection, List<rtc.RTCIceCandidate>>{};
  final _ready = <rtc.RTCPeerConnection>{};
  Object? _failure;

  void _check() {
    if (_closed) throw StateError('Microphone test was cancelled.');
    if (_failure case final failure?) throw failure;
  }

  Future<void> _candidate(
    rtc.RTCPeerConnection pc,
    rtc.RTCIceCandidate c,
  ) async {
    if (_closed || c.candidate == null || c.candidate!.isEmpty) return;
    if (!_ready.contains(pc)) {
      _pending.putIfAbsent(pc, () => []).add(c);
      return;
    }
    try {
      await pc.addCandidate(c);
    } catch (error) {
      if (!_closed) _failure = error;
    }
  }

  Future<void> _remoteDescription(
    rtc.RTCPeerConnection pc,
    rtc.RTCSessionDescription description,
  ) async {
    await pc.setRemoteDescription(description);
    _check();
    // Drain before marking ready, so new candidates join this same queue.
    final pending = _pending.putIfAbsent(pc, () => []);
    while (pending.isNotEmpty) {
      await pc.addCandidate(pending.removeAt(0));
      _check();
    }
    _ready.add(pc);
  }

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
    try {
      _track = await _createTrack(
        VoiceCaptureOptions(
          lk.AudioCaptureOptions(
            deviceId: microphoneId,
            voiceIsolation: false,
            processor: noiseSuppression
                ? createVoiceFilter(
                    autoGainControl: autoGainControl,
                    strong: strongNoiseSuppression,
                    revision: revision,
                  )
                : null,
            echoCancellation: echoCancellation,
            noiseSuppression: noiseSuppression && !supportsNeuralVoiceFilter,
            autoGainControl: autoGainControl,
            highPassFilter: noiseSuppression && !supportsNeuralVoiceFilter,
            typingNoiseDetection:
                noiseSuppression && !supportsNeuralVoiceFilter,
          ),
        ),
      );
      _check();
      final processor = _track!.currentOptions.processor;
      if (processor is VoiceFilterMonitor) {
        _monitor = processor as VoiceFilterMonitor;
        _monitor!.diagnostics.addListener(_filterChanged);
        _filterChanged();
        _check();
      }
      const configuration = {'iceServers': <Map<String, dynamic>>[]};
      _sender = await _createPeerConnection(configuration);
      _check();
      _receiver = await _createPeerConnection(configuration);
      _check();
      final sender = _sender!, receiver = _receiver!;
      if (kIsWeb) {
        _renderer = rtc.RTCVideoRenderer();
        await _renderer!.initialize();
        _check();
      }
      receiver.onTrack = (event) {
        if (_closed || event.track.kind != 'audio') return;
        _remoteTrack = event.track;
        if (kIsWeb && event.streams.isNotEmpty) {
          _renderer!.srcObject = event.streams.first;
        }
        setPlayback(_playback);
      };
      void connectionState(rtc.RTCPeerConnectionState state) {
        if (!_closed &&
            state == rtc.RTCPeerConnectionState.RTCPeerConnectionStateFailed) {
          _failure = StateError('Local microphone loopback connection failed.');
        }
      }

      sender.onConnectionState = receiver.onConnectionState = connectionState;
      sender.onIceCandidate = (c) => unawaited(_candidate(receiver, c));
      receiver.onIceCandidate = (c) => unawaited(_candidate(sender, c));
      // A web processor replaces mediaStreamTrack while mediaStream still owns
      // the raw microphone. Match the track used by LiveKit publication.
      await sender.addTrack(_track!.mediaStreamTrack, _track!.mediaStream);
      _check();
      final offer = await sender.createOffer();
      _check();
      await sender.setLocalDescription(offer);
      _check();
      await _remoteDescription(receiver, offer);
      final answer = await receiver.createAnswer();
      _check();
      await receiver.setLocalDescription(answer);
      _check();
      await _remoteDescription(sender, answer);
      await verifyVoiceCaptureReady(_track!.currentOptions.processor);
      _check();
      if (speakerId != null) {
        if (kIsWeb) {
          final routed = await _renderer!.audioOutput(speakerId);
          if (!routed) throw StateError('Speaker selection failed.');
        } else {
          await rtc.Helper.selectAudioOutput(speakerId);
        }
        _check();
      }
    } catch (_) {
      await _release();
      rethrow;
    }
  }

  @override
  void setPlayback(bool enabled) {
    _playback = enabled;
    _remoteTrack?.enabled = enabled;
    _renderer?.muted = !enabled;
  }

  @override
  Future<double?> level() async {
    _check();
    final reports = await _sender!.getStats();
    _check();
    // Outbound/source audio only: a remote inbound level measures the wrong mic.
    for (final report in reports) {
      if (report.type != 'media-source' &&
          report.type != 'outbound-rtp' &&
          report.type != 'track') {
        continue;
      }
      final values = report.values;
      if (values['remoteSource'] == true ||
          values['kind'] == 'video' ||
          values['mediaType'] == 'video') {
        continue;
      }
      final raw = values['audioLevel'];
      final value = raw is num ? raw.toDouble() : double.tryParse('$raw');
      if (value != null && value.isFinite) return value.clamp(0, 1);
    }
    return null; // No fabricated activity when the platform has no meter.
  }

  @override
  Future<void> close() async {
    _closed = true;
    await _release();
  }

  Future<void> _releasing = Future<void>.value();
  Future<void> _release() {
    final operation = _releasing.then((_) => _releaseNow());
    _releasing = operation.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return operation;
  }

  Future<void> _releaseNow() async {
    _monitor?.diagnostics.removeListener(_filterChanged);
    _monitor = null;
    final sender = _sender, receiver = _receiver, track = _track;
    final renderer = _renderer;
    _sender = _receiver = null;
    _track = null;
    _renderer = null;
    _remoteTrack = null;
    _pending.clear();
    _ready.clear();
    for (final pc in [sender, receiver]) {
      if (pc == null) continue;
      pc.onIceCandidate = null;
      pc.onTrack = null;
      pc.onConnectionState = null;
      try {
        await pc.close();
      } catch (_) {}
      try {
        await pc.dispose();
      } catch (_) {}
    }
    if (renderer != null) {
      try {
        renderer.srcObject = null;
      } catch (_) {}
      try {
        await renderer.dispose();
      } catch (_) {}
    }
    if (track != null) {
      try {
        await track.stop();
      } catch (_) {}
      try {
        await track.dispose();
      } catch (_) {}
    }
  }
}
