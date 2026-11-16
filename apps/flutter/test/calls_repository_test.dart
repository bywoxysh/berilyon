import 'dart:async';

import 'package:berilyon_flutter/data/models/stream_quality.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:berilyon_flutter/data/models/conversation.dart';
import 'package:berilyon_flutter/data/models/call.dart';
import 'package:berilyon_flutter/data/repositories/remote_calls_repository.dart';
import 'package:berilyon_flutter/data/repositories/media_preferences_repository.dart';
import 'package:berilyon_flutter/data/models/media_participant.dart';
import 'package:berilyon_flutter/data/services/berilyon_api_service.dart';

import 'support/fakes.dart';
import 'support/fake_preferences.dart';

void main() {
  late FakeTransport transport;
  late FakeMedia media;
  late RemoteCallsRepository calls;
  late int mediaCreated;
  setUp(() {
    transport = FakeTransport(callState: 'active');
    media = FakeMedia();
    mediaCreated = 0;
    calls = RemoteCallsRepository(
      BerilyonApiService(transport),
      () {
        mediaCreated++;
        return media;
      },
      me: 'me',
      onUnauthorized: () {},
    );
  });
  tearDown(() => calls.dispose());

  test(
    'outgoing direct call waits without media or microphone until answered',
    () async {
      transport.callState = 'ringing';
      await calls.start(Conversation.fromJson(conversationJson()));
      expect(calls.phase, 'ringing');
      expect(calls.active!.state, 'ringing');
      expect(mediaCreated, 0);
      expect(calls.microphone, isFalse);
      expect(calls.participants, isEmpty);
      expect(transport.posts.map((p) => p.path), [
        '/v1/conversations/c1/calls',
      ]);
      await calls.toggleMicrophone();
      await calls.toggleCamera();
      expect(mediaCreated, 0);
    },
  );

  test(
    'recipient acceptance connects once even with repeated active events',
    () async {
      transport.callState = 'ringing';
      media.waitForConnect = true;
      await calls.start(Conversation.fromJson(conversationJson()));
      void accepted() => calls.receive({
        'type': 'call.updated',
        'data': {'call': callJson('active')},
      });
      accepted();
      await settle();
      expect(calls.phase, 'joining');
      accepted();
      await settle();
      expect(mediaCreated, 1);
      expect(
        transport.posts.where((p) => p.path.endsWith('/media')),
        hasLength(1),
      );
      media.join.complete();
      await settle();
      expect(calls.phase, 'connected');
      await calls.leave();
    },
  );

  test(
    'active event before create response skips stale ringing and connects',
    () async {
      final response = Completer<Map<String, dynamic>>();
      transport.onPost = (path, body) {
        if (path.endsWith('/calls')) return response.future;
        return {
          'endpoint': 'wss://media.qubezone.com',
          'token': 'test',
          'expiresIn': 300,
        };
      };
      final starting = calls.start(Conversation.fromJson(conversationJson()));
      expect(calls.phase, 'calling');
      calls.receive({
        'type': 'call.updated',
        'data': {'call': callJson('active')},
      });
      response.complete({'call': callJson()});
      await starting;
      expect(calls.phase, 'connected');
      expect(mediaCreated, 1);
      await calls.leave();
    },
  );

  test('cancelled ringing cannot join on a late acceptance event', () async {
    transport.callState = 'ringing';
    await calls.start(Conversation.fromJson(conversationJson()));
    await calls.leave();
    calls.receive({
      'type': 'call.updated',
      'data': {'call': callJson('active')},
    });
    await settle();
    expect(calls.phase, 'idle');
    expect(mediaCreated, 0);
    expect(transport.posts.any((p) => p.path.endsWith('/leave')), isTrue);
  });

  test('rejected outgoing call returns idle without acquiring media', () async {
    transport.callState = 'ringing';
    await calls.start(Conversation.fromJson(conversationJson()));
    calls.receive({
      'type': 'call.updated',
      'data': {'call': callJson('ended')},
    });
    await settle();
    expect(calls.phase, 'idle');
    expect(calls.active, isNull);
    expect(mediaCreated, 0);
  });

  testWidgets('unanswered call expires after sixty seconds without media', (
    tester,
  ) async {
    transport.callState = 'ringing';
    await calls.start(Conversation.fromJson(conversationJson()));
    await tester.pump(const Duration(seconds: 61));
    await tester.pump();
    expect(calls.phase, 'idle');
    expect(mediaCreated, 0);
    expect(transport.posts.any((p) => p.path.endsWith('/leave')), isTrue);
  });

  test(
    'recovery joins an answered outgoing call after a missed websocket event',
    () async {
      transport.callState = 'ringing';
      await calls.start(Conversation.fromJson(conversationJson()));
      transport.onGet = (_) => {
        'calls': [callJson('active')],
      };
      await calls.recover();
      await settle();
      expect(calls.phase, 'connected');
      expect(mediaCreated, 1);
      await calls.leave();
    },
  );

  test(
    'a successful participant adjustment is saved for the next session',
    () async {
      final storage = FakePreferences();
      final preferences = MediaPreferencesRepository(storage);
      final service = FakeMedia()
        ..people = [
          MediaParticipant(
            id: 'friend',
            local: false,
            speaking: false,
            microphone: true,
            camera: false,
          ),
        ];
      final repository = RemoteCallsRepository(
        BerilyonApiService(transport),
        () => service,
        me: 'listener',
        onUnauthorized: () {},
        preferences: preferences,
      );
      addTearDown(repository.dispose);
      await repository.start(Conversation.fromJson(conversationJson()));
      await repository.setParticipantVolume('friend', .35);
      await repository.leave();
      final restarted = MediaPreferencesRepository(storage);
      await restarted.initialize();
      expect(restarted.volumes('listener')['friend'], .35);
      expect(restarted.volumes('another-listener'), isEmpty);
    },
  );

  test(
    'saved levels finish loading before a media service is constructed',
    () async {
      final read = Completer<String?>();
      final storage = FakePreferences()..onRead = () => read.future;
      final preferences = MediaPreferencesRepository(storage);
      var created = false;
      final repository = RemoteCallsRepository(
        BerilyonApiService(transport),
        () {
          created = true;
          expect(preferences.volumes('me')['friend'], .6);
          return FakeMedia();
        },
        me: 'me',
        onUnauthorized: () {},
        preferences: preferences,
      );
      addTearDown(repository.dispose);
      final joining = repository.start(
        Conversation.fromJson(conversationJson()),
      );
      await Future<void>.delayed(Duration.zero);
      expect(created, isFalse);
      read.complete('{"version":1,"volumes":{"me":{"friend":0.6}}}');
      await joining;
      expect(created, isTrue);
      await repository.leave();
    },
  );

  test(
    'failed media control can be retried and clears the old error',
    () async {
      final delayed = ControlledShareMedia();
      media = delayed;
      await calls.start(Conversation.fromJson(conversationJson()));
      final sharing = calls.toggleSharing(sourceId: 'screen:1');
      delayed.pending.completeError(StateError('capture failed'));
      await sharing;
      expect(calls.error, isNotNull);
      delayed.pending = Completer<void>()..complete();
      await calls.toggleSharing(sourceId: 'screen:1');
      expect(calls.error, isNull);
      expect(calls.sharing, isTrue);
    },
  );

  test('old capture failure cannot block or change a new call', () async {
    final oldMedia = ControlledShareMedia();
    media = oldMedia;
    await calls.start(Conversation.fromJson(conversationJson()));
    final oldToggle = calls.toggleSharing(sourceId: 'screen:1');
    await calls.leave();
    media = FakeMedia();
    await calls.start(Conversation.fromJson(conversationJson()));
    await calls.toggleCamera();
    expect(calls.camera, isTrue);
    oldMedia.pending.completeError(StateError('old permission failure'));
    await oldToggle;
    expect(calls.error, isNull);
    expect(calls.active, isNotNull);
  });

  test('accepted API state wins over an older ringing event', () async {
    final json = callJson()..['initiatorId'] = 'other';
    calls.receive({
      'type': 'call.ringing',
      'data': {'call': json},
    });
    await calls.accept(Call.fromJson(json));
    expect(calls.phase, 'connected');
    expect(calls.active!.state, 'active');
  });
  test(
    'joining an existing group accepts membership before requesting media',
    () async {
      transport.onPost = (path, body) async {
        if (path.endsWith('/media')) {
          return {
            'endpoint': 'wss://media.qubezone.com',
            'token': 'test',
            'expiresIn': 300,
          };
        }
        return {
          'call': callJson(path.endsWith('/accept') ? 'active' : 'ringing')
            ..['initiatorId'] = 'other',
        };
      };
      await calls.start(
        Conversation.fromJson(conversationJson()..['kind'] = 'group'),
      );
      expect(transport.posts.map((p) => p.path), [
        '/v1/conversations/c1/calls',
        '/v1/calls/call1/accept',
        '/v1/calls/call1/media',
      ]);
      expect(calls.phase, 'connected');
    },
  );
  test(
    'fast acceptance while media connects stays connected, never returns to ringing',
    () async {
      media.waitForConnect = true;
      final pending = calls.start(Conversation.fromJson(conversationJson()));
      await settle();
      calls.receive({
        'type': 'call.updated',
        'data': {'call': callJson('active')},
      });
      media.join.complete();
      await pending;
      expect(calls.phase, 'connected');
      expect(calls.active!.state, 'active');
    },
  );
  test(
    'ended event before create response prevents stale media join',
    () async {
      final response = Completer<Map<String, dynamic>>();
      transport.onPost = (_, _) => response.future;
      final pending = calls.start(Conversation.fromJson(conversationJson()));
      calls.receive({
        'type': 'call.updated',
        'data': {'call': callJson('ended')},
      });
      response.complete({'call': callJson()});
      await pending;
      expect(calls.phase, 'idle');
      expect(calls.active, isNull);
      expect(media.connected, isFalse);
    },
  );
  test(
    'leave during pending media connect releases tracks and ignores late success',
    () async {
      media.waitForConnect = true;
      final pending = calls.start(Conversation.fromJson(conversationJson()));
      await settle();
      await calls.leave();
      media.join.complete();
      await pending;
      expect(calls.phase, 'idle');
      expect(media.closed, isTrue);
      expect(calls.participants, isEmpty);
      expect(transport.posts.any((p) => p.path.endsWith('/leave')), isTrue);
    },
  );
  test(
    'terminal media disconnect closes local state and leaves server call',
    () async {
      await calls.start(Conversation.fromJson(conversationJson()));
      media.disconnect();
      await settle();
      expect(calls.phase, 'idle');
      expect(media.closed, isTrue);
      expect(calls.error, isNotNull);
    },
  );
  test('media errors remain visible after cleanup', () async {
    transport.onPost = (path, body) async {
      if (path.endsWith('/media')) {
        throw StateError('private token must not be shown');
      }
      return {'call': callJson('active')};
    };
    await calls.start(Conversation.fromJson(conversationJson()));
    expect(calls.phase, 'idle');
    expect(calls.error, isNotNull);
    expect(calls.error, isNot(contains('private')));
  });
  test('ended call never becomes incoming again on late ringing event', () {
    final ended = callJson('ended')..['initiatorId'] = 'other';
    final ringing = callJson()..['initiatorId'] = 'other';
    calls.receive({
      'type': 'call.updated',
      'data': {'call': ended},
    });
    calls.receive({
      'type': 'call.ringing',
      'data': {'call': ringing},
    });
    expect(calls.incoming, isNull);
  });
  test(
    'update guard remains active until local media teardown completes',
    () async {
      final closing = Completer<void>();
      media = DelayedCloseMedia(closing);
      await calls.start(Conversation.fromJson(conversationJson()));
      final leaving = calls.leave();
      await settle();
      expect(calls.active, isNull);
      expect(calls.mediaClosing, true);
      calls.receive({
        'type': 'call.updated',
        'data': {'call': callJson('ended')},
      });
      expect(calls.mediaClosing, true);
      closing.complete();
      await leaving;
      expect(calls.mediaClosing, false);
    },
  );
}

class DelayedCloseMedia extends FakeMedia {
  DelayedCloseMedia(this.closing);
  final Completer<void> closing;
  @override
  Future<void> close() async {
    await closing.future;
    await super.close();
  }
}

class ControlledShareMedia extends FakeMedia {
  Completer<void> pending = Completer<void>();
  @override
  Future<void> setSharing(
    bool enabled, {
    String? sourceId,
    StreamQualityPreset quality = StreamQualityPreset.fhd30,
  }) async {
    await pending.future;
    await super.setSharing(enabled, sourceId: sourceId, quality: quality);
  }
}
