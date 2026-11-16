import 'package:flutter_test/flutter_test.dart';
import 'package:berilyon_flutter/core/config/service_config.dart';
import 'package:berilyon_flutter/core/realtime/events_client.dart';
import 'package:berilyon_flutter/core/session/session_cookie.dart';
import 'package:berilyon_flutter/core/session/session_store.dart';
import 'package:berilyon_flutter/data/models/user_presence.dart';
import 'package:berilyon_flutter/data/repositories/remote_workspace_repository.dart';
import 'package:berilyon_flutter/data/services/berilyon_api_service.dart';
import 'package:berilyon_flutter/features/chat/view_models/workspace_view_model.dart';
import 'support/fakes.dart';

void main() {
  test(
    'friends include accepted offline people in either direction, not requests',
    () async {
      final transport = FakeTransport();
      transport.onGet = (path) => switch (path) {
        '/v1/conversations' => {'conversations': []},
        '/v1/presence' => {
          'online': [],
          'statuses': {},
          'ownStatus': 'invisible',
        },
        '/v1/relationships' => {
          'relationships': [
            {
              'id': 'r1',
              'from': personJson(),
              'to': personJson('alice'),
              'state': 'accepted',
            },
            {
              'id': 'r2',
              'from': personJson('bob'),
              'to': personJson(),
              'state': 'accepted',
            },
            {
              'id': 'r3',
              'from': personJson(),
              'to': personJson('pending'),
              'state': 'pending',
            },
          ],
        },
        _ => {},
      };
      final config = ServiceConfig('https://qubezone.com');
      var now = DateTime(2026);
      final repository = RemoteWorkspaceRepository(
        BerilyonApiService(transport),
        EventsClient(
          config,
          SessionCookie(config.origin, MemorySessionStore()),
          factory: (_, _, _) => FakeSocket(),
        ),
        onUnauthorized: () {},
        files: FakeFiles(),
        normalizeProfileImage: (_) async => 'unused',
        onPerson: (_) {},
        now: () => now,
      );
      final model = WorkspaceViewModel(repository);
      addTearDown(model.dispose);
      addTearDown(repository.dispose);
      await repository.refresh();
      expect(model.friends('me').map((p) => p.id), ['alice', 'bob']);
      expect(model.presenceFor('alice'), UserPresence.offline);
      expect(model.preferredStatus, UserPresence.invisible);
      await model.setStatus(UserPresence.online);
      now = now.add(const Duration(minutes: 5));
      model.checkActivity();
      expect(model.effectiveStatus, UserPresence.idle);
      model.recordActivity();
      expect(model.effectiveStatus, UserPresence.online);
      await model.setStatus(UserPresence.dnd);
      now = now.add(const Duration(minutes: 6));
      model.checkActivity();
      expect(model.effectiveStatus, UserPresence.dnd);
      await model.setStatus(UserPresence.invisible);
      model.recordActivity();
      expect(model.effectiveStatus, UserPresence.invisible);
    },
  );
}
