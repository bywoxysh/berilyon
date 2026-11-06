import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qubecord_flutter/core/media/encoded_image_size.dart';
import 'package:qubecord_flutter/core/network/api_problem.dart';
import 'package:qubecord_flutter/data/models/conversation.dart';
import 'package:qubecord_flutter/data/models/person.dart';
import 'package:qubecord_flutter/data/repositories/workspace_repository.dart';
import 'package:qubecord_flutter/features/groups/view_models/group_settings_view_model.dart';
import 'package:qubecord_flutter/features/groups/views/group_header.dart';
import 'package:qubecord_flutter/features/groups/views/group_members_panel.dart';
import 'package:qubecord_flutter/features/profile/views/image_editor_dialog.dart';
import 'package:qubecord_flutter/features/profile/view_models/profile_view_model.dart';
import 'package:qubecord_flutter/ui/core/group_avatar.dart';
import 'package:qubecord_flutter/ui/core/theme/app_theme.dart';

Person _person(String id, String name) => Person(
  id: id,
  handle: id,
  username: id,
  discriminator: '0001',
  tag: '$name#0001',
  name: name,
);

Conversation _group({String? icon, String? banner}) => Conversation(
  id: 'g1',
  kind: 'group',
  name: 'Test Grubu',
  ownerId: 'owner',
  description: 'Merhaba',
  icon: icon,
  banner: banner,
  members: [_person('owner', 'Kurucu Kişi'), _person('u2', 'Ayşe')],
  createdAt: DateTime(2026),
);

/// Records what the view model sends; everything else is unused here.
class _Repo implements WorkspaceRepository {
  Map<String, dynamic>? sent;
  ApiProblem? failure;

  @override
  Future<Person> updateProfile(Map<String, dynamic> values) async {
    sent = values;
    if (failure != null) throw failure!;
    return _person('owner', 'Kurucu');
  }

  @override
  Future<String?> pickGroupImage({
    required bool banner,
    Future<Uint8List?> Function(Uint8List bytes)? edit,
  }) async => banner
      ? 'data:image/gif;base64,R0lGODlhAQABAAAAADs='
      : 'data:image/png;base64,iVBORw0KGgo=';

  @override
  Future<Conversation> updateGroupProfile(
    String id,
    Map<String, dynamic> values,
  ) async {
    sent = values;
    if (failure != null) throw failure!;
    return _group();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<Uint8List> _png(int width, int height) async {
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawRect(
    Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
    Paint()..color = const Color(0xff2b7bd9),
  );
  final image = await recorder.endRecording().toImage(width, height);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}

void main() {
  test('only a changed picture is sent, a removed one is cleared', () async {
    final repo = _Repo();
    final model = GroupSettingsViewModel(repo, _group(icon: 'old-icon'));
    addTearDown(model.dispose);
    await model.pickBanner();
    expect(await model.save(name: ' Yeni ad ', description: 'x'), isNotNull);
    expect(repo.sent!.keys, unorderedEquals(['name', 'description', 'banner']));
    expect(repo.sent!['name'], 'Yeni ad');
    model.removeIcon();
    await model.save(name: 'Yeni ad', description: 'x');
    expect(repo.sent!.containsKey('icon'), isTrue);
    expect(repo.sent!['icon'], isNull);
  });

  test('empty or overlong values are refused before any request', () async {
    final repo = _Repo();
    final model = GroupSettingsViewModel(repo, _group());
    addTearDown(model.dispose);
    expect(await model.save(name: '  ', description: ''), isNull);
    expect(model.error, isNotNull);
    expect(await model.save(name: 'a', description: 'x' * 501), isNull);
    expect(repo.sent, isNull);
  });

  testWidgets('member panel shows roles, invite and owner-only settings', (
    tester,
  ) async {
    var invited = 0, opened = 0;
    Widget panel({bool owner = true}) => MaterialApp(
      theme: appTheme(Brightness.dark),
      home: Scaffold(
        body: GroupMembersPanel(
          group: _group(),
          online: const {'owner'},
          me: _person(owner ? 'owner' : 'u2', owner ? 'Kurucu Kişi' : 'Ayşe'),
          onInvite: () => invited++,
          onSettings: owner ? () => opened++ : null,
        ),
      ),
    );
    await tester.pumpWidget(panel());
    expect(find.text('Grup üyeleri'), findsOneWidget);
    expect(find.text('Kurucu Kişi (sen)'), findsOneWidget);
    expect(find.text('Kurucu'), findsOneWidget);
    expect(find.text('Üye'), findsOneWidget);
    await tester.tap(find.text('Üye davet et'));
    await tester.tap(find.byTooltip('Grup ayarları'));
    expect(invited, 1);
    expect(opened, 1);
    await tester.pumpWidget(panel(owner: false));
    expect(find.byTooltip('Grup ayarları'), findsNothing);
  });

  testWidgets('a group without a picture shows its initials', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(Brightness.dark),
        home: Scaffold(body: GroupAvatar(group: _group(), size: 48)),
      ),
    );
    expect(find.text('TE'), findsOneWidget);
  });

  testWidgets('a banner is exported wide (3:1) at the requested width', (
    tester,
  ) async {
    final source = (await tester.runAsync(() => _png(300, 120)))!;
    tester.view.physicalSize = const Size(1000, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(Brightness.dark),
        home: Builder(
          builder: (c) {
            context = c;
            return const Scaffold();
          },
        ),
      ),
    );
    Uint8List? output;
    unawaited(
      showImageEditor(
        context,
        source,
        aspect: 3,
        outputWidth: 960,
        title: 'Banner Düzenle',
      ).then((v) => output = v),
    );
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 500)),
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Banner Düzenle'), findsOneWidget);
    // The avatar-size preview row is for pictures, not banners.
    expect(find.text('Profilde böyle görünecek'), findsNothing);
    await tester.tap(find.text('Uygula'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 800)),
    );
    await tester.pump(const Duration(milliseconds: 300));
    final size = encodedImageSize(output!)!;
    expect(size.width, 960);
    expect(size.height, 320);
  });

  test('profile and group errors do not blame an existing GIF', () async {
    const refusal = ApiProblem(400, 'invalid_request');
    const gif = 'data:image/gif;base64,R0lGODlhAQABAAAAADs=';
    final repo = _Repo()..failure = refusal;
    final group = GroupSettingsViewModel(repo, _group(banner: gif));
    final profile = ProfileViewModel(
      repo,
      const Person(
        id: 'owner',
        handle: 'owner',
        username: 'owner',
        discriminator: '0001',
        tag: 'owner#0001',
        name: 'Kurucu',
        banner: gif,
      ),
    );
    addTearDown(group.dispose);
    addTearDown(profile.dispose);
    expect(await group.save(name: 'Grup', description: ''), isNull);
    expect(group.error, readableProblem(refusal));
    expect(
      await profile.save(
        name: 'Kurucu',
        bio: '',
        username: 'owner',
        discriminator: '0001',
      ),
      isFalse,
    );
    expect(profile.error, readableProblem(refusal));
    expect(profile.banner, gif);
    expect(group.banner, gif);
    expect(
      readableProblem(const ApiProblem(413, 'profile_image_too_large')),
      contains('banner için 10 MB'),
    );
  });

  testWidgets('every group gets the profile card, with or without a banner', (
    tester,
  ) async {
    Widget card(Conversation g) => MaterialApp(
      theme: appTheme(Brightness.dark),
      home: Scaffold(
        body: SingleChildScrollView(child: GroupProfileCard(group: g)),
      ),
    );
    // No banner and no picture: fallback strip plus initials, nothing breaks.
    await tester.pumpWidget(card(_group()));
    expect(find.text('Test Grubu'), findsOneWidget);
    expect(find.text('2 üye · Merhaba'), findsOneWidget);
    expect(find.text('TE'), findsOneWidget);
    // A real banner (data URL) is decoded and drawn.
    final png = (await tester.runAsync(() => _png(40, 8)))!;
    final dataUrl = 'data:image/png;base64,${base64Encode(png)}';
    await tester.pumpWidget(card(_group(banner: dataUrl)));
    await tester.pump();
    expect(find.text('Test Grubu'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
