import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:berilyon_flutter/data/services/berilyon_api_service.dart';
import 'package:berilyon_flutter/data/services/profile_image_cache.dart';
import 'package:berilyon_flutter/data/services/media/participant_identity.dart';
import 'package:berilyon_flutter/ui/core/profile_image_bytes.dart';

import 'support/fakes.dart';

const a =
    '/v1/people/aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa/images/banner?revision=1';
const b =
    '/v1/people/bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb/images/banner?revision=1';

class ImageTransport extends FakeTransport {
  int reads = 0;
  Future<Uint8List> Function(String)? read;
  @override
  Future<Uint8List> download(String path) async {
    reads++;
    return read?.call(path) ?? Uint8List.fromList([1, 2, 3]);
  }
}

void main() {
  test(
    'profile image cache rejects arbitrary and credential-bearing URLs',
    () async {
      final transport = ImageTransport();
      final cache = ProfileImageCache(transport);
      for (final path in [
        'https://attacker.invalid/avatar',
        '//attacker.invalid/avatar',
        '/v1/files/id',
        '$a&redirect=https://attacker.invalid',
      ]) {
        expect(await cache.load(path), isNull);
      }
      expect(transport.reads, 0);
    },
  );
  test(
    'simultaneous image requests share one authenticated download',
    () async {
      final transport = ImageTransport();
      final waiting = Completer<Uint8List>();
      transport.read = (_) => waiting.future;
      final cache = ProfileImageCache(transport);
      final first = cache.load(a);
      final second = cache.load(a);
      waiting.complete(Uint8List.fromList([1, 2, 3]));
      expect(await first, [1, 2, 3]);
      expect(await second, [1, 2, 3]);
      expect(await cache.load(a), [1, 2, 3]);
      expect(transport.reads, 1);
    },
  );
  test(
    'logout discards an image download started in the previous account',
    () async {
      final transport = ImageTransport();
      final waiting = Completer<Uint8List>();
      transport.read = (_) => waiting.future;
      final cache = ProfileImageCache(transport);
      final old = cache.load(a);
      cache.clear();
      waiting.complete(Uint8List.fromList([1]));
      expect(await old, isNull);
      transport.read = (_) async => Uint8List.fromList([2]);
      expect(await cache.load(a), [2]);
      expect(transport.reads, 2);
    },
  );
  test('profile image memory cache evicts within its byte budget', () async {
    final transport = ImageTransport();
    final cache = ProfileImageCache(transport, maxBytes: 4);
    await cache.load(a);
    await cache.load(b);
    await cache.load(a);
    expect(transport.reads, 3);
  });
  testWidgets(
    'account change hides stale image bytes before the next request completes',
    (tester) async {
      final transport = ImageTransport();
      final waiting = Completer<Uint8List>();
      var count = 0;
      transport.read = (_) async =>
          ++count == 1 ? Uint8List.fromList([1]) : await waiting.future;
      Widget tree(String account) => MaterialApp(
        home: ProfileImagesScope(
          transport: transport,
          account: account,
          child: ProfileImageBytes(
            value: a,
            builder: (_, bytes) => Text(bytes?.first.toString() ?? 'empty'),
          ),
        ),
      );
      await tester.pumpWidget(tree('first'));
      await tester.pump();
      expect(find.text('1'), findsOneWidget);
      await tester.pumpWidget(tree('second'));
      await tester.pump();
      expect(find.text('1'), findsNothing);
      expect(find.text('empty'), findsOneWidget);
      waiting.complete(Uint8List.fromList([2]));
      await tester.pump();
      await tester.pump();
      expect(find.text('2'), findsOneWidget);
    },
  );
  test(
    'API consumes all conversation pages before replacing the workspace list',
    () async {
      final transport = FakeTransport();
      final paths = <String>[];
      transport.onGet = (path) {
        paths.add(path);
        return path.contains('?before=')
            ? {
                'conversations': [conversationJson('c2')],
                'before': null,
              }
            : {
                'conversations': [conversationJson('c1')],
                'before': '123:next',
              };
      };
      final result = await BerilyonApiService(transport).conversations();
      expect(result.map((c) => c.id), ['c1', 'c2']);
      expect(paths.last, '/v1/conversations?before=123%3Anext');
    },
  );
  test(
    'API rejects a repeated pagination cursor instead of looping forever',
    () async {
      final transport = FakeTransport();
      transport.onGet = (_) => {'relationships': [], 'before': 'same'};
      await expectLater(
        BerilyonApiService(transport).relationships(),
        throwsA(isA<Exception>()),
      );
    },
  );
  test(
    'media participation generation maps back to stable account identity',
    () {
      const person = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
      expect(
        mediaPersonId('$person:bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb'),
        person,
      );
      expect(mediaPersonId(person), person);
      expect(mediaPersonId('person:invalid'), 'person:invalid');
    },
  );
}
