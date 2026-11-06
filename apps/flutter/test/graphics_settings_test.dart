import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qubecord_flutter/data/services/window/graphics_service.dart';
import 'package:qubecord_flutter/features/settings/views/graphics_settings.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('qubecord/window');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  void nativeWidgets(String name, WidgetTesterCallback callback) {
    testWidgets(
      name,
      callback,
      variant: TargetPlatformVariant.only(TargetPlatform.windows),
    );
  }

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    debugDefaultTargetPlatformOverride = null;
  });

  nativeWidgets(
    'saves graphics preference and reports restart without restarting',
    (tester) async {
      var enabled = true;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'setHardwareAcceleration') {
          enabled = (call.arguments as Map)['enabled'] as bool;
        }
        return {'supported': true, 'enabled': enabled, 'active': true};
      });
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: GraphicsSettings())),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();
      expect(enabled, false);
      expect(
        tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
        false,
      );
      expect(find.textContaining('yeniden başlatınca'), findsOneWidget);
      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();
      expect(enabled, true);
      expect(find.textContaining('yeniden başlatınca'), findsNothing);
    },
  );

  nativeWidgets('stock engine cannot offer a nonfunctional toggle', (
    tester,
  ) async {
    messenger.setMockMethodCallHandler(
      channel,
      (_) async => {'supported': false, 'enabled': true, 'active': true},
    );
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: GraphicsSettings())),
    );
    await tester.pumpAndSettle();
    expect(
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).onChanged,
      isNull,
    );
  });

  nativeWidgets('failed persistence retains the saved mode', (tester) async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'setHardwareAcceleration') {
        throw PlatformException(code: 'write_failed');
      }
      return {'supported': true, 'enabled': true, 'active': true};
    });
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: GraphicsSettings())),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();
    expect(
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
      true,
    );
    expect(find.textContaining('kaydedilemedi'), findsOneWidget);
  });

  nativeWidgets('unsupported native platforms hide the setting', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: GraphicsSettings())),
    );
    await tester.pumpAndSettle();
    expect(find.byType(SwitchListTile), findsNothing);
  });

  test(
    'missing native channel is unsupported, not a saved preference',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      messenger.setMockMethodCallHandler(
        channel,
        (_) async => throw MissingPluginException(),
      );
      expect((await const GraphicsService().read()).supported, false);
    },
  );

  test('malformed native reply is rejected', () {
    expect(
      () => GraphicsState.fromMap({'supported': true}),
      throwsFormatException,
    );
  });
}
