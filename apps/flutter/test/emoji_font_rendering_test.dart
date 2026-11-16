import 'dart:ui' as ui;
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'bundled emoji font paints visible color pixels, not blank glyphs',
    (tester) async {
      // Default widget tests use Ahem and cannot detect a broken real font asset.
      await tester.runAsync(() async {
        await (FontLoader('BerilyonEmoji')..addFont(
              rootBundle.load(
                'assets/fonts/NotoColorEmoji_WindowsCompatible.ttf',
              ),
            ))
            .load();
        for (final emoji in [
          '😀',
          '❤️',
          '👍🏿',
          '👩🏽‍💻',
          '🧑🏿‍🤝‍🧑🏻',
          '👨‍👩‍👧‍👦',
          '🇹🇷',
          '🇺🇸',
          '🏳️‍🌈',
          '1️⃣',
          '🫪',
        ]) {
          final recorder = ui.PictureRecorder();
          final canvas = ui.Canvas(recorder);
          final painter = TextPainter(
            text: TextSpan(
              text: emoji,
              style: const TextStyle(
                fontFamily: 'BerilyonEmoji',
                fontSize: 32,
                color: ui.Color(0xff000000),
              ),
            ),
            textDirection: ui.TextDirection.ltr,
          )..layout();
          painter.paint(canvas, ui.Offset.zero);
          final picture = recorder.endRecording();
          final image = await picture.toImage(80, 80);
          final data = (await image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          ))!;
          var colored = 0, visible = 0;
          for (var i = 0; i < data.lengthInBytes; i += 4) {
            final r = data.getUint8(i),
                g = data.getUint8(i + 1),
                b = data.getUint8(i + 2),
                a = data.getUint8(i + 3);
            if (a > 100) visible++;
            if (a > 100 &&
                ((r - g).abs() > 30 ||
                    (g - b).abs() > 30 ||
                    (r - b).abs() > 30)) {
              colored++;
            }
          }
          image.dispose();
          picture.dispose();
          painter.dispose();
          expect(
            visible,
            greaterThan(20),
            reason: '$emoji must paint visible pixels',
          );
          // Unicode neutral family silhouettes intentionally have gray artwork.
          if (emoji == '👨‍👩‍👧‍👦') continue;
          expect(
            colored,
            greaterThan(20),
            reason: '$emoji must have visible colored pixels',
          );
        }
      });
    },
  );
}
