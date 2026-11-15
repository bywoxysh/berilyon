import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:berilyon_flutter/core/config/service_config.dart';
import 'package:berilyon_flutter/core/realtime/events_client.dart';
import 'package:berilyon_flutter/core/session/session_cookie.dart';
import 'package:berilyon_flutter/core/session/session_store.dart';
import 'package:berilyon_flutter/data/models/conversation.dart';
import 'package:berilyon_flutter/data/models/app_preferences.dart';
import 'package:berilyon_flutter/features/chat/views/widgets/message_bubble.dart';
import 'package:berilyon_flutter/data/models/person.dart';
import 'package:berilyon_flutter/data/repositories/remote_calls_repository.dart';
import 'package:berilyon_flutter/data/repositories/remote_workspace_repository.dart';
import 'package:berilyon_flutter/data/services/berilyon_api_service.dart';
import 'package:berilyon_flutter/features/calls/view_models/call_view_model.dart';
import 'package:berilyon_flutter/features/chat/view_models/workspace_view_model.dart';
import 'package:berilyon_flutter/features/chat/views/chat_view.dart';
import 'package:berilyon_flutter/ui/core/theme/app_theme.dart';

import 'support/fakes.dart';

Map<String, dynamic> _groupJson() => {
  'id': 'g1',
  'kind': 'group',
  'name': 'Test Grubu',
  'ownerId': 'me',
  'description': 'Merhaba',
  'members': [personJson(), personJson('other')],
  'createdAt': '2026-10-29T00:00:00Z',
};

/// Pumps the real ChatView on a group, so layout problems that a stand-alone
/// widget test cannot see (like a child that cannot report its size) surface.
Future<CallViewModel> _pumpGroupChat(
  WidgetTester tester, {
  required List<Map<String, dynamic>> messages,
  bool inCall = false,
  bool group = true,
  MessageStyle messageStyle = MessageStyle.classic,
  Future<Map<String, dynamic>> Function(Map<String, dynamic>)? sendMessage,
}) async {
  final transport = FakeTransport()
    ..onPost = (path, body) {
      if (path.endsWith('/messages') && sendMessage != null) {
        return sendMessage(body);
      }
      if (path.endsWith('/calls')) {
        return {
          'call': {...callJson(), 'conversationId': 'g1'},
        };
      }
      if (path.endsWith('/accept')) {
        return {
          'call': {...callJson('active'), 'conversationId': 'g1'},
        };
      }
      if (path.endsWith('/media')) {
        return {
          'endpoint': 'wss://media.qubezone.com',
          'token': 'test-not-a-real-token',
          'expiresIn': 300,
        };
      }
      return {};
    }
    ..onGet = (path) {
      if (path == '/v1/conversations') {
        return {
          'conversations': [
            {..._groupJson(), 'kind': group ? 'group' : 'direct'},
          ],
        };
      }
      if (path == '/v1/relationships') return {'relationships': []};
      if (path == '/v1/presence') {
        return {
          'online': ['me'],
        };
      }
      if (path.contains('/messages')) {
        return {'items': messages, 'before': null};
      }
      if (path == '/v1/calls') return {'calls': []};
      throw StateError('Unexpected GET $path');
    };
  final config = ServiceConfig('https://qubezone.com');
  final repository = RemoteWorkspaceRepository(
    BerilyonApiService(transport),
    EventsClient(
      config,
      SessionCookie(config.origin, MemorySessionStore()),
      factory: (_, _, _) => FakeSocket(),
    ),
    onUnauthorized: () {},
    files: FakeFiles(),
    normalizeProfileImage: (_) async => 'x',
    onPerson: (_) {},
  );
  final calls = RemoteCallsRepository(
    BerilyonApiService(transport),
    FakeMedia.new,
    me: 'me',
    onUnauthorized: () {},
  );
  addTearDown(() {
    repository.dispose();
    calls.dispose();
  });
  await tester.runAsync(() async {
    await repository.initialize();
    await repository.select('g1');
  });
  if (inCall) await calls.start(Conversation.fromJson(_groupJson()));
  final model = WorkspaceViewModel(repository);
  addTearDown(model.dispose);
  final callModel = CallViewModel(calls);
  addTearDown(callModel.dispose);
  tester.view.physicalSize = const Size(1000, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: appTheme(
        Brightness.dark,
        AppPreferences(messageStyle: messageStyle),
      ),
      home: Scaffold(
        body: ListenableBuilder(
          listenable: model,
          builder: (context, _) => ChatView(
            model: model,
            calls: callModel,
            me: Person.fromJson(personJson()),
            onBack: () {},
            onSettings: () {},
          ),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 200));
  return callModel;
}

void main() {
  testWidgets(
    'replying to another author carries the target through pending and ACK',
    (tester) async {
      final ack = Completer<Map<String, dynamic>>();
      Map<String, dynamic>? sent;
      await _pumpGroupChat(
        tester,
        messages: [
          {
            ...messageJson(
              id: 'original',
              conversationId: 'g1',
              text: 'Özgün mesaj',
            ),
            'authorId': 'other',
          },
        ],
        sendMessage: (body) {
          sent = body;
          return ack.future;
        },
      );
      await tester.tap(find.byTooltip('Mesaj işlemleri'));
      await tester.pumpAndSettle();
      expect(find.text('Düzenle'), findsNothing);
      expect(find.text('Sil'), findsNothing);
      await tester.tap(find.text('Yanıtla'));
      await tester.pumpAndSettle();
      expect(find.text('other kişisine yanıt'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '**Yanıt**');
      await tester.tap(find.byTooltip('Gönder'));
      await tester.pump();
      expect(sent!['replyToId'], 'original');
      final pending = tester
          .widgetList<MessageBubble>(find.byType(MessageBubble))
          .firstWhere((w) => w.sending);
      expect(pending.message.replyToId, 'original');
      expect(pending.message.reply!.text, 'Özgün mesaj');
      expect(find.byTooltip('Yanıtlamayı iptal et'), findsNothing);
      ack.complete({
        'message': {
          ...messageJson(
            id: 'reply',
            conversationId: 'g1',
            clientId: sent!['clientId'] as String,
            text: '**Yanıt**',
            position: '2',
          ),
          'replyToId': 'original',
          'reply': {
            'id': 'original',
            'authorId': 'other',
            'text': 'Özgün mesaj',
          },
        },
      });
      await tester.pump();
      expect(
        tester
            .widgetList<MessageBubble>(find.byType(MessageBubble))
            .firstWhere((w) => w.message.id == 'reply')
            .message
            .replyToId,
        'original',
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('cancel reply keeps draft text and sends without a target', (
    tester,
  ) async {
    Map<String, dynamic>? sent;
    await _pumpGroupChat(
      tester,
      messages: [messageJson(conversationId: 'g1')],
      sendMessage: (body) async {
        sent = body;
        return {
          'message': messageJson(
            conversationId: 'g1',
            clientId: body['clientId'] as String,
            text: body['text'] as String,
          ),
        };
      },
    );
    await tester.tap(find.byTooltip('Mesaj işlemleri'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Yanıtla'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Metni koru');
    await tester.tap(find.byTooltip('Yanıtlamayı iptal et'));
    await tester.tap(find.byTooltip('Gönder'));
    await tester.pump();
    expect(sent!['text'], 'Metni koru');
    expect(sent!.containsKey('replyToId'), isFalse);
  });

  for (final group in [false, true]) {
    for (final style in MessageStyle.values) {
      testWidgets(
        'send acknowledgement keeps row geometry and element: group=$group style=$style',
        (tester) async {
          final ack = Completer<Map<String, dynamic>>();
          Map<String, dynamic>? sent;
          await _pumpGroupChat(
            tester,
            group: group,
            messageStyle: style,
            messages: [
              messageJson(
                id: 'old',
                clientId: 'old-client',
                conversationId: 'g1',
                position: '1',
                text: 'Önceki mesaj',
              ),
            ],
            sendMessage: (body) {
              sent = body;
              return ack.future;
            },
          );
          const text = 'Yeni mesaj\nikinci satır';
          await tester.enterText(find.byType(TextField), text);
          await tester.tap(find.byTooltip('Gönder'));
          await tester.pump();
          final pending = find.byWidgetPredicate(
            (w) => w is MessageBubble && w.message.text == text,
          );
          expect(pending, findsOneWidget);
          final element = tester.element(pending);
          final bounds = tester.getRect(pending);
          final oldBounds = tester.getRect(
            find.byWidgetPredicate(
              (w) => w is MessageBubble && w.message.id == 'old',
            ),
          );
          expect(find.byTooltip('Gönderiliyor…'), findsOneWidget);
          ack.complete({
            'message': messageJson(
              id: 'confirmed',
              clientId: sent!['clientId'] as String,
              conversationId: 'g1',
              position: '2',
              text: text,
            ),
          });
          await tester.pump();
          expect(tester.element(pending), same(element));
          expect(tester.getRect(pending), bounds);
          expect(
            tester.getRect(
              find.byWidgetPredicate(
                (w) => w is MessageBubble && w.message.id == 'old',
              ),
            ),
            oldBounds,
          );
          expect(find.byTooltip('Gönderiliyor…'), findsNothing);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
  testWidgets('a new group shows its profile and the empty-chat note', (
    tester,
  ) async {
    await _pumpGroupChat(tester, messages: const []);
    expect(tester.takeException(), isNull);
    expect(find.text('Test Grubu'), findsWidgets);
    expect(find.text('2 üye · Merhaba'), findsOneWidget);
    expect(find.text('Sohbet burada başlıyor'), findsOneWidget);
    expect(find.text('Grubu ara'), findsOneWidget);
    expect(find.byTooltip('Grup ayarları'), findsOneWidget);
  });

  testWidgets('the message box keeps focus after sending so typing continues', (
    tester,
  ) async {
    await _pumpGroupChat(tester, messages: const []);
    final field = find.byType(TextField);
    FocusNode focus() => tester.widget<TextField>(field).focusNode!;
    await tester.tap(field);
    await tester.pump();
    for (final text in ['bir', 'iki']) {
      await tester.enterText(field, text);
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await tester.pump(const Duration(milliseconds: 50));
      expect(focus().hasFocus, isTrue, reason: 'Enter sonrası odak kaldı');
    }
    await tester.enterText(field, 'üç');
    await tester.tap(find.byTooltip('Gönder'));
    await tester.pump(const Duration(milliseconds: 50));
    expect(
      focus().hasFocus,
      isTrue,
      reason: 'Gönder düğmesi sonrası odak kaldı',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('with messages the profile stays pinned while the list scrolls', (
    tester,
  ) async {
    await _pumpGroupChat(
      tester,
      messages: [
        for (var i = 0; i < 30; i++)
          messageJson(
            id: 'm$i',
            clientId: 'c$i',
            conversationId: 'g1',
            position: '${9007199254740993 + i}',
            text: 'mesaj $i',
          ),
      ],
    );
    expect(tester.takeException(), isNull);
    expect(find.text('Sohbet burada başlıyor'), findsNothing);
    expect(find.text('mesaj 29'), findsWidgets);
    // The profile is pinned: it is still there before and after scrolling the
    // whole history.
    expect(find.text('Test Grubu'), findsWidgets);
    await tester.drag(find.byType(ListView).first, const Offset(0, 20000));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('Test Grubu'), findsWidgets);
    expect(find.text('2 üye · Merhaba'), findsOneWidget);
    expect(find.text('Grubu ara'), findsOneWidget);
  });
  testWidgets('during a call the big group card gives way to a slim header', (
    tester,
  ) async {
    final callModel = await _pumpGroupChat(
      tester,
      messages: const [],
      inCall: true,
    );
    expect(tester.takeException(), isNull);
    expect(find.text('Test Grubu'), findsOneWidget);
    expect(find.text('2 üye · Merhaba'), findsNothing);
    expect(find.text('Grubu ara'), findsNothing);
    expect(find.byTooltip('Grup ayarları'), findsOneWidget);
    expect(find.byTooltip('Mesajlarda ara'), findsNothing);
    await callModel.leave();
  });
}
