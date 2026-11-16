import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:berilyon_flutter/core/config/service_config.dart';
import 'package:berilyon_flutter/core/network/api_problem.dart';
import 'package:berilyon_flutter/core/platform/user_clipboard_service.dart';
import 'package:berilyon_flutter/core/realtime/events_client.dart';
import 'package:berilyon_flutter/core/session/session_cookie.dart';
import 'package:berilyon_flutter/core/session/session_store.dart';
import 'package:berilyon_flutter/data/models/person.dart';
import 'package:berilyon_flutter/data/repositories/remote_workspace_repository.dart';
import 'package:berilyon_flutter/data/services/berilyon_api_service.dart';
import 'package:berilyon_flutter/features/chat/view_models/message_search_view_model.dart';
import 'package:berilyon_flutter/features/profile/view_models/person_profile_view_model.dart';

import 'support/fakes.dart';

class FakeClipboard extends UserClipboardService {
  String? copied;
  bool fail = false;
  @override
  Future<void> copy(String value) async {
    if (fail) throw StateError('Unavailable clipboard');
    copied = value;
  }
}

void main() {
  late FakeTransport transport;
  late FakeSocket socket;
  late FakeClipboard clipboard;
  late RemoteWorkspaceRepository repository;
  var unauthorized = 0;
  setUp(() async {
    transport = FakeTransport();
    socket = FakeSocket();
    clipboard = FakeClipboard();
    unauthorized = 0;
    final config = ServiceConfig('https://qubezone.com');
    repository = RemoteWorkspaceRepository(
      BerilyonApiService(transport),
      EventsClient(
        config,
        SessionCookie(config.origin, MemorySessionStore()),
        factory: (_, _, _) => socket,
      ),
      onUnauthorized: () => unauthorized++,
      files: FakeFiles(),
      normalizeProfileImage: (_) async => 'image',
      onPerson: (_) {},
      clipboard: clipboard,
    );
    await repository.initialize();
    await repository.select('c1');
  });
  tearDown(() => repository.dispose());

  test(
    'message search binds conversation and ignores an older response',
    () async {
      final old = Completer<Map<String, dynamic>>();
      final paths = <String>[];
      transport.onGet = (path) {
        paths.add(path);
        if (path.endsWith('old')) return old.future;
        return {
          'items': [
            messageJson(text: 'new'),
            messageJson(id: 'foreign', conversationId: 'c2'),
          ],
        };
      };
      final model = MessageSearchViewModel(repository, 'c1');
      addTearDown(model.dispose);
      final pending = model.search('old');
      await model.search('new');
      old.complete({
        'items': [messageJson(text: 'old')],
      });
      await pending;
      expect(model.results.single.text, 'new');
      expect(
        paths.every((p) => p.startsWith('/v1/conversations/c1/search?')),
        isTrue,
      );
      expect(() => model.results.clear(), throwsUnsupportedError);
    },
  );
  test(
    'invalid query clears previous results without sending requests',
    () async {
      transport.onGet = (_) async => throw StateError('No request expected');
      final model = MessageSearchViewModel(repository, 'c1');
      addTearDown(model.dispose);
      await model.search('a');
      expect(model.busy, isFalse);
      expect(model.error, contains('2–100'));
      expect(model.results, isEmpty);
    },
  );
  test('membership removal clears results and cancels a late search', () async {
    final response = Completer<Map<String, dynamic>>();
    transport.onGet = (_) => response.future;
    final model = MessageSearchViewModel(repository, 'c1');
    addTearDown(model.dispose);
    final pending = model.search('hello');
    socket.emit({
      'version': 1,
      'id': 'removed',
      'type': 'conversation.left',
      'data': {'conversationId': 'c1'},
    });
    await settle();
    response.complete({
      'items': [messageJson()],
    });
    await pending;
    expect(model.results, isEmpty);
    expect(model.error, contains('erişilemiyor'));
    expect(model.busy, isFalse);
  });
  test('search and invite 401 both expire the protected workspace', () async {
    transport.onGet = (_) async =>
        throw const ApiProblem(401, 'authentication_required');
    final model = MessageSearchViewModel(repository, 'c1');
    addTearDown(model.dispose);
    await model.search('hello');
    expect(unauthorized, 1);
    transport.onPost = (_, _) async =>
        throw const ApiProblem(401, 'authentication_required');
    await expectLater(
      repository.createInvite('c1'),
      throwsA(isA<ApiProblem>()),
    );
    expect(unauthorized, 2);
  });
  test('profile reloads bio and copies current public tag and ID', () async {
    final initial = Person.fromJson(personJson('other'));
    transport.onGet = (_) async => {
      'people': [
        {...personJson('other'), 'bio': 'Updated bio', 'tag': 'New#0007'},
      ],
    };
    final model = PersonProfileViewModel(repository, initial);
    addTearDown(model.dispose);
    await model.initialize();
    expect(model.person.bio, 'Updated bio');
    await model.copyTag();
    expect(clipboard.copied, 'New#0007');
    await model.copyId();
    expect(clipboard.copied, 'other');
    clipboard.fail = true;
    await model.copyTag();
    expect(model.notice, contains('kopyalanamadı'));
  });
  test('profile closed during loading ignores a late completion', () async {
    final response = Completer<Map<String, dynamic>>();
    transport.onGet = (_) => response.future;
    final model = PersonProfileViewModel(
      repository,
      Person.fromJson(personJson('other')),
    );
    final pending = model.initialize();
    model.dispose();
    response.complete({
      'people': [
        {...personJson('other'), 'bio': 'Late'},
      ],
    });
    await pending;
    expect(model.person.bio, isEmpty);
  });
}
