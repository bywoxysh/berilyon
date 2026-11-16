import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:berilyon_flutter/data/models/media_device.dart';
import 'package:berilyon_flutter/data/repositories/devices_repository.dart';
import 'package:berilyon_flutter/data/repositories/preferences_repository.dart';
import 'package:berilyon_flutter/data/services/media/devices_service.dart';
import 'package:berilyon_flutter/features/settings/view_models/devices_view_model.dart';
import 'package:berilyon_flutter/features/settings/view_models/preferences_view_model.dart';
import 'package:berilyon_flutter/features/settings/views/settings_dialog.dart';
import 'support/fake_preferences.dart';

class _Devices implements DevicesService {
  MediaDeviceInfo? selected;
  @override
  bool supportsSelection(MediaDeviceKind kind) =>
      kind != MediaDeviceKind.speaker;
  @override
  Future<void> requestMicrophonePermission() async {}
  @override
  Future<List<MediaDeviceInfo>> enumerate() async => const [
    MediaDeviceInfo(
      'real-usb',
      'USB test microphone',
      MediaDeviceKind.microphone,
    ),
  ];
  @override
  Future<void> select(MediaDeviceInfo device) async {
    selected = device;
  }
}

void main() {
  testWidgets(
    'redesigned settings keep real device enumeration and selection',
    (tester) async {
      final service = _Devices();
      final repository = DevicesRepository(service);
      final devices = DevicesViewModel(repository);
      final preferencesRepository = PreferencesRepository(FakePreferences());
      final preferences = PreferencesViewModel(preferencesRepository);
      tester.view.physicalSize = const Size(1200, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SettingsDialog(
              model: preferences,
              devices: devices,
              initialTab: 2,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Dahili Mikrofon'), findsNothing);
      expect(preferences.value.autoGainControl, isFalse);
      await tester.tap(find.text('Otomatik mikrofon kazancı'));
      await tester.pumpAndSettle();
      expect(preferences.value.autoGainControl, isTrue);
      await tester.tap(find.text('Akıllı gürültü azaltma'));
      await tester.pumpAndSettle();
      expect(preferences.value.noiseSuppression, isFalse);
      expect(find.text('Mikrofon izni ver'), findsNothing);
      expect(find.text('Aygıtları yenile'), findsNothing);
      await tester.ensureVisible(
        find.byKey(const ValueKey(MediaDeviceKind.microphone)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey(MediaDeviceKind.microphone)));
      await tester.pumpAndSettle();
      await tester.tap(find.text('USB test microphone').last);
      await tester.pumpAndSettle();
      expect(service.selected?.id, 'real-usb');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      devices.dispose();
      repository.dispose();
      preferences.dispose();
      preferencesRepository.dispose();
    },
  );
}
