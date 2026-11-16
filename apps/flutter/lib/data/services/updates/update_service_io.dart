import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as hashes;
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/update_release.dart';
import '../../../core/migration/legacy_brand.dart';
import 'signed_update_manifest.dart';
import 'update_service.dart';

UpdateService createUpdateService() {
  if (!Platform.isWindows) {
    return UnavailableUpdateService(
      Platform.isIOS || Platform.isAndroid
          ? 'Mağaza güncelleme bağlantısı henüz yapılandırılmadı.'
          : 'Bu platformun güncelleme adaptörü henüz yapılandırılmadı.',
    );
  }
  const key = String.fromEnvironment('BERILYON_UPDATE_PUBLIC_KEY');
  const keyId = String.fromEnvironment('BERILYON_UPDATE_KEY_ID');
  const feed = String.fromEnvironment('BERILYON_UPDATE_FEED');
  const channel = String.fromEnvironment(
    'BERILYON_UPDATE_CHANNEL',
    defaultValue: 'preview',
  );
  final local = Platform.environment['LOCALAPPDATA'];
  final folder = switch (channel) {
    'preview' => 'BerilyonFlutterPreview',
    'beta' => 'BerilyonFlutterBeta',
    'stable' => 'BerilyonFlutter',
    _ => '',
  };
  final installed = local == null
      ? ''
      : '$local\\Programs\\$folder\\berilyon_flutter.exe';
  if (Platform.resolvedExecutable.toLowerCase() != installed.toLowerCase()) {
    return UnavailableUpdateService(
      'Otomatik güncellemeler Windows kurulum sürümünde kullanılabilir.',
    );
  }
  try {
    if (feed.isEmpty || keyId.isEmpty || base64Decode(key).length != 32) {
      throw const FormatException('Update channel unconfigured');
    }
    return WindowsUpdateService(
      verifier: SignedUpdateManifest(
        keys: {keyId: base64Decode(key)},
        feed: Uri.parse(feed),
        channel: channel,
        platform: 'windows-x64',
      ),
      build: const int.fromEnvironment(
        'BERILYON_BUILD_NUMBER',
        defaultValue: 1,
      ),
      currentVersion: const String.fromEnvironment(
        'BERILYON_BUILD_NAME',
        defaultValue: '0.1.0',
      ),
    );
  } catch (_) {
    return UnavailableUpdateService(
      'İmzalı güncelleme kanalı henüz yapılandırılmadı.',
    );
  }
}

abstract class UpdateWatermark {
  Future<String?> read();
  Future<void> write(String value);
}

class LocalUpdateWatermark implements UpdateWatermark {
  LocalUpdateWatermark(String channel) : _key = 'berilyon.update.v1.$channel';
  final String _key;
  @override
  Future<String?> read() async {
    final store = SharedPreferencesAsync();
    final current = await store.getString(_key);
    if (current != null) return current;
    final legacy = legacyStorageKey(_key)!;
    final value = await store.getString(legacy);
    if (value != null) {
      await store.setString(_key, value);
      await store.remove(legacy);
    }
    return value;
  }

  @override
  Future<void> write(String value) =>
      SharedPreferencesAsync().setString(_key, value);
}

/// Dedicated unauthenticated transport: never carries API cookies or RTC tokens.
class WindowsUpdateService implements UpdateService {
  WindowsUpdateService({
    required this.verifier,
    required this.build,
    required this.currentVersion,
    http.Client Function()? clients,
    Future<Directory> Function()? cacheDirectory,
    UpdateWatermark? watermark,
    DateTime Function()? clock,
    Future<void> Function(String, List<String>)? launchInstaller,
    void Function()? exitApplication,
  }) : _clients = clients ?? http.Client.new,
       _cacheDirectory = cacheDirectory ?? getApplicationSupportDirectory,
       _watermark = watermark ?? LocalUpdateWatermark(verifier.channel),
       _clock = clock ?? DateTime.now,
       _launchInstaller = launchInstaller ?? _startInstaller,
       _exitApplication = exitApplication ?? (() => exit(0));
  final SignedUpdateManifest verifier;
  final int build;
  @override
  int get currentBuild => build;
  @override
  final String currentVersion;
  final http.Client Function() _clients;
  final Future<Directory> Function() _cacheDirectory;
  final UpdateWatermark _watermark;
  final DateTime Function() _clock;
  final Future<void> Function(String, List<String>) _launchInstaller;
  final void Function() _exitApplication;

  static Future<void> _startInstaller(
    String executable,
    List<String> arguments,
  ) async {
    if (!Platform.isWindows) {
      throw UnsupportedError('Windows installer requires Windows');
    }
    await Process.start(executable, arguments, mode: ProcessStartMode.detached);
  }

  final _openClients = <http.Client>{};
  String? _checkedEnvelope;
  UpdateRelease? _checked, _downloaded;
  Directory? _stage;
  File? _installer;
  bool _closed = false;
  @override
  bool get enabled => true;
  @override
  String get channel => verifier.channel;
  @override
  String get description => 'İmzalı Windows güncellemesi';

  void _ensureOpen() {
    if (_closed) throw StateError('Update service closed');
  }

  Future<http.StreamedResponse> _request(http.Client client, Uri uri) async {
    final response = await client
        .send(http.Request('GET', uri)..followRedirects = false)
        .timeout(const Duration(seconds: 20));
    if (response.statusCode != 200) {
      throw const FormatException('Update server unavailable');
    }
    return response;
  }

  @override
  Future<UpdateRelease?> check() async {
    _ensureOpen();
    final cache = await _cacheDirectory();
    final previous = File(
      '${cache.path}${Platform.pathSeparator}updates${Platform.pathSeparator}last-result.json',
    );
    if (await previous.exists()) {
      if (await previous.length() > 4096) {
        throw const FormatException('Invalid update result');
      }
      final result =
          jsonDecode(await previous.readAsString()) as Map<String, dynamic>;
      await previous.delete();
      if (result['exitCode'] != 0) throw UpdateInstallationFailed();
    }
    final client = _clients();
    _openClients.add(client);
    try {
      final document = await (() async {
        final response = await client
            .send(http.Request('GET', verifier.feed)..followRedirects = false)
            .timeout(const Duration(seconds: 20));
        if (response.statusCode == 404) {
          return null;
        }
        if (response.statusCode != 200) {
          throw const FormatException('Update server unavailable');
        }
        if ((response.contentLength ?? 0) > 48 * 1024) {
          throw const FormatException('Manifest too large');
        }
        final bytes = BytesBuilder(copy: false);
        await for (final chunk in response.stream.timeout(
          const Duration(seconds: 10),
        )) {
          if (bytes.length + chunk.length > 48 * 1024) {
            throw const FormatException('Manifest too large');
          }
          bytes.add(chunk);
        }
        final text = utf8.decode(bytes.takeBytes());
        if (text.trimLeft().startsWith('<')) {
          return null;
        }
        return text;
      })().timeout(const Duration(seconds: 30));
      if (document == null) return null;
      _ensureOpen();
      final next = await verifier.verify(document, _clock().toUtc());
      final saved = await _watermark.read();
      var highest = build;
      String? previousHash;
      if (saved != null) {
        final j = jsonDecode(saved) as Map<String, dynamic>;
        highest = (j['build'] as int) > highest ? j['build'] as int : highest;
        previousHash = j['sha256'] as String;
        if (next.build == j['build'] && next.sha256 != previousHash) {
          throw const FormatException('Published build changed');
        }
      }
      if (next.build <= build) return null;
      if (next.build < highest) throw const FormatException('Update replay');
      await _watermark.write(
        jsonEncode({'build': next.build, 'sha256': next.sha256}),
      );
      _ensureOpen();
      _checked = next;
      _checkedEnvelope = document;
      return next;
    } finally {
      _openClients.remove(client);
      client.close();
    }
  }

  @override
  Future<void> download(
    UpdateRelease release,
    void Function(double) progress,
  ) async {
    _ensureOpen();
    if (!identical(release, _checked)) {
      throw const FormatException('Unchecked update');
    }
    await _removeStage();
    final cache = await _cacheDirectory();
    final parent = Directory('${cache.path}${Platform.pathSeparator}updates');
    await parent.create(recursive: true);
    // Only our abandoned directories, beyond every manifest's max lifetime.
    await for (final entry in parent.list(followLinks: false)) {
      if (entry is Directory &&
          entry.path
              .split(Platform.pathSeparator)
              .last
              .startsWith('download-') &&
          _clock().toUtc().difference((await entry.stat()).modified.toUtc()) >
              const Duration(days: 15)) {
        await entry.delete(recursive: true);
      }
    }
    final stage = await parent.createTemp('download-');
    _stage = stage;
    final file = File('${stage.path}${Platform.pathSeparator}installer.exe');
    final client = _clients();
    _openClients.add(client);
    RandomAccessFile? handle;
    try {
      handle = await file.open(mode: FileMode.write);
      final output = handle;
      await (() async {
        final response = await _request(client, release.url);
        if (response.contentLength != null &&
            response.contentLength != release.bytes) {
          throw const FormatException('Package size mismatch');
        }
        final digest = _DigestSink();
        final hash = hashes.sha256.startChunkedConversion(digest);
        var received = 0;
        final magic = <int>[];
        await for (final chunk in response.stream.timeout(
          const Duration(seconds: 15),
        )) {
          _ensureOpen();
          received += chunk.length;
          if (received > release.bytes) {
            throw const FormatException('Package too large');
          }
          for (final byte in chunk) {
            if (magic.length < 2) magic.add(byte);
          }
          hash.add(chunk);
          await output.writeFrom(chunk);
          progress(received / release.bytes);
        }
        hash.close();
        if (received != release.bytes ||
            magic.length != 2 ||
            magic[0] != 0x4d ||
            magic[1] != 0x5a ||
            digest.value.toString() != release.sha256) {
          throw const FormatException('Package integrity failed');
        }
        await output.flush();
      })().timeout(const Duration(minutes: 10));
      _ensureOpen();
      _installer = file;
      _downloaded = release;
    } catch (_) {
      await handle?.close();
      handle = null;
      await _removeStage();
      rethrow;
    } finally {
      await handle?.close();
      _openClients.remove(client);
      client.close();
    }
  }

  @override
  Future<void> install({required bool Function() mayRestart}) async {
    _ensureOpen();
    if (_downloaded == null || _installer == null) {
      throw StateError('No Windows update prepared');
    }
    if (!mayRestart()) throw UpdateDeferred();
    final release = await verifier.verify(_checkedEnvelope!, _clock().toUtc());
    final watermark = await _watermark.read();
    if (watermark != null) {
      final j = jsonDecode(watermark) as Map<String, dynamic>;
      if ((j['build'] as int) > release.build ||
          (j['build'] == release.build && j['sha256'] != release.sha256)) {
        throw const FormatException('A newer release has already been seen');
      }
    }
    if (release.build != _downloaded!.build ||
        release.sha256 != _downloaded!.sha256 ||
        (await hashes.sha256.bind(_installer!.openRead()).first).toString() !=
            release.sha256) {
      throw const FormatException('Staged package changed');
    }
    final cache = await _cacheDirectory();
    final log = File(
      '${cache.path}${Platform.pathSeparator}updates${Platform.pathSeparator}install-${release.build}.log',
    );
    await log.parent.create(recursive: true);
    if (!mayRestart()) throw UpdateDeferred();
    try {
      await _launchInstaller(_installer!.path, [
        '/VERYSILENT',
        '/SP-',
        '/SUPPRESSMSGBOXES',
        '/NORESTART',
        '/CLOSEAPPLICATIONS',
        '/FORCECLOSEAPPLICATIONS',
        '/LOG=${log.path}',
        '/DIR=${File(Platform.resolvedExecutable).parent.path}',
      ]);
    } on ProcessException catch (failure) {
      // Keep the client open and retain the verified package on launch failure.
      await File(
        '${log.path}.launch-error.txt',
      ).writeAsString('${_clock().toUtc().toIso8601String()}\n$failure\n');
      throw UpdateLaunchFailed(failure.errorCode);
    }
    _exitApplication();
  }

  Future<void> _removeStage() async {
    final directory = _stage;
    _stage = null;
    _installer = null;
    _downloaded = null;
    if (directory != null && await directory.exists()) {
      await directory.delete(recursive: true);
    }
  }

  @override
  void close() {
    _closed = true;
    for (final client in _openClients.toList()) {
      client.close();
    }
    unawaited(_removeStage().catchError((Object _) {}));
  }
}

class _DigestSink implements Sink<hashes.Digest> {
  hashes.Digest? value;
  @override
  void add(hashes.Digest data) {
    value = data;
  }

  @override
  void close() {}
}
