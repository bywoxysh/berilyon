import 'dart:async';
import 'package:flutter/services.dart';
import 'package:berilyon_flutter/data/services/media/noise/microphone_control.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:livekit_client/livekit_client.dart';
import 'package:berilyon_flutter/data/services/media/noise/voice_filter_native.dart';

class _Track extends Fake implements MediaStreamTrack {
  _Track(this.id);
  @override
  final String id;
}

class _Room extends Fake implements Room {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('berilyon/voice_filter');
  test('restart releases old ownership and destroy is idempotent', () async {
    final calls = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          final args = call.arguments;
          if (call.method == 'enable') {
            expect(args['strong'], isFalse);
            calls.add('enable:${args['trackId']}');
          } else {
            calls.add('${call.method}:$args');
          }
          return call.method == 'enable'
              ? {'attached': true, 'ready': false}
              : null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );
    final processor = WindowsVoiceFilter();
    await processor.init(AudioProcessorOptions(track: _Track('first')));
    expect(
      processor.processedTrack,
      isNull,
    ); // Native processor works in-place.
    await processor.restart(AudioProcessorOptions(track: _Track('second')));
    await processor.destroy();
    await processor.destroy();
    expect(calls, [
      'enable:first',
      'disable:first',
      'enable:second',
      'disable:second',
    ]);
  });
  test('strong profile reaches the native capture processor', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'enable') {
            expect(call.arguments, {'trackId': 'strong-mic', 'strong': true});
            return {'attached': true, 'ready': true};
          }
          expect(call.arguments, 'strong-mic');
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );
    final processor = WindowsVoiceFilter(strong: true);
    await processor.init(AudioProcessorOptions(track: _Track('strong-mic')));
    expect(processor.ready, isTrue);
    await processor.destroy();
  });
  test(
    'microphone operations stay ordered and recover after failure',
    () async {
      final room = _Room();
      final first = Completer<void>();
      final order = <String>[];
      final failed = serializeMicrophoneUpdate(room, () async {
        order.add('mute');
        await first.future;
        throw StateError('device disconnected');
      });
      final recovered = serializeMicrophoneUpdate(room, () async {
        order.add('new microphone');
      });
      final expectation = expectLater(failed, throwsStateError);
      await Future<void>.delayed(Duration.zero);
      expect(order, ['mute']);
      first.complete();
      await expectation;
      await recovered;
      expect(order, ['mute', 'new microphone']);
    },
  );
  test(
    'native startup failure propagates without publishing a raw track',
    () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            channel,
            (_) async => throw PlatformException(code: 'unavailable'),
          );
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );
      final processor = WindowsVoiceFilter();
      await expectLater(
        processor.init(AudioProcessorOptions(track: _Track('failed'))),
        throwsA(isA<PlatformException>()),
      );
      await processor.destroy();
    },
  );
}
