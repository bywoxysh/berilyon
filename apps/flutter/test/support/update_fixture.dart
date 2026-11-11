import 'dart:convert';

import 'package:crypto/crypto.dart' as hashes;
import 'package:cryptography/cryptography.dart';
import 'package:berilyon_flutter/data/models/update_release.dart';
import 'package:berilyon_flutter/data/services/updates/signed_update_manifest.dart';
import 'package:berilyon_flutter/data/services/updates/update_service.dart';

final updateNow = DateTime.utc(2026, 10, 29, 12);
final updatePackage = <int>[0x4d, 0x5a, 1, 2, 3];
final updateFeed = Uri.parse(
  'https://qubezone.com/berilyon-client/flutter-updates/preview/windows-x64/latest.json',
);

Future<SimpleKeyPair> updateKey() =>
    Ed25519().newKeyPairFromSeed(List.generate(32, (i) => i));

Future<SignedUpdateManifest> updateVerifier() async => SignedUpdateManifest(
  keys: {'test-key': (await (await updateKey()).extractPublicKey()).bytes},
  feed: updateFeed,
  channel: 'preview',
  platform: 'windows-x64',
);

Map<String, dynamic> updatePayload([Map<String, dynamic> changes = const {}]) =>
    {
      'schemaVersion': 1,
      'channel': 'preview',
      'platform': 'windows-x64',
      'version': '0.1.1',
      'build': 2,
      'issuedAt': updateNow.toIso8601String(),
      'expiresAt': updateNow.add(const Duration(days: 7)).toIso8601String(),
      'url': updateFeed
          .resolve('Berilyon-Flutter-Preview-0.1.1.2-win-x64-Setup.exe')
          .toString(),
      'bytes': updatePackage.length,
      'sha256': hashes.sha256.convert(updatePackage).toString(),
      ...changes,
    };

Future<String> updateEnvelope([Map<String, dynamic> changes = const {}]) async {
  final bytes = utf8.encode(jsonEncode(updatePayload(changes)));
  final signature = await Ed25519().sign(bytes, keyPair: await updateKey());
  return jsonEncode({
    'keyId': 'test-key',
    'payload': base64Encode(bytes),
    'signature': base64Encode(signature.bytes),
  });
}

UpdateRelease fakeRelease() => UpdateRelease(
  version: '0.1.1',
  build: 2,
  channel: 'preview',
  platform: 'windows-x64',
  url: updateFeed.resolve('Berilyon-Flutter-Preview-Setup.exe'),
  sha256: '0' * 64,
  bytes: 5,
  expiresAt: updateNow.add(const Duration(days: 7)),
);

class FakeUpdates implements UpdateService {
  @override
  bool enabled = true;
  @override
  String description = 'Unconfigured';
  @override
  String currentVersion = '0.1.0';
  @override
  int currentBuild = 1;
  @override
  String channel = 'preview';
  int checks = 0, downloads = 0, installs = 0;
  bool closed = false;
  UpdateRelease? next = fakeRelease();
  Future<UpdateRelease?> Function()? onCheck;
  Future<void> Function()? beforeInstall;
  @override
  Future<UpdateRelease?> check() async {
    checks++;
    return onCheck == null ? next : onCheck!();
  }

  @override
  Future<void> download(
    UpdateRelease release,
    void Function(double) progress,
  ) async {
    downloads++;
    progress(0.5);
    progress(1);
  }

  @override
  Future<void> install({required bool Function() mayRestart}) async {
    await beforeInstall?.call();
    if (!mayRestart()) throw UpdateDeferred();
    installs++;
  }

  @override
  void close() {
    closed = true;
  }
}
