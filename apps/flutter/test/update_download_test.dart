import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:berilyon_flutter/data/services/updates/update_service_io.dart';
import 'package:berilyon_flutter/data/services/updates/update_service.dart';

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
    cache = await Directory.systemTemp.createTemp('berilyon-update-test-');
  });
  tearDown(() async {
    await cache.delete(recursive: true);
  });

  Future<WindowsUpdateService> make({
    Future<http.StreamedResponse> Function(http.BaseRequest)? package,
    MemoryWatermark? watermark,
    Future<void> Function(String, List<String>)? launchInstaller,
    void Function()? exitApplication,
    Future<String> Function()? envelope,
    int build = 1,
  }) async {
    final document = await (envelope?.call() ?? updateEnvelope());
    return WindowsUpdateService(
      verifier: await updateVerifier(),
      launchInstaller: launchInstaller,
      exitApplication: exitApplication,
      build: build,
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
  test('launches verified installer with logging before exiting', () async {
    var launched = false;
    var exited = false;
    final service = await make(
      launchInstaller: (executable, arguments) async {
        expect(await File(executable).readAsBytes(), updatePackage);
        expect(arguments, contains('/FORCECLOSEAPPLICATIONS'));
        expect(
          arguments,
          contains('/DIR=${File(Platform.resolvedExecutable).parent.path}'),
        );
        expect(
          arguments,
          contains(
            '/LOG=${cache.path}${Platform.pathSeparator}updates${Platform.pathSeparator}install-2.log',
          ),
        );
        expect(exited, false);
        launched = true;
      },
      exitApplication: () {
        expect(launched, true);
        exited = true;
      },
    );
    await service.download((await service.check())!, (_) {});
    await service.install(mayRestart: () => true);
    expect(exited, true);
    service.close();
    await Future<void>.delayed(const Duration(milliseconds: 10));
  });

  test('launch failure retains client and records Windows error', () async {
    var exited = false;
    final service = await make(
      launchInstaller: (executable, arguments) async {
        throw ProcessException(executable, arguments, 'Access denied', 5);
      },
      exitApplication: () => exited = true,
    );
    await service.download((await service.check())!, (_) {});
    await expectLater(
      service.install(mayRestart: () => true),
      throwsA(
        isA<UpdateLaunchFailed>().having((e) => e.errorCode, 'errorCode', 5),
      ),
    );
    expect(exited, false);
    expect(
      await File(
        '${cache.path}/updates/install-2.log.launch-error.txt',
      ).readAsString(),
      contains('Access denied'),
    );
    service.close();
    await Future<void>.delayed(const Duration(milliseconds: 10));
  });

  test('never launches modified packages or exits during a call', () async {
    var launches = 0;
    var exits = 0;
    final service = await make(
      launchInstaller: (_, _) async {
        launches++;
      },
      exitApplication: () {
        exits++;
      },
    );
    await service.download((await service.check())!, (_) {});
    await expectLater(
      service.install(mayRestart: () => false),
      throwsA(isA<UpdateDeferred>()),
    );
    var checks = 0;
    await expectLater(
      service.install(mayRestart: () => ++checks == 1),
      throwsA(isA<UpdateDeferred>()),
    );
    final installer = await cache
        .list(recursive: true)
        .where((e) => e is File && e.path.endsWith('installer.exe'))
        .single;
    await (installer as File).writeAsBytes([0x4d, 0x5a, 9]);
    await expectLater(
      service.install(mayRestart: () => true),
      throwsFormatException,
    );
    expect(launches, 0);
    expect(exits, 0);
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
  for (final installed in [2, 3]) {
    test('installed build $installed is current for signed build 2', () async {
      final watermark = MemoryWatermark();
      final service = await make(build: installed, watermark: watermark);
      expect(await service.check(), isNull);
      expect(watermark.value, isNull);
      service.close();
    });
  }
  test('manual install ahead of an older watermark is current', () async {
    final watermark = MemoryWatermark();
    final old = await make(watermark: watermark);
    await old.check();
    old.close();
    final installed = await make(build: 3, watermark: watermark);
    expect(await installed.check(), isNull);
    installed.close();
  });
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
  test(
    'returns null when manifest endpoint returns 404 or HTML fallback',
    () async {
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
        clients: () => MockClient(
          (_) async => http.Response(
            '<!DOCTYPE html><html><body>Error</body></html>',
            200,
          ),
        ),
      );
      expect(await htmlService.check(), isNull);
      htmlService.close();
    },
  );
}
