import 'package:flutter_test/flutter_test.dart';
import 'package:livekit_client/livekit_client.dart';
import 'package:berilyon_flutter/data/models/app_preferences.dart';
import 'package:berilyon_flutter/data/services/media/livekit_media_service.dart';
import 'package:berilyon_flutter/data/services/media/noise/microphone_control.dart';

class _Track extends Fake implements LocalAudioTrack {
  final List<String> actions;
  _Track(this.actions);
  @override
  Future<void> disable() async {
    actions.add('disable');
  }

  @override
  Future<bool> dispose() async {
    actions.add('dispose');
    return true;
  }
}

class _Publication extends Fake implements LocalTrackPublication {
  _Publication(this.track);
  @override
  final LocalAudioTrack track;
  @override
  String get sid => 'microphone-publication';
}

class _Participant extends Fake implements LocalParticipant {
  _Participant({required this.enabled}) {
    publication = _Publication(_Track(actions));
  }
  bool enabled;
  final actions = <String>[];
  late _Publication publication;
  bool removed = false;
  @override
  bool isMicrophoneEnabled() => enabled;
  @override
  LocalTrackPublication? getTrackPublicationBySource(TrackSource source) =>
      removed ? null : publication;
  @override
  Future<void> removePublishedTrack(
    String trackSid, {
    bool notify = true,
  }) async {
    removed = true;
    actions.add('unpublish');
  }

  @override
  Future<LocalTrackPublication?> setMicrophoneEnabled(
    bool enabled, {
    AudioCaptureOptions? audioCaptureOptions,
  }) async {
    this.enabled = enabled;
    actions.add('enable');
    return null;
  }
}

class _Room extends Room {
  _Room(this.participant)
    : super(
        roomOptions: const RoomOptions(
          defaultAudioCaptureOptions: AudioCaptureOptions(
            deviceId: 'chosen-mic',
          ),
        ),
      );
  final _Participant participant;
  @override
  LocalParticipant get localParticipant => participant;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'turning noise reduction off tears down the old publication and preserves input and mute state',
    () async {
      for (final enabled in [true, false]) {
        final participant = _Participant(enabled: enabled);
        final room = _Room(participant);
        addTearDown(room.dispose);
        final options = LiveKitMediaService.captureOptions(
          const AppPreferences(
            noiseSuppression: false,
            echoCancellation: false,
          ),
        );
        await replaceMicrophoneCapture(room, options, isCurrent: () => true);
        expect(participant.actions, [
          'disable',
          'unpublish',
          'dispose',
          if (enabled) 'enable',
        ]);
        expect(room.roomOptions.defaultAudioCaptureOptions.processor, isNull);
        expect(
          room.roomOptions.defaultAudioCaptureOptions.noiseSuppression,
          false,
        );
        expect(
          room.roomOptions.defaultAudioCaptureOptions.echoCancellation,
          false,
        );
        expect(
          room.roomOptions.defaultAudioCaptureOptions.deviceId,
          'chosen-mic',
        );
        expect(participant.enabled, enabled);
      }
    },
  );
  test(
    'queued updates do not reopen the microphone after closing the call',
    () async {
      final participant = _Participant(enabled: true);
      final room = _Room(participant);
      addTearDown(room.dispose);
      await replaceMicrophoneCapture(
        room,
        const AudioCaptureOptions(),
        isCurrent: () => false,
      );
      expect(participant.actions, isEmpty);
    },
  );
  test('echo cancellation and noise suppression are independent', () {
    for (final noise in [false, true]) {
      for (final echo in [false, true]) {
        final options = LiveKitMediaService.captureOptions(
          AppPreferences(noiseSuppression: noise, echoCancellation: echo),
        );
        expect(options.echoCancellation, echo);
        if (!noise) {
          expect(options.processor, isNull);
          expect(options.noiseSuppression, false);
          expect(options.highPassFilter, false);
          expect(options.typingNoiseDetection, false);
        }
      }
    }
  });
}
