import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:berilyon_flutter/data/models/chat_message.dart';
import 'package:berilyon_flutter/data/models/person.dart';
import 'package:berilyon_flutter/features/chat/views/widgets/message_composer.dart';
import 'package:berilyon_flutter/features/chat/views/widgets/message_text.dart';

import 'support/fakes.dart';

void main() {
  test('formatting keeps selected emoji intact and the API scalar limit', () {
    final formatted = formatDraft(
      const TextEditingValue(
        text: 'a😀b',
        selection: TextSelection(baseOffset: 1, extentOffset: 3),
      ),
      '**',
    )!;
    expect(formatted.text, 'a**😀**b');
    expect(
      formatted.selection,
      const TextSelection(baseOffset: 3, extentOffset: 5),
    );
    expect(
      formatDraft(
        TextEditingValue(
          text: 'a' * 3999,
          selection: const TextSelection.collapsed(offset: 3999),
        ),
        '**',
      ),
      isNull,
    );
    final code = formatDraft(
      const TextEditingValue(
        text: 'öncekisonraki',
        selection: TextSelection.collapsed(offset: 6),
      ),
      '```',
      block: true,
    )!;
    expect(code.text, 'önceki\n```\nkod\n```\nsonraki');
  });

  test(
    'format toggle, nested emphasis and plain backslashes remain usable',
    () {
      final first = formatDraft(
        const TextEditingValue(
          text: 'seç',
          selection: TextSelection(baseOffset: 0, extentOffset: 3),
        ),
        '**',
      )!;
      expect(formatDraft(first, '**')!.text, 'seç');
      final bold = messageSpans(
        '**kalın ve *italik***',
        const TextStyle(),
      ).cast<TextSpan>().toList();
      expect(bold.map((s) => s.text).join(), 'kalın ve italik');
      expect(bold.last.style!.fontWeight, FontWeight.bold);
      expect(bold.last.style!.fontStyle, FontStyle.italic);
      final italic = messageSpans(
        '*italik ve **kalın***',
        const TextStyle(),
      ).cast<TextSpan>().toList();
      expect(italic.map((s) => s.text).join(), 'italik ve kalın');
      expect(italic.last.style!.fontWeight, FontWeight.bold);
      expect(italic.last.style!.fontStyle, FontStyle.italic);
      expect(
        messageSpans(
          r'C:\temp\file.txt',
          const TextStyle(),
        ).cast<TextSpan>().map((s) => s.text).join(),
        r'C:\temp\file.txt',
      );
      expect(
        messageSpans(
          r'\*normal\*',
          const TextStyle(),
        ).cast<TextSpan>().map((s) => s.text).join(),
        '*normal*',
      );
    },
  );

  test('formatting does not replace composing IME text', () {
    expect(
      formatDraft(
        const TextEditingValue(
          text: 'abc',
          selection: TextSelection.collapsed(offset: 3),
          composing: TextRange(start: 0, end: 3),
        ),
        '**',
      ),
      isNull,
    );
  });

  test('Markdown renders styles, literal code and authorized mention tags', () {
    final spans = messageSpans(
      '**kalın** *italik* `**kod** @other#0001`\n```dart\nprint("<script>");\n```\n@other#0001 @unknown#0001',
      const TextStyle(),
      accent: Colors.orange,
      mentions: const [MessageMention(personId: 'other', tag: 'other#0001')],
    ).cast<TextSpan>();
    expect(
      spans.firstWhere((s) => s.text == 'kalın').style!.fontWeight,
      FontWeight.bold,
    );
    expect(
      spans.firstWhere((s) => s.text == 'italik').style!.fontStyle,
      FontStyle.italic,
    );
    expect(
      spans
          .firstWhere((s) => s.text == '**kod** @other#0001')
          .style!
          .fontFamily,
      'monospace',
    );
    expect(
      spans.firstWhere((s) => s.text!.contains('print(')).text,
      'print("<script>");\n',
    );
    expect(
      spans.where((s) => s.text == '@other#0001').single.style!.color,
      Colors.orange,
    );
    expect(spans.map((s) => s.text).join(), contains('@unknown#0001'));
    expect(
      messageSpans(
        '```unfinished **raw**',
        const TextStyle(),
      ).cast<TextSpan>().map((s) => s.text).join(),
      '```unfinished **raw**',
    );
  });

  Future<({TextEditingController input, FocusNode focus})> pump(
    WidgetTester tester, {
    required VoidCallback onSend,
    bool uploading = false,
  }) async {
    final input = TextEditingController();
    final focus = FocusNode();
    addTearDown(input.dispose);
    addTearDown(focus.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: MessageComposer(
              controller: input,
              focusNode: focus,
              members: [Person.fromJson(personJson('other'))],
              onSend: onSend,
              onAttach: () {},
              onEmoji: () {},
              uploading: uploading,
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byType(TextField));
    await tester.pump();
    return (input: input, focus: focus);
  }

  testWidgets(
    'hardware Enter sends once and Shift+Enter inserts a line at the selection',
    (tester) async {
      var sends = 0;
      final p = await pump(tester, onSend: () => sends++);
      await tester.enterText(find.byType(TextField), 'ilk son');
      p.input.selection = const TextSelection.collapsed(offset: 3);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump();
      expect(p.input.text, 'ilk\n son');
      expect(sends, 0);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(sends, 1);
      expect(p.focus.hasFocus, isTrue);
    },
  );

  testWidgets(
    'mention suggestions use members, Enter chooses before sending, Escape dismisses',
    (tester) async {
      var sends = 0;
      final p = await pump(tester, onSend: () => sends++);
      await tester.enterText(find.byType(TextField), '@oth');
      await tester.pump();
      expect(find.text('@other#0001'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(p.input.text, '@other#0001 ');
      expect(sends, 0);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(sends, 1);
      await tester.enterText(find.byType(TextField), '@');
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(find.text('@other#0001'), findsNothing);
    },
  );

  testWidgets(
    'Ctrl+B formats selection and upload blocks hardware and IME send',
    (tester) async {
      var sends = 0;
      final p = await pump(tester, onSend: () => sends++, uploading: true);
      await tester.enterText(find.byType(TextField), 'seç');
      p.input.selection = const TextSelection(baseOffset: 0, extentOffset: 3);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();
      expect(p.input.text, '**seç**');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await tester.pump();
      expect(sends, 0);
    },
  );

  testWidgets(
    'compact composer hides the prompt on focus and has no formatting toolbar',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final p = await pump(tester, onSend: () {});
      final semantics = tester.ensureSemantics();
      p.focus.unfocus();
      await tester.pump();
      expect(find.text('Mesaj yaz'), findsOneWidget);
      await tester.tap(find.byType(TextField));
      await tester.pump();
      expect(find.text('Mesaj yaz'), findsNothing);
      expect(p.input.text, isEmpty);
      expect(find.bySemanticsLabel('Mesaj yaz'), findsOneWidget);
      expect(find.byIcon(Icons.format_bold), findsNothing);
      expect(find.byIcon(Icons.format_italic), findsNothing);
      expect(find.byIcon(Icons.code), findsNothing);
      expect(find.byIcon(Icons.data_object), findsNothing);
      expect(tester.takeException(), isNull);
      semantics.dispose();
    },
  );
}
