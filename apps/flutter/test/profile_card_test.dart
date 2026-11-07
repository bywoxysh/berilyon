import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qubecord_flutter/core/config/service_config.dart';
import 'package:qubecord_flutter/core/realtime/events_client.dart';
import 'package:qubecord_flutter/core/session/session_cookie.dart';
import 'package:qubecord_flutter/core/session/session_store.dart';
import 'package:qubecord_flutter/data/repositories/remote_workspace_repository.dart';
import 'package:qubecord_flutter/data/services/qubecord_api_service.dart';
import 'package:qubecord_flutter/data/models/person.dart';
import 'package:qubecord_flutter/features/profile/views/person_profile_dialog.dart';
import 'package:qubecord_flutter/features/profile/views/profile_card.dart';
import 'package:qubecord_flutter/features/profile/view_models/person_profile_view_model.dart';
import 'package:qubecord_flutter/ui/core/theme/app_theme.dart';

import 'support/fakes.dart';

// 8x8 kırmızı PNG (geçerli avatar/banner).
const _png =
    'iVBORw0KGgoAAAANSUhEUgAAAAgAAAAICAIAAABLbSncAAAAEklEQVR4nGP4z8CAFzGMSgMAUZNr0XZbMjUAAAAASUVORK5CYII=';

Person _person({bool images = false, DateTime? joined}) => Person(
  id: 'u1',
  handle: 'regulyus',
  username: 'regulyus',
  discriminator: '1985',
  tag: 'regulyus#1985',
  name: 'Regulyus',
  bio: 'Hayatı bir melodi gibi yaşa!',
  avatar: images ? 'data:image/png;base64,$_png' : null,
  banner: images ? 'data:image/png;base64,$_png' : null,
  joinedAt: joined,
);

RemoteWorkspaceRepository _repo() {
  final config = ServiceConfig('https://qubezone.com');
  return RemoteWorkspaceRepository(
    QubeCordApiService(FakeTransport()),
    EventsClient(
      config,
      SessionCookie(config.origin, MemorySessionStore()),
      factory: (_, _, _) => FakeSocket(),
    ),
    onUnauthorized: () {},
    files: FakeFiles(),
    normalizeProfileImage: (_) async => 'avatar',
    onPerson: (_) {},
  );
}

Future<void> _pump(WidgetTester tester, Widget child, {Size? size}) async {
  if (size != null) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }
  await tester.pumpWidget(
    MaterialApp(
      theme: appTheme(Brightness.dark),
      home: Scaffold(
        body: Center(child: SingleChildScrollView(child: child)),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('card shows name, about and the online dot', (tester) async {
    await _pump(
      tester,
      SizedBox(
        width: 440,
        child: ProfileCard(
          person: _person(),
          online: true,
          children: const [
            ProfileInfoPanel(
              title: 'Hakkımda',
              icon: Icons.info_outline,
              child: Text('Hayatı bir melodi gibi yaşa!'),
            ),
          ],
        ),
      ),
    );
    expect(find.text('Regulyus'), findsOneWidget);
    expect(find.text('Hakkımda'), findsOneWidget);
    expect(find.text('Hayatı bir melodi gibi yaşa!'), findsOneWidget);
    expect(find.byKey(const ValueKey('profile-online-dot')), findsOneWidget);
    expect(find.byTooltip('Banner’ı düzenle'), findsNothing);
  });

  testWidgets('offline person has no dot', (tester) async {
    await _pump(
      tester,
      SizedBox(width: 440, child: ProfileCard(person: _person())),
    );
    expect(find.byKey(const ValueKey('profile-online-dot')), findsNothing);
  });

  testWidgets('own card: banner pencil and avatar menus change or remove', (
    tester,
  ) async {
    final log = <String>[];
    await _pump(
      tester,
      SizedBox(
        width: 440,
        child: ProfileCard(
          person: _person(images: true),
          online: true,
          onEditBanner: () => log.add('banner'),
          onRemoveBanner: () => log.add('banner-kaldir'),
          onEditAvatar: () => log.add('avatar'),
          onRemoveAvatar: () => log.add('avatar-kaldir'),
        ),
      ),
    );
    await tester.tap(find.byTooltip('Banner’ı düzenle'));
    await tester.pumpAndSettle();
    expect(find.text('Banner’ı değiştir'), findsOneWidget);
    await tester.tap(find.text('Banner’ı kaldır'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Fotoğrafı düzenle'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fotoğrafı değiştir'));
    await tester.pumpAndSettle();
    expect(log, ['banner-kaldir', 'avatar']);
  });

  testWidgets('menus offer remove only when there is an image', (tester) async {
    await _pump(
      tester,
      SizedBox(
        width: 440,
        child: ProfileCard(
          person: _person(),
          onEditBanner: () {},
          onRemoveBanner: () {},
          onEditAvatar: () {},
          onRemoveAvatar: () {},
        ),
      ),
    );
    await tester.tap(find.byTooltip('Banner’ı düzenle'));
    await tester.pumpAndSettle();
    expect(find.text('Banner’ı değiştir'), findsOneWidget);
    expect(find.text('Banner’ı kaldır'), findsNothing);
  });

  testWidgets('person dialog shows the join date tile only when known', (
    tester,
  ) async {
    Future<void> open(Person p) async {
      final repo = _repo();
      final model = PersonProfileViewModel(repo, p);
      addTearDown(model.dispose);
      addTearDown(repo.dispose);
      await _pump(tester, PersonProfileDialog(model: model, online: true));
    }

    await open(_person(joined: DateTime.utc(2024, 10, 12, 12)));
    expect(find.text('Katılım Tarihi'), findsOneWidget);
    expect(find.text('12 Eki 2024'), findsOneWidget);
    expect(find.text('Kullanıcı etiketi'), findsOneWidget);
    expect(find.text('regulyus#1985'), findsOneWidget);
    await open(_person());
    expect(find.text('Katılım Tarihi'), findsNothing);
    expect(find.text('Kullanıcı etiketi'), findsOneWidget);
  });

  for (final size in [const Size(1100, 800), const Size(360, 700)]) {
    testWidgets('card fits at $size without overflow', (tester) async {
      final repo = _repo();
      final model = PersonProfileViewModel(repo, _person());
      addTearDown(model.dispose);
      addTearDown(repo.dispose);
      await _pump(
        tester,
        PersonProfileDialog(model: model, online: true),
        size: size,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('own card is editable in place: name, about and tag', (
    tester,
  ) async {
    final name = TextEditingController(text: 'Regulyus');
    final bio = TextEditingController();
    final user = TextEditingController(text: 'regulyus');
    final number = TextEditingController(text: '1985');
    addTearDown(name.dispose);
    addTearDown(bio.dispose);
    addTearDown(user.dispose);
    addTearDown(number.dispose);
    await _pump(
      tester,
      SizedBox(
        width: 460,
        child: ProfileCard(
          person: _person(),
          online: true,
          nameController: name,
          children: [
            ProfileTextPanel(
              title: 'Hakkımda',
              icon: Icons.info_outline,
              controller: bio,
              hint: 'Kendinden bahset…',
            ),
            const SizedBox(height: 12),
            ProfileTagPanel(username: user, discriminator: number),
          ],
        ),
      ),
    );
    // İsim hapı yazılabilir.
    await tester.enterText(
      find.widgetWithText(TextField, 'Regulyus'),
      'Yeni Ad',
    );
    expect(name.text, 'Yeni Ad');
    // Kalem simgesi Hakkımda alanına odaklanır, yazılanlar denetleyiciye gider.
    await tester.tap(find.byTooltip('Hakkımda düzenle'));
    await tester.pump();
    await tester.enterText(find.byType(TextField).at(1), 'Merhaba');
    expect(bio.text, 'Merhaba');
    // Etiket: kullanıcı adı ve numara ayrı alanlardır.
    await tester.enterText(find.widgetWithText(TextField, 'regulyus'), 'abc_1');
    await tester.enterText(find.widgetWithText(TextField, '1985'), '4321');
    expect(user.text, 'abc_1');
    expect(number.text, '4321');
    expect(tester.takeException(), isNull);
  });
}
