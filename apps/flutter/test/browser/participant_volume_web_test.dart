@TestOn('browser')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:livekit_client/livekit_client.dart';
import 'package:web/web.dart' as web;
import 'package:berilyon_flutter/data/services/media/participant_volume_web.dart';

class _Track extends Fake implements RemoteAudioTrack {
  _Track(this.cid);
  final String cid;
  @override
  String getCid() => cid;
}

void main() {
  test(
    'web adapter changes only the requested LiveKit playback element',
    () async {
      final alice = web.HTMLAudioElement()..id = 'livekit_audio_alice';
      final bob = web.HTMLAudioElement()..id = 'livekit_audio_bob';
      web.document.body!
        ..append(alice)
        ..append(bob);
      addTearDown(() {
        alice.remove();
        bob.remove();
      });
      await setRemoteVoiceVolume(_Track('alice'), .3);
      expect(alice.volume, closeTo(.3, .0001));
      expect(bob.volume, 1);
      await setRemoteVoiceVolume(_Track('alice'), 0);
      expect(alice.volume, 0);
      await setRemoteVoiceVolume(_Track('alice'), 1);
      expect(alice.volume, 1);
    },
  );

  test(
    'subscription can finish attaching after its room notification',
    () async {
      final audio = web.HTMLAudioElement()..id = 'livekit_audio_later';
      addTearDown(() => audio.remove());
      final pending = setRemoteVoiceVolume(_Track('later'), .45);
      await Future<void>.delayed(const Duration(milliseconds: 60));
      web.document.body!.append(audio);
      await pending;
      expect(audio.volume, closeTo(.45, .0001));
    },
  );
}
