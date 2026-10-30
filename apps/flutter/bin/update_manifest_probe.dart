import 'dart:convert';
import 'dart:io';

import 'package:qubecord_flutter/data/services/updates/signed_update_manifest.dart';

/// Interoperability probe for a synthetic Node-signed release. Does not download.
Future<void> main(List<String> args) async {
  if (args.length != 1) {
    throw ArgumentError('Expected a synthetic vector JSON path');
  }
  final j =
      jsonDecode(await File(args.single).readAsString())
          as Map<String, dynamic>;
  final verifier = SignedUpdateManifest(
    keys: {
      (j['envelope'] as Map<String, dynamic>)['keyId'] as String: base64Decode(
        j['publicKey'] as String,
      ),
    },
    feed: Uri.parse(j['feed'] as String),
    channel: 'preview',
    platform: 'windows-x64',
  );
  final release = await verifier.verify(
    jsonEncode(j['envelope']),
    DateTime.parse(j['now'] as String),
  );
  stdout.writeln(
    jsonEncode({
      'signatureVerified': true,
      'build': release.build,
      'bytes': release.bytes,
    }),
  );
}
