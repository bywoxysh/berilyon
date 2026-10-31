import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qubecord_flutter/data/services/tray/tray_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('tray service forwards platform calls to registered callbacks', () async {
    const channel = MethodChannel('qubecord/tray_test');
    final service = TrayService(channel: channel);
    service.initialize();

    var muted = false;
    var deafened = false;
    var voiceSettingsOpened = false;
    var updatesChecked = false;
    var thanksOpened = false;

    service.onToggleMute = () => muted = true;
    service.onToggleDeafen = () => deafened = true;
    service.onOpenVoiceSettings = () => voiceSettingsOpened = true;
    service.onCheckUpdates = () => updatesChecked = true;
    service.onOpenThanks = () => thanksOpened = true;

    // Simulate method channel calls from native runner
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const codec = StandardMethodCodec();

    await messenger.handlePlatformMessage(
      channel.name,
      codec.encodeMethodCall(const MethodCall('toggleMute')),
      (_) {},
    );
    expect(muted, true);

    await messenger.handlePlatformMessage(
      channel.name,
      codec.encodeMethodCall(const MethodCall('toggleDeafen')),
      (_) {},
    );
    expect(deafened, true);

    await messenger.handlePlatformMessage(
      channel.name,
      codec.encodeMethodCall(const MethodCall('openVoiceSettings')),
      (_) {},
    );
    expect(voiceSettingsOpened, true);

    await messenger.handlePlatformMessage(
      channel.name,
      codec.encodeMethodCall(const MethodCall('checkUpdates')),
      (_) {},
    );
    expect(updatesChecked, true);

    await messenger.handlePlatformMessage(
      channel.name,
      codec.encodeMethodCall(const MethodCall('openThanks')),
      (_) {},
    );
    expect(thanksOpened, true);

    service.dispose();
  });
}

