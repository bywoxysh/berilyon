import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:berilyon_flutter/data/models/app_preferences.dart';
import 'package:berilyon_flutter/data/models/emoji_catalog.dart';
import 'package:berilyon_flutter/data/repositories/preferences_repository.dart';
import 'package:berilyon_flutter/features/settings/view_models/preferences_view_model.dart';
import 'package:berilyon_flutter/features/settings/views/settings_dialog.dart';
import 'package:berilyon_flutter/features/appearance/views/appearance_dialog.dart';
import 'package:berilyon_flutter/features/chat/views/widgets/emoji_picker_dialog.dart';
import 'package:berilyon_flutter/ui/core/draft_edit.dart';

import 'support/fake_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => EmojiCatalog.load());
  test('emoji replaces a selection and places caret after UTF-16 text', () {
    final value = insertDraftText(
      const TextEditingValue(
        text: 'Merhaba dostum',
        selection: TextSelection(baseOffset: 8, extentOffset: 15),
      ),
      '😀',
    );
    // Clamp invalid selection to the end rather than failing on stale input state.
    expect(value!.text, 'Merhaba dostum😀');
    final selected = insertDraftText(
      const TextEditingValue(
        text: 'Merhaba dostum',
        selection: TextSelection(baseOffset: 8, extentOffset: 14),
      ),
      '😀',
    );
    expect(selected!.text, 'Merhaba 😀');
    expect(selected.selection.baseOffset, 10);
    expect(selected.composing, TextRange.empty);
  });
  test(
    'emoji uses the API scalar limit while keeping UTF-16 caret offsets',
    () {
      final value = TextEditingValue(
        text: 'a' * 3999,
        selection: const TextSelection.collapsed(offset: 3999),
      );
      final full = insertDraftText(value, '😀')!;
      expect(full.text.runes.length, 4000);
      expect(full.selection.baseOffset, 4001);
      expect(insertDraftText(full, 'a'), isNull);
      expect(value.text.length, 3999);
      expect(insertDraftText(value, 'a')!.text.length, 4000);
    },
  );
  for (final size in [const Size(320, 568), const Size(640, 360)]) {
    testWidgets('emoji picker is accessible and scrollable at $size', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final semantics = tester.ensureSemantics();
      String? selected;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async => selected = await showDialog<String>(
                  context: context,
                  builder: (_) => const EmojiPickerDialog(),
                ),
                child: const Text('Aç'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Aç'));
      await tester.pumpAndSettle();
      final button = find.bySemanticsLabel('sırıtan yüz');
      expect(button, findsOneWidget);
      expect(
        tester.getSemantics(button),
        matchesSemantics(
          label: 'sırıtan yüz',
          isButton: true,
          hasTapAction: true,
        ),
      );
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(selected, '😀');
      expect(tester.takeException(), isNull);
      semantics.dispose();
    });
  }
  testWidgets(
    'settings and appearance expose separate controls on a compact screen',
    (tester) async {
      tester.view.physicalSize = const Size(390, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repository = PreferencesRepository(FakePreferences());
      final model = PreferencesViewModel(repository);
      addTearDown(repository.dispose);
      addTearDown(model.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: SettingsDialog(model: model)),
        ),
      );
      expect(find.text('Hareketi azalt'), findsOneWidget);
      expect(find.text('Koyu'), findsNothing);
      await tester.tap(find.widgetWithText(SwitchListTile, 'Hareketi azalt'));
      await tester.pumpAndSettle();
      expect(model.value.reduceMotion, isTrue);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: AppearanceDialog(model: model)),
        ),
      );
      expect(find.text('Hareketi azalt'), findsNothing);
      await tester.tap(find.text('Koyu'));
      await tester.pumpAndSettle();
      expect(model.value.theme, AppThemePreference.dark);
      expect(tester.takeException(), isNull);
    },
  );
}
