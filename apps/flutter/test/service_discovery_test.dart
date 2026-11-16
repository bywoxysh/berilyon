import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:berilyon_flutter/core/config/service_discovery.dart';
import 'package:berilyon_flutter/data/services/updates/signed_update_manifest.dart';

import 'support/update_fixture.dart';

String discovery([String url = 'https://working.trycloudflare.com']) =>
    jsonEncode({'schemaVersion': 1, 'appUrl': url, 'testPreview': true});

void main() {
  test(
    'native discovery uses HTTPS IP without credentials or redirects',
    () async {
      var requests = 0;
      final client = MockClient((request) async {
        requests++;
        expect(request.url.toString(), serviceDiscoveryUrls.first);
        expect(request.url.scheme, 'https');
        expect(request.followRedirects, isFalse);
        expect(request.headers.containsKey('cookie'), isFalse);
        expect(request.headers.containsKey('authorization'), isFalse);
        return http.Response(discovery(), 200);
      });
      addTearDown(client.close);
      final config = await discoverServiceConfig(client: client);
      expect(config.origin.host, 'working.trycloudflare.com');
      expect(requests, 1);
    },
  );

  for (final failure in ['tls', 'redirect', 'large', 'untrusted', 'timeout']) {
    test('falls back to domain on $failure', () async {
      final seen = <String>[];
      final client = MockClient((request) async {
        seen.add(request.url.host);
        if (seen.length == 1) {
          switch (failure) {
            case 'tls':
              throw http.ClientException('TLS verification failed');
            case 'redirect':
              return http.Response(
                '',
                302,
                headers: {'location': 'https://evil.test'},
              );
            case 'large':
              return http.Response(' ' * 2049, 200);
            case 'untrusted':
              return http.Response(discovery('https://evil.test'), 200);
            case 'timeout':
              return Completer<http.Response>().future;
          }
        }
        return http.Response(discovery(), 200);
      });
      addTearDown(client.close);
      final config = await discoverServiceConfig(
        client: client,
        timeout: const Duration(milliseconds: 30),
      );
      expect(config.origin.host, 'working.trycloudflare.com');
      expect(seen, ['78.186.241.146', 'qubezone.com']);
    });
  }

  test('uses HTTPS recovery source when IP and domain fail', () async {
    final seen = <String>[];
    final client = MockClient((request) async {
      seen.add(request.url.toString());
      expect(request.followRedirects, isFalse);
      expect(request.headers.containsKey('cookie'), isFalse);
      expect(request.headers.containsKey('authorization'), isFalse);
      if (seen.length < 3) throw http.ClientException('Address unavailable');
      return http.Response(discovery(), 200);
    });
    addTearDown(client.close);
    final config = await discoverServiceConfig(client: client);
    expect(config.origin.host, 'working.trycloudflare.com');
    expect(seen, serviceDiscoveryUrls);
  });

  test('fails closed when all discovery sources fail', () async {
    final client = MockClient(
      (_) async => http.Response(discovery('http://evil.test'), 200),
    );
    addTearDown(client.close);
    await expectLater(
      discoverServiceConfig(client: client),
      throwsFormatException,
    );
  });

  test(
    'temporary IP feed preserves signature and same-origin validation',
    () async {
      final existing = await updateVerifier();
      final feed = Uri.parse(
        'https://78.186.241.146/berilyon-client/flutter-updates/preview/windows-x64/latest.json',
      );
      final verifier = SignedUpdateManifest(
        keys: existing.keys,
        feed: feed,
        channel: 'preview',
        platform: 'windows-x64',
      );
      final release = await verifier.verify(
        await updateEnvelope({
          'url': feed
              .resolve('Berilyon-Flutter-Preview-0.1.1.2-win-x64-Setup.exe')
              .toString(),
        }),
        updateNow,
      );
      expect(release.url.host, '78.186.241.146');
      await expectLater(
        verifier.verify(await updateEnvelope(), updateNow),
        throwsFormatException,
      );
      for (final host in ['78.186.241.147', '78.186.241.146.evil.test']) {
        expect(
          () => SignedUpdateManifest(
            keys: existing.keys,
            feed: feed.replace(host: host),
            channel: 'preview',
            platform: 'windows-x64',
          ),
          throwsFormatException,
        );
      }
    },
  );
}
