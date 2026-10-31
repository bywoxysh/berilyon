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
