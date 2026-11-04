import 'dart:convert';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qubecord_flutter/ui/core/bounded_memory_image.dart';

// İki karelik küçük hareketli GIF (8x8).
final _gif = base64Decode(
  'R0lGODlhCAAIAIEAAP8AAAAAAAAAAAAAACH/C05FVFNDQVBFMi4wAwEAAAAh+QQACgAAACwAAAAACAAIAAAIDwABCBxIsKDBgwgTKkwYEAAh+QQBCgABACwAAAAACAAIAIEAAP8AAAAAAAAAAAAIDwABCBxIsKDBgwgTKkwYEAA7',
);

Future<void> _pump(
  WidgetTester tester, {
  GifPlayback playback = GifPlayback.hover,
  bool playNow = false,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Center(
        child: BoundedMemoryImage(
          bytes: _gif,
          width: 40,
          height: 40,
          playback: playback,
          playNow: playNow,
          fallback: const Text('yedek'),
        ),
      ),
    ),
  );
  // Durağan ilk kare gerçek bir kod çözücüyle çözülür.
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 200)),
  );
  await tester.pump();
}

void main() {
  testWidgets('a GIF avatar stays still until the mouse is over it', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.byType(RawImage), findsOneWidget);
    expect(find.byType(Image), findsNothing, reason: 'oynayan görüntü yok');
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(1, 1));
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(find.byType(BoundedMemoryImage)));
    await tester.pump();
    expect(find.byType(Image), findsOneWidget, reason: 'fareyle oynar');
    await mouse.moveTo(const Offset(1, 1));
    await tester.pump();
    expect(find.byType(Image), findsNothing, reason: 'fare çıkınca durur');
    expect(find.byType(RawImage), findsOneWidget);
  });

  testWidgets('always plays and playNow plays without the mouse', (
    tester,
  ) async {
    await _pump(tester, playback: GifPlayback.always);
    expect(find.byType(Image), findsOneWidget);
    await _pump(tester, playNow: true);
    expect(find.byType(Image), findsOneWidget);
    await _pump(tester);
    expect(find.byType(Image), findsNothing);
  });
}
