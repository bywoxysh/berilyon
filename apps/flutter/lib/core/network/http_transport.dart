import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../config/service_config.dart';
import '../session/session_cookie.dart';
import '../session/session_store.dart';
import 'api_problem.dart';
import 'api_transport.dart';

class HttpTransport implements ApiTransport {
  HttpTransport(this.config, this.client, {this.cookie, this.native = false}) {
    if (cookie != null && cookie!.origin.origin != config.origin.origin) {
      throw ArgumentError('Session origin must match the transport origin');
    }
  }
  final ServiceConfig config;
  final http.Client client;
  final SessionCookie? cookie;
  final bool native;
  Future<Uint8List> _request(
    String method,
    String path, {
    Object? body,
    bool binary = false,
  }) async {
    final cancelled = Completer<void>();
    final request = http.AbortableRequest(
      method,
      config.endpoint(path),
      abortTrigger: cancelled.future,
    )..followRedirects = false;
    request.headers['x-berilyon-images'] = 'links';
    request.headers['x-berilyon-media'] = 'generations';
    if (native) {
      request.headers['Origin'] = config.origin.origin;
      if (cookie?.header case final String value) {
        request.headers['Cookie'] = value;
      }
    }
    if (body is Uint8List) {
      request.headers['Content-Type'] = 'application/octet-stream';
      request.bodyBytes = body;
    } else if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    final limit = binary ? 10485760 : 33554432;
    try {
      return await (() async {
        final response = await client.send(request);
        if (native) await cookie?.capture(response.headers['set-cookie']);
        final builder = BytesBuilder(copy: false);
        await for (final chunk in response.stream) {
          if (builder.length + chunk.length > limit) {
            throw const ApiProblem(0, 'response_too_large');
          }
          builder.add(chunk);
        }
        final bytes = builder.takeBytes();
        if (response.statusCode < 200 || response.statusCode >= 300) {
          String code = response.statusCode == 413
              ? 'file_too_large'
              : 'request_failed';
          String? requestId;
          try {
            final problem =
                (jsonDecode(utf8.decode(bytes))
                        as Map<String, dynamic>)['error']
                    as Map<String, dynamic>;
            code = problem['code'] as String? ?? code;
            requestId = problem['requestId'] as String?;
          } catch (_) {
            /* A proxy may send an HTML error page. */
          }
          throw ApiProblem(response.statusCode, code, requestId: requestId);
        }
        return bytes;
      })().timeout(Duration(seconds: body is Uint8List ? 60 : 15));
    } on TimeoutException {
      throw const ApiProblem(0, 'timeout');
    } on ApiProblem {
      rethrow;
    } on SessionStoreFailure {
      rethrow;
    } catch (_) {
      throw const ApiProblem(0, 'connection_failed');
    } finally {
      if (!cancelled.isCompleted) cancelled.complete();
    }
  }

  Future<Map<String, dynamic>> _json(
    String method,
    String path, {
    Object? body,
  }) async {
    final bytes = await _request(method, path, body: body);
    try {
      return jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
    } catch (_) {
      throw const ApiProblem(0, 'invalid_response');
    }
  }

  @override
  Future<Map<String, dynamic>> get(String path) => _json('GET', path);
  @override
  Future<Map<String, dynamic>> post(String path, Map<String, dynamic> body) =>
      _json('POST', path, body: body);
  @override
  Future<Map<String, dynamic>> upload(String path, Uint8List bytes) =>
      _json('POST', path, body: bytes);
  @override
  Future<Uint8List> download(String path) =>
      _request('GET', path, binary: true);
  @override
  void close() => client.close();
}
