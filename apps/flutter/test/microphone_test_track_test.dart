import 'package:berilyon_flutter/data/services/media/microphone_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/foundation.dart';
import 'package:berilyon_flutter/data/services/media/noise/voice_filter_diagnostics.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart' as rtc;
import 'package:livekit_client/livekit_client.dart' as lk;

class _MediaTrack extends Fake implements rtc.MediaStreamTrack {}

class _Stream extends Fake implements rtc.MediaStream {
  _Stream(this.raw);
  final rtc.MediaStreamTrack raw;
  @override
  List<rtc.MediaStreamTrack> getAudioTracks() => [raw];
}

class _AudioTrack extends Fake implements lk.LocalAudioTrack {
  _AudioTrack(this.mediaStream, this.mediaStreamTrack);
  @override
  final rtc.MediaStream mediaStream;
  @override
  final rtc.MediaStreamTrack mediaStreamTrack;
  lk.AudioCaptureOptions options = const lk.AudioCaptureOptions();
  @override
  lk.AudioCaptureOptions get currentOptions => options;
  int stops = 0, disposals = 0;
  @override
  Future<bool> stop() async {
    stops++;
    return true;
  }

  @override
  Future<bool> dispose() async {
    disposals++;
    return true;
  }
}

class _Processor extends Fake
    implements lk.TrackProcessor<lk.AudioProcessorOptions>, VoiceFilterMonitor {
  @override
  final ValueNotifier<VoiceFilterSnapshot> diagnostics = ValueNotifier(
    const VoiceFilterSnapshot(
      state: 'running',
      successfulBlocks: 1,
      revision: 3,
      strong: true,
    ),
  );
}

class _Sender extends Fake implements rtc.RTCRtpSender {}

class _Peer extends Fake implements rtc.RTCPeerConnection {
  final sent = <rtc.MediaStreamTrack>[];
  bool failSending = false;
  int closes = 0, disposals = 0;
  @override
  set onTrack(void Function(rtc.RTCTrackEvent)? value) {}
  @override
  set onConnectionState(void Function(rtc.RTCPeerConnectionState)? value) {}
  @override
  set onIceCandidate(void Function(rtc.RTCIceCandidate)? value) {}
  @override
  Future<rtc.RTCRtpSender> addTrack(
    rtc.MediaStreamTrack track, [
    rtc.MediaStream? stream,
  ]) async {
    if (failSending) throw StateError('Loopback sender failed');
    sent.add(track);
    return _Sender();
  }

  @override
  Future<rtc.RTCSessionDescription> createOffer([
    Map<String, dynamic>? constraints,
  ]) async => rtc.RTCSessionDescription('offer', 'offer');
  @override
  Future<rtc.RTCSessionDescription> createAnswer([
    Map<String, dynamic>? constraints,
  ]) async => rtc.RTCSessionDescription('answer', 'answer');
  @override
  Future<void> setLocalDescription(rtc.RTCSessionDescription value) async {}
  @override
  Future<void> setRemoteDescription(rtc.RTCSessionDescription value) async {}
  @override
  Future<void> close() async {
    closes++;
  }

  @override
  Future<void> dispose() async {
    disposals++;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final processed in [true, false]) {
    test(
      'loopback sends ${processed ? 'processed' : 'in-place'} microphone',
      () async {
        final raw = _MediaTrack();
        final published = processed ? _MediaTrack() : raw;
        final track = _AudioTrack(_Stream(raw), published);
        final sender = _Peer(), receiver = _Peer();
        final peers = [sender, receiver].iterator;
        final session = WebRtcMicrophoneTest(
          createTrack: (options) async {
            expect(options.deviceId, 'selected-microphone');
            expect(options.echoCancellation, isFalse);
            expect(options.autoGainControl, isFalse);
            return track;
          },
          createPeerConnection: (configuration) async {
            expect(configuration['iceServers'], isEmpty);
            peers.moveNext();
            return peers.current;
          },
        );
        await session.start(
          microphoneId: 'selected-microphone',
          echoCancellation: false,
          noiseSuppression: true,
          autoGainControl: false,
        );
        expect(sender.sent, [same(published)]);
        expect(receiver.sent, isEmpty);
        await session.close();
        expect([sender.closes, receiver.closes, track.stops], [1, 1, 1]);
        expect(
          [sender.disposals, receiver.disposals, track.disposals],
          [1, 1, 1],
        );
      },
    );
  }
  test(
    'runtime processor fault reaches Flutter and releases the loopback microphone',
    () async {
      final raw = _MediaTrack();
      final processor = _Processor();
      final track = _AudioTrack(_Stream(raw), raw)
        ..options = lk.AudioCaptureOptions(processor: processor);
      final peers = [_Peer(), _Peer()].iterator;
      final session = WebRtcMicrophoneTest(
        createTrack: (_) async => track,
        createPeerConnection: (_) async {
          peers.moveNext();
          return peers.current;
        },
      );
      await session.start(
        echoCancellation: true,
        noiseSuppression: true,
        autoGainControl: false,
        revision: 3,
      );
      expect(session.diagnostics.value.strong, true);
      processor.diagnostics.value = processor.diagnostics.value.fault(
        'processor crashed',
      );
      await expectLater(session.level(), throwsStateError);
      await session.close();
      expect(track.stops, 1);
      expect(session.diagnostics.value.error, 'processor crashed');
    },
  );
  test('loopback failure releases capture and both peers', () async {
    final raw = _MediaTrack();
    final track = _AudioTrack(_Stream(raw), _MediaTrack());
    final sender = _Peer()..failSending = true;
    final receiver = _Peer();
    final peers = [sender, receiver].iterator;
    final session = WebRtcMicrophoneTest(
      createTrack: (_) async => track,
      createPeerConnection: (_) async {
        peers.moveNext();
        return peers.current;
      },
    );
    await expectLater(
      session.start(
        echoCancellation: true,
        noiseSuppression: true,
        autoGainControl: false,
      ),
      throwsStateError,
    );
    expect([sender.closes, receiver.closes, track.stops], [1, 1, 1]);
    await session.close();
    expect(track.stops, 1);
  });
}
