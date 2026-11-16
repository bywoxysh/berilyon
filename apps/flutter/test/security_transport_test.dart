import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:berilyon_flutter/core/config/service_config.dart';
import 'package:berilyon_flutter/core/network/api_problem.dart';
import 'package:berilyon_flutter/core/network/http_transport.dart';
import 'package:berilyon_flutter/core/session/session_cookie.dart';
import 'package:berilyon_flutter/core/session/session_store.dart';
import 'package:berilyon_flutter/data/models/call.dart';
import 'package:berilyon_flutter/data/services/berilyon_api_service.dart';

import 'support/fakes.dart';

void main() {
  group('service trust boundary', () {
    test('rejects credentials, external origins, paths and release HTTP', () {
      for (final url in [
        'https://evil.test',
        'https://qubezone.com.evil.test',
        'https://u:p@qubezone.com',
        'https://qubezone.com/v1',
        'https://qubezone.com?x=y',
        'http://qubezone.com',
        'http://127.0.0.1:3106',
      ]) {
        expect(
          () => ServiceConfig(url, allowLocal: false),
          throwsFormatException,
          reason: url,
        );
      }
    });
    test(
      'local is opt-in, preview requires approval and API paths stay same-origin',
      () {
        final c = ServiceConfig('http://127.0.0.1:3196', allowLocal: true);
        expect(
          c.endpoint('/v1/people?query=ad%230001').origin,
          c.origin.origin,
        );
        expect(() => c.endpoint('//evil.test/v1/me'), throwsFormatException);
        expect(() => c.endpoint('/v1/../private'), throwsFormatException);
        expect(
          () => ServiceConfig(
            'https://preview-a.trycloudflare.com',
            allowLocal: false,
          ),
          throwsFormatException,
        );
        expect(
          ServiceConfig(
            'https://preview-a.trycloudflare.com',
            approvedPreview: true,
          ).origin.host,
          'preview-a.trycloudflare.com',
        );
      },
    );
    test('media token may only reach trusted secure endpoints', () {
      final c = ServiceConfig('https://qubezone.com', allowLocal: false);
      c.validateMediaEndpoint('wss://istanbul.qubezone.com/media');
      for (final url in [
        'ws://istanbul.qubezone.com',
        'wss://evil.test',
        'wss://media.qubezone.com?token=x',
        'wss://u:p@media.qubezone.com',
      ]) {
        expect(() => c.validateMediaEndpoint(url), throwsFormatException);
      }
    });
  });
  group('native cookie', () {
    final token = List.filled(64, 'a').join();
    test('persists origin-bound session and clears deletion cookies', () async {
      final store = MemorySessionStore();
      final c = SessionCookie(Uri.parse('https://qubezone.com'), store);
      await c.capture(
        'berilyon_session=$token; Path=/; Secure; HttpOnly; Max-Age=3600',
      );
      expect(c.header, 'berilyon_session=$token');
      final restored = SessionCookie(c.origin, store);
      await restored.restore();
      expect(restored.header, c.header);
      final external = SessionCookie(
        Uri.parse('https://other.qubezone.com'),
        store,
      );
      await external.restore();
      expect(external.header, isNull);
      expect(await store.read(), isNull);
      await c.capture('berilyon_session=; Path=/; Max-Age=0');
      expect(c.header, isNull);
    });
    test(
      'rejects foreign domain, restricted path, malformed and expired sessions',
      () async {
        final store = MemorySessionStore();
        final c = SessionCookie(Uri.parse('https://qubezone.com'), store);
        for (final raw in [
          'berilyon_session=$token; Domain=evil.test; Path=/; Max-Age=3600',
          'berilyon_session=$token; Path=/other; Max-Age=3600',
          'berilyon_session=bad; Max-Age=3600',
          'berilyon_session=$token; Max-Age=-1',
        ]) {
          await c.capture(raw);
          expect(c.header, isNull);
        }
        await store.write(
          jsonEncode({
            'version': 1,
            'origin': c.origin.origin,
            'token': token,
            'expiresAt': '2020-01-01T00:00:00Z',
          }),
        );
        await c.restore();
        expect(c.header, isNull);
        expect(await store.read(), isNull);
      },
    );
    test('Secure cookie is rejected on local HTTP', () async {
      final c = SessionCookie(
        Uri.parse('http://127.0.0.1'),
        MemorySessionStore(),
      );
      await c.capture('berilyon_session=$token; Secure; Max-Age=3600');
      expect(c.header, isNull);
    });
  });
  group('HTTP', () {
    test(
      'native sets Origin and session; JSON bodies and redirects stay controlled',
      () async {
        final config = ServiceConfig('https://qubezone.com');
        final cookie = SessionCookie(config.origin, MemorySessionStore());
        final token = List.filled(64, 'b').join();
        await cookie.capture('berilyon_session=$token; Secure; Max-Age=600');
        final t = HttpTransport(
          config,
          MockClient((r) async {
            expect(r.headers['Origin'], 'https://qubezone.com');
            expect(r.headers['Cookie'], 'berilyon_session=$token');
            expect(r.followRedirects, isFalse);
            expect(jsonDecode(r.body), {
              'handle': 'ad#0001',
              'password': 'temporary-test',
            });
            return http.Response('{"person":{}}', 200);
          }),
          native: true,
          cookie: cookie,
        );
        expect(
          await t.post('/v1/auth/login', {
            'handle': 'ad#0001',
            'password': 'temporary-test',
          }),
          contains('person'),
        );
        t.close();
      },
    );
    test('HTML proxy errors never leak body into exceptions', () async {
      final t = HttpTransport(
        ServiceConfig('https://qubezone.com'),
        MockClient((r) async => http.Response('<html>secret</html>', 413)),
      );
      await expectLater(
        t.get('/v1/me'),
        throwsA(
          isA<ApiProblem>()
              .having((e) => e.code, 'code', 'file_too_large')
              .having(
                (e) => e.toString().contains('secret'),
                'redacted',
                false,
              ),
        ),
      );
    });
    test('invalid successful JSON is a safe invalid_response', () async {
      final t = HttpTransport(
        ServiceConfig('https://qubezone.com'),
        MockClient((r) async => http.Response('not-json', 200)),
      );
      await expectLater(
        t.get('/v1/me'),
        throwsA(
          isA<ApiProblem>().having((e) => e.code, 'code', 'invalid_response'),
        ),
      );
    });
    test(
      'download preserves raw bytes; upload is binary without multipart wrappers',
      () async {
        final bytes = Uint8List.fromList([0, 255, 123, 0]);
        final t = HttpTransport(
          ServiceConfig('https://qubezone.com'),
          MockClient((r) async {
            if (r.method == 'POST') {
              expect(r.bodyBytes, bytes);
              expect(r.headers['Content-Type'], 'application/octet-stream');
              return http.Response('{}', 200);
            }
            return http.Response.bytes(bytes, 200);
          }),
        );
        expect(await t.download('/v1/files/id'), bytes);
        await t.upload('/v1/conversations/c/files?name=x', bytes);
      },
    );
    test('API encodes public tag and preserves 64-bit cursor text', () async {
      final fake = FakeTransport()
        ..onGet = (p) async {
          if (p.startsWith('/v1/people')) {
            expect(p, '/v1/people?query=ad%230001');
            return {
              'people': [personJson('ad')],
            };
          }
          expect(p, '/v1/conversations/c1/messages?before=9007199254740993');
          return {
            'items': [messageJson()],
            'before': '9007199254740992',
          };
        };
      final api = BerilyonApiService(fake);
      expect((await api.people('ad#0001')).single.discriminator, '0001');
      final page = await api.messages('c1', before: '9007199254740993');
      expect(page.items.single.position, '9007199254740993');
      expect(
        const MediaAccess('wss://x', 'secret', 300).toString(),
        isNot(contains('secret')),
      );
    });
  });
}
