import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:berilyon_flutter/data/models/app_preferences.dart';
import 'package:berilyon_flutter/data/models/sound_preferences.dart';
import 'package:berilyon_flutter/data/repositories/notification_sounds.dart';
import 'package:berilyon_flutter/data/repositories/preferences_repository.dart';
import 'package:berilyon_flutter/features/settings/view_models/preferences_view_model.dart';

import 'support/fake_preferences.dart';
import 'support/fake_notification_audio.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late PreferencesRepository preferences;
  late FakeAudio audio;
  late NotificationSounds sounds;
  setUp(() {
    preferences = PreferencesRepository(FakePreferences());
    audio = FakeAudio();
    sounds = NotificationSounds(preferences, audio);
  });
  tearDown(() {
    sounds.dispose();
    preferences.dispose();
  });

  test(
    'caller hears ringback until answer or cancellation, never a premature join cue',
    () {
      void ring() => sounds.updateCall(
        outgoingId: 'call',
        connected: false,
        deafened: false,
      );
      ring();
      ring();
      expect(audio.ringCues, [NotificationCue.outgoingCall]);
      expect(audio.played, isEmpty);
      sounds.updateCall(connected: false, deafened: false);
      expect(audio.stops, 1);
      expect(audio.played, isEmpty);
      ring();
      sounds.updateCall(connected: true, deafened: false);
      expect(audio.stops, 2);
      expect(audio.played, [NotificationCue.callJoined]);
      sounds.updateCall(connected: false, deafened: false);
      expect(audio.played.last, NotificationCue.callLeft);
    },
  );

  test(
    'ring direction switches, outgoing category and mute settings are respected',
    () async {
      void ring() => sounds.updateCall(
        outgoingId: 'call',
        connected: false,
        deafened: false,
      );
      ring();
      sounds.updateCall(incomingId: 'other', connected: false, deafened: false);
      expect(audio.ringCues, [
        NotificationCue.outgoingCall,
        NotificationCue.incomingCall,
      ]);
      await preferences.update(
        preferences.value.copyWith(
          sounds: const SoundPreferences(outgoingCalls: false),
        ),
      );
      ring();
      expect(audio.stops, 1);
      expect(
        SoundPreferences.fromJson(
          preferences.value.sounds.toJson(),
        ).outgoingCalls,
        isFalse,
      );
      await preferences.update(const AppPreferences());
      expect(audio.ringCues.last, NotificationCue.outgoingCall);
      sounds.setDoNotDisturb(true);
      expect(audio.stops, 2);
      sounds.setDoNotDisturb(false);
      expect(audio.ringCues.last, NotificationCue.outgoingCall);
      sounds.updateCall(outgoingId: 'call', connected: false, deafened: true);
      expect(audio.stops, 3);
      expect(
        SoundPreferences.fromJson({'enabled': true}).outgoingCalls,
        isTrue,
      );
    },
  );

  test(
    'every notification tone and cue has a bundled PCM wave asset',
    () async {
      for (final tone in NotificationTone.values) {
        for (final cue in NotificationCue.values) {
          final bytes = await rootBundle.load(
            'assets/audio/notifications/${tone.name}-${cue.name}.wav',
          );
          expect(String.fromCharCodes(bytes.buffer.asUint8List(0, 4)), 'RIFF');
          expect(String.fromCharCodes(bytes.buffer.asUint8List(8, 4)), 'WAVE');
          expect(bytes.lengthInBytes, greaterThan(44));
        }
      }
    },
  );

  test('do not disturb suppresses messages and incoming ringing', () {
    sounds.setDoNotDisturb(true);
    sounds.message();
    sounds.updateCall(
      incomingId: 'incoming',
      connected: false,
      deafened: false,
    );
    expect(audio.played, isEmpty);
    expect(audio.rings, isEmpty);
    sounds.setDoNotDisturb(false);
    expect(audio.rings.length, 1);
    sounds.message();
    expect(audio.played, [NotificationCue.message]);
  });

  test(
    'message category, master mute, zero volume and deafen suppress audio',
    () async {
      sounds.message();
      expect(audio.played, [NotificationCue.message]);
      await preferences.update(
        preferences.value.copyWith(
          sounds: const SoundPreferences(messages: false),
        ),
      );
      sounds.message();
      await preferences.update(
        preferences.value.copyWith(
          sounds: const SoundPreferences(enabled: false),
        ),
      );
      sounds.message();
      await preferences.update(
        preferences.value.copyWith(sounds: const SoundPreferences(volume: 0)),
      );
      sounds.message();
      await preferences.update(const AppPreferences());
      sounds.updateCall(connected: false, deafened: true);
      sounds.message();
      expect(audio.played, [NotificationCue.message]);
      sounds.updateCall(connected: false, deafened: false);
      sounds.message();
      expect(audio.played.length, 2);
    },
  );

  test(
    'ringing is deduplicated, settings apply live, accept and reset stop it',
    () async {
      void ring([String? id = 'incoming']) =>
          sounds.updateCall(incomingId: id, connected: false, deafened: false);
      ring();
      ring();
      expect(audio.rings.length, 1);
      await preferences.update(
        preferences.value.copyWith(
          sounds: const SoundPreferences(
            volume: .25,
            tone: NotificationTone.soft,
          ),
        ),
      );
      expect(audio.rings.last, (tone: NotificationTone.soft, volume: .25));
      await preferences.update(
        preferences.value.copyWith(
          sounds: const SoundPreferences(enabled: false),
        ),
      );
      expect(audio.stops, 1);
      await preferences.update(const AppPreferences());
      expect(audio.rings.length, 3);
      ring(null);
      expect(audio.stops, 2);
      ring();
      sounds.reset();
      expect(audio.stops, 3);
    },
  );

  test(
    'call state changes play once; disabled call events stay silent',
    () async {
      sounds.updateCall(connected: true, deafened: false);
      sounds.updateCall(connected: true, deafened: false);
      sounds.updateCall(connected: false, deafened: false);
      expect(audio.played, [
        NotificationCue.callJoined,
        NotificationCue.callLeft,
      ]);
      await preferences.update(
        preferences.value.copyWith(
          sounds: const SoundPreferences(
            callEvents: false,
            incomingCalls: false,
          ),
        ),
      );
      sounds.updateCall(connected: true, deafened: false);
      sounds.updateCall(incomingId: 'call', connected: false, deafened: false);
      expect(audio.played.length, 2);
      expect(audio.rings, isEmpty);
    },
  );

  test(
    'failed audio does not fail notifications; preview reports failure',
    () async {
      audio.fail = true;
      sounds.message();
      expect(await sounds.preview(NotificationCue.message), false);
    },
  );

  test(
    'sound settings survive restart and theme reset/import without entering export',
    () async {
      const choice = SoundPreferences(
        messages: false,
        incomingCalls: false,
        volume: .25,
        tone: NotificationTone.bright,
      );
      final storage = FakePreferences();
      final repository = PreferencesRepository(storage);
      final model = PreferencesViewModel(repository);
      addTearDown(repository.dispose);
      addTearDown(model.dispose);
      await model.update((p) => p.copyWith(sounds: choice));
      await model.reset();
      expect(model.value.sounds, choice);
      expect(model.exportTheme(), isNot(contains('sounds')));
      await model.importTheme(model.exportTheme());
      expect(model.value.clearColors().sounds, choice);
      final reopened = PreferencesRepository(storage);
      addTearDown(reopened.dispose);
      await reopened.initialize();
      expect(reopened.value.sounds, choice);
      expect(reopened.value, model.value);
      expect(reopened.value.hashCode, model.value.hashCode);
    },
  );

  test('legacy and malformed files get defaults, volumes are bounded', () {
    expect(
      AppPreferences.fromJson({'version': 1}).sounds,
      const SoundPreferences(),
    );
    expect(
      SoundPreferences.fromJson({
        'enabled': 'false',
        'tone': 'unknown',
        'volume': double.nan,
      }),
      const SoundPreferences(),
    );
    expect(SoundPreferences.fromJson({'volume': 8}).volume, 1);
    expect(SoundPreferences.fromJson({'volume': -1}).volume, 0);
  });
}
