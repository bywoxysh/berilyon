import 'dart:convert';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qubecord_flutter/data/models/person.dart';
import 'package:qubecord_flutter/features/profile/views/user_banner_header.dart';
import 'package:qubecord_flutter/ui/core/theme/app_theme.dart';

import 'support/fakes.dart';

// 8x8 kırmızı PNG: geçerli bir banner / avatar resmi.
const _png =
    'iVBORw0KGgoAAAANSUhEUgAAAAgAAAAICAIAAABLbSncAAAAEklEQVR4nGP4z8CAFzGMSgMAUZNr0XZbMjUAAAAASUVORK5CYII=';

Person _person({bool images = false}) => Person.fromJson({
  ...personJson(),
  if (images) 'banner': 'data:image/png;base64,$_png',
  if (images) 'avatar': 'data:image/png;base64,$_png',
});

Future<void> _pump(
  WidgetTester tester,
  Person person, {
  VoidCallback? editBanner,
  VoidCallback? editAvatar,
  VoidCallback? removeBanner,
  VoidCallback? removeAvatar,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: appTheme(Brightness.dark),
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 480,
            child: UserBannerHeader(
              person: person,
              bannerHeight: 110,
              avatarSize: 76,
              showDetails: false,
              onEditBanner: editBanner,
              onEditAvatar: editAvatar,
              onRemoveBanner: removeBanner,
              onRemoveAvatar: removeAvatar,
            ),
          ),
        ),
      ),
    ),
  );
}

Offset _bannerPoint(WidgetTester tester) {
  final box = tester.getRect(find.byType(UserBannerHeader));
  return Offset(box.left + 40, box.top + 40);
}

void main() {
  // Sağlam bir sabit: PNG gerçekten çözülebiliyor mu?
  test('the test image is valid base64', () {
    expect(base64Decode(_png), isNotEmpty);
  });

  testWidgets('tapping the banner or the photo starts the change', (
    tester,
  ) async {
    var banner = 0, avatar = 0;
    await _pump(
      tester,
      _person(),
      editBanner: () => banner++,
      editAvatar: () => avatar++,
    );
    await tester.tapAt(_bannerPoint(tester));
    await tester.pump();
    expect(banner, 1);
    expect(avatar, 0);
    await tester.tapAt(
      tester.getCenter(find.bySemanticsLabel('Fotoğraf değiştir')),
    );
    await tester.pump();
    expect(avatar, 1);
    // Eski ek düğmeler ve kamera simgesi artık yok.
    expect(find.byTooltip('Banner değiştir'), findsNothing);
    expect(find.byIcon(Icons.camera_alt_outlined), findsNothing);
  });

  testWidgets('the hint appears on hover', (tester) async {
    await _pump(tester, _person(), editBanner: () {}, editAvatar: () {});
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(1, 1));
    addTearDown(mouse.removePointer);
    await mouse.moveTo(_bannerPoint(tester));
    await tester.pumpAndSettle();
    final opacity = tester
        .widgetList<AnimatedOpacity>(find.byType(AnimatedOpacity))
        .map((o) => o.opacity)
        .toList();
    expect(opacity, contains(1.0));
  });

  testWidgets('right click offers remove only when there is an image', (
    tester,
  ) async {
    var removed = 0;
    await _pump(
      tester,
      _person(images: true),
      editBanner: () {},
      editAvatar: () {},
      removeBanner: () => removed++,
      removeAvatar: () => removed += 10,
    );
    await tester.tapAt(_bannerPoint(tester), buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    expect(find.text('Kaldır'), findsOneWidget);
    await tester.tap(find.text('Kaldır'));
    await tester.pumpAndSettle();
    expect(removed, 1, reason: 'banner kaldırıldı');
  });

  testWidgets('without an image there is nothing to remove', (tester) async {
    await _pump(
      tester,
      _person(),
      editBanner: () {},
      editAvatar: () {},
      removeBanner: () {},
      removeAvatar: () {},
    );
    await tester.tapAt(_bannerPoint(tester), buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    expect(find.text('Kaldır'), findsNothing);
  });
}
