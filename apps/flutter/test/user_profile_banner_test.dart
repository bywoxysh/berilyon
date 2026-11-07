import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qubecord_flutter/core/config/service_config.dart';
import 'package:qubecord_flutter/core/platform/user_files_service.dart';
import 'package:qubecord_flutter/core/realtime/events_client.dart';
import 'package:qubecord_flutter/core/session/session_cookie.dart';
import 'package:qubecord_flutter/core/session/session_store.dart';
import 'package:qubecord_flutter/data/models/person.dart';
import 'package:qubecord_flutter/data/repositories/remote_workspace_repository.dart';
import 'package:qubecord_flutter/data/services/qubecord_api_service.dart';
import 'package:qubecord_flutter/features/profile/view_models/person_profile_view_model.dart';
import 'package:qubecord_flutter/features/profile/view_models/profile_view_model.dart';
import 'package:qubecord_flutter/features/profile/views/person_profile_dialog.dart';
import 'package:qubecord_flutter/features/profile/views/profile_dialog.dart';
import 'package:qubecord_flutter/features/profile/views/profile_card.dart';
import 'package:qubecord_flutter/features/profile/views/user_banner_header.dart';
import 'package:qubecord_flutter/ui/core/theme/app_theme.dart';

import 'support/fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const sampleBanner =
      'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';

  group('ProfileViewModel Banner', () {
    late FakeTransport transport;
    late RemoteWorkspaceRepository repository;

    setUp(() {
      transport = FakeTransport();
      final config = ServiceConfig('https://qubezone.com');
      final fakeFiles = FakeFiles()
        ..onPick = () async => SelectedFile(
              'banner.png',
              Uint8List(10),
            );
      repository = RemoteWorkspaceRepository(
        QubeCordApiService(transport),
        EventsClient(
          config,
          SessionCookie(config.origin, MemorySessionStore()),
          factory: (_, _, _) => FakeSocket(),
        ),
        onUnauthorized: () {},
        files: fakeFiles,
        normalizeProfileImage: (_) async => 'data:image/png;base64,avatar123',
        normalizeBannerImage: (_) async => sampleBanner,
        onPerson: (_) {},
      );
    });

    tearDown(() {
      repository.dispose();
    });

    test('picks, removes and previews profile banner', () async {
      final person = Person(
        id: 'user-1',
        handle: 'testuser',
        username: 'testuser',
        discriminator: '1234',
        tag: 'testuser#1234',
        name: 'Test User',
      );
      final model = ProfileViewModel(repository, person);

      expect(model.hasBanner, isFalse);
      expect(model.banner, isNull);

      await model.pickBanner();
      expect(model.hasBanner, isTrue);
      expect(model.banner, sampleBanner);
      expect(model.bannerChanged, isTrue);
      expect(model.preview.banner, sampleBanner);

      model.removeBanner();
      expect(model.hasBanner, isFalse);
      expect(model.banner, isNull);
      expect(model.preview.banner, isNull);

      model.dispose();
    });

    test('saves picked banner to update profile payload', () async {
      final person = Person(
        id: 'user-1',
        handle: 'testuser',
        username: 'testuser',
        discriminator: '1234',
        tag: 'testuser#1234',
        name: 'Test User',
      );
      final model = ProfileViewModel(repository, person);

      transport.onPost = (path, body) {
        expect(path, '/v1/me/profile');
        expect(body['name'], 'Updated User');
        expect(body['banner'], sampleBanner);
        return {
          'person': {
            ...personJson(),
            'name': 'Updated User',
            'banner': sampleBanner,
          }
        };
      };

      await model.pickBanner();
      final saved = await model.save(
        name: 'Updated User',
        bio: 'Hello world',
        username: 'testuser',
        discriminator: '1234',
      );

      expect(saved, isTrue);
      model.dispose();
    });
  });

  group('UserBannerHeader & Profile Dialogs', () {
    Widget wrapWithTheme(Widget child) => MaterialApp(
          theme: appTheme(Brightness.dark),
          home: Scaffold(
            body: child,
          ),
        );

    testWidgets('UserBannerHeader renders centered overlapping avatar layout',
        (tester) async {
      final person = Person(
        id: 'user-123',
        handle: 'resolve',
        username: 'resolve',
        discriminator: '0001',
        tag: 'resolve#0001',
        name: 'Resolve',
        bio: 'Living in the digital world',
        banner: sampleBanner,
      );

      await tester.pumpWidget(
        wrapWithTheme(
          Center(
            child: SizedBox(
              width: 400,
              child: UserBannerHeader(
                person: person,
                bannerHeight: 120,
                avatarSize: 80,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Resolve'), findsOneWidget);
      expect(find.text('resolve#0001'), findsOneWidget);
      expect(find.byType(UserBannerHeader), findsOneWidget);
    });

    testWidgets('PersonProfileDialog renders user banner card and bio',
        (tester) async {
      final transport = FakeTransport();
      final config = ServiceConfig('https://qubezone.com');
      final repository = RemoteWorkspaceRepository(
        QubeCordApiService(transport),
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

      final person = Person(
        id: 'user-abc-123',
        handle: 'resolve',
        username: 'resolve',
        discriminator: '0001',
        tag: 'resolve#0001',
        name: 'Resolve',
        bio: 'Bio bilgisi burada yer alıyor',
        banner: sampleBanner,
      );

      final model = PersonProfileViewModel(repository, person);

      await tester.pumpWidget(
        wrapWithTheme(
          PersonProfileDialog(model: model),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Resolve'), findsOneWidget);
      expect(find.text('resolve#0001'), findsOneWidget);
      expect(find.text('Bio bilgisi burada yer alıyor'), findsOneWidget);
      expect(find.byType(ProfileCard), findsOneWidget);
      // Başkasının kartında düzenleme kalemi yoktur.
      expect(find.byTooltip('Banner’ı düzenle'), findsNothing);

      model.dispose();
      repository.dispose();
    });

    testWidgets('ProfileDialog renders banner and avatar actions',
        (tester) async {
      final transport = FakeTransport();
      final config = ServiceConfig('https://qubezone.com');
      final repository = RemoteWorkspaceRepository(
        QubeCordApiService(transport),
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

      final person = Person(
        id: 'user-me',
        handle: 'kehiron',
        username: 'kehiron',
        discriminator: '0001',
        tag: 'kehiron#0001',
        name: 'Kehiron',
        bio: 'Admin',
      );

      final model = ProfileViewModel(repository, person);

      await tester.pumpWidget(
        wrapWithTheme(
          ProfileDialog(model: model),
        ),
      );
      await tester.pumpAndSettle();

      // Eski "Banner Seç / Fotoğraf Seç" düğmeleri yok; kalem ve avatar menüsü var.
      expect(find.text('Banner Seç'), findsNothing);
      expect(find.text('Fotoğraf Seç'), findsNothing);
      expect(find.byTooltip('Banner’ı düzenle'), findsOneWidget);
      expect(find.byTooltip('Fotoğrafı düzenle'), findsOneWidget);
      expect(find.text('Görünen ad'), findsOneWidget);
      expect(find.text('Hakkımda'), findsOneWidget);
      expect(find.byType(ProfileCard), findsOneWidget);
      expect(find.byKey(const ValueKey('profile-online-dot')), findsOneWidget);

      model.dispose();
      repository.dispose();
    });
  });
}
