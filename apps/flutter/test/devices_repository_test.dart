import 'package:flutter_test/flutter_test.dart';
import 'package:qubecord_flutter/data/models/media_device.dart';
import 'package:qubecord_flutter/data/repositories/devices_repository.dart';
import 'package:qubecord_flutter/data/services/media/devices_service.dart';
import 'package:qubecord_flutter/data/repositories/media_preferences_repository.dart';
import 'support/fake_preferences.dart';

class FakeDevices implements DevicesService {
  List<MediaDeviceInfo> found = [
    const MediaDeviceInfo(
      'usb-mic',
      'USB mikrofon',
      MediaDeviceKind.microphone,
    ),
    const MediaDeviceInfo('headset', 'Kulaklık', MediaDeviceKind.speaker),
  ];
  bool denied = false;
  bool switchFails = false;
  int permissionRequests = 0;
  MediaDeviceInfo? applied;
  @override
  bool supportsSelection(MediaDeviceKind kind) => true;
  @override
  Future<List<MediaDeviceInfo>> enumerate() async => found;
  @override
  Future<void> requestMicrophonePermission() async {
    permissionRequests++;
    if (denied) throw StateError('Permission denied');
  }

  @override
  Future<void> select(MediaDeviceInfo device) async {
    if (switchFails) throw StateError('Device in use');
    applied = device;
  }
}

void main() {
  test(
    'saved mixer selection is restored before a call, even without settings',
    () async {
      final storage = FakePreferences();
      final saved = MediaPreferencesRepository(storage);
      await saved.saveDevice(
        const MediaDeviceInfo(
          'usb-mic',
          'USB mikrofon',
          MediaDeviceKind.microphone,
        ),
      );
      final service = FakeDevices();
      final repository = DevicesRepository(
        service,
        preferences: MediaPreferencesRepository(storage),
      );
      addTearDown(repository.dispose);
      await repository.prepareForCall();
      expect(service.applied?.id, 'usb-mic');
      expect(repository.selected(MediaDeviceKind.microphone), 'usb-mic');
      expect(service.permissionRequests, 0);
      await repository.select(
        MediaDeviceKind.microphone,
        MediaDeviceInfo.automaticId,
      );
      final nextService = FakeDevices();
      final next = DevicesRepository(
        nextService,
        preferences: MediaPreferencesRepository(storage),
      );
      addTearDown(next.dispose);
      await next.prepareForCall();
      expect(
        next.selected(MediaDeviceKind.microphone),
        MediaDeviceInfo.automaticId,
      );
      expect(nextService.applied, isNull);
    },
  );

  test(
    'unplugged mixer falls back temporarily and its preference returns on reconnect',
    () async {
      final storage = FakePreferences();
      final saved = MediaPreferencesRepository(storage);
      await saved.saveDevice(
        const MediaDeviceInfo(
          'old-id',
          'USB mikrofon',
          MediaDeviceKind.microphone,
        ),
      );
      final service = FakeDevices()..found = [];
      final repository = DevicesRepository(service, preferences: saved);
      addTearDown(repository.dispose);
      await repository.prepareForCall();
      expect(
        repository.selected(MediaDeviceKind.microphone),
        MediaDeviceInfo.automaticId,
      );
      expect(saved.device(MediaDeviceKind.microphone)?.id, 'old-id');
      service.found = [
        const MediaDeviceInfo(
          'new-id',
          'USB mikrofon',
          MediaDeviceKind.microphone,
        ),
      ];
      await repository.refresh();
      expect(service.applied?.id, 'new-id');
      service.found = [];
      await repository.refresh();
      expect(service.applied?.id, MediaDeviceInfo.automaticId);
      expect(saved.device(MediaDeviceKind.microphone)?.id, 'old-id');
    },
  );

  test('duplicate mixer labels are not guessed after IDs change', () async {
    final saved = MediaPreferencesRepository(FakePreferences());
    await saved.saveDevice(
      const MediaDeviceInfo('old', 'Mixer', MediaDeviceKind.microphone),
    );
    final service = FakeDevices()
      ..found = [
        const MediaDeviceInfo('one', 'Mixer', MediaDeviceKind.microphone),
        const MediaDeviceInfo('two', 'Mixer', MediaDeviceKind.microphone),
      ];
    final repository = DevicesRepository(service, preferences: saved);
    addTearDown(repository.dispose);
    await repository.prepareForCall();
    expect(service.applied, isNull);
  });

  test(
    'enumeration does not request microphone permission implicitly',
    () async {
      final service = FakeDevices();
      final repository = DevicesRepository(service);
      addTearDown(repository.dispose);
      await repository.refresh();
      expect(service.permissionRequests, 0);
      expect(repository.devices.map((d) => d.label), [
        'USB mikrofon',
        'Kulaklık',
      ]);
      await repository.select(MediaDeviceKind.microphone, 'usb-mic');
      expect(service.applied?.id, 'usb-mic');
      expect(repository.selected(MediaDeviceKind.microphone), 'usb-mic');
    },
  );

  test(
    'starts automatic and can return to automatic after a manual choice',
    () async {
      final service = FakeDevices();
      final repository = DevicesRepository(service);
      addTearDown(repository.dispose);
      for (final kind in MediaDeviceKind.values) {
        expect(repository.selected(kind), MediaDeviceInfo.automaticId);
      }
      await repository.refresh();
      await repository.select(MediaDeviceKind.microphone, 'usb-mic');
      await repository.select(
        MediaDeviceKind.microphone,
        MediaDeviceInfo.automaticId,
      );
      expect(
        repository.selected(MediaDeviceKind.microphone),
        MediaDeviceInfo.automaticId,
      );
      expect(service.applied?.id, MediaDeviceInfo.automaticId);
      expect(service.permissionRequests, 0);
    },
  );

  test('permission denial is recoverable and leaves no busy state', () async {
    final service = FakeDevices()..denied = true;
    final repository = DevicesRepository(service);
    addTearDown(repository.dispose);
    await repository.refresh(requestPermission: true);
    expect(repository.error, isNotNull);
    expect(repository.busy, false);
    service.denied = false;
    await repository.refresh(requestPermission: true);
    expect(repository.error, isNull);
    expect(repository.devices, hasLength(2));
  });

  test('failed switching does not claim the device was selected', () async {
    final service = FakeDevices()..switchFails = true;
    final repository = DevicesRepository(service);
    addTearDown(repository.dispose);
    await repository.refresh();
    await repository.select(MediaDeviceKind.microphone, 'usb-mic');
    expect(repository.error, isNotNull);
    expect(
      repository.selected(MediaDeviceKind.microphone),
      MediaDeviceInfo.automaticId,
    );
  });

  test(
    'refresh clears a disconnected selection and rejects stale IDs',
    () async {
      final service = FakeDevices();
      final repository = DevicesRepository(service);
      addTearDown(repository.dispose);
      await repository.refresh();
      await repository.select(MediaDeviceKind.microphone, 'usb-mic');
      service.found = [];
      await repository.refresh();
      expect(service.applied?.id, MediaDeviceInfo.automaticId);
      expect(
        repository.selected(MediaDeviceKind.microphone),
        MediaDeviceInfo.automaticId,
      );
      await repository.select(MediaDeviceKind.microphone, 'usb-mic');
      expect(repository.error, isNotNull);
      expect(repository.devices, isEmpty);
    },
  );

  test(
    'async enumeration after disposal does not notify disposed listeners',
    () async {
      final repository = DevicesRepository(FakeDevices());
      final pending = repository.refresh();
      repository.dispose();
      await pending;
    },
  );
}
