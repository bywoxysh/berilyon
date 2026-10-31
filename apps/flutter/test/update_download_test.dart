import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:qubecord_flutter/data/services/updates/update_service_io.dart';
import 'package:qubecord_flutter/data/services/updates/update_service.dart';

import 'support/update_fixture.dart';

class MemoryWatermark implements UpdateWatermark {
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String next) async {
    value = next;
  }
}

void main() {
  late Directory cache;
  setUp(() async {
    cache = await Directory.systemTemp.createTemp('qc-update-test-');
  });
  tearDown(() async {
    await cache.delete(recursive: true);
  });

  Future<WindowsUpdateService> make({
    Future<http.StreamedResponse> Function(http.BaseRequest)? package,
    MemoryWatermark? watermark,
    Future<String> Function()? envelope,
  }) async {
    final document = await (envelope?.call() ?? updateEnvelope());
    return WindowsUpdateService(
      verifier: await updateVerifier(),
      build: 1,
      currentVersion: '0.1.0',
      watermark: watermark ?? MemoryWatermark(),
      clock: () => updateNow,
      cacheDirectory: () async => cache,
      clients: () => MockClient.streaming((request, body) async {
        expect(request.headers.containsKey('Cookie'), false);
        expect(request.headers.containsKey('Authorization'), false);
        expect(request.followRedirects, false);
        if (request.url == updateFeed) {
          return http.StreamedResponse(Stream.value(document.codeUnits), 200);
        }
        return package == null
            ? http.StreamedResponse(Stream.value(updatePackage), 200)
            : package(request);
      }),
    );
  }

  test('streams, verifies and retains the complete signed package', () async {
    final service = await make();
    final release = await service.check();
    final values = <double>[];
    await service.download(release!, values.add);
    final files = await cache
        .list(recursive: true)
        .where((e) => e is File)
        .toList();
    expect(await (files.single as File).readAsBytes(), updatePackage);
    expect(values.last, 1);
    service.close();
    await Future<void>.delayed(const Duration(milliseconds: 10));
  });
  for (final kind in [
    'hash',
    'truncated',
    'oversized',
    'redirect',
    'interrupted',
  ]) {
    test('cleans partial files after $kind failure', () async {
      final service = await make(
        package: (_) async {
          if (kind == 'redirect') {
            return http.StreamedResponse(const Stream.empty(), 302);
          }
          if (kind == 'interrupted') {
            return http.StreamedResponse(
              Stream<List<int>>.error(const SocketException('offline')),
              200,
            );
          }
          final bytes = kind == 'hash'
              ? [0x4d, 0x5a, 9, 9, 9]
              : kind == 'oversized'
              ? [...updatePackage, 9]
              : [0x4d, 0x5a];
          return http.StreamedResponse(Stream.value(bytes), 200);
        },
      );
      final release = await service.check();
      await expectLater(service.download(release!, (_) {}), throwsException);
      expect(
        await cache.list(recursive: true).where((e) => e is File).isEmpty,
        true,
      );
      service.close();
    });
  }
  test('rejects a replay after a newer signed build has been seen', () async {
    final watermark = MemoryWatermark();
    final newer = await make(
      watermark: watermark,
      envelope: () => updateEnvelope({'build': 3}),
    );
    expect((await newer.check())!.build, 3);
    newer.close();
    final older = await make(watermark: watermark);
    await expectLater(older.check(), throwsFormatException);
    older.close();
  });
  test('rejects mutation of an already published build', () async {
    final watermark = MemoryWatermark();
    final first = await make(watermark: watermark);
    await first.check();
    first.close();
    final changed = await make(
      watermark: watermark,
      envelope: () => updateEnvelope({'sha256': 'f' * 64}),
    );
    await expectLater(changed.check(), throwsFormatException);
    changed.close();
  });
  test(
    'reports a previous native installer failure once without a restart loop',
    () async {
      final directory = Directory('${cache.path}/updates');
      await directory.create();
      final result = File('${directory.path}/last-result.json');
      await result.writeAsString('{"exitCode":5}');
      final service = await make();
      await expectLater(
        service.check(),
        throwsA(isA<UpdateInstallationFailed>()),
      );
      expect(await result.exists(), false);
      expect((await service.check())!.build, 2);
      service.close();
    },
  );
  test('returns null when manifest endpoint returns 404 or HTML fallback', () async {
    final notFoundService = WindowsUpdateService(
      verifier: await updateVerifier(),
      build: 1,
      currentVersion: '0.1.0',
      watermark: MemoryWatermark(),
      clock: () => updateNow,
      cacheDirectory: () async => cache,
      clients: () => MockClient((_) async => http.Response('Not Found', 404)),
    );
    expect(await notFoundService.check(), isNull);
    notFoundService.close();

    final htmlService = WindowsUpdateService(
      verifier: await updateVerifier(),
      build: 1,
      currentVersion: '0.1.0',
      watermark: MemoryWatermark(),
      clock: () => updateNow,
      cacheDirectory: () async => cache,
      clients: () => MockClient((_) async => http.Response('<!DOCTYPE html><html><body>Error</body></html>', 200)),
    );
    expect(await htmlService.check(), isNull);
    htmlService.close();
  });
}
