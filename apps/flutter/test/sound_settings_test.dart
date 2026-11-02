import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qubecord_flutter/data/models/sound_preferences.dart';
import 'package:qubecord_flutter/data/repositories/notification_sounds.dart';
import 'package:qubecord_flutter/data/repositories/preferences_repository.dart';
import 'package:qubecord_flutter/features/settings/view_models/preferences_view_model.dart';
import 'package:qubecord_flutter/features/settings/views/settings_dialog.dart';
import 'package:qubecord_flutter/ui/core/theme/app_theme.dart';

import 'support/fake_preferences.dart';
import 'support/fake_notification_audio.dart';

void main() {
  for (final size in [const Size(1100, 800), const Size(390, 844)]) {
    testWidgets('sound tab saves changes and previews at $size', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repository = PreferencesRepository(FakePreferences());
      final model = PreferencesViewModel(repository);
      final audio = FakeAudio();
      final sounds = NotificationSounds(repository, audio);
      addTearDown(() {
        sounds.dispose();
        model.dispose();
        repository.dispose();
      });
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme(Brightness.dark),
          home: Scaffold(
            body: SettingsDialog(model: model, sounds: sounds, initialTab: 3),
          ),
        ),
      );
      expect(find.text('Bildirim sesleri'), findsOneWidget);
      expect(find.textContaining('henüz bağlı değil'), findsNothing);
      await tester.tap(find.byTooltip('Yeni mesaj sesini dinle'));
      await tester.pump();
      expect(audio.played, [NotificationCue.message]);
      await tester.tap(find.text('Yeni mesaj'));
      await tester.pump();
      expect(model.value.sounds.messages, false);
      expect(
        tester
            .widget<IconButton>(
              find.widgetWithIcon(IconButton, Icons.play_circle_outline).first,
            )
            .onPressed,
        isNull,
      );
      await tester.tap(find.text('Bildirim seslerini aç'));
      await tester.pump();
      expect(model.value.sounds.enabled, false);
      expect(tester.widget<Slider>(find.byType(Slider)).onChanged, isNull);
      expect(tester.takeException(), isNull);
    });
  }
}
