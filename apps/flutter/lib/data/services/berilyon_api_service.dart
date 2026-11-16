import 'dart:typed_data';

import '../../core/network/api_transport.dart';
import '../../core/network/api_problem.dart';
import '../models/person.dart';
import '../models/conversation.dart';
import '../models/chat_message.dart';
import '../models/call.dart';
import '../models/relationship.dart';
import '../models/user_presence.dart';

class BerilyonApiService {
  BerilyonApiService(this.transport);
  final ApiTransport transport;
  String _id(String id) => Uri.encodeComponent(id);
  Future<Person> login(String handle, String password) async => Person.fromJson(
    (await transport.post('/v1/auth/login', {
          'handle': handle,
          'password': password,
        }))['person']
        as Map<String, dynamic>,
  );

  /// Yeni hesap açar ve oturumu başlatır (giriş yanıtıyla aynı biçim).
  /// Sunucu sözleşmesi doğrulanmadı: `POST /v1/auth/register`
  /// `{handle, password, name?}` varsayıldı.
  Future<Person> register(
    String handle,
    String password, {
    String name = '',
  }) async => Person.fromJson(
    (await transport.post('/v1/auth/register', {
          'handle': handle,
          'password': password,
          if (name.isNotEmpty) 'name': name,
        }))['person']
        as Map<String, dynamic>,
  );
  Future<void> logout() async {
    await transport.post('/v1/auth/logout', {});
  }

  Future<Person> me() async => Person.fromJson(
    (await transport.get('/v1/me'))['person'] as Map<String, dynamic>,
  );
  Future<List<Person>> people(String query) async => _list(
    (await transport.get(
      '/v1/people?query=${Uri.encodeComponent(query)}',
    ))['people'],
    Person.fromJson,
  );
  Future<List<Conversation>> conversations() =>
      _pages('/v1/conversations', 'conversations', Conversation.fromJson);
  Future<Conversation> createConversation(
    String kind,
    List<String> memberIds, {
    String? name,
  }) async => Conversation.fromJson(
    (await transport.post('/v1/conversations', {
          'kind': kind,
          'memberIds': memberIds,
          'name': ?name,
        }))['conversation']
        as Map<String, dynamic>,
  );
  Future<MessagePage> messages(
    String id, {
    String? before,
  }) async => MessagePage.fromJson(
    await transport.get(
      '/v1/conversations/${_id(id)}/messages${before == null ? '' : '?before=${_id(before)}'}',
    ),
  );
  Future<ChatMessage> send(
    String id,
    String text,
    String clientId,
    List<String> attachments, {
    String? replyToId,
  }) async => ChatMessage.fromJson(
    (await transport.post('/v1/conversations/${_id(id)}/messages', {
          'text': text,
          'clientId': clientId,
          'replyToId': ?replyToId,
          if (attachments.isNotEmpty) 'attachmentIds': attachments,
        }))['message']
        as Map<String, dynamic>,
  );
  Future<Person> profile(Map<String, dynamic> input) async => Person.fromJson(
    (await transport.post('/v1/me/profile', input))['person']
        as Map<String, dynamic>,
  );
  Future<List<Relationship>> relationships() =>
      _pages('/v1/relationships', 'relationships', Relationship.fromJson);
  Future<Relationship> requestFriend(String id) async => Relationship.fromJson(
    (await transport.post('/v1/relationships', {
          'personId': id,
        }))['relationship']
        as Map<String, dynamic>,
  );
  Future<Relationship> acceptFriend(String id) async => Relationship.fromJson(
    (await transport.post(
          '/v1/relationships/${_id(id)}/accept',
          {},
        ))['relationship']
        as Map<String, dynamic>,
  );
  Future<Relationship> blockRelationship(String id) async =>
      Relationship.fromJson(
        (await transport.post(
              '/v1/relationships/${_id(id)}/block',
              {},
            ))['relationship']
            as Map<String, dynamic>,
      );
  Future<Relationship> blockPerson(String id) async => Relationship.fromJson(
    (await transport.post(
          '/v1/people/${_id(id)}/block',
          {},
        ))['relationship']
        as Map<String, dynamic>,
  );
  Future<void> removeRelationship(String id) async {
    await transport.post(
      '/v1/relationships/${_id(id)}/remove',
      {},
    );
  }
  Future<Conversation> groupProfile(
    String id,
    Map<String, dynamic> input,
  ) async => Conversation.fromJson(
    (await transport.post(
          '/v1/conversations/${_id(id)}/profile',
          input,
        ))['conversation']
        as Map<String, dynamic>,
  );
  Future<String> invite(String id) async =>
      (await transport.post(
            '/v1/conversations/${_id(id)}/invites',
            {},
          ))['token']
          as String;
  Future<Conversation> join(String token) async => Conversation.fromJson(
    (await transport.post('/v1/invites/join', {'token': token}))['conversation']
        as Map<String, dynamic>,
  );
  Future<Conversation> removeMember(String id, String personId) async =>
      Conversation.fromJson(
        (await transport.post('/v1/conversations/${_id(id)}/members/remove', {
              'personId': personId,
            }))['conversation']
            as Map<String, dynamic>,
      );
  Future<ChatMessage> editMessage(String id, String text) async =>
      ChatMessage.fromJson(
        (await transport.post('/v1/messages/${_id(id)}/edit', {
              'text': text,
            }))['message']
            as Map<String, dynamic>,
      );
  Future<void> deleteMessage(String id) async {
    await transport.post('/v1/messages/${_id(id)}/delete', {});
  }

  Future<List<ChatMessage>> search(String id, String query) async => _list(
    (await transport.get(
      '/v1/conversations/${_id(id)}/search?query=${Uri.encodeComponent(query)}',
    ))['items'],
    ChatMessage.fromJson,
  );
  Future<Set<String>> presence() async => Set<String>.unmodifiable(
    ((await transport.get('/v1/presence'))['online'] as List).cast<String>(),
  );
  Future<PresenceSnapshot> presenceSnapshot() async =>
      PresenceSnapshot.fromJson(await transport.get('/v1/presence'));
  Future<void> setPresence(UserPresence status) async {
    await transport.post('/v1/me/presence', {'status': status.name});
  }

  Future<void> activity(int inactiveForMs) async {
    await transport.post('/v1/me/activity', {'inactiveForMs': inactiveForMs});
  }

  Future<Attachment> upload(
    String id,
    String name,
    Uint8List bytes,
  ) async => Attachment.fromJson(
    (await transport.upload(
          '/v1/conversations/${_id(id)}/files?name=${Uri.encodeComponent(name)}',
          bytes,
        ))['attachment']
        as Map<String, dynamic>,
  );
  Future<List<Call>> calls() async =>
      _list((await transport.get('/v1/calls'))['calls'], Call.fromJson);
  Future<Call?> currentCall(String id) async {
    final j = (await transport.get(
      '/v1/conversations/${_id(id)}/call',
    ))['call'];
    return j == null ? null : Call.fromJson(j as Map<String, dynamic>);
  }

  Future<Call> startCall(String id) async =>
      _call('/v1/conversations/${_id(id)}/calls');
  Future<Call> acceptCall(String id) async =>
      _call('/v1/calls/${_id(id)}/accept');
  Future<Call> endCall(String id) async => _call('/v1/calls/${_id(id)}/end');
  Future<Call> _call(String path) async => Call.fromJson(
    (await transport.post(path, {}))['call'] as Map<String, dynamic>,
  );
  Future<void> leaveCall(String id) async {
    await transport.post('/v1/calls/${_id(id)}/leave', {});
  }

  Future<void> heartbeatCall(String id) async {
    await transport.post('/v1/calls/${_id(id)}/heartbeat', {});
  }

  Future<MediaAccess> media(String id) async => MediaAccess.fromJson(
    await transport.post('/v1/calls/${_id(id)}/media', {}),
  );
  Future<List<T>> _pages<T>(
    String path,
    String field,
    T Function(Map<String, dynamic>) decode,
  ) async {
    final items = <String, T>{};
    final seen = <String>{};
    String? before;
    do {
      final page = await transport.get(
        '$path${before == null ? '' : '?before=${_id(before)}'}',
      );
      for (final entry in page[field] as List) {
        final value = entry as Map<String, dynamic>;
        items[value['id'] as String] = decode(value);
      }
      before = page['before'] as String?;
      if (before != null && !seen.add(before)) {
        throw const ApiProblem(503, 'invalid_pagination');
      }
    } while (before != null);
    return List.unmodifiable(items.values);
  }

  List<T> _list<T>(Object? data, T Function(Map<String, dynamic>) decode) =>
      List.unmodifiable(
        (data as List).map((e) => decode(e as Map<String, dynamic>)),
      );
}
