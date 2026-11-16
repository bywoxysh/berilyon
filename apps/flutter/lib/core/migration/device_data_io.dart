import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'legacy_brand.dart';

/// Copy only known data files, with Windows DPAPI encryption left intact.
/// Existing Berilyon files take priority; links and executables are never copied.
Future<void> copyLegacyDeviceFiles(Directory source, Directory target) async {
  for (final name in [
    'shared_preferences.json',
    'flutter_secure_storage.dat',
  ]) {
    final old = File('${source.path}/$name');
    final next = File('${target.path}/$name');
    if (await FileSystemEntity.type(old.path, followLinks: false) !=
            FileSystemEntityType.file ||
        await FileSystemEntity.type(next.path, followLinks: false) !=
            FileSystemEntityType.notFound) {
      continue;
    }
    await target.create(recursive: true);
    final staging = File('${next.path}.migration');
    await old.copy(staging.path);
    await staging.rename(next.path);
  }
}

Future<void> migrateLegacyDeviceData() async {
  if (!Platform.isWindows) return;
  final target = await getApplicationSupportDirectory();
  for (final folder in [legacyWindowsSupportFolder]) {
    final legacy = Directory('${target.parent.path}/$folder');
    if (legacy.path != target.path) await copyLegacyDeviceFiles(legacy, target);
  }
}
