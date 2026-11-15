import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:berilyon_flutter/data/models/emoji_catalog.dart';
import 'package:berilyon_flutter/features/chat/views/widgets/emoji_picker_dialog.dart';
import 'package:berilyon_flutter/ui/core/draft_edit.dart';
import 'package:berilyon_flutter/ui/core/emoji_sequences.g.dart';
import 'package:berilyon_flutter/ui/core/emoji_text.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late EmojiCatalog catalog;
  setUpAll(() async => catalog = await EmojiCatalog.load());

  test(
    'bundled Unicode 18 catalog includes every group and complex variant',
    () {
      expect(catalog.version, '18.0');
      expect(catalog.entries, hasLength(3972));
      final emojis = catalog.entries.map((entry) => entry.text).toSet();
      expect(emojis, hasLength(3972));
      expect(catalog.groups, hasLength(10));
      expect(
        [for (var i = 0; i < 10; i++) catalog.search('', group: i).length],
        [172, 2430, 9, 161, 132, 221, 85, 268, 224, 270],
      );
      for (final text in [
        '😀',
        '❤️',
        '👍🏿',
        '👩🏽‍💻',
        '🧑🏿‍🤝‍🧑🏻',
        '👨‍👩‍👧‍👦',
        '🇹🇷',
        '🇺🇸',
        '1️⃣',
        '🏳️‍🌈',
        '🫪',
      ]) {
        expect(emojis, contains(text));
      }
      expect(catalog.entries.every((entry) => entry.label.isNotEmpty), isTrue);
      expect(rgiEmojiSequences, emojis);
      for (final emoji in emojis) {
        final painted = withEmojiFont(TextSpan(text: emoji));
        expect(painted.toPlainText(), emoji);
        expect(painted.children, hasLength(1), reason: emoji);
        expect(
          painted.children!.single.style!.fontFamily,
          'BerilyonEmoji',
          reason: emoji,
        );
      }
    },
  );

  test(
    'search accepts Turkish without accents, English, aliases and emoji',
    () {
      List<String> search(String query) =>
          catalog.search(query).map((entry) => entry.text).toList();
      expect(search('SIRITAN YUZ'), contains('😀'));
      expect(search('GÜLÜMSE'), contains('😀'));
      expect(search('grinning face'), contains('😀'));
      expect(search('TÜRKİYE'), ['🇹🇷']);
      expect(search('turkiye'), ['🇹🇷']);
      expect(search('👍🏿'), ['👍🏿']);
      expect(catalog.search('grinning', group: 9), isEmpty);
      expect(search('bulunmayan-bir-emoji-123'), isEmpty);
    },
  );

  test('emoji painting preserves ordinary text, digits and code styling', () {
    final span = withEmojiFont(
      const TextSpan(
        text: 'ABC 123 # * ☀︎ 😀 🇹🇷',
        style: TextStyle(fontFamily: 'Consolas', fontWeight: FontWeight.bold),
        children: [
          TextSpan(
            text: '❤️',
            style: TextStyle(backgroundColor: Colors.blue),
          ),
        ],
      ),
    );
    expect(span.toPlainText(), 'ABC 123 # * ☀︎ 😀 🇹🇷❤️');
    expect(span.style!.fontFamily, 'Consolas');
    expect(span.style!.fontWeight, FontWeight.bold);
    expect((span.children!.first as TextSpan).text, 'ABC 123 # * ☀︎ ');
    expect(span.children!.first.style, isNull);
    expect(span.children!.last.style!.backgroundColor, Colors.blue);
  });

  testWidgets('emoji input painting preserves IME and UTF-16 selection', (
    tester,
  ) async {
    final controller = EmojiTextEditingController(text: 'a😀b');
    addTearDown(controller.dispose);
    controller.value = const TextEditingValue(
      text: 'a😀b',
      selection: TextSelection.collapsed(offset: 3),
      composing: TextRange(start: 1, end: 3),
    );
    final before = controller.value;
    late TextSpan span;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            span = controller.buildTextSpan(
              context: context,
              style: const TextStyle(fontFamily: 'Arial'),
              withComposing: true,
            );
            return const SizedBox();
          },
        ),
      ),
    );
    expect(controller.value, before);
    expect(span.toPlainText(), before.text);
    final composing = span.children![1] as TextSpan;
    expect(composing.style!.decoration, TextDecoration.underline);
    expect(composing.children!.single.style!.fontFamily, 'BerilyonEmoji');
  });

  test('multi-person ZWJ insertion preserves all scalars and UTF-16 caret', () {
    const emoji = '🧑🏿‍🤝‍🧑🏻';
    final updated = insertDraftText(
      const TextEditingValue(
        text: 'ab',
        selection: TextSelection.collapsed(offset: 1),
      ),
      emoji,
    )!;
    expect(updated.text, 'a${emoji}b');
    expect(updated.selection.baseOffset, 1 + emoji.length);
    final full = TextEditingValue(
      text: 'a' * (4000 - emoji.runes.length),
      selection: TextSelection.collapsed(offset: 4000 - emoji.runes.length),
    );
    expect(insertDraftText(full, emoji)!.text.runes.length, 4000);
    expect(
      insertDraftText(full.copyWith(text: '${full.text}a'), emoji),
      isNull,
    );
  });

  Future<void> open(
    WidgetTester tester, {
    ValueChanged<String?>? onPick,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                final value = await showDialog<String>(
                  context: context,
                  builder: (_) => const EmojiPickerDialog(),
                );
                onPick?.call(value);
              },
              child: const Text('Aç'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Aç'));
    await tester.pumpAndSettle();
  }

  testWidgets('search finds and returns an intact mixed skin-tone sequence', (
    tester,
  ) async {
    String? selected;
    await open(tester, onPick: (value) => selected = value);
    // The full catalog stays lazy rather than constructing thousands of cells.
    expect(find.byType(Tooltip).evaluate().length, lessThan(100));
    await tester.enterText(find.byType(TextField), '🧑🏿‍🤝‍🧑🏻');
    await tester.pumpAndSettle();
    final cell = find.descendant(
      of: find.byType(GridView),
      matching: find.text('🧑🏿‍🤝‍🧑🏻'),
    );
    expect(cell, findsOneWidget);
    await tester.tap(cell);
    await tester.pumpAndSettle();
    expect(selected, '🧑🏿‍🤝‍🧑🏻');
  });

  testWidgets('category, empty result and clear search work together', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.text('Tüm emojiler'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Bayraklar'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bayraklar').last);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<DropdownButton<int>>(find.byType(DropdownButton<int>))
          .value,
      9,
    );
    await tester.enterText(find.byType(TextField), 'turkiye');
    await tester.pumpAndSettle();
    expect(find.text('🇹🇷'), findsOneWidget);
    expect(find.text('😀'), findsNothing);
    await tester.enterText(find.byType(TextField), 'grinning face');
    await tester.pumpAndSettle();
    expect(find.text('Emoji bulunamadı'), findsOneWidget);
    await tester.tap(find.byTooltip('Aramayı temizle'));
    await tester.pumpAndSettle();
    expect(find.text('Emoji bulunamadı'), findsNothing);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      '',
    );
  });

  testWidgets('large text on a compact window remains selectable', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await open(tester);
    expect(tester.takeException(), isNull);
    await tester.enterText(find.byType(TextField), 'turkiye');
    await tester.pumpAndSettle();
    await tester.tap(find.text('🇹🇷'));
    await tester.pumpAndSettle();
    expect(find.byType(EmojiPickerDialog), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
