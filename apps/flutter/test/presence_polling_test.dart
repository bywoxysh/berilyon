import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:qubecord_flutter/core/config/service_config.dart';
import 'package:qubecord_flutter/core/realtime/events_client.dart';
import 'package:qubecord_flutter/core/session/session_cookie.dart';
import 'package:qubecord_flutter/core/session/session_store.dart';
import 'package:qubecord_flutter/data/repositories/remote_workspace_repository.dart';
import 'package:qubecord_flutter/data/services/qubecord_api_service.dart';

import 'support/fakes.dart';

void main() {
  RemoteWorkspaceRepository create(FakeTransport transport) {
    final config = ServiceConfig('https://qubezone.com');
    return RemoteWorkspaceRepository(
      QubeCordApiService(transport),
      EventsClient(
        config,
        SessionCookie(config.origin, MemorySessionStore()),
        factory: (_, _, _) => FakeSocket(),
      ),
      onUnauthorized: () {},
      files: FakeFiles(),
      normalizeProfileImage: (_) async => 'unused',
      onPerson: (_) {},
    );
  }

  testWidgets(
    'unchanged presence does not rebuild workspace; changes still notify',
    (tester) async {
      final transport = FakeTransport();
      final repository = create(transport);
      await repository.initialize();
      var updates = 0;
      repository.addListener(() => updates++);
      try {
        await tester.pump(const Duration(seconds: 30));
        expect(updates, 0);
        transport.onGet = (_) async => {
          'online': ['other', 'me'],
        };
        await tester.pump(const Duration(seconds: 30));
        expect(updates, 1);
        expect(repository.online, {'me', 'other'});
        transport.onGet = (_) async => {
          'online': ['me', 'other'],
        };
        await tester.pump(const Duration(seconds: 30));
        expect(updates, 1);
      } finally {
        repository.dispose();
      }
    },
  );

  testWidgets('slow presence requests never overlap and resume after failure', (
    tester,
  ) async {
    final transport = FakeTransport();
    final repository = create(transport);
    await repository.initialize();
    var requests = 0;
    final pending = Completer<Map<String, dynamic>>();
    transport.onGet = (_) {
      requests++;
      return pending.future;
    };
    try {
      await tester.pump(const Duration(seconds: 30));
      await tester.pump(const Duration(seconds: 90));
      expect(requests, 1);
      pending.completeError(StateError('network unavailable'));
      await tester.pump();
      transport.onGet = (_) async {
        requests++;
        return {
          'online': ['other'],
        };
      };
      await tester.pump(const Duration(seconds: 30));
      expect(requests, 2);
      expect(repository.online, {'other'});
    } finally {
      repository.dispose();
    }
  });

  testWidgets('late presence response after disposal does not notify', (
    tester,
  ) async {
    final transport = FakeTransport();
    final repository = create(transport);
    await repository.initialize();
    final pending = Completer<Map<String, dynamic>>();
    transport.onGet = (_) => pending.future;
    var updates = 0;
    repository.addListener(() => updates++);
    await tester.pump(const Duration(seconds: 30));
    repository.dispose();
    pending.complete({
      'online': ['other'],
    });
    await tester.pump();
    expect(updates, 0);
  });
}
