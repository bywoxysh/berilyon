import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/foundation.dart';
import 'package:berilyon_flutter/data/services/media/noise/voice_filter_diagnostics.dart';
import 'package:livekit_client/livekit_client.dart';
import 'package:berilyon_flutter/core/config/service_config.dart';
import 'package:berilyon_flutter/data/models/app_preferences.dart';
import 'package:berilyon_flutter/data/models/call.dart';
import 'package:berilyon_flutter/data/services/media/livekit_media_service.dart';

class _Track extends Fake implements LocalAudioTrack {
  _Track(this.processor);
  @override
  TrackSource get source => TrackSource.microphone;
  @override
  final TrackProcessor<AudioProcessorOptions>? processor;
  @override
  Future<void> disable() async {}
  @override
  Future<bool> stop() async => true;
  @override
  Future<bool> dispose() async => true;
}

class _Publication extends Fake implements LocalTrackPublication {
  _Publication(TrackProcessor<AudioProcessorOptions>? processor)
    : track = _Track(processor);
  @override
  final LocalAudioTrack track;
  @override
  String get sid => 'mic';
}

class _Participant extends Fake implements LocalParticipant {
  bool enabled = false, fail = false;
  TrackProcessor<AudioProcessorOptions>? processor;
  int attempts = 0;
  Completer<void>? pending;
  LocalTrackPublication? publication;
  @override
  bool isMicrophoneEnabled() => enabled;
  @override
  LocalTrackPublication? getTrackPublicationBySource(TrackSource source) =>
      publication;
  @override
  Future<void> removePublishedTrack(String sid, {bool notify = true}) async {
    enabled = false;
    publication = null;
  }

  @override
  Future<LocalTrackPublication?> setMicrophoneEnabled(
    bool enabled, {
    AudioCaptureOptions? audioCaptureOptions,
  }) async {
    if (!enabled) {
      this.enabled = false;
      return null;
    }
    attempts++;
    if (pending case final gate?) await gate.future;
    if (fail) throw StateError('capture failed');
    this.enabled = true;
    return publication = _Publication(processor);
  }
}

class _Room extends Room {
  _Room(this.participant, RoomOptions options) : super(roomOptions: options);
  final _Participant participant;
  @override
  LocalParticipant get localParticipant => participant;
  @override
  ConnectionState get connectionState => ConnectionState.connected;
  @override
  Future<void> connect(
    String url,
    String token, {
    ConnectOptions? connectOptions,
    RoomOptions? roomOptions,
    FastConnectOptions? fastConnectOptions,
  }) async {}
  @override
  Future<void> disconnect() async {}
}

class _Processor extends Fake
    implements TrackProcessor<AudioProcessorOptions>, VoiceFilterMonitor {
  @override
  final ValueNotifier<VoiceFilterSnapshot> diagnostics = ValueNotifier(
    const VoiceFilterSnapshot(state: 'running', successfulBlocks: 1),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final config = ServiceConfig('http://localhost:9999', allowLocal: true);
  const access = MediaAccess('ws://localhost:9998', 'test-token', 60);
  const balanced = AppPreferences();
  final strong = balanced.copyWith(strongNoiseSuppression: true);
  Future<(LiveKitMediaService, _Participant)> connect() async {
    final local = _Participant();
    final service = LiveKitMediaService(
      config,
      roomFactory: (options) => _Room(local, options),
    );
    addTearDown(service.close);
    await service.connect(access);
    return (service, local);
  }

  test(
    'failed live capture retries identical preferences and restores requested mic',
    () async {
      final (service, local) = await connect();
      expect(service.appliedAudioPreferences?.strongNoiseSuppression, false);
      local.fail = true;
      await expectLater(
        service.updateAudioPreferences(strong),
        throwsStateError,
      );
      expect(service.audioPreferences.strongNoiseSuppression, true);
      expect(service.appliedAudioPreferences, isNull);
      expect(service.playbackError, isNotNull);
      expect(service.microphone, false);
      local.fail = false;
      await service.updateAudioPreferences(strong);
      expect(service.microphone, true);
      expect(service.appliedAudioPreferences?.strongNoiseSuppression, true);
      expect(service.appliedAudioRevision, service.requestedAudioRevision);
      expect(service.playbackError, isNull);
      expect(local.attempts, 3);
    },
  );
  test(
    'live runtime DSP fault stops only microphone and invalidates applied acknowledgement',
    () async {
      final (service, local) = await connect();
      final processor = _Processor();
      local.processor = processor;
      await service.updateAudioPreferences(strong);
      expect(service.appliedAudioPreferences, isNotNull);
      processor.diagnostics.value = processor.diagnostics.value.fault(
        'native block failed',
      );
      await Future<void>.delayed(Duration.zero);
      expect(service.microphone, false);
      expect(service.connected, true);
      expect(service.appliedAudioPreferences, isNull);
      expect(service.playbackError, contains('filtresi durdu'));
      expect(service.voiceDiagnostics?.error, 'native block failed');
    },
  );
  test(
    'rapid live profile updates finish at balanced and preserve explicit mute',
    () async {
      final (service, local) = await connect();
      local.pending = Completer<void>();
      final first = service.updateAudioPreferences(strong);
      await Future<void>.delayed(Duration.zero);
      final last = service.updateAudioPreferences(balanced);
      local.pending!.complete();
      await Future.wait([first, last]);
      expect(service.appliedAudioPreferences?.strongNoiseSuppression, false);
      expect(service.appliedAudioRevision, service.requestedAudioRevision);
      await service.setMicrophone(false);
      final attempts = local.attempts;
      await service.updateAudioPreferences(strong);
      expect(service.microphone, false);
      expect(local.attempts, attempts);
      expect(
        service.appliedAudioPreferences,
        isNull,
      ); // staged, no DSP acknowledgement
      await service.setMicrophone(true);
      expect(service.appliedAudioPreferences?.strongNoiseSuppression, true);
    },
  );
}
