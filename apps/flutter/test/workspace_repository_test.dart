import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:qubecord_flutter/core/config/service_config.dart';
import 'package:qubecord_flutter/core/network/api_problem.dart';
import 'package:qubecord_flutter/core/realtime/events_client.dart';
import 'package:qubecord_flutter/core/session/session_cookie.dart';
import 'package:qubecord_flutter/core/session/session_store.dart';
import 'package:qubecord_flutter/data/models/chat_message.dart';
import 'package:qubecord_flutter/data/repositories/remote_workspace_repository.dart';
import 'package:qubecord_flutter/data/services/qubecord_api_service.dart';

import 'support/fakes.dart';

void main() {
  late FakeTransport transport;
  late FakeSocket socket;
  late RemoteWorkspaceRepository repository;
  final notifications = <ChatMessage>[];
  var eventId = 0;
  void event(String type, Map<String, dynamic> data) => socket.emit({
    'version': 1,
    'id': 'e${eventId++}',
    'type': type,
    'data': data,
  });
  setUp(() async {
    notifications.clear();
    transport = FakeTransport();
    socket = FakeSocket();
    final config = ServiceConfig('https://qubezone.com');
    repository = RemoteWorkspaceRepository(
      QubeCordApiService(transport),
      EventsClient(
        config,
        SessionCookie(config.origin, MemorySessionStore()),
        factory: (_, _, _) => socket,
      ),
      onUnauthorized: () {},
      files: FakeFiles(),
      normalizeProfileImage: (_) async => 'test-profile',
      onPerson: (_) {},
      onMessageCreated: notifications.add,
    );
    await repository.initialize();
    await repository.select('c1');
  });
  tearDown(() => repository.dispose());
  test(
    'only new live messages notify, not history, edits or duplicate creates',
    () async {
      expect(notifications, isEmpty);
      final message = messageJson(id: 'notification-test');
      event('message.created', {'message': message});
      await settle();
      event('message.created', {'message': message});
      event('message.updated', {
        'message': {...message, 'text': 'Edited'},
      });
      await settle();
      expect(notifications.map((m) => m.id), ['notification-test']);
    },
  );
  test(
    'uncertain send retries use exact clientId, text and immutable attachments',
    () async {
      var attempts = 0;
      transport.onPost = (path, body) async {
        if (++attempts == 1) throw const ApiProblem(0, 'timeout');
        return {
          'message': messageJson(
            clientId: body['clientId'] as String,
            text: body['text'] as String,
          ),
        };
      };
      final files = <Attachment>[
        const Attachment(
          id: 'f1',
          name: 'image.png',
          size: 12,
          mime: 'image/png',
          url: '/v1/files/f1',
        ),
      ];
      expect(await repository.send('  Merhaba  ', files), isTrue);
      files.clear();
      await settle();
      final pending = repository.pending.single;
      expect(pending.failed, isTrue);
      expect(pending.attachments, hasLength(1));
      await repository.retry(pending.clientId);
      expect(transport.posts.length, 2);
      expect(transport.posts.first.body, transport.posts.last.body);
      expect(repository.pending, isEmpty);
      expect(repository.messages.single.text, 'Merhaba');
    },
  );
  test('own WebSocket event before HTTP completion is deduplicated', () async {
    final response = Completer<Map<String, dynamic>>();
    transport.onPost = (_, _) => response.future;
    await repository.send('test', []);
    await settle();
    final id = repository.pending.single.clientId;
    final message = messageJson(clientId: id, text: 'test');
    event('message.created', {'message': message});
    await settle();
    expect(repository.pending, isEmpty);
    response.complete({'message': message});
    await settle();
    expect(repository.messages, hasLength(1));
  });
  test(
    'late history cannot resurrect deleted messages or overwrite edits',
    () async {
      final response = Completer<Map<String, dynamic>>();
      transport.onGet = (_) => response.future;
      final loading = repository.select('c1');
      event('message.deleted', {'conversationId': 'c1', 'messageId': 'm1'});
      event('message.updated', {
        'message': messageJson(
          id: 'm2',
          text: 'edited',
          position: '9007199254740994',
        ),
      });
      await settle();
      response.complete({
        'items': [
          messageJson(),
          messageJson(id: 'm2', text: 'old', position: '9007199254740994'),
        ],
        'before': null,
      });
      await loading;
      expect(repository.messages.map((m) => m.text), ['edited']);
    },
  );
  test('messages sort by arbitrary precision positions', () async {
    event('message.created', {
      'message': messageJson(id: 'b', position: '9007199254740994'),
    });
    event('message.created', {
      'message': messageJson(id: 'a', position: '9007199254740993'),
    });
    await settle();
    expect(repository.messages.map((m) => m.id), ['a', 'b']);
  });
  test(
    'live message window is bounded and full history does not loop',
    () async {
      for (var i = 0; i < 1010; i++) {
        event('message.created', {
          'message': messageJson(id: 'm$i', position: '${i + 1}'),
        });
      }
      await settle();
      expect(repository.messages.length, 1000);
      expect(repository.messages.first.id, 'm10');
      expect(repository.before, isNull);
    },
  );
  test(
    'conversation removal immediately removes cached and pending content',
    () async {
      event('message.created', {'message': messageJson()});
      await settle();
      event('conversation.left', {'conversationId': 'c1'});
      await settle();
      expect(repository.selectedId, isNull);
      expect(repository.messages, isEmpty);
      expect(repository.pending, isEmpty);
    },
  );
  test('ready recovery refreshes call state as well as chat snapshots', () async {
    // A separate instance proves recovery is attached at the repository boundary.
    var recoveries = 0;
    final config = ServiceConfig('https://qubezone.com');
    final s = FakeSocket();
    final r = RemoteWorkspaceRepository(
      QubeCordApiService(FakeTransport()),
      EventsClient(
        config,
        SessionCookie(config.origin, MemorySessionStore()),
        factory: (_, _, _) => s,
      ),
      onUnauthorized: () {},
      files: FakeFiles(),
      normalizeProfileImage: (_) async => 'test-profile',
      onPerson: (_) {},
      onRecovered: () async {
        recoveries++;
      },
    );
    await r.initialize();
    s.emit({'type': 'ready', 'version': 1});
    await settle();
    expect(recoveries, 1);
    r.dispose();
  });
}
