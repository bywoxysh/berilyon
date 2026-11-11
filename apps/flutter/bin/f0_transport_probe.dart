import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/io_client.dart';
import 'package:berilyon_flutter/core/config/service_config.dart';
import 'package:berilyon_flutter/core/network/http_transport.dart';
import 'package:berilyon_flutter/core/network/api_problem.dart';
import 'package:berilyon_flutter/core/realtime/events_client.dart';
import 'package:berilyon_flutter/core/session/session_cookie.dart';
import 'package:berilyon_flutter/core/session/session_store.dart';
import 'package:berilyon_flutter/data/services/berilyon_api_service.dart';

/// Native Dart IO protocol probe. The memory stores below intentionally do not
/// claim OS keyring verification; Flutter GUI storage has its own acceptance gate.
Future<void> main(List<String> arguments) async {
  final fixture =
      jsonDecode(await File(arguments.single).readAsString())
          as Map<String, dynamic>;
  final account = (fixture['accounts'] as List).first as Map<String, dynamic>;
  final config = ServiceConfig(
    fixture['origin'] as String? ?? 'http://127.0.0.1:5196',
    allowLocal: true,
  );
  final firstCookie = SessionCookie(config.origin, MemorySessionStore());
  final first = HttpTransport(
    config,
    IOClient(),
    native: true,
    cookie: firstCookie,
  );
  final second = HttpTransport(
    config,
    IOClient(),
    native: true,
    cookie: SessionCookie(config.origin, MemorySessionStore()),
  );
  final api = BerilyonApiService(first), other = BerilyonApiService(second);
  final events = EventsClient(config, firstCookie);
  final ready = Completer<void>(), revoked = Completer<void>();
  events.onConnection = (value) {
    if (value && !ready.isCompleted) ready.complete();
  };
  events.onSessionEnded = () {
    if (!revoked.isCompleted) revoked.complete();
  };
  try {
    final loggedIn = await api.login(
      account['handle'] as String,
      account['password'] as String,
    );
    if (loggedIn.id != (await api.me()).id) {
      throw StateError('Native identity mismatch');
    }
    events.start();
    await ready.future.timeout(const Duration(seconds: 15));
    final conversation = (await api.conversations()).first;
    final bytes = Uint8List.fromList(List.generate(4096, (i) => i % 256));
    final attachment = await api.upload(
      conversation.id,
      'native-roundtrip.bin',
      bytes,
    );
    final downloaded = await first.download('/v1/files/${attachment.id}');
    if (base64Encode(downloaded) != base64Encode(bytes)) {
      throw StateError('File bytes changed');
    }
    await other.login(
      account['handle'] as String,
      account['password'] as String,
    );
    await api.logout();
    await revoked.future.timeout(const Duration(seconds: 15));
    await other.me();
    var rejected = false;
    try {
      await api.me();
    } on ApiProblem catch (e) {
      rejected = e.status == 401;
    }
    if (!rejected) throw StateError('Revoked native session accepted');
    await other.logout();
    stdout.writeln(
      jsonEncode({
        'nativeLogin': true,
        'me': true,
        'webSocketReady': true,
        'privateFileBytes': bytes.length,
        'logoutRevokesFirstSocket': true,
        'secondSessionPreserved': true,
        'loggedOutMeRejected': true,
        'osKeyringTested': false,
      }),
    );
  } finally {
    events.stop();
    first.close();
    second.close();
  }
}
