import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:berilyon_flutter/data/services/updates/signed_update_manifest.dart';

import 'support/update_fixture.dart';

void main() {
  test('exact signed payload verifies with its embedded trust key', () async {
    final verifier = await updateVerifier();
    final release = await verifier.verify(await updateEnvelope(), updateNow);
    expect(release.build, 2);
    expect(release.bytes, updatePackage.length);
  });
  test('compact installer name verifies with embedded trust key', () async {
    final verifier = await updateVerifier();
    final release = await verifier.verify(
      await updateEnvelope({
        'url': updateFeed.resolve('Berilyon-P.0.1.1.7-w64x.exe').toString(),
      }),
      updateNow,
    );
    expect(release.build, 2);
    expect(
      release.url.pathSegments.last,
      'Berilyon-P.0.1.1.7-w64x.exe',
    );
  });
  test('modified payload and unknown key are rejected', () async {
    final verifier = await updateVerifier();
    final envelope = jsonDecode(await updateEnvelope()) as Map<String, dynamic>;
    envelope['payload'] = base64Encode(
      utf8.encode(jsonEncode(updatePayload({'build': 99}))),
    );
    await expectLater(
      verifier.verify(jsonEncode(envelope), updateNow),
      throwsFormatException,
    );
    envelope['keyId'] = 'attacker';
    await expectLater(
      verifier.verify(jsonEncode(envelope), updateNow),
      throwsFormatException,
    );
  });
  final invalid = <String, Map<String, dynamic>>{
    'wrong platform': {'platform': 'linux-x64'},
    'wrong channel': {'channel': 'stable'},
    'expired manifest': {'expiresAt': updateNow.toIso8601String()},
    'future-issued manifest': {
      'issuedAt': updateNow.add(const Duration(hours: 1)).toIso8601String(),
    },
    'excessive lifetime': {
      'expiresAt': updateNow.add(const Duration(days: 15)).toIso8601String(),
    },
    'external download': {
      'url': 'https://attacker.example/Berilyon-Flutter-Setup.exe',
    },
    'another owned path': {
      'url': 'https://qubezone.com/download/Berilyon-Flutter-Setup.exe',
    },
    'insecure download': {
      'url': updatePayload()['url'].toString().replaceFirst('https:', 'http:'),
    },
    'path traversal': {
      'url': '${updateFeed.resolve('./')}%2e%2e/Berilyon-Flutter-Setup.exe',
    },
    'download query': {'url': '${updatePayload()['url']}?token=secret'},
    'oversized download': {'bytes': 513 * 1024 * 1024},
    'invalid build': {'build': -1},
    'malformed hash': {'sha256': 'bad'},
  };
  for (final entry in invalid.entries) {
    test('rejects a signed release with ${entry.key}', () async {
      final verifier = await updateVerifier();
      await expectLater(
        verifier.verify(await updateEnvelope(entry.value), updateNow),
        throwsFormatException,
      );
    });
  }
  test('rejects oversized documents and untrusted feed origins', () async {
    final verifier = await updateVerifier();
    await expectLater(
      verifier.verify(' ' * (49 * 1024), updateNow),
      throwsFormatException,
    );
    expect(
      () => SignedUpdateManifest(
        keys: {},
        feed: Uri.parse('https://attacker.example/latest.json'),
        channel: 'preview',
        platform: 'windows-x64',
      ),
      throwsFormatException,
    );
  });
}
