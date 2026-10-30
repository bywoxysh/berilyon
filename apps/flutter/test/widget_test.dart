import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qubecord_flutter/core/network/api_problem.dart';
import 'package:qubecord_flutter/core/session/session_cookie.dart';
import 'package:qubecord_flutter/core/session/session_store.dart';
import 'package:qubecord_flutter/data/repositories/remote_session_repository.dart';
import 'package:qubecord_flutter/data/services/qubecord_api_service.dart';
import 'package:qubecord_flutter/features/auth/view_models/auth_view_model.dart';
import 'package:qubecord_flutter/features/auth/views/login_view.dart';
import 'package:qubecord_flutter/ui/core/theme/app_theme.dart';

import 'support/fakes.dart';

import 'package:qubecord_flutter/features/chat/views/widgets/message_bubble.dart';
import 'package:qubecord_flutter/data/models/chat_message.dart';
import 'package:qubecord_flutter/ui/core/accessible_selectable_text.dart';

void main() {
  testWidgets('profile identifiers and bio remain selectable accessible text', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              AccessibleSelectableText('tester#0007'),
              AccessibleSelectableText('Kullanıcı açıklaması'),
            ],
          ),
        ),
      ),
    );
    expect(find.bySemanticsLabel('tester#0007'), findsOneWidget);
    expect(find.bySemanticsLabel('Kullanıcı açıklaması'), findsOneWidget);
    expect(find.byType(SelectableText), findsNWidgets(2));
    semantics.dispose();
  });
  testWidgets(
    'message text is exposed as accessible text while remaining selectable',
    (tester) async {
      final semantics = tester.ensureSemantics();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MessageBubble(
              message: ChatMessage.fromJson(messageJson()),
              author: null,
              mine: false,
              onFile: (_) {},
              onEdit: () {},
              onDelete: () {},
              onProfile: () {},
            ),
          ),
        ),
      );
      expect(find.bySemanticsLabel('Merhaba'), findsOneWidget);
      expect(find.byType(SelectableText), findsOneWidget);
      final profileTarget = find.bySemanticsLabel('Kullanıcı profilini aç');
      expect(profileTarget, findsOneWidget);
      expect(tester.getSemantics(profileTarget).rect.width, lessThan(100));
      semantics.dispose();
    },
  );

  testWidgets('compact login validates fields without sending requests', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final t = FakeTransport();
    final session = RemoteSessionRepository(
      QubeCordApiService(t),
      SessionCookie(Uri.parse('https://qubezone.com'), MemorySessionStore()),
    );
    await session.restore();
    final model = AuthViewModel(session);
    addTearDown(model.dispose);
    addTearDown(session.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(Brightness.light),
        home: LoginView(model: model),
      ),
    );
    await tester.tap(find.text('Giriş Yap'));
    await tester.pump();
    expect(find.text('Kullanıcı adını yaz.'), findsOneWidget);
    expect(find.text('Parolanı yaz.'), findsOneWidget);
    expect(t.posts, isEmpty);
    expect(tester.takeException(), isNull);
  });
  testWidgets('login error is safe and password clears after request', (
    tester,
  ) async {
    final t = FakeTransport()
      ..onPost = (_, _) async =>
          throw const ApiProblem(401, 'invalid_credentials');
    final session = RemoteSessionRepository(
      QubeCordApiService(t),
      SessionCookie(Uri.parse('https://qubezone.com'), MemorySessionStore()),
    );
    await session.restore();
    final model = AuthViewModel(session);
    addTearDown(model.dispose);
    addTearDown(session.dispose);
    await tester.pumpWidget(MaterialApp(home: LoginView(model: model)));
    await tester.enterText(find.byType(TextFormField).at(0), 'tester');
    await tester.enterText(find.byType(TextFormField).at(1), 'secret-test');
    await tester.tap(find.text('Giriş Yap'));
    await tester.pumpAndSettle();
    expect(model.error, isNotNull);
    expect(find.text('secret-test'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
