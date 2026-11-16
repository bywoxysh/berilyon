import 'dart:async';
import 'package:berilyon_flutter/data/models/chat_message.dart';
import 'package:berilyon_flutter/core/network/api_problem.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:berilyon_flutter/core/config/service_config.dart';
import 'package:berilyon_flutter/core/realtime/events_client.dart';
import 'package:berilyon_flutter/core/session/session_cookie.dart';
import 'package:berilyon_flutter/core/session/session_store.dart';
import 'package:berilyon_flutter/data/repositories/remote_workspace_repository.dart';
import 'package:berilyon_flutter/data/services/berilyon_api_service.dart';
import 'support/fakes.dart';

void main() {
  late FakeTransport transport;
  late FakeSocket socket;
  late RemoteWorkspaceRepository repo;
  int seq = 0;
  void emit(String type, Map<String, dynamic> data) => socket.emit({
    'version': 1,
    'id': 'audit-${seq++}',
    'type': type,
    'data': data,
  });
  setUp(() async {
    transport = FakeTransport();
    socket = FakeSocket();
    final config = ServiceConfig('https://qubezone.com');
    repo = RemoteWorkspaceRepository(
      BerilyonApiService(transport),
      EventsClient(
        config,
        SessionCookie(config.origin, MemorySessionStore()),
        factory: (_, _, _) => socket,
      ),
      onUnauthorized: () {},
      files: FakeFiles(),
      normalizeProfileImage: (_) async => 'synthetic',
      onPerson: (_) {},
    );
    await repo.initialize();
    await repo.select('c1');
  });
  tearDown(() => repo.dispose());
  test(
    'reply preview follows target edits and deletion and rejects late stale quotes',
    () async {
      emit('message.created', {
        'message': messageJson(id: 'root', text: 'original')
          ..['revision'] = '1',
      });
      emit('message.created', {
        'message': messageJson(id: 'reply', position: '2')
          ..addAll({
            'revision': '1',
            'replyToId': 'root',
            'reply': {'id': 'root', 'authorId': 'me', 'text': 'original'},
          }),
      });
      await settle();
      emit('message.updated', {
        'message': messageJson(id: 'root', text: 'edited')..['revision'] = '2',
      });
      await settle();
      expect(
        repo.messages.firstWhere((m) => m.id == 'reply').reply!.text,
        'edited',
      );
      emit('message.deleted', {'conversationId': 'c1', 'messageId': 'root'});
      await settle();
      expect(repo.messages.single.reply, isNull);
      expect(repo.messages.single.replyToId, 'root');
      emit('message.updated', {
        'message': messageJson(id: 'reply', text: 'new reply', position: '2')
          ..addAll({
            'revision': '2',
            'replyToId': 'root',
            'reply': {'id': 'root', 'authorId': 'me', 'text': 'stale'},
          }),
      });
      await settle();
      expect(repo.messages.single.reply, isNull);
    },
  );
  test(
    'snapshot clears an offline-deleted quote outside the cached page without changing reply revision',
    () async {
      emit('message.created', {
        'message': messageJson(id: 'reply', position: '2')
          ..addAll({
            'revision': '1',
            'replyToId': 'not-cached',
            'reply': {'id': 'not-cached', 'authorId': 'me', 'text': 'old'},
          }),
      });
      await settle();
      transport.onGet = (_) => {
        'items': [
          messageJson(id: 'reply', position: '2')..addAll({
            'revision': '1',
            'replyToId': 'not-cached',
            'reply': null,
          }),
        ],
        'before': null,
      };
      await repo.select('c1');
      expect(repo.messages.single.reply, isNull);
    },
  );
  test(
    'retry preserves reply target, client ID and pending timestamp',
    () async {
      transport.onPost = (_, _) => throw const ApiProblem(503, 'service_error');
      await repo.send(
        'reply',
        [],
        reply: const MessageReply(
          id: 'root',
          authorId: 'other',
          text: 'original',
        ),
      );
      await settle();
      final pending = repo.pending.single;
      expect(pending.failed, isTrue);
      await repo.retry(pending.clientId);
      expect(transport.posts, hasLength(2));
      expect(transport.posts[0].body, transport.posts[1].body);
      expect(transport.posts[1].body['replyToId'], 'root');
      expect(repo.pending.single.createdAt, pending.createdAt);
    },
  );
  test(
    'AUD-F01 recovery must remove a cached message absent from complete authoritative history',
    () async {
      emit('message.created', {'message': messageJson()});
      await settle();
      expect(repo.messages, hasLength(1));
      // Default fake now returns an empty complete history, modelling deletion while disconnected.
      await repo.refresh();
      expect(
        repo.messages,
        isEmpty,
        reason:
            'A complete empty server snapshot must remove stale cached messages',
      );
    },
  );
  test(
    'AUD-F02 delayed send HTTP response must not resurrect a message already deleted over WS',
    () async {
      final response = Completer<Map<String, dynamic>>();
      transport.onPost = (_, _) => response.future;
      await repo.send('synthetic', []);
      await settle();
      final clientId = repo.pending.single.clientId;
      final msg = messageJson(clientId: clientId, text: 'synthetic');
      emit('message.created', {'message': msg});
      await settle();
      emit('message.deleted', {'conversationId': 'c1', 'messageId': 'm1'});
      await settle();
      expect(repo.messages, isEmpty);
      response.complete({'message': msg});
      await settle();
      await settle();
      expect(
        repo.messages,
        isEmpty,
        reason: 'The HTTP acknowledgement predates the deletion event',
      );
    },
  );
  test(
    'AUD-F03 a late older event must not overwrite newer edited message content',
    () async {
      final newer = messageJson(text: 'newer')
        ..['editedAt'] = '2026-11-14T20:00:02Z';
      final older = messageJson(text: 'older')
        ..['editedAt'] = '2026-11-14T20:00:01Z';
      emit('message.updated', {'message': newer});
      await settle();
      emit('message.updated', {'message': older});
      await settle();
      expect(
        repo.messages.single.text,
        'newer',
        reason: 'Out-of-order delivery must not regress persisted edit state',
      );
    },
  );
  test(
    'AUD-F05 valid Unicode scalar count must match server message limit',
    () async {
      final text = List.filled(2001, '😀').join();
      expect(text.runes.length, 2001);
      expect(text.length, 4002);
      final accepted = await repo.send(text, []);
      expect(
        accepted,
        isTrue,
        reason: 'The Rust API permits up to 4000 Unicode scalar values',
      );
    },
  );
  test(
    'deleted message cannot be resurrected by a late created or edited event',
    () async {
      emit('message.created', {'message': messageJson()});
      await settle();
      emit('message.deleted', {'conversationId': 'c1', 'messageId': 'm1'});
      await settle();
      emit('message.created', {'message': messageJson()});
      await settle();
      emit('message.updated', {'message': messageJson(text: 'late')});
      await settle();
      expect(repo.messages, isEmpty);
    },
  );
  test('same timestamp edits are ordered by server revision', () async {
    emit('message.updated', {
      'message': messageJson(text: 'older')
        ..addAll({'editedAt': '2026-11-14T20:00:02Z', 'revision': '2'}),
    });
    await settle();
    emit('message.updated', {
      'message': messageJson(text: 'newer')
        ..addAll({'editedAt': '2026-11-14T20:00:02Z', 'revision': '3'}),
    });
    await settle();
    emit('message.created', {
      'message': messageJson(text: 'original')..['revision'] = '1',
    });
    await settle();
    expect(repo.messages.single.text, 'newer');
  });
  test(
    'a newer snapshot revision can supersede an older in-flight event',
    () async {
      final response = Completer<Map<String, dynamic>>();
      transport.onGet = (_) => response.future;
      final loading = repo.select('c1');
      emit('message.updated', {
        'message': messageJson(text: 'event')..['revision'] = '2',
      });
      await settle();
      response.complete({
        'items': [messageJson(text: 'snapshot')..['revision'] = '3'],
        'before': null,
      });
      await loading;
      expect(repo.messages.single.text, 'snapshot');
    },
  );
  test(
    'latest history reconciles deletions within its page and preserves older pages',
    () async {
      for (var i = 1; i <= 80; i++) {
        emit('message.created', {
          'message': messageJson(id: 'm$i', position: '$i'),
        });
      }
      await settle();
      transport.onGet = (path) async {
        if (path.contains('/messages')) {
          return {
            'items': [
              for (var i = 31; i <= 80; i++)
                if (i != 50) messageJson(id: 'm$i', position: '$i'),
            ],
            'before': '31',
          };
        }
        throw StateError(path);
      };
      await repo.select('c1');
      expect(repo.messages.any((m) => m.id == 'm50'), isFalse);
      expect(repo.messages.any((m) => m.id == 'm1'), isTrue);
    },
  );
  test(
    'AUD-F04 stale selected conversation changes must not reset another history request busy flag',
    () async {
      final first = Completer<Map<String, dynamic>>();
      final second = Completer<Map<String, dynamic>>();
      transport.onGet = (path) {
        if (path.contains('/c1/messages')) return first.future;
        if (path.contains('/c2/messages')) return second.future;
        throw StateError(path);
      };
      final a = repo.select('c1');
      final b = repo.select('c2');
      first.complete({'items': [], 'before': null});
      await a;
      second.complete({'items': [], 'before': null});
      await b;
      expect(repo.selectedId, 'c2');
    },
  );
}
