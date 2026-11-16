import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:berilyon_flutter/core/media/encoded_image_size.dart';
import 'package:berilyon_flutter/data/services/profile_image_service.dart';
import 'package:berilyon_flutter/features/profile/views/image_editor_dialog.dart';
import 'package:berilyon_flutter/ui/core/theme/app_theme.dart';

Future<Uint8List> _png(int width, int height) async {
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawRect(
    Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
    Paint()..color = const Color(0xffe95420),
  );
  final image = await recorder.endRecording().toImage(width, height);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}

/// Smallest valid GIF89a (1x1), used to prove animated files are kept as is.
final _gif = Uint8List.fromList([
  0x47, 0x49, 0x46, 0x38, 0x39, 0x61, 0x01, 0x00, 0x01, 0x00, 0x80, 0x00, //
  0x00, 0x00, 0x00, 0x00, 0xff, 0xff, 0xff, 0x21, 0xf9, 0x04, 0x01, 0x00,
  0x00, 0x00, 0x00, 0x2c, 0x00, 0x00, 0x00, 0x00, 0x01, 0x00, 0x01, 0x00,
  0x00, 0x02, 0x02, 0x44, 0x01, 0x00, 0x3b,
]);

void main() {
  testWidgets('apply returns a square 512 png after rotate and zoom', (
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
    var finished = false;
    unawaited(
      showImageEditor(context, source).then((value) {
        output = value;
        finished = true;
      }),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 500)),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Görsel Düzenle'), findsOneWidget);
    expect(find.text('100%'), findsOneWidget);
    expect(find.text('Profilde böyle görünecek'), findsOneWidget);
    expect(find.text('Sohbet'), findsOneWidget);
    await tester.tap(find.byTooltip('Sağa döndür'));
    await tester.tap(find.byTooltip('Yakınlaştır').first);
    await tester.pump();
    expect(find.text('125%'), findsOneWidget);
    await tester.tap(find.text('Uygula'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 800)),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(finished, isTrue);
    final size = encodedImageSize(output!);
    expect(size, isNotNull);
    expect(size!.width, 512);
    expect(size.height, 512);
  });

  testWidgets('cancel returns nothing and unsupported files are refused', (
    tester,
  ) async {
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
    Uint8List? output = Uint8List(1);
    unawaited(
      showImageEditor(context, Uint8List.fromList([1, 2, 3, 4])).then((v) {
        output = v;
      }),
    );
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Bu dosya biçimi desteklenmiyor'),
      findsOneWidget,
    );
    final apply = tester.widget<FilledButton>(find.byType(FilledButton));
    expect(apply.onPressed, isNull);
    await tester.tap(find.text('İptal'));
    await tester.pumpAndSettle();
    expect(output, isNull);
  });

  test('a GIF is recognised and kept byte for byte', () async {
    expect(isGifImage(_gif), isTrue);
    expect(encodedImageSize(_gif)!.width, 1);
    final dataUrl = await const ProfileImageService().normalize(_gif);
    expect(dataUrl, startsWith('data:image/gif;base64,'));
    expect(base64Decode(dataUrl.split(',').last), _gif);
  });

  testWidgets('a GIF can be moved, zoomed and is cropped to 256 px', (
    tester,
  ) async {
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
    unawaited(showImageEditor(context, _gif).then((v) => output = v));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byTooltip('Sağa döndür'), findsOneWidget);
    expect(find.text('Profilde böyle görünecek'), findsOneWidget);
    await tester.tap(find.byTooltip('Yakınlaştır').first);
    await tester.pump();
    await tester.tap(find.text('Uygula'));
    // The cropper yields between frames (fake clock) and renders on the
    // engine (real clock), so alternate both until it finishes.
    for (var i = 0; i < 40 && output == null; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(output, isNotNull);
    expect(isGifImage(output!), isTrue);
    expect(encodedImageSize(output!)!.width, 256);
  });

  testWidgets('a very large picture is refused with its size, not silently', (
    tester,
  ) async {
    // A PNG header declaring 9000x9000: only the header is read, never decoded.
    final header = ByteData(33)
      ..setUint8(0, 137)
      ..setUint8(1, 80)
      ..setUint8(2, 78)
      ..setUint8(3, 71)
      ..setUint8(4, 13)
      ..setUint8(5, 10)
      ..setUint8(6, 26)
      ..setUint8(7, 10)
      ..setUint32(8, 13)
      ..setUint8(12, 73)
      ..setUint8(13, 72)
      ..setUint8(14, 68)
      ..setUint8(15, 82)
      ..setUint32(16, 9000)
      ..setUint32(20, 9000);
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
    unawaited(
      showImageEditor(context, header.buffer.asUint8List()).then((_) {}),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('9000×9000'), findsOneWidget);
  });
}

