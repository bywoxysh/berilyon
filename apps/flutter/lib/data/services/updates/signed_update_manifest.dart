import 'dart:convert';

import 'package:cryptography/cryptography.dart';

import '../../models/update_release.dart';

/// The signature covers the exact payload bytes; no JSON canonicalization.
class SignedUpdateManifest {
  SignedUpdateManifest({
    required this.keys,
    required this.feed,
    required this.channel,
    required this.platform,
    this.maximumPackageBytes = 512 * 1024 * 1024,
  }) {
    if (feed.scheme != 'https' ||
        feed.userInfo.isNotEmpty ||
        feed.hasQuery ||
        feed.hasFragment ||
        !(feed.host == 'qubezone.com' ||
            feed.host.endsWith('.qubezone.com') ||
            feed.host == '78.186.241.146') ||
        !feed.path.startsWith('/berilyon-client/flutter-updates/') ||
        !feed.path.endsWith('/latest.json')) {
      throw const FormatException('Invalid update feed');
    }
  }
  final Map<String, List<int>> keys;
  final Uri feed;
  final String channel, platform;
  final int maximumPackageBytes;

  Future<UpdateRelease> verify(String document, DateTime now) async {
    if (utf8.encode(document).length > 48 * 1024) {
      throw const FormatException('Manifest too large');
    }
    final envelope = jsonDecode(document) as Map<String, dynamic>;
    final key = keys[envelope['keyId']];
    if (key == null || key.length != 32) {
      throw const FormatException('Unknown update signing key');
    }
    final payload = base64Decode(envelope['payload'] as String);
    final signature = base64Decode(envelope['signature'] as String);
    if (payload.length > 32 * 1024 ||
        signature.length != 64 ||
        !await Ed25519().verify(
          payload,
          signature: Signature(
            signature,
            publicKey: SimplePublicKey(key, type: KeyPairType.ed25519),
          ),
        )) {
      throw const FormatException('Invalid update signature');
    }
    final j = jsonDecode(utf8.decode(payload)) as Map<String, dynamic>;
    final url = Uri.parse(j['url'] as String);
    final issued = DateTime.parse(j['issuedAt'] as String).toUtc();
    final expiry = DateTime.parse(j['expiresAt'] as String).toUtc();
    final build = j['build'];
    final size = j['bytes'];
    final prefix = feed.resolve('./').path;
    if (j['schemaVersion'] != 1 ||
        j['channel'] != channel ||
        j['platform'] != platform ||
        build is! int ||
        build < 1 ||
        build > 65535 ||
        size is! int ||
        size < 2 ||
        size > maximumPackageBytes ||
        j['version'] is! String ||
        !RegExp(r'^\d+\.\d+\.\d+$').hasMatch(j['version'] as String) ||
        j['sha256'] is! String ||
        !RegExp(r'^[a-f0-9]{64}$').hasMatch(j['sha256'] as String) ||
        issued.isAfter(now.add(const Duration(minutes: 5))) ||
        !expiry.isAfter(now) ||
        !expiry.isAfter(issued) ||
        expiry.difference(issued) > const Duration(days: 14) ||
        url.origin != feed.origin ||
        url.userInfo.isNotEmpty ||
        url.hasQuery ||
        url.hasFragment ||
        !url.path.startsWith(prefix) ||
        !RegExp(
          r'^(Berilyon-Flutter-[a-zA-Z0-9._-]+-Setup\.exe|Berilyon-P[a-zA-Z0-9._-]+\.exe)$',
        ).hasMatch(url.path.substring(prefix.length)) ||
        url.pathSegments.any((s) => s == '..' || s == '.')) {
      throw const FormatException('Invalid update release');
    }
    return UpdateRelease(
      version: j['version'] as String,
      build: build,
      channel: channel,
      platform: platform,
      url: url,
      sha256: j['sha256'] as String,
      bytes: size,
      expiresAt: expiry,
    );
  }
}
