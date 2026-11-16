import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:berilyon_flutter/core/migration/device_data_io.dart';
import 'package:berilyon_flutter/core/migration/legacy_brand.dart';

void main() {
  test('old storage keys move to the new namespace', () {
    expect(legacyStorageKey('berilyon.media.v1'), 'qubecord.media.v1');
    expect(legacyStorageKey('external.key'), isNull);
  });
  test(
    'device migration copies preferences and encrypted sessions once',
    () async {
      final root = await Directory.systemTemp.createTemp('berilyon-migration-');
      addTearDown(() => root.delete(recursive: true));
      final source = await Directory('${root.path}/old').create();
      final target = Directory('${root.path}/new');
      await File(
        '${source.path}/shared_preferences.json',
      ).writeAsString('preferences');
      await File(
        '${source.path}/flutter_secure_storage.dat',
      ).writeAsBytes([0, 255, 3]);
      await File('${source.path}/unexpected.exe').writeAsString('never copy');
      await copyLegacyDeviceFiles(source, target);
      expect(
        await File('${target.path}/flutter_secure_storage.dat').readAsBytes(),
        [0, 255, 3],
      );
      expect(await File('${target.path}/unexpected.exe').exists(), isFalse);
      await File(
        '${target.path}/shared_preferences.json',
      ).writeAsString('new preferences');
      await copyLegacyDeviceFiles(source, target);
      expect(
        await File('${target.path}/shared_preferences.json').readAsString(),
        'new preferences',
      );
      expect(
        await File('${source.path}/shared_preferences.json').readAsString(),
        'preferences',
      );
    },
  );
  test('device migration does not follow symbolic links', () async {
    final root = await Directory.systemTemp.createTemp('berilyon-migration-');
    addTearDown(() => root.delete(recursive: true));
    final source = await Directory('${root.path}/old').create();
    final target = Directory('${root.path}/new');
    final other = await File('${root.path}/other').writeAsString('private');
    await Link('${source.path}/shared_preferences.json').create(other.path);
    await copyLegacyDeviceFiles(source, target);
    expect(
      await File('${target.path}/shared_preferences.json').exists(),
      isFalse,
    );
  }, skip: Platform.isWindows);
}
