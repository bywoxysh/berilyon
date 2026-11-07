import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qubecord_flutter/core/config/service_config.dart';
import 'package:qubecord_flutter/core/realtime/events_client.dart';
import 'package:qubecord_flutter/core/session/session_cookie.dart';
import 'package:qubecord_flutter/core/session/session_store.dart';
import 'package:qubecord_flutter/data/models/app_preferences.dart';
import 'package:qubecord_flutter/data/models/person.dart';
import 'package:qubecord_flutter/data/repositories/remote_calls_repository.dart';
import 'package:qubecord_flutter/data/repositories/remote_workspace_repository.dart';
import 'package:qubecord_flutter/data/services/qubecord_api_service.dart';
import 'package:qubecord_flutter/features/calls/view_models/call_view_model.dart';
import 'package:qubecord_flutter/features/chat/view_models/workspace_view_model.dart';
import 'package:qubecord_flutter/features/home/views/modern_home_view.dart';
import 'package:qubecord_flutter/ui/core/theme/app_theme.dart';

import 'support/fakes.dart';

Map<String, dynamic> _person(String id, String name) => {
  ...personJson(id),
  'name': name,
};
final _me = _person('me', 'WoxyDev');
final _fearlews = _person('fearlews', 'Fearlews');
final _kehiron = _person('kehiron', 'Kehiron');
final _group = {
  ...conversationJson('group1'),
  'kind': 'group',
  'name': 'Tasarım ekibi',
  'members': [_me, _fearlews, _kehiron],
};

Future<
  ({TextEditingController search, List<String> actions, CallViewModel? call})
>
_pump(
  WidgetTester tester, {
  Size size = const Size(1440, 900),
  double scale = 1,
  bool empty = false,
  bool connectedCall = false,
  String name = 'WoxyDev',
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final defaults = FakeTransport();
  final transport = FakeTransport()
    ..onGet = (path) {
      if (path == '/v1/conversations') {
        return {
          'conversations': empty
              ? []
              : [
                  {
                    ...conversationJson('direct1'),
                    'members': [_me, _fearlews],
                  },
                  _group,
                ],
        };
      }
      if (path == '/v1/relationships') {
        return {
          'relationships': empty
              ? []
              : [
                  {
                    'id': 'r1',
                    'from': _me,
                    'to': _fearlews,
                    'state': 'accepted',
                  },
                  {
                    'id': 'r2',
                    'from': _me,
                    'to': _kehiron,
                    'state': 'accepted',
                  },
                ],
        };
      }
      if (path == '/v1/presence') {
        return {
          'online': empty ? ['me'] : ['me', 'fearlews', 'kehiron'],
        };
      }
      return defaults.get(path);
    };
  final config = ServiceConfig('https://qubezone.com');
  final repo = RemoteWorkspaceRepository(
    QubeCordApiService(transport),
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
  await tester.runAsync(repo.initialize);
  final vm = WorkspaceViewModel(repo);
  final search = TextEditingController();
  final actions = <String>[];
  CallViewModel? call;
  if (connectedCall) {
    final media = FakeMedia();
    final fallbackCalls = FakeTransport();
    final callTransport = FakeTransport()
      ..onPost = (path, body) {
        if (path.endsWith('/calls') || path.endsWith('/accept')) {
          return {
            'call': {...callJson('active'), 'conversationId': 'group1'},
          };
        }
        return fallbackCalls.post(path, body);
      };
    final calls = RemoteCallsRepository(
      QubeCordApiService(callTransport),
      () => media,
      me: 'me',
      onUnauthorized: () {},
    );
    call = CallViewModel(calls);
    await tester.runAsync(() => calls.start(vm.conversations.last));
    addTearDown(call.dispose);
    addTearDown(calls.dispose);
  }
  addTearDown(search.dispose);
  addTearDown(vm.dispose);
  addTearDown(repo.dispose);
  await tester.pumpWidget(
    MaterialApp(
      theme: appTheme(Brightness.dark),
      home: MediaQuery(
        data: MediaQueryData(size: size, textScaler: TextScaler.linear(scale)),
        child: Scaffold(
          body: ModernHomeView(
            vm: vm,
            me: Person.fromJson({..._me, 'name': name}),
            search: search,
            call: call,
            onFriends: (tab) => actions.add('friends:$tab'),
            onChats: () => actions.add('chats'),
            onGroups: () => actions.add('groups'),
            onInvite: () => actions.add('invite'),
            onSettings: () => actions.add('settings'),
            onVoiceSettings: () => actions.add('voice-settings'),
            onProfile: () => actions.add('profile'),
            onNewConversation: () => actions.add('new'),
            onOpen: (c) => actions.add('open:${c.id}'),
            onPerson: (p) => actions.add('profile:${p.id}'),
            onMessage: (p) => actions.add('message:${p.id}'),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return (search: search, actions: actions, call: call);
}

void main() {
  test('homeStyle defaults modern and round trips classic', () {
    expect(const AppPreferences().homeStyle, HomeStyle.modern);
    expect(const AppPreferences().toJson().containsKey('homeStyle'), isFalse);
    final classic = const AppPreferences(homeStyle: HomeStyle.classic);
    expect(
      AppPreferences.fromJson(classic.toJson()).homeStyle,
      HomeStyle.classic,
    );
    expect(
      AppPreferences.fromJson({'homeStyle': 'bozuk'}).homeStyle,
      HomeStyle.modern,
    );
  });

  testWidgets('home actions use the existing people and conversation routes', (
    tester,
  ) async {
    final fixture = await _pump(tester);
    expect(find.text('Berliyon'), findsOneWidget);
    expect(find.text('MARKET'), findsNothing);
    await tester.tap(find.text('Yeni sohbet'));
    await tester.tap(find.text('Arkadaş ekle'));
    await tester.tap(find.byTooltip('Fearlews kişisine mesaj gönder'));
    await tester.tap(find.text('Sohbeti aç'));
    await tester.tap(find.text('Gruplar'));
    expect(
      fixture.actions,
      containsAll([
        'new',
        'friends:add',
        'message:fearlews',
        'open:group1',
        'groups',
      ]),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('search filters real conversations and Ctrl K focuses it', (
    tester,
  ) async {
    final fixture = await _pump(tester);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    final field = tester.widget<TextField>(
      find.byKey(const Key('home-search')),
    );
    expect(field.focusNode!.hasFocus, isTrue);
    await tester.enterText(find.byKey(const Key('home-search')), 'Tasarım');
    await tester.pumpAndSettle();
    expect(find.text('Fearlews'), findsNothing);
    expect(find.text('Tasarım ekibi'), findsWidgets);
    await tester.tap(find.byTooltip('Aramayı temizle'));
    await tester.pumpAndSettle();
    expect(fixture.search.text, isEmpty);
    expect(find.text('Fearlews'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'empty account has useful actions without invented friends or rooms',
    (tester) async {
      final fixture = await _pump(tester, empty: true);
      expect(find.text('Bir merhaba ile başlar'), findsOneWidget);
      expect(find.text('Sohbeti birlikte büyütün'), findsOneWidget);
      expect(find.text('Fearlews'), findsNothing);
      expect(find.text('Katıl'), findsNothing);
      await tester.tap(find.text('Gruplara göz at'));
      expect(fixture.actions, contains('groups'));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('account mic controls change an active call without leaving it', (
    tester,
  ) async {
    final fixture = await _pump(tester, connectedCall: true);
    expect(fixture.call!.phase, 'connected');
    expect(find.text('Görüşmen devam ediyor'), findsOneWidget);
    final initialMic = fixture.call!.microphone;
    await tester.tap(
      find.byTooltip(initialMic ? 'Mikrofonu kapat' : 'Mikrofonu aç'),
    );
    await tester.pumpAndSettle();
    expect(fixture.call!.microphone, !initialMic);
    expect(fixture.call!.active, isNotNull);
    expect(tester.takeException(), isNull);
  });

  for (final size in [
    const Size(900, 600),
    const Size(1280, 720),
    const Size(1600, 900),
  ]) {
    testWidgets('home fits $size with long names and larger text', (
      tester,
    ) async {
      await _pump(
        tester,
        size: size,
        scale: 1.3,
        name: 'Çok uzun bir görünen kullanıcı adı ile WoxyDev',
      );
      expect(find.byKey(const Key('home-greeting')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
