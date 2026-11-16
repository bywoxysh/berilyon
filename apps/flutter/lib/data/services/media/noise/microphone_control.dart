import 'package:livekit_client/livekit_client.dart';

final _updates = Expando<Future<void>>();

/// Serialize mute and input selection across their separate view models.
Future<T> serializeMicrophoneUpdate<T>(Room room, Future<T> Function() action) {
  final operation = (_updates[room] ?? Future<void>.value()).then(
    (_) => action(),
  );
  _updates[room] = operation.then<void>(
    (_) {},
    onError: (Object error, StackTrace stack) {},
  );
  return operation;
}

/// Replace the publication so the old processor is destroyed, including when
/// switching RNNoise off. Restarting the SDK track can retain/drop processors.
Future<LocalTrackPublication?> replaceMicrophoneCapture(
  Room room,
  AudioCaptureOptions options, {
  required bool Function() isCurrent,
  bool Function()? shouldEnable,
}) => serializeMicrophoneUpdate(room, () async {
  if (!isCurrent()) return null;
  final participant = room.localParticipant;
  final wasEnabled = participant?.isMicrophoneEnabled() ?? false;
  if (participant != null) {
    await setFilteredMicrophoneEnabled(participant, false);
  }
  if (!isCurrent()) return null;
  // Pinned SDK 2.13.2 has no public setter for capture defaults. Update the
  // defaults too, so later unmute and device switches retain the new processor.
  // ignore: invalid_use_of_internal_member
  room.engine.roomOptions = room.roomOptions.copyWith(
    defaultAudioCaptureOptions: options.copyWith(
      deviceId: room.roomOptions.defaultAudioCaptureOptions.deviceId,
    ),
  );
  if ((shouldEnable?.call() ?? wasEnabled) && participant != null) {
    return participant.setMicrophoneEnabled(true);
  }
  return null;
});

/// The pinned SDK's restartTrack clears its processor during stop(). A fresh
/// publication is required after mute/input changes to avoid sending raw audio.
/// Unpublishing also releases the physical microphone and worklet on mute.
Future<LocalTrackPublication?> setFilteredMicrophoneEnabled(
  LocalParticipant participant,
  bool enabled,
) async {
  if (enabled) return participant.setMicrophoneEnabled(true);
  final publication = participant.getTrackPublicationBySource(
    TrackSource.microphone,
  );
  if (publication != null) {
    final track = publication.track;
    // Disable before negotiation so no audio escapes while unpublishing.
    await track?.disable();
    await participant.removePublishedTrack(publication.sid);
    await track?.dispose();
  }
  return null;
}
