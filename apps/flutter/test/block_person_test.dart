import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:berilyon_flutter/core/config/service_config.dart';
import 'package:berilyon_flutter/core/realtime/events_client.dart';
import 'package:berilyon_flutter/core/session/session_cookie.dart';
import 'package:berilyon_flutter/core/session/session_store.dart';
import 'package:berilyon_flutter/data/models/person.dart';
import 'package:berilyon_flutter/data/repositories/remote_workspace_repository.dart';
import 'package:berilyon_flutter/data/services/berilyon_api_service.dart';
import 'package:berilyon_flutter/features/chat/view_models/workspace_view_model.dart';
import 'package:berilyon_flutter/features/profile/view_models/person_profile_view_model.dart';
import 'package:berilyon_flutter/features/profile/views/person_profile_dialog.dart';
import 'package:berilyon_flutter/ui/core/theme/app_theme.dart';
import 'support/fakes.dart';

const mePerson = Person(
  id: 'me',
  handle: 'me',
  username: 'me',
  discriminator: '0001',
  tag: 'me#0001',
  name: 'Ben',
);

const otherPerson = Person(
  id: 'other-user',
  handle: 'other',
  username: 'other',
  discriminator: '0002',
  tag: 'other#0002',
  name: 'Diğer Kullanıcı',
);

RemoteWorkspaceRepository _createRepo(FakeTransport transport) {
  final config = ServiceConfig('https://qubezone.com');
  return RemoteWorkspaceRepository(
    BerilyonApiService(transport),
    EventsClient(
      config,
      SessionCookie(config.origin, MemorySessionStore()),
      factory: (_, _, _) => FakeSocket(),
    ),
    onUnauthorized: () {},
    files: FakeFiles(),
    normalizeProfileImage: (_) async => 'test-image',
    onPerson: (_) {},
  );
}

void main() {
  test('RemoteWorkspaceRepository blocks person and updates relationships', () async {
    final transport = FakeTransport();
    final relationships = <Map<String, dynamic>>[];
    transport.onGet = (path) async {
      if (path == '/v1/relationships') return {'relationships': relationships};
      if (path == '/v1/conversations') return {'conversations': []};
      if (path == '/v1/presence') return {'online': []};
      return {'items': [], 'before': null};
    };
    transport.onPost = (path, body) async {
      if (path.contains('/block')) {
        final rel = {
          'id': 'r1',
          'from': personJson('me'),
          'to': personJson(otherPerson.id),
          'state': 'blocked',
        };
        relationships.add(rel);
        return {'relationship': rel};
      }
      return {};
    };

    final repo = _createRepo(transport);
    addTearDown(repo.dispose);

    await repo.blockPerson(otherPerson.id);
    expect(
      transport.posts.any((p) => p.path == '/v1/people/${otherPerson.id}/block'),
      isTrue,
    );
    expect(repo.relationships.any((r) => r.state == 'blocked'), isTrue);
  });

  test('WorkspaceViewModel tracks blocked state', () async {
    final transport = FakeTransport();
    final relationships = <Map<String, dynamic>>[];
    transport.onGet = (path) async {
      if (path == '/v1/relationships') return {'relationships': relationships};
      if (path == '/v1/conversations') return {'conversations': []};
      if (path == '/v1/presence') return {'online': []};
      return {'items': [], 'before': null};
    };
    transport.onPost = (path, body) async {
      if (path.contains('/block')) {
        final rel = {
          'id': 'r1',
          'from': personJson('me'),
          'to': personJson(otherPerson.id),
          'state': 'blocked',
        };
        relationships.add(rel);
        return {'relationship': rel};
      }
      return {};
    };

    final repo = _createRepo(transport);
    addTearDown(repo.dispose);
    final vm = WorkspaceViewModel(repo);
    addTearDown(vm.dispose);

    expect(vm.isBlocked('me', otherPerson.id), isFalse);
    await vm.blockPerson(otherPerson.id);
    expect(vm.isBlocked('me', otherPerson.id), isTrue);
  });

  testWidgets('PersonProfileDialog has Kişiyi Engelle button and confirms', (tester) async {
    final transport = FakeTransport();
    final repo = _createRepo(transport);
    addTearDown(repo.dispose);

    final profileVm = PersonProfileViewModel(repo, otherPerson);
    addTearDown(profileVm.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(Brightness.dark),
        home: Scaffold(
          body: PersonProfileDialog(model: profileVm),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Kişiyi Engelle'), findsOneWidget);
    await tester.tap(find.text('Kişiyi Engelle'));
    await tester.pumpAndSettle();

    expect(find.text('Kullanıcıyı Engelle'), findsOneWidget);
    expect(find.text('Engelle'), findsOneWidget);

    await tester.tap(find.text('Engelle'));
    await tester.pumpAndSettle();

    expect(
      transport.posts.any((p) => p.path == '/v1/people/${otherPerson.id}/block'),
      isTrue,
    );
  });
}
