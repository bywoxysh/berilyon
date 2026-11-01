import 'dart:async';
import 'dart:ui' as ui;
import 'dart:typed_data';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:qubecord_flutter/features/groups/views/create_group_dialog.dart';
import 'package:qubecord_flutter/core/config/service_config.dart';
import 'package:qubecord_flutter/core/network/api_problem.dart';
import 'package:qubecord_flutter/core/realtime/events_client.dart';
import 'package:qubecord_flutter/core/session/session_cookie.dart';
import 'package:qubecord_flutter/core/session/session_store.dart';
import 'package:qubecord_flutter/data/models/person.dart';
import 'package:qubecord_flutter/data/repositories/remote_workspace_repository.dart';
import 'package:qubecord_flutter/data/services/qubecord_api_service.dart';
import 'package:qubecord_flutter/data/services/profile_image_service.dart';
import 'package:qubecord_flutter/features/profile/view_models/profile_view_model.dart';
import 'package:qubecord_flutter/features/groups/view_models/create_group_view_model.dart';
import 'package:qubecord_flutter/features/chat/view_models/people_search_view_model.dart';

import 'support/fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeTransport transport;
  late RemoteWorkspaceRepository repository;
  late ProfileViewModel profile;
  var unauthorized = 0;
  setUp(() {
    transport = FakeTransport();
    final config = ServiceConfig('https://qubezone.com');
    repository = RemoteWorkspaceRepository(
      QubeCordApiService(transport),
      EventsClient(
        config,
        SessionCookie(config.origin, MemorySessionStore()),
        factory: (_, _, _) => FakeSocket(),
      ),
      onUnauthorized: () => unauthorized++,
      files: FakeFiles(),
      normalizeProfileImage: (_) async => 'test-image',
      onPerson: (_) {},
    );
    profile = ProfileViewModel(repository, Person.fromJson(personJson()));
    unauthorized = 0;
  });
  tearDown(() {
    profile.dispose();
    repository.dispose();
  });
  test(
    'invalid profile is rejected locally; valid public tag preserves leading zeroes',
    () async {
      expect(
        await profile.save(
          name: '',
          bio: '',
          username: 'bad#',
          discriminator: '1',
        ),
        isFalse,
      );
      expect(transport.posts, isEmpty);
      transport.onPost = (path, body) async => {'person': personJson()};
      expect(
        await profile.save(
          name: 'Yeni ad',
          bio: 'Merhaba',
          username: 'tester',
          discriminator: '0007',
        ),
        isTrue,
      );
      expect(transport.posts.single.body['discriminator'], '0007');
      expect(transport.posts.single.body, isNot(contains('avatar')));
    },
  );
  test(
    'profile collision stays visible and is not reported as saved',
    () async {
      transport.onPost = (_, _) async =>
          throw const ApiProblem(409, 'user_tag_taken');
      expect(
        await profile.save(
          name: 'Tester',
          bio: '',
          username: 'tester',
          discriminator: '0001',
        ),
        isFalse,
      );
      expect(profile.error, contains('kullanılıyor'));
    },
  );
  test('protected profile and lookup 401 expire the session', () async {
    transport.onPost = (_, _) async =>
        throw const ApiProblem(401, 'authentication_required');
    await profile.save(
      name: 'Tester',
      bio: '',
      username: 'tester',
      discriminator: '0001',
    );
    expect(unauthorized, 1);
    transport.onGet = (_) async =>
        throw const ApiProblem(401, 'authentication_required');
    await expectLater(
      repository.findPeople('tester'),
      throwsA(isA<ApiProblem>()),
    );
    expect(unauthorized, 2);
  });
  test('older search response cannot replace a newer query', () async {
    final first = Completer<Map<String, dynamic>>();
    transport.onGet = (path) => path.endsWith('first')
        ? first.future
        : Future.value({
            'people': [personJson('second')],
          });
    final search = PeopleSearchViewModel(repository);
    addTearDown(search.dispose);
    final pending = search.search('first');
    await search.search('second');
    first.complete({
      'people': [personJson('first')],
    });
    await pending;
    expect(search.results.single.id, 'second');
    expect(search.busy, isFalse);
  });
  test(
    'creating a group validates a name and supports inviting members later',
    () async {
      final model = CreateGroupViewModel(repository, 'me');
      addTearDown(model.dispose);
      expect(await model.create('  '), isNull);
      expect(transport.posts, isEmpty);
      transport.onPost = (_, _) async => {
        'conversation': {
          ...conversationJson(),
          'kind': 'group',
          'name': 'Takım',
        },
      };
      transport.onGet = (_) async => {'items': [], 'before': null};
      final c = await model.create(' Takım ');
      expect(c!.kind, 'group');
      expect(transport.posts.single.body, {
        'kind': 'group',
        'memberIds': [],
        'name': 'Takım',
      });
    },
  );
  test('a late snapshot cannot erase a newly created group', () async {
    final snapshot = Completer<Map<String, dynamic>>();
    transport.onGet = (path) async {
      if (path == '/v1/conversations') return snapshot.future;
      if (path == '/v1/relationships') return {'relationships': []};
      if (path == '/v1/presence') return {'online': []};
      return {'items': [], 'before': null};
    };
    transport.onPost = (_, _) async => {
      'conversation': {
        ...conversationJson('new-group'),
        'kind': 'group',
        'name': 'Takım',
      },
    };
    final pending = repository.refresh();
    await repository.create('group', [], name: 'Takım');
    snapshot.complete({'conversations': []});
    await pending;
    expect(repository.conversations.single.id, 'new-group');
    expect(repository.selectedId, 'new-group');
  });
  test('successful friendship survives a failed follow-up refresh', () async {
    transport.onPost = (_, _) async => {
      'relationship': {
        'id': 'r1',
        'from': personJson(),
        'to': personJson('other'),
        'state': 'accepted',
      },
    };
    transport.onGet = (_) async => throw const ApiProblem(503, 'unavailable');
    await repository.requestFriend('other');
    expect(repository.relationships.single.state, 'accepted');
  });
  test('new and failed searches do not leave old people actionable', () async {
    final search = PeopleSearchViewModel(repository);
    addTearDown(search.dispose);
    transport.onGet = (_) async => {
      'people': [personJson('old')],
    };
    await search.search('old');
    final pending = Completer<Map<String, dynamic>>();
    transport.onGet = (_) => pending.future;
    final next = search.search('new');
    expect(search.results, isEmpty);
    pending.completeError(const ApiProblem(503, 'unavailable'));
    await next;
    expect(search.results, isEmpty);
    expect(search.error, isNotNull);
    await search.search('x' * 38);
    expect(search.busy, isFalse);
    expect(search.error, contains('37'));
  });
  testWidgets('group can be created on a narrow screen with keyboard open', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 640);
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = const FakeViewPadding(bottom: 280);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    final model = CreateGroupViewModel(repository, 'me');
    addTearDown(model.dispose);
    transport.onPost = (_, _) async => {
      'conversation': {...conversationJson(), 'kind': 'group', 'name': 'Takım'},
    };
    transport.onGet = (_) async => {'items': [], 'before': null};
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => CreateGroupDialog(model: model),
              ),
              child: const Text('Aç'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Aç'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Takım');
    await tester.tap(find.text('Oluştur'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(CreateGroupDialog), findsNothing);
    expect(repository.conversations.single.kind, 'group');
  });
  test('profile image rejects oversized and corrupt inputs safely', () async {
    const processor = ProfileImageService();
    await expectLater(
      processor.normalize(Uint8List(1048577)),
      throwsA(isA<ApiProblem>()),
    );
    await expectLater(
      processor.normalize(Uint8List.fromList([1, 2, 3])),
      throwsA(isA<ApiProblem>()),
    );
  });
  test(
    'profile image is bounded, re-encoded as PNG and keeps its aspect ratio',
    () async {
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      canvas.drawRect(
        const ui.Rect.fromLTWH(0, 0, 2048, 128),
        ui.Paint()..color = const ui.Color(0xffe95420),
      );
      final picture = recorder.endRecording();
      final image = await picture.toImage(2048, 128);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      picture.dispose();
      final result = await const ProfileImageService().normalize(
        bytes!.buffer.asUint8List(),
      );
      expect(result, startsWith('data:image/png;base64,'));
      final buffer = await ui.ImmutableBuffer.fromUint8List(
        base64Decode(result.split(',').last),
      );
      final descriptor = await ui.ImageDescriptor.encoded(buffer);
      expect(descriptor.width, 512);
      expect(descriptor.height, 32);
      descriptor.dispose();
      buffer.dispose();
    },
  );
}
