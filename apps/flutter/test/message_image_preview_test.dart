import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qubecord_flutter/data/models/chat_message.dart';
import 'package:qubecord_flutter/features/chat/views/widgets/message_bubble.dart';
import 'package:qubecord_flutter/features/chat/views/widgets/message_image_preview.dart';
import 'package:qubecord_flutter/ui/core/bounded_memory_image.dart';
import 'package:qubecord_flutter/ui/core/theme/app_theme.dart';

const image = Attachment(
  id: 'image1',
  name: 'screenshot.png',
  size: 86 * 1024,
  mime: 'image/png',
  url: '/v1/files/image1',
);
final png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAgAAAAICAIAAABLbSncAAAAEklEQVR4nGP4z8CAFzGMSgMAUZNr0XZbMjUAAAAASUVORK5CYII=',
);

Widget app(
  Future<Uint8List> Function(Attachment) load,
  VoidCallback open, {
  Attachment attachment = image,
  double width = 390,
}) => MaterialApp(
  theme: appTheme(Brightness.dark),
  home: Scaffold(
    body: SizedBox(
      width: width,
      child: MessageBubble(
        message: ChatMessage(
          id: 'm',
          conversationId: 'c',
          authorId: 'p',
          clientId: 'client',
          text: '',
          position: '1',
          createdAt: DateTime(2026),
          attachments: [attachment],
        ),
        author: null,
        mine: true,
        onFile: (_) => open(),
        loadImage: load,
        onEdit: () {},
        onDelete: () {},
      ),
    ),
  ),
);

void main() {
  testWidgets(
    'PNG renders inline, opens on tap and does not reload on rebuild',
    (tester) async {
      var loads = 0, opens = 0;
      Future<Uint8List> load(Attachment a) async {
        expect(a.id, 'image1');
        loads++;
        return png;
      }

      await tester.pumpWidget(app(load, () => opens++));
      await tester.pumpAndSettle();
      expect(find.byType(BoundedMemoryImage), findsOneWidget);
      expect(find.text('screenshot.png · 86 KB'), findsNothing);
      await tester.tap(find.byType(MessageImagePreview));
      await tester.pump();
      expect(opens, 1);
      await tester.pumpWidget(app(load, () => opens++));
      await tester.pumpAndSettle();
      expect(loads, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('failed preview keeps the attachment accessible', (tester) async {
    var opens = 0;
    await tester.pumpWidget(
      app((_) async => throw Exception('offline'), () => opens++),
    );
    await tester.pumpAndSettle();
    expect(find.text('screenshot.png · 86 KB'), findsOneWidget);
    await tester.tap(find.text('screenshot.png · 86 KB'));
    expect(opens, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('invalid image falls back without decoding', (tester) async {
    await tester.pumpWidget(app((_) async => Uint8List(16), () {}));
    await tester.pumpAndSettle();
    expect(find.byType(BoundedMemoryImage), findsNothing);
    expect(find.text('screenshot.png · 86 KB'), findsOneWidget);
  });

  testWidgets(
    'non-image attachment stays a file and is not downloaded for preview',
    (tester) async {
      var loads = 0;
      await tester.pumpWidget(
        app(
          (_) async {
            loads++;
            return png;
          },
          () {},
          attachment: const Attachment(
            id: 'pdf',
            name: 'document.pdf',
            size: 1024,
            mime: 'application/pdf',
            url: '/v1/files/pdf',
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(MessageImagePreview), findsNothing);
      expect(find.text('document.pdf · 1 KB'), findsOneWidget);
      expect(loads, 0);
    },
  );
}
