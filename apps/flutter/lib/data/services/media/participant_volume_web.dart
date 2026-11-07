import 'package:livekit_client/livekit_client.dart';
import 'package:web/web.dart' as web;

double get maximumVolume => 1;

Future<void> setRemoteVoiceVolume(RemoteAudioTrack track, double volume) async {
  // LiveKit 2.13.2 owns one HTML audio element per remote track CID.
  // It may attach just after the room's subscription notification.
  for (var attempt = 0; attempt < 20; attempt++) {
    final element = web.document.getElementById(
      'livekit_audio_${track.getCid()}',
    );
    if (element != null && element.tagName == 'AUDIO') {
      (element as web.HTMLAudioElement).volume = volume;
      return;
    }
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
  throw StateError('Remote audio playback element is unavailable.');
}
