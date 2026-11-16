import 'dart:io';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:berilyon_flutter/core/config/service_config.dart';
import 'package:berilyon_flutter/core/realtime/events_client.dart';
import 'package:berilyon_flutter/core/session/session_cookie.dart';
import 'package:berilyon_flutter/core/session/session_store.dart';
import 'package:berilyon_flutter/data/models/app_preferences.dart';
import 'package:berilyon_flutter/data/models/person.dart';
import 'package:berilyon_flutter/data/repositories/remote_calls_repository.dart';
import 'package:berilyon_flutter/data/repositories/remote_workspace_repository.dart';
import 'package:berilyon_flutter/data/services/berilyon_api_service.dart';
import 'package:berilyon_flutter/features/calls/view_models/call_view_model.dart';
import 'package:berilyon_flutter/features/chat/view_models/workspace_view_model.dart';
import 'package:berilyon_flutter/features/home/views/modern_home_view.dart';
import 'package:berilyon_flutter/features/home/views/home_navigation_icon.dart';
import 'package:berilyon_flutter/features/friends/views/friends_page.dart';
import 'package:berilyon_flutter/features/groups/views/groups_page.dart';
import 'package:berilyon_flutter/features/groups/views/group_members_panel.dart';
import 'package:berilyon_flutter/features/chat/views/conversations_page.dart';
import 'package:berilyon_flutter/features/chat/views/chat_view.dart';
import 'package:berilyon_flutter/features/chat/view_models/people_search_view_model.dart';
import 'package:berilyon_flutter/ui/core/theme/app_theme.dart';

import 'support/fakes.dart';

Map<String, dynamic> _person(String id, String name) => {
  ...personJson(id),
  'name': name,
};
final _me = _person('me', 'WoxyDev');
final _fearlews = _person('fearlews', 'Fearlews');
final _kehiron = _person('kehiron', 'Kehiron');
bool _fontsLoaded = false;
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
  bool offline = false,
  bool connectedCall = false,
  bool manyPeople = false,
  bool verified = false,
  bool banner = false,
  String name = 'WoxyDev',
  HomeDestination destination = HomeDestination.home,
  String? conversation,
}) async {
  if (Platform.environment['BERILYON_CAPTURE_HOME'] == '1' && !_fontsLoaded) {
    await tester.runAsync(() async {
      await (FontLoader(
        'MaterialIcons',
      )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
      await (FontLoader('BerilyonSans')
            ..addFont(rootBundle.load('assets/fonts/DejaVuSans.ttf'))
            ..addFont(rootBundle.load('assets/fonts/DejaVuSans-Bold.ttf')))
          .load();
    });
    _fontsLoaded = true;
  }
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final people = [
    {..._fearlews, 'verified': verified},
    _kehiron,
    if (manyPeople)
      ...List.generate(
        19,
        (i) => _person('friend${i + 1}', 'Kullanıcı ${i + 1}'),
      ),
  ];
  final bannerData = banner
      ? await tester.runAsync(() async {
          final bytes = await rootBundle.load(
            'assets/branding/profile-banner.jpg',
          );
          return 'data:image/jpeg;base64,${base64Encode(bytes.buffer.asUint8List())}';
        })
      : null;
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
                  for (final person in people)
                    {
                      'id': 'r-${person['id']}',
                      'from': _me,
                      'to': person,
                      'state': 'accepted',
                    },
                ],
        };
      }
      if (path == '/v1/presence') {
        return {
          'online': empty || offline ? ['me'] : ['me', 'fearlews', 'kehiron'],
        };
      }
      return defaults.get(path);
    };
  final config = ServiceConfig('https://qubezone.com');
  final repo = RemoteWorkspaceRepository(
    BerilyonApiService(transport),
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
  if (connectedCall || conversation != null) {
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
      BerilyonApiService(callTransport),
      () => media,
      me: 'me',
      onUnauthorized: () {},
    );
    call = CallViewModel(calls);
    if (connectedCall) {
      await tester.runAsync(() => calls.start(vm.conversations.last));
    }
    addTearDown(call.dispose);
    addTearDown(calls.dispose);
  }
  final me = Person.fromJson({..._me, 'name': name, 'banner': bannerData});
  if (conversation != null) {
    await tester.runAsync(() => vm.select(conversation));
  }
  Widget? feature;
  Widget? details;
  if (conversation != null) {
    feature = ChatView(
      model: vm,
      calls: call!,
      me: me,
      onBack: () => actions.add('back'),
      onProfile: (p) => actions.add('profile:${p.id}'),
    );
    if (vm.selected!.kind == 'group') {
      details = GroupMembersPanel(
        group: vm.selected!,
        online: vm.online,
        me: me,
      );
    }
  } else if (destination == HomeDestination.chats) {
    feature = ListenableBuilder(
      listenable: search,
      builder: (_, _) => ConversationsPage(
        model: vm,
        me: me,
        query: search.text,
        onNew: () => actions.add('new'),
        onOpen: (c) => actions.add('open:${c.id}'),
      ),
    );
  } else if (destination == HomeDestination.friends) {
    feature = ListenableBuilder(
      listenable: search,
      builder: (_, _) => FriendsPage(
        model: vm,
        me: me,
        modern: true,
        filter: search.text,
        searchFactory: () => PeopleSearchViewModel(repo),
        onMessage: (c) => actions.add('open:${c.id}'),
        onProfile: (p) => actions.add('profile:${p.id}'),
      ),
    );
  } else if (destination == HomeDestination.groups) {
    feature = ListenableBuilder(
      listenable: search,
      builder: (_, _) => GroupsPage(
        model: vm,
        me: me,
        modern: true,
        filter: search.text,
        onCreateGroup: () => actions.add('create-group'),
        onJoinGroup: () => actions.add('invite'),
        onOpen: (c) => actions.add('open:${c.id}'),
      ),
    );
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
          body: RepaintBoundary(
            key: const Key('home-review-capture'),
            child: ModernHomeView(
              vm: vm,
              me: me,
              destination: destination,
              content: feature,
              detailPanel: details,
              onHome: () => actions.add('home'),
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
    ),
  );
  await tester.pumpAndSettle();
  if (banner) {
    final image = tester.widget<Image>(
      find
          .descendant(
            of: find.byKey(const Key('home-user-banner')),
            matching: find.byType(Image),
          )
          .first,
    );
    await tester.runAsync(
      () => precacheImage(
        image.image,
        tester.element(find.byKey(const Key('home-user-banner'))),
      ),
    );
    await tester.pumpAndSettle();
  }
  if (Platform.environment['BERILYON_CAPTURE_HOME'] == '1') {
    final context = tester.element(find.byType(ModernHomeView));
    await tester.runAsync(() async {
      for (final image in tester.widgetList<Image>(find.byType(Image))) {
        if (image.image is AssetImage) {
          await precacheImage(image.image, context);
        }
      }
    });
    await tester.pumpAndSettle();
  }
  return (search: search, actions: actions, call: call);
}

Future<void> _capturePage(WidgetTester tester, String name) async {
  if (Platform.environment['BERILYON_CAPTURE_HOME'] != '1') return;
  // Taps can leave an InkWell ripple or focus highlight awaiting its paint.
  // A screenshot must flush those frames before reading the boundary.
  await tester.pumpAndSettle();
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const Key('home-review-capture')),
  );
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1);
    try {
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final dir = Directory('build/home-review');
      await dir.create(recursive: true);
      await File(
        '${dir.path}/$name.png',
      ).writeAsBytes(bytes!.buffer.asUint8List());
    } finally {
      image.dispose();
    }
  });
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
    expect(find.text('Berilyon'), findsOneWidget);
    expect(find.text('MARKET'), findsNothing);
    await tester.tap(find.text('Yeni sohbet'));
    await tester.tap(find.text('Arkadaş ekle'));
    await tester.tap(find.byTooltip('Fearlews kişisine mesaj gönder'));
    await tester.tap(find.byKey(const ValueKey('home-conversation-group1')));
    await tester.tap(find.byTooltip('Gruplar'));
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
      expect(find.text('İlk arkadaşını ekle'), findsOneWidget);
      expect(find.text('Birlikte konuşacak bir yer aç'), findsOneWidget);
      expect(find.text('Fearlews'), findsNothing);
      expect(find.text('Katıl'), findsNothing);
      await tester.tap(find.text('Grupları aç'));
      expect(fixture.actions, contains('groups'));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'offline friends stay visible and a sparse group appears once in content',
    (tester) async {
      final fixture = await _pump(
        tester,
        offline: true,
        size: const Size(1920, 1080),
      );
      expect(find.byTooltip('Fearlews kişisine mesaj gönder'), findsOneWidget);
      expect(find.byTooltip('Kehiron kişisine mesaj gönder'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('home-conversation-group1')),
        findsOneWidget,
      );
      expect(find.text('Birlikte konuşun'), findsNothing);
      await tester.tap(find.text('Davet koduyla katıl'));
      expect(fixture.actions, contains('invite'));
      final art = tester.widget<Image>(find.byKey(const Key('home-hero-art')));
      expect(art.fit, BoxFit.contain);
      expect(
        tester.getSize(find.byKey(const Key('home-hero-art'))).height,
        inInclusiveRange(140, 180),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Windows controls reach the right edge at Full HD', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    const channel = MethodChannel('berilyon/window');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          channel,
          (call) async => call.method == 'isMaximized' ? false : null,
        );
    addTearDown(() {
      debugDefaultTargetPlatformOverride = null;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });
    await _pump(
      tester,
      size: const Size(1920, 1080),
      offline: true,
      manyPeople: Platform.environment['BERILYON_CAPTURE_HOME'] == '1',
      verified: Platform.environment['BERILYON_CAPTURE_HOME'] == '1',
      banner: Platform.environment['BERILYON_CAPTURE_HOME'] == '1',
    );
    final controls = find.byKey(const Key('home-window-controls'));
    expect(controls, findsOneWidget);
    expect(tester.getTopRight(controls).dx, closeTo(1920, .1));
    expect(tester.takeException(), isNull);
    if (Platform.environment['BERILYON_CAPTURE_HOME'] == '1') {
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const Key('home-review-capture')),
      );
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 1);
        try {
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          final dir = Directory('build/home-review');
          await dir.create(recursive: true);
          await File(
            '${dir.path}/windows-full-hd.png',
          ).writeAsBytes(bytes!.buffer.asUint8List());
        } finally {
          image.dispose();
        }
      });
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    debugDefaultTargetPlatformOverride = null;
  });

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

  testWidgets('icon-only rail keeps navigation and settings accessible', (
    tester,
  ) async {
    final fixture = await _pump(tester);
    expect(find.text('Ana sayfa'), findsNothing);
    expect(find.text('Sohbetler'), findsNothing);
    expect(find.text('Gruplar'), findsNothing);
    await tester.tap(find.byTooltip('Arkadaşlar'));
    await tester.tap(find.byTooltip('Sohbetler'));
    await tester.tap(find.byTooltip('Gruplar'));
    await tester.tap(find.byTooltip('Ayarlar'));
    expect(
      fixture.actions,
      containsAll(['friends:all', 'chats', 'groups', 'settings']),
    );
  });

  testWidgets('profile grid keeps all friends and opens their profile', (
    tester,
  ) async {
    final fixture = await _pump(
      tester,
      manyPeople: true,
      size: const Size(1920, 1080),
    );
    expect(find.byKey(const Key('home-people-grid')), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) =>
            w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith('home-person-'),
      ),
      findsNWidgets(21),
    );
    await tester.tap(find.byTooltip('Fearlews profilini aç'));
    expect(fixture.actions, contains('profile:fearlews'));
    await tester.enterText(
      find.byKey(const Key('home-search')),
      'Kullanıcı 19',
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('home-person-friend19')), findsOneWidget);
    expect(find.byKey(const ValueKey('home-person-fearlews')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'only verified people get a badge and the own banner is rendered',
    (tester) async {
      final fixture = await _pump(tester, verified: true, banner: true);
      expect(find.byTooltip('Onaylı hesap'), findsOneWidget);
      expect(find.byKey(const Key('home-user-banner')), findsOneWidget);
      await tester.tap(find.byTooltip('Profil ayrıntıları'));
      await tester.tap(find.byTooltip('Ses ayarları'));
      expect(fixture.actions, containsAll(['profile', 'voice-settings']));
      await tester.tap(find.byTooltip('Durumunu değiştir'));
      await tester.pumpAndSettle();
      expect(find.text('Görünmez'), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'verification defaults to false unless the API explicitly supplies it',
    () {
      expect(Person.fromJson(_fearlews).verified, isFalse);
      expect(
        Person.fromJson({..._fearlews, 'verified': 'true'}).verified,
        isFalse,
      );
      expect(
        Person.fromJson({..._fearlews, 'verified': true}).verified,
        isTrue,
      );
    },
  );

  for (final destination in [
    HomeDestination.chats,
    HomeDestination.friends,
    HomeDestination.groups,
  ]) {
    for (final size in [const Size(900, 600), const Size(1920, 1080)]) {
      testWidgets('$destination keeps the shared shell at $size', (
        tester,
      ) async {
        final fixture = await _pump(
          tester,
          size: size,
          scale: 1.3,
          destination: destination,
          banner: true,
        );
        expect(find.byKey(const Key('home-titlebar')), findsOneWidget);
        expect(find.byKey(const Key('home-profile-panel')), findsOneWidget);
        expect(find.byKey(const Key('home-greeting')), findsNothing);
        await tester.tap(find.byTooltip('Ana sayfa'));
        expect(fixture.actions, contains('home'));
        if (destination == HomeDestination.chats) {
          await tester.tap(
            find.byKey(const ValueKey('conversation-card-direct1')),
          );
          expect(fixture.actions, contains('open:direct1'));
        } else if (destination == HomeDestination.friends) {
          await tester.ensureVisible(
            find.byTooltip('Fearlews profilini aç').first,
          );
          await tester.tap(find.byTooltip('Fearlews profilini aç').first);
          expect(fixture.actions, contains('profile:fearlews'));
          await tester.ensureVisible(find.text('Bekleyen (0)'));
          await tester.tap(find.text('Bekleyen (0)'));
          await tester.pumpAndSettle();
          expect(find.text('Bekleyen arkadaşlık isteği yok.'), findsOneWidget);
          await tester.tap(find.text('Tümü'));
          await tester.pumpAndSettle();
        } else {
          await tester.tap(find.text('Grup oluştur'));
          await tester.tap(find.text('Davetle katıl'));
          expect(fixture.actions, containsAll(['create-group', 'invite']));
        }
        if (size.width == 1920) {
          await _capturePage(tester, '${destination.name}-full-hd');
        }
        await tester.enterText(
          find.byKey(const Key('home-search')),
          'eşleşmeyen',
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  }

  for (final id in ['direct1', 'group1']) {
    testWidgets('$id conversation keeps the shared shell and composer', (
      tester,
    ) async {
      final fixture = await _pump(
        tester,
        size: const Size(1280, 720),
        conversation: id,
        destination: id == 'group1'
            ? HomeDestination.groups
            : HomeDestination.chats,
      );
      expect(find.byKey(const Key('home-profile-panel')), findsOneWidget);
      expect(find.text('Davet koduyla katıl'), findsOneWidget);
      await tester.tap(find.text('Davet koduyla katıl'));
      expect(fixture.actions, contains('invite'));
      expect(find.widgetWithText(TextField, 'Mesaj yaz'), findsOneWidget);
      expect(find.byTooltip('Gönder'), findsOneWidget);
      await _capturePage(tester, '$id-conversation');
      if (id == 'group1') expect(find.text('Grup üyeleri'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  for (final size in [
    const Size(900, 600),
    const Size(1280, 720),
    const Size(1600, 900),
    const Size(1920, 1080),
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
    });
  }
}
