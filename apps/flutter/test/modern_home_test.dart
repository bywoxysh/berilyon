import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qubecord_flutter/core/config/service_config.dart';
import 'package:qubecord_flutter/core/realtime/events_client.dart';
import 'package:qubecord_flutter/core/session/session_cookie.dart';
import 'package:qubecord_flutter/core/session/session_store.dart';
import 'package:qubecord_flutter/data/models/app_preferences.dart';
import 'package:qubecord_flutter/data/models/person.dart';
import 'package:qubecord_flutter/data/repositories/remote_workspace_repository.dart';
import 'package:qubecord_flutter/data/services/qubecord_api_service.dart';
import 'package:qubecord_flutter/features/chat/view_models/workspace_view_model.dart';
import 'package:qubecord_flutter/features/home/views/modern_home_view.dart';
import 'package:qubecord_flutter/ui/core/theme/app_theme.dart';

import 'support/fakes.dart';

void main() {
  test(
    'homeStyle varsayılan olarak yeni; yalnız klasik seçilince kaydedilir',
    () {
      expect(const AppPreferences().homeStyle, HomeStyle.modern);
      expect(const AppPreferences().toJson().containsKey('homeStyle'), isFalse);
      final classic = const AppPreferences(homeStyle: HomeStyle.classic);
      expect(classic.toJson()['homeStyle'], 'classic');
      expect(
        AppPreferences.fromJson(classic.toJson()).homeStyle,
        HomeStyle.classic,
      );
      expect(
        AppPreferences.fromJson({'homeStyle': 'bozuk'}).homeStyle,
        HomeStyle.modern,
      );
      expect(
        classic.copyWith(homeStyle: HomeStyle.modern).homeStyle,
        HomeStyle.modern,
      );
    },
  );

  testWidgets('yeni ana sayfa karşılama, berilyon ve düğmeleri gösterir', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final config = ServiceConfig('https://qubezone.com');
    final repo = RemoteWorkspaceRepository(
      QubeCordApiService(FakeTransport()),
      EventsClient(
        config,
        SessionCookie(config.origin, MemorySessionStore()),
        factory: (_, _, _) => FakeSocket(),
      ),
      onUnauthorized: () {},
      files: FakeFiles(),
      normalizeProfileImage: (_) async => 'a',
      onPerson: (_) {},
    );
    await tester.runAsync(() => repo.initialize());
    final vm = WorkspaceViewModel(repo);
    final search = TextEditingController();
    final calls = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(Brightness.dark),
        home: Scaffold(
          body: ModernHomeView(
            vm: vm,
            me: Person.fromJson({...personJson(), 'name': 'Regulyus'}),
            search: search,
            onFriends: (tab) => calls.add('friends:$tab'),
            onChats: () => calls.add('chats'),
            onInvite: () => calls.add('invite'),
            onSettings: () => calls.add('settings'),
            onProfile: () => calls.add('profile'),
            onNewConversation: () => calls.add('new'),
            onOpen: (_) => calls.add('open'),
            onPerson: (_) => calls.add('person'),
            onFeatures: () => calls.add('features'),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('berilyon'), findsOneWidget);
    expect(find.text('qubechat'), findsNothing);
    expect(find.text('ANA SAYFA'), findsOneWidget);
    expect(find.text('ÖZELLİKLER'), findsOneWidget);

    await tester.tap(find.text('ÖZELLİKLER'));
    await tester.tap(find.text('Çevrim içi'));
    expect(calls, contains('features'));
    expect(calls, contains('friends:online'));
  });
}
