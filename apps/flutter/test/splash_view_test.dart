import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:berilyon_flutter/ui/core/splash_effects.dart';
import 'package:berilyon_flutter/ui/core/splash_view.dart';

void main() {
  testWidgets('splash shows the background and a spinning ring', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: SplashView()));
    expect(find.bySemanticsLabel('Yükleniyor'), findsOneWidget);
    double turns() => tester
        .widget<RotationTransition>(find.byType(RotationTransition))
        .turns
        .value;
    final before = turns();
    await tester.pump(const Duration(milliseconds: 300));
    expect(turns(), isNot(before));
    // Tam tur tamamlanınca başa döner; ekran hiçbir zaman durmaz.
    await tester.pump(const Duration(milliseconds: 1000));
    expect(find.byType(RotationTransition), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final size in [const Size(1600, 900), const Size(390, 844)]) {
    testWidgets('splash fits $size without overflow', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const MaterialApp(home: SplashView()));
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('failed splash offers a retry instead of the ring', (
    tester,
  ) async {
    var retried = 0;
    await tester.pumpWidget(
      MaterialApp(home: SplashView(failed: true, onRetry: () => retried++)),
    );
    expect(find.byType(RotationTransition), findsNothing);
    expect(find.text('Berilyon’a bağlanılamadı.'), findsOneWidget);
    await tester.tap(find.text('Yeniden dene'));
    await tester.pumpAndSettle();
    expect(retried, 1);
  });

  test('sparkle layers drift from the upper right to the lower left', () {
    for (var layer = 0; layer < 3; layer++) {
      final a = sparkleOffset(layer, 10);
      final b = sparkleOffset(layer, 11);
      // Bir saniyede sola ve aşağıya kayar; sarmada (kenara varınca) başa döner.
      final moved = (b - a);
      final wrapped = moved.dx > 0 || moved.dy < 0;
      if (!wrapped) {
        expect(moved.dx, lessThan(0));
        expect(moved.dy, greaterThan(0));
        expect(moved.distance, lessThan(35));
      }
    }
    // Üst katman alttakinden hızlı akar (derinlik).
    double speed(int layer) =>
        (sparkleOffset(layer, 10.1) - sparkleOffset(layer, 10)).distance;
    expect(speed(2), greaterThan(speed(1)));
    expect(speed(1), greaterThan(speed(0)));
  });

  test('eye glow breathes between dim and bright', () {
    final values = [for (var t = 0.0; t < 2.8; t += .1) eyeGlow(t)];
    expect(values.reduce((a, b) => a < b ? a : b), lessThan(.05));
    expect(values.reduce((a, b) => a > b ? a : b), greaterThan(.95));
  });

  test('effects paint at any time without errors', () async {
    final time = ValueNotifier<double>(0);
    final glow = SplashEyeGlowPainter(time);
    final recorder0 = ui.PictureRecorder();
    final canvas0 = ui.Canvas(recorder0);
    final layers = <ui.Image>[];
    final blank = ui.PictureRecorder();
    ui.Canvas(blank).drawRect(
      const Rect.fromLTWH(0, 0, 10, 10),
      Paint()..color = const Color(0xFFFFFFFF),
    );
    layers.add(await blank.endRecording().toImage(10, 10));
    final sparkles = SplashSparklesPainter(time, layers);
    for (final t in [0.0, 3.3, 59.9, 3600.0]) {
      time.value = t;
      glow.paint(canvas0, const Size(1600, 900));
      sparkles.paint(canvas0, const Size(1600, 900));
    }
    recorder0.endRecording().dispose();
    for (final i in layers) {
      i.dispose();
    }
  });

  test('a shooting star streaks now and then, upper right to lower left', () {
    var seen = 0;
    var gone = 0;
    for (var t = 0.0; t < 120; t += .05) {
      final a = shootingStar(t);
      if (a == null) {
        gone++;
        continue;
      }
      seen++;
      final b = shootingStar(t + .05);
      if (b != null && b.index == a.index) {
        expect(b.head.dx, lessThan(a.head.dx));
        expect(b.head.dy, greaterThan(a.head.dy));
      }
      expect(a.alpha, inInclusiveRange(0, 1));
    }
    // 120 sn'de ~18 yıldız; her biri ~1 sn görünür: çoğu zaman ekran boştur.
    expect(seen, inInclusiveRange(200, 600));
    expect(gone, greaterThan(seen));
  });

  test('shooting star fades out over the logo', () {
    for (var t = 0.0; t < 200; t += .02) {
      final s = shootingStar(t);
      if (s == null) continue;
      final nearLogo = (s.head - const Offset(800, 296)).distance < 70;
      if (nearLogo) expect(s.alpha, lessThan(.2));
    }
  });
}
