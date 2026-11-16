import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart' as rtc;
import 'package:livekit_client/livekit_client.dart';
import 'package:berilyon_flutter/data/services/media/participant_volume.dart';
import 'package:berilyon_flutter/features/calls/views/participant_volume_control.dart';

class _Track extends Fake implements RemoteAudioTrack {
  _Track(this.id);
  final String id;
  @override
  rtc.MediaStreamTrack get mediaStreamTrack => _RtcTrack(id);
}

class _RtcTrack extends Fake implements rtc.MediaStreamTrack {
  _RtcTrack(this.id);
  @override
  final String id;
  @override
  String get kind => 'audio';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'boost applies only to the chosen person and survives replacement',
    () async {
      final first = _Track('first'), other = _Track('other');
      var tracks = <String, List<RemoteAudioTrack>>{
        'alice': [first],
        'bob': [other],
      };
      final applied = <RemoteAudioTrack, double>{};
      final volumes = ParticipantVolumes(
        () => tracks,
        maximumVolume: 2,
        apply: (track, value) async => applied[track] = value,
      );
      await volumes.sync();
      await volumes.set('alice', 2);
      expect(applied[first], 2);
      expect(applied[other], 1);
      final replacement = _Track('replacement');
      tracks = {
        'alice': [replacement],
        'bob': [other],
      };
      await volumes.sync();
      expect(applied[replacement], 2);
      await expectLater(volumes.set('alice', 2.01), throwsArgumentError);
      expect(volumes.volume('alice'), 2);
      volumes.close();
    },
  );

  testWidgets('boost slider reaches 200 percent and resets to 100', (
    tester,
  ) async {
    var volume = 1.0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => ParticipantVolumeControl(
              volume: volume,
              maximumVolume: 2,
              onChanged: (value) async => setState(() => volume = value),
            ),
          ),
        ),
      ),
    );
    final slider = tester.widget<Slider>(find.byType(Slider));
    expect(slider.max, 2);
    slider.onChanged!(2);
    slider.onChangeEnd!(2);
    await tester.pump();
    expect(find.text('%200'), findsOneWidget);
    await tester.tap(find.byTooltip('Ses seviyesini %100 yap'));
    await tester.pump();
    expect(volume, 1);
    expect(find.text('%100'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test(
    'a subscription arriving during sync receives the saved volume',
    () async {
      final first = _Track('first'), replacement = _Track('replacement');
      var tracks = <String, List<RemoteAudioTrack>>{};
      final pending = Completer<void>();
      final applied = <RemoteAudioTrack, double>{};
      final volumes = ParticipantVolumes(
        () => tracks,
        apply: (track, value) async {
          if (identical(track, first)) await pending.future;
          applied[track] = value;
        },
      );
      await volumes.set('alice', .4);
      tracks = {
        'alice': [first],
      };
      final syncing = volumes.sync();
      await Future<void>.delayed(Duration.zero);
      tracks = {
        'alice': [replacement],
      };
      final resync = volumes.sync();
      pending.complete();
      await Future.wait([syncing, resync]);
      expect(applied[replacement], .4);
      volumes.close();
    },
  );
  test(
    'native adapter changes only the requested remote audio track',
    () async {
      final calls = <MethodCall>[];
      const channel = MethodChannel('FlutterWebRTC.Method');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            calls.add(call);
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );
      await setRemoteVoiceVolume(_Track('friend-a'), .35);
      final volumeCall = calls
          .where((call) => call.method == 'setVolume')
          .single;
      expect(volumeCall.arguments['trackId'], 'friend-a');
      expect(volumeCall.arguments['volume'], .35);
    },
  );

  test(
    'independent levels survive track replacement and zero means mute',
    () async {
      final a = _Track('a'), b = _Track('b');
      var tracks = <String, List<RemoteAudioTrack>>{
        'alice': [a],
        'bob': [b],
      };
      final applied = <RemoteAudioTrack, double>{};
      final volumes = ParticipantVolumes(
        () => tracks,
        apply: (track, value) async {
          applied[track] = value;
        },
      );
      await volumes.sync();
      await volumes.set('alice', .4);
      expect(applied[a], .4);
      expect(applied[b], 1);
      await volumes.set('bob', 0);
      expect(applied[b], 0);
      expect(volumes.volume('alice'), .4);
      tracks = {};
      await volumes.sync();
      final replacement = _Track('a-new');
      tracks = {
        'alice': [replacement],
        'bob': [b],
      };
      await volumes.sync();
      expect(applied[replacement], .4);
      expect(applied[b], 0);
      await volumes.set('alice', 1);
      expect(applied[replacement], 1);
      volumes.close();
    },
  );

  test('failed changes roll back and later changes still work', () async {
    final a = _Track('a');
    var fail = true;
    final values = <double>[];
    final volumes = ParticipantVolumes(
      () => {
        'alice': [a],
      },
      apply: (_, value) async {
        if (fail && value == .2) throw StateError('device failed');
        values.add(value);
      },
    );
    await expectLater(volumes.set('alice', .2), throwsStateError);
    expect(volumes.volume('alice'), 1);
    expect(values.last, 1);
    fail = false;
    await volumes.set('alice', .2);
    expect(volumes.volume('alice'), .2);
    for (final value in [double.nan, double.infinity, -.1, 1.1]) {
      await expectLater(volumes.set('alice', value), throwsArgumentError);
    }
    volumes.close();
  });

  test(
    'leaving while an adjustment is pending discards queued changes',
    () async {
      final pending = Completer<void>();
      var count = 0;
      final volumes = ParticipantVolumes(
        () => {
          'alice': [_Track('a')],
        },
        apply: (_, _) async {
          count++;
          await pending.future;
        },
      );
      final first = volumes.set('alice', .3);
      await Future<void>.delayed(Duration.zero);
      final second = volumes.set('alice', .6);
      volumes.close();
      pending.complete();
      await Future.wait([first, second]);
      expect(count, 1);
      expect(volumes.volume('alice'), 1);
    },
  );

  testWidgets('slider adjusts local volume and reset returns to 100 percent', (
    tester,
  ) async {
    var volume = 1.0;
    final applied = <double>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => ParticipantVolumeControl(
              volume: volume,
              onChanged: (value) async {
                applied.add(value);
                setState(() => volume = value);
              },
            ),
          ),
        ),
      ),
    );
    final slider = tester.widget<Slider>(find.byType(Slider));
    slider.onChanged!(.25);
    slider.onChangeEnd!(.25);
    await tester.pump();
    expect(find.text('%25'), findsOneWidget);
    await tester.tap(find.byTooltip('Ses seviyesini %100 yap'));
    await tester.pump();
    expect(applied, [.25, 1]);
    expect(find.text('%100'), findsOneWidget);
  });
}
