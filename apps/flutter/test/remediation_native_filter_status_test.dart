import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:livekit_client/livekit_client.dart';
import 'package:berilyon_flutter/data/services/media/noise/voice_filter_native.dart';

class TrackStub extends Fake implements MediaStreamTrack {
  @override
  String get id => 'synthetic-microphone';
}

class RoomStub extends Fake implements Room {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('berilyon/voice_filter');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late WindowsVoiceFilter filter;
  setUp(() => filter = WindowsVoiceFilter());
  tearDown(() async {
    await filter.destroy();
    messenger.setMockMethodCallHandler(channel, null);
  });
  test(
    'attachment alone does not claim ready; callback status confirms it',
    () async {
      messenger.setMockMethodCallHandler(
        channel,
        (call) async => call.method == 'enable'
            ? {'attached': true, 'ready': false}
            : {
                'attached': true,
                'ready': true,
                'state': 'running',
                'successfulBlocks': 1,
              },
      );
      await filter.init(AudioProcessorOptions(track: TrackStub()));
      expect(filter.ready, isFalse);
      await filter.onPublish(RoomStub());
      expect(filter.ready, isTrue);
    },
  );
  test('failed processor attachment is rejected', () async {
    messenger.setMockMethodCallHandler(
      channel,
      (_) async => {'attached': false, 'ready': false},
    );
    await expectLater(
      filter.init(AudioProcessorOptions(track: TrackStub())),
      throwsA(isA<PlatformException>()),
    );
    expect(filter.ready, isFalse);
  });
  test(
    'unsupported callback format fails publication and releases ownership',
    () async {
      var disabled = false;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'disable') {
          disabled = true;
          return null;
        }
        return {
          'attached': true,
          'ready': false,
          'rate': 44100,
          'channels': 2,
          'state': 'fault',
          'failedBlocks': 1,
          'unsupportedFormats': 1,
          'error': 'Unsupported audio format',
        };
      });
      await filter.init(AudioProcessorOptions(track: TrackStub()));
      await expectLater(
        filter.onPublish(RoomStub()),
        throwsA(isA<PlatformException>()),
      );
      expect(disabled, isTrue);
      expect(filter.ready, isFalse);
    },
  );
  test(
    'status received after destruction cannot reactivate the old processor',
    () async {
      final status = Completer<Map<String, dynamic>>();
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'status') return status.future;
        return {'attached': true, 'ready': false};
      });
      await filter.init(AudioProcessorOptions(track: TrackStub()));
      final publishing = expectLater(
        filter.onPublish(RoomStub()),
        throwsA(
          isA<PlatformException>().having(
            (e) => e.code,
            'code',
            'filter_cancelled',
          ),
        ),
      );
      await Future<void>.delayed(Duration.zero);
      await filter.destroy();
      status.complete({
        'attached': true,
        'ready': true,
        'state': 'running',
        'successfulBlocks': 1,
      });
      await publishing;
      expect(filter.ready, isFalse);
    },
  );
}
