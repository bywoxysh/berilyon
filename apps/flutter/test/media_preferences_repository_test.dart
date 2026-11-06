import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:livekit_client/livekit_client.dart';
import 'package:qubecord_flutter/data/models/media_device.dart';
import 'package:qubecord_flutter/data/repositories/media_preferences_repository.dart';
import 'package:qubecord_flutter/data/services/media/participant_volume.dart';

import 'support/fake_preferences.dart';

void main() {
  test(
    'levels survive a new call and restart, scoped to the listening account',
    () async {
      final storage = FakePreferences();
      final first = MediaPreferencesRepository(storage);
      await first.saveVolume('listener-a', 'friend', 1.8);
      await first.saveVolume('listener-a', 'muted-friend', 0);
      await first.saveVolume('listener-b', 'friend', .4);
      final restarted = MediaPreferencesRepository(storage);
      await restarted.initialize();
      expect(restarted.volumes('listener-a'), {
        'friend': 1.8,
        'muted-friend': 0,
      });
      expect(restarted.volumes('listener-b'), {'friend': .4});
      expect(restarted.volumes('unrelated'), isEmpty);
      for (var call = 0; call < 2; call++) {
        final levels = ParticipantVolumes(
          () => <String, List<RemoteAudioTrack>>{},
          maximumVolume: 2,
          initialValues: restarted.volumes('listener-a'),
        );
        expect(levels.volume('friend'), 1.8);
        expect(levels.volume('muted-friend'), 0);
        levels.close();
      }
      // A browser can play a stored Windows boost at its supported limit.
      final webLevels = ParticipantVolumes(
        () => {},
        initialValues: restarted.volumes('listener-a'),
      );
      expect(webLevels.volume('friend'), 1);
      expect(restarted.volumes('listener-a')['friend'], 1.8);
      webLevels.close();
      await restarted.saveVolume('listener-a', 'friend', 1);
      final reset = MediaPreferencesRepository(storage);
      await reset.initialize();
      expect(reset.volumes('listener-a').containsKey('friend'), isFalse);
    },
  );

  test(
    'all manual devices and returning to automatic survive a restart',
    () async {
      final storage = FakePreferences();
      final first = MediaPreferencesRepository(storage);
      for (final kind in MediaDeviceKind.values) {
        await first.saveDevice(
          MediaDeviceInfo(kind.name, 'Mixer ${kind.name}', kind),
        );
      }
      final restarted = MediaPreferencesRepository(storage);
      await restarted.initialize();
      for (final kind in MediaDeviceKind.values) {
        expect(restarted.device(kind)?.id, kind.name);
      }
      await restarted.saveDevice(
        MediaDeviceInfo.automatic(MediaDeviceKind.microphone),
      );
      final automatic = MediaPreferencesRepository(storage);
      await automatic.initialize();
      expect(automatic.device(MediaDeviceKind.microphone), isNull);
      expect(automatic.device(MediaDeviceKind.speaker)?.id, 'speaker');
    },
  );

  test(
    'late storage reads finish before updates and ordered writes retain both changes',
    () async {
      final pending = Completer<String?>();
      final storage = FakePreferences()..onRead = () => pending.future;
      final preferences = MediaPreferencesRepository(storage);
      final first = preferences.saveVolume('me', 'a', .2);
      final second = preferences.saveVolume('me', 'b', .8);
      pending.complete('{"version":1,"volumes":{"me":{"old":0.5}}}');
      await Future.wait([first, second]);
      storage.onRead = null;
      final restarted = MediaPreferencesRepository(storage);
      await restarted.initialize();
      expect(restarted.volumes('me'), {'old': .5, 'a': .2, 'b': .8});
    },
  );

  test(
    'failed writes surface an error, later saves recover, corrupt data is safe',
    () async {
      final storage = FakePreferences()..stored = 'broken';
      final preferences = MediaPreferencesRepository(storage);
      await preferences.initialize();
      expect(preferences.error, isNotNull);
      expect(preferences.volumes('me'), isEmpty);
      storage.onWrite = (_) async => throw StateError('disk unavailable');
      await expectLater(
        preferences.saveVolume('me', 'friend', .4),
        throwsStateError,
      );
      expect(preferences.error, isNotNull);
      storage.onWrite = null;
      await preferences.saveVolume('me', 'friend', .6);
      expect(preferences.error, isNull);
      final restarted = MediaPreferencesRepository(storage);
      await restarted.initialize();
      expect(restarted.volumes('me')['friend'], .6);
    },
  );
}
