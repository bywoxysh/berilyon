import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:berilyon_flutter/data/services/window/window_service.dart';
import 'package:berilyon_flutter/ui/core/window_caption.dart';

void main() {
  const channel = MethodChannel('test/window');
  final calls = <String>[];

  setUp(() {
    calls.clear();
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call.method);
          return call.method == 'isMaximized' ? false : null;
        });
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('pencere servisi doğru komutları gönderir', () async {
    final service = WindowService(channel: channel);
    await service.setCustomFrame(true);
    await service.minimize();
    await service.toggleMaximize();
    await service.close();
    expect(await service.isMaximized(), isFalse);
    expect(calls, [
      'setCustomFrame',
      'minimize',
      'toggleMaximize',
      'closeWindow',
      'isMaximized',
    ]);
  });

  test('Windows dışında hiçbir şey göndermez', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final service = WindowService(channel: channel);
    await service.minimize();
    expect(calls, isEmpty);
  });

  testWidgets('başlık şeridi düğmeleri küçült ve kapat komutunu yollar', (
    tester,
  ) async {
    final service = WindowService(channel: channel);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: WindowStrip(window: service)),
      ),
    );
    await tester.pump();
    await tester.tap(find.bySemanticsLabel('Küçült'));
    await tester.tap(find.bySemanticsLabel('Kapat'));
    expect(calls, containsAllInOrder(['minimize', 'closeWindow']));
    debugDefaultTargetPlatformOverride = null;
  });
}
