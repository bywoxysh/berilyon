import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qubecord_flutter/data/models/update_release.dart';
import 'package:qubecord_flutter/data/repositories/update_repository.dart';
import 'package:qubecord_flutter/features/settings/view_models/update_view_model.dart';
import 'package:qubecord_flutter/features/settings/views/update_settings.dart';
import 'package:qubecord_flutter/features/settings/views/update_banner.dart';

import 'support/update_fixture.dart';

void main() {
  testWidgets('global update banner shows ready release and protects calls', (
    tester,
  ) async {
    final service = FakeUpdates();
    final repository = UpdateRepository(service);
    final model = UpdateViewModel(repository);
    addTearDown(repository.dispose);
    addTearDown(model.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: UpdateBanner(model: model)),
      ),
    );
    expect(find.text('Güncelle ve yeniden başlat'), findsNothing);
    await repository.check();
    final call = Object();
    repository.protect(call, true);
    await tester.pump();
    expect(find.textContaining('görüşmenin bitmesini'), findsOneWidget);
    await tester.tap(find.text('Güncelle ve yeniden başlat'));
    expect(service.installs, 0);
    repository.protect(call, false);
    await tester.pump();
    await tester.tap(find.text('Güncelle ve yeniden başlat'));
    await tester.pump();
    expect(service.installs, 1);
  });
  test(
    'automatically downloads verified releases without installing',
    () async {
      final service = FakeUpdates();
      final repository = UpdateRepository(service);
      addTearDown(repository.dispose);
      await repository.check();
      expect(service.downloads, 1);
      expect(service.installs, 0);
      expect(repository.phase, UpdatePhase.ready);
      expect(repository.progress, 1);
    },
  );
  test('multiple activity owners block restart until all finish', () async {
    final service = FakeUpdates();
    final repository = UpdateRepository(service);
    addTearDown(repository.dispose);
    await repository.check();
    final call = Object(), export = Object();
    repository.protect(call, true);
    repository.protect(export, true);
    await repository.install();
    repository.protect(call, false);
    await repository.install();
    expect(service.installs, 0);
    expect(repository.phase, UpdatePhase.ready);
    repository.protect(export, false);
    await repository.install();
    expect(service.installs, 1);
  });
  test('activity starting during installer preparation defers exit', () async {
    final service = FakeUpdates();
    final repository = UpdateRepository(service);
    addTearDown(repository.dispose);
    await repository.check();
    service.beforeInstall = () async {
      repository.protect(Object(), true);
    };
    await repository.install();
    expect(service.installs, 0);
    expect(repository.phase, UpdatePhase.ready);
  });
  test(
    'concurrent checks coalesce and disposed late responses do not notify',
    () async {
      final response = Completer<UpdateRelease?>();
      final service = FakeUpdates()..onCheck = () => response.future;
      final repository = UpdateRepository(service);
      final checking = repository.check();
      await repository.check();
      expect(service.checks, 1);
      repository.dispose();
      response.complete(fakeRelease());
      await checking;
      expect(service.downloads, 0);
      expect(service.closed, true);
    },
  );
  test(
    'server and verification errors remain visible and are retryable',
    () async {
      final service = FakeUpdates()
        ..onCheck = () async => throw const FormatException('private URL');
      final repository = UpdateRepository(service);
      addTearDown(repository.dispose);
      await repository.check();
      expect(repository.phase, UpdatePhase.failed);
      expect(repository.error, isNot(contains('private URL')));
      service.onCheck = null;
      service.next = null;
      await repository.check();
      expect(repository.phase, UpdatePhase.current);
    },
  );
  testWidgets('automatic schedule starts once and stops on dispose', (
    tester,
  ) async {
    final service = FakeUpdates()..next = null;
    final repository = UpdateRepository(service);
    repository.start(
      firstCheck: const Duration(seconds: 1),
      interval: const Duration(seconds: 4),
    );
    repository.start();
    await tester.pump(const Duration(seconds: 1));
    expect(service.checks, 1);
    await tester.pump(const Duration(seconds: 3));
    expect(service.checks, 2);
    repository.dispose();
    await tester.pump(const Duration(seconds: 8));
    expect(service.checks, 2);
  });
  testWidgets('settings disable restart during a call and enable it after', (
    tester,
  ) async {
    final service = FakeUpdates();
    final repository = UpdateRepository(service);
    final model = UpdateViewModel(repository);
    addTearDown(() {
      model.dispose();
      repository.dispose();
    });
    await repository.check();
    final owner = Object();
    repository.protect(owner, true);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: UpdateSettings(model: model)),
      ),
    );
    final button = find.widgetWithText(
      FilledButton,
      'Güncelle ve yeniden başlat',
    );
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
    repository.protect(owner, false);
    await tester.pump();
    expect(tester.widget<FilledButton>(button).onPressed, isNotNull);
  });
}
