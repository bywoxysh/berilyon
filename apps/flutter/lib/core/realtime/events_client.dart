import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:web_socket_channel/web_socket_channel.dart';

import '../config/service_config.dart';
import '../session/session_cookie.dart';
import 'socket_factory.dart';

typedef SocketFactory =
    WebSocketChannel Function(Uri uri, String origin, String? cookie);

class EventsClient {
  EventsClient(this.config, this.cookie, {SocketFactory? factory})
    : _factory = factory ?? createSocket {
    if (cookie.origin.origin != config.origin.origin) {
      throw ArgumentError('Session origin must match the event origin');
    }
  }
  final ServiceConfig config;
  final SessionCookie cookie;
  final SocketFactory _factory;
  final _seen = <String>{};
  WebSocketChannel? _socket;
  StreamSubscription<dynamic>? _subscription;
  Timer? _retry;
  int _generation = 0, _attempt = 0;
  bool _stopped = true;
  void Function(Map<String, dynamic>)? onEvent;
  void Function()? onRecover, onSessionEnded;
  void Function(bool)? onConnection;
  void start() {
    stop();
    _stopped = false;
    _seen.clear();
    _attempt = 0;
    _connect();
  }

  void _connect() {
    if (_stopped) return;
    final generation = ++_generation;
    final uri = config
        .endpoint('/v1/events')
        .replace(
          scheme: config.origin.scheme == 'https' ? 'wss' : 'ws',
          queryParameters: const {'images': 'links'},
        );
    try {
      final socket = _factory(uri, config.origin.origin, cookie.header);
      _socket = socket;
      _subscription = socket.stream.listen(
        (raw) {
          if (_stopped || generation != _generation || raw is! String) return;
          Map<String, dynamic> event;
          try {
            event = jsonDecode(raw) as Map<String, dynamic>;
          } catch (_) {
            return;
          }
          if (event['type'] == 'ready' && event['version'] == 1) {
            _attempt = 0;
            onConnection?.call(true);
            onRecover?.call();
            return;
          }
          if (event['version'] != 1 ||
              event['id'] is! String ||
              event['type'] is! String ||
              event['data'] is! Map) {
            return;
          }
          if (!_seen.add(event['id'] as String)) return;
          if (_seen.length > 2048) _seen.remove(_seen.first);
          onEvent?.call(event);
        },
        onError: (Object _) {},
        onDone: () {
          if (_stopped || generation != _generation) return;
          onConnection?.call(false);
          if (socket.closeCode == 4001) {
            stop();
            onSessionEnded?.call();
            return;
          }
          _schedule();
        },
      );
      unawaited(
        socket.ready.catchError((Object _) {
          /* Stream close schedules recovery. */
        }),
      );
    } catch (_) {
      onConnection?.call(false);
      _schedule();
    }
  }

  void _schedule() {
    if (_stopped) return;
    _retry?.cancel();
    final delay =
        min(10000, 500 * pow(2, min(_attempt++, 5)).toInt()) +
        Random().nextInt(251);
    _retry = Timer(Duration(milliseconds: delay), _connect);
  }

  void stop() {
    _stopped = true;
    _generation++;
    _retry?.cancel();
    _retry = null;
    unawaited(_subscription?.cancel());
    _subscription = null;
    unawaited(_socket?.sink.close());
    _socket = null;
    onConnection?.call(false);
  }
}
