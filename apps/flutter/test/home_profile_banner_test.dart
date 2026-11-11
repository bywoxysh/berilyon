import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:berilyon_flutter/data/models/person.dart';
import 'package:berilyon_flutter/features/home/views/home_profile_panel.dart';
import 'package:berilyon_flutter/ui/core/data_image.dart';

// Two coloured frames plus valid GIF comment blocks. The upload is accepted by
// the 10 MB banner contract but its data URL exceeds the former 5M character cap.
Uint8List _largeGif() {
  final gif = base64Decode(
    'R0lGODlhCAAIAIEAAP8AAAAAAAAAAAAAACH/C05FVFNDQVBFMi4wAwEAAAAh+QQACgAAACwAAAAACAAIAAAIDwABCBxIsKDBgwgTKkwYEAAh+QQBCgABACwAAAAACAAIAIEAAP8AAAAAAAAAAAAIDwABCBxIsKDBgwgTKkwYEAA7',
  );
  final bytes = BytesBuilder()..add(gif.sublist(0, gif.length - 1));
  bytes.add([0x21, 0xfe]);
  final block = Uint8List(255);
  for (var n = 0; n < 16000; n++) {
    bytes.add([255]);
    bytes.add(block);
  }
  bytes.add([0, 0x3b]);
  return bytes.takeBytes();
}

void main() {
  test(
    'banner decoding accepts supported GIF sizes and bounds allocations',
    () {
      final gif = _largeGif();
      final source = 'data:image/gif;base64,${base64Encode(gif)}';
      expect(source.length, greaterThan(5000000));
      expect(decodeBannerImage(source), orderedEquals(gif));
      expect(decodeBannerImage('data:image/gif;base64,?'), isNull);
      expect(
        decodeBannerImage(
          'data:image/gif;base64,${base64Encode(Uint8List(10485761))}',
        ),
        isNull,
      );
    },
  );

  testWidgets(
    'saved banner updates in the account card and GIF keeps animating',
    (tester) async {
      Future<void> show(String? banner) => tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              child: HomeProfilePanel(
                person: Person(
                  id: 'me',
                  handle: 'me',
                  username: 'ben',
                  discriminator: '0001',
                  tag: 'ben#0001',
                  name: 'Ben',
                  banner: banner,
                ),
                onProfile: () {},
                status: const Text('Çevrimiçi'),
                controls: const [
                  Text('Mikrofon'),
                  Text('Kulaklık'),
                  Text('Ayarlar'),
                ],
              ),
            ),
          ),
        ),
      );
      await show(null);
      expect(find.byKey(const Key('home-user-banner')), findsNothing);
      await show('data:image/gif;base64,${base64Encode(_largeGif())}');
      final banner = find.byKey(const Key('home-user-banner'));
      expect(banner, findsOneWidget);
      final colours = <String>{};
      for (var n = 0; n < 6; n++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pump(const Duration(milliseconds: 120));
        final raw = find.descendant(
          of: banner,
          matching: find.byType(RawImage),
        );
        if (raw.evaluate().isEmpty) continue;
        final image = tester.widget<RawImage>(raw).image;
        if (image == null) continue;
        final pixels = await tester.runAsync(
          () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
        );
        colours.add(pixels!.buffer.asUint8List().take(4).join(','));
      }
      expect(
        colours.length,
        greaterThan(1),
        reason: 'The account banner must display successive GIF frames.',
      );
      await show(null);
      expect(find.byKey(const Key('home-user-banner')), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
