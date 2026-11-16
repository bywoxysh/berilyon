import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:berilyon_flutter/data/models/app_preferences.dart';
import 'package:berilyon_flutter/data/services/media/noise/audio_preference_controller.dart';
import 'package:berilyon_flutter/data/services/media/noise/voice_filter_health.dart';
import 'package:berilyon_flutter/data/services/media/noise/voice_filter_diagnostics.dart';

void main() {
  const balanced = AppPreferences();
  final strong = balanced.copyWith(strongNoiseSuppression: true);
  test(
    'latest queued preference wins and only engine acknowledgement advances applied',
    () async {
      final gate = Completer<void>();
      final seen = <bool>[];
      final controller = AudioPreferenceController(balanced, (p, r) async {
        seen.add(p.strongNoiseSuppression);
        if (seen.length == 1) await gate.future;
        return true;
      });
      addTearDown(controller.dispose);
      controller.confirm(balanced, 0);
      final first = controller.update(strong);
      await Future<void>.delayed(Duration.zero);
      expect(controller.applied, isNull);
      final second = controller.update(balanced);
      final last = controller.update(strong);
      expect(controller.desired.strongNoiseSuppression, isTrue);
      gate.complete();
      await Future.wait([first, second, last]);
      expect(seen, [true, true]);
      expect(controller.applied?.strongNoiseSuppression, isTrue);
      expect(controller.appliedRevision, controller.revision);
    },
  );
  test(
    'identical preferences retry failed capture without a fake success',
    () async {
      var attempts = 0;
      final controller = AudioPreferenceController(balanced, (p, r) async {
        if (++attempts == 1) throw StateError('capture failed');
        return true;
      });
      addTearDown(controller.dispose);
      await expectLater(controller.update(strong), throwsStateError);
      expect(controller.desired, strong);
      expect(controller.applied, isNull);
      expect(controller.error, isA<StateError>());
      await controller.update(strong);
      expect(attempts, 2);
      expect(controller.applied, strong);
      expect(controller.error, isNull);
    },
  );
  test(
    'muted staging and disposed/late capture cannot claim application',
    () async {
      final controller = AudioPreferenceController(
        balanced,
        (p, r) async => false,
      );
      await controller.update(strong);
      expect(controller.applied, isNull);
      controller.confirm(balanced, 0);
      expect(controller.applied, isNull);
      controller.confirm(strong, controller.revision);
      expect(controller.applied, strong);
      controller.invalidate(StateError('DSP stopped'));
      expect(controller.applied, isNull);
      controller.dispose();
      await controller.retry();
    },
  );
  testWidgets('health requires actual blocks and detects runtime failure', (
    tester,
  ) async {
    final health = VoiceFilterHealth(7, true);
    health.start(
      () async => {
        'revision': 7,
        'strong': true,
        'state': 'running',
        'successfulBlocks': 1,
      },
    );
    health.accept({'revision': 7, 'strong': true, 'state': 'running'});
    expect(health.value.running, isFalse);
    await tester.pump(const Duration(milliseconds: 250));
    expect(health.value.running, isTrue);
    health.accept({
      'revision': 7,
      'strong': true,
      'state': 'running',
      'successfulBlocks': 1,
      'failedBlocks': 1,
    });
    expect(health.value.error, isNotNull);
    health.stop();
  });
  test('wrong profile/revision is rejected and dBFS is normalized RMS', () {
    final health = VoiceFilterHealth(4, true);
    health.accept({
      'revision': 3,
      'strong': true,
      'state': 'running',
      'successfulBlocks': 9,
    });
    expect(health.value.running, isFalse);
    expect(health.value.error, contains('revision'));
    expect(VoiceFilterSnapshot.dbfs(1), 0);
    expect(VoiceFilterSnapshot.dbfs(.5), closeTo(-6.0206, .0001));
    expect(VoiceFilterSnapshot.dbfs(0), closeTo(-120, .0001));
    health.stop();
  });
}
