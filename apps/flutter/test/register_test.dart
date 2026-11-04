import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qubecord_flutter/core/network/api_problem.dart';
import 'package:qubecord_flutter/core/session/session_cookie.dart';
import 'package:qubecord_flutter/core/session/session_store.dart';
import 'package:qubecord_flutter/data/repositories/remote_session_repository.dart';
import 'package:qubecord_flutter/data/services/qubecord_api_service.dart';
import 'package:qubecord_flutter/features/auth/view_models/auth_view_model.dart';
import 'package:qubecord_flutter/features/auth/views/auth_widgets.dart';
import 'package:qubecord_flutter/features/auth/views/login_view.dart';
import 'package:qubecord_flutter/features/auth/views/register_dialog.dart';
import 'package:qubecord_flutter/ui/core/theme/app_theme.dart';

import 'support/fakes.dart';

Future<({FakeTransport transport, AuthViewModel model})> _pump(
  WidgetTester tester, {
  Size size = const Size(1280, 800),
  FakeTransport? transport,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final t = transport ?? FakeTransport();
  t.onGet ??= (_) async =>
      throw const ApiProblem(401, 'authentication_required');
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
      theme: appTheme(Brightness.dark),
      home: LoginView(model: model),
    ),
  );
  return (transport: t, model: model);
}

Finder _dialogFields() => find.descendant(
  of: find.byType(RegisterDialog),
  matching: find.byType(TextFormField),
);
Finder _dialogSubmit() => find.descendant(
  of: find.byType(RegisterDialog),
  matching: find.widgetWithText(AuthPrimaryButton, 'Kayıt Ol'),
);

void main() {
  testWidgets('register opens from the login card, validates and signs in', (
    tester,
  ) async {
    final t = FakeTransport()
      ..onPost = (path, body) async {
        if (path == '/v1/auth/register') return {'person': personJson('yeni')};
        return {};
      };
    final r = await _pump(tester, transport: t);
    await tester.tap(find.widgetWithText(AuthSecondaryButton, 'Kayıt Ol'));
    await tester.pumpAndSettle();
    expect(find.byType(RegisterDialog), findsOneWidget);
    await tester.enterText(_dialogFields().at(0), 'yeni');
    await tester.enterText(_dialogFields().at(1), 'Yeni Kişi');
    await tester.enterText(_dialogFields().at(2), 'gizli-sifre-1');
    await tester.enterText(_dialogFields().at(3), 'baska-sifre');
    await tester.tap(_dialogSubmit());
    await tester.pump();
    expect(find.text('Şifreler aynı değil.'), findsOneWidget);
    expect(t.posts, isEmpty);
    await tester.enterText(_dialogFields().at(3), 'gizli-sifre-1');
    await tester.tap(_dialogSubmit());
    await tester.pumpAndSettle();
    expect(t.posts.single.path, '/v1/auth/register');
    expect(t.posts.single.body['handle'], 'yeni');
    expect(t.posts.single.body['name'], 'Yeni Kişi');
    expect(t.posts.single.body['password'], 'gizli-sifre-1');
    expect(r.model.person?.id, 'yeni');
    expect(find.byType(RegisterDialog), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('missing registration endpoint is explained', () {
    expect(
      const RegistrationProblem(ApiProblem(404, 'not_found')).message,
      contains('kayıt henüz açık değil'),
    );
  });

  testWidgets('a server without registration says so in plain words', (
    tester,
  ) async {
    final t = FakeTransport()
      ..onPost = (_, _) async =>
          throw const ApiProblem(401, 'authentication_required');
    final r = await _pump(tester, transport: t);
    await tester.tap(find.widgetWithText(AuthSecondaryButton, 'Kayıt Ol'));
    await tester.pumpAndSettle();
    await tester.enterText(_dialogFields().at(0), 'yeni');
    await tester.enterText(_dialogFields().at(2), 'gizli-sifre-1');
    await tester.enterText(_dialogFields().at(3), 'gizli-sifre-1');
    await tester.tap(_dialogSubmit());
    await tester.pumpAndSettle();
    expect(find.textContaining('kayıt henüz açık değil'), findsOneWidget);
    expect(find.byType(RegisterDialog), findsOneWidget);
    expect(r.model.person, isNull);
  });

  testWidgets('taken user name is reported clearly', (tester) async {
    final t = FakeTransport()
      ..onPost = (_, _) async => throw const ApiProblem(409, 'handle_taken');
    final r = await _pump(tester, transport: t);
    await tester.tap(find.widgetWithText(AuthSecondaryButton, 'Kayıt Ol'));
    await tester.pumpAndSettle();
    await tester.enterText(_dialogFields().at(0), 'var');
    await tester.enterText(_dialogFields().at(2), 'gizli-sifre-1');
    await tester.enterText(_dialogFields().at(3), 'gizli-sifre-1');
    await tester.tap(_dialogSubmit());
    await tester.pumpAndSettle();
    expect(find.text('Bu kullanıcı adı kullanılıyor.'), findsOneWidget);
    expect(r.model.person, isNull);
  });

  for (final size in [const Size(1280, 800), const Size(390, 700)]) {
    testWidgets('login and register fit at $size', (tester) async {
      await _pump(tester, size: size);
      expect(find.text('Kayıt Ol'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.widgetWithText(AuthSecondaryButton, 'Kayıt Ol'));
      await tester.pumpAndSettle();
      expect(find.byType(RegisterDialog), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
