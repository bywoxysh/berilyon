import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:berilyon_flutter/core/network/api_transport.dart';
import 'package:berilyon_flutter/core/platform/user_files_service.dart';
import 'package:berilyon_flutter/data/models/call.dart';
import 'package:berilyon_flutter/data/models/media_participant.dart';
import 'package:berilyon_flutter/data/models/stream_quality.dart';
import 'package:berilyon_flutter/data/services/media/media_service.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

Map<String, dynamic> personJson([String id = 'me']) => {
  'id': id,
  'handle': id,
  'username': id,
  'discriminator': '0001',
  'tag': '$id#0001',
  'name': id,
  'bio': '',
  'color': '#e95420',
};
Map<String, dynamic> conversationJson([String id = 'c1']) => {
  'id': id,
  'kind': 'direct',
  'members': [personJson(), personJson('other')],
  'createdAt': '2026-10-29T00:00:00Z',
};
Map<String, dynamic> messageJson({
  String id = 'm1',
  String clientId = 'client-1',
  String conversationId = 'c1',
  String position = '9007199254740993',
  String text = 'Merhaba',
}) => {
  'id': id,
  'clientId': clientId,
  'conversationId': conversationId,
  'authorId': 'me',
  'position': position,
  'text': text,
  'createdAt': '2026-10-29T00:00:00Z',
  'attachments': [],
};
Map<String, dynamic> callJson([String state = 'ringing']) => {
  'id': 'call1',
  'conversationId': 'c1',
  'initiatorId': 'me',
  'state': state,
  'createdAt': DateTime.now().toUtc().toIso8601String(),
  'reason': null,
};
Future<void> settle() => Future<void>.delayed(Duration.zero);

class FakeTransport implements ApiTransport {
  FakeTransport({this.callState = 'ringing'});
  String callState;
  FutureOr<Map<String, dynamic>> Function(String path)? onGet;
  FutureOr<Map<String, dynamic>> Function(
    String path,
    Map<String, dynamic> body,
  )?
  onPost;
  final posts = <({String path, Map<String, dynamic> body})>[];
  @override
  Future<Map<String, dynamic>> get(String path) async {
    if (onGet != null) return onGet!(path);
    if (path == '/v1/conversations') {
      return {
        'conversations': [conversationJson(), conversationJson('c2')],
      };
    }
    if (path == '/v1/relationships') return {'relationships': []};
    if (path == '/v1/presence') {
      return {
        'online': ['me'],
      };
    }
    if (path.contains('/messages')) return {'items': [], 'before': null};
    if (path == '/v1/calls') return {'calls': []};
    if (path == '/v1/me') return {'person': personJson()};
    throw StateError('Unexpected GET $path');
  }

  @override
  Future<Map<String, dynamic>> post(
    String path,
    Map<String, dynamic> body,
  ) async {
    posts.add((path: path, body: Map.of(body)));
    if (onPost != null) return onPost!(path, body);
    if (path.endsWith('/media')) {
      return {
        'endpoint': 'wss://media.qubezone.com',
        'token': 'test-not-a-real-token',
        'expiresIn': 300,
      };
    }
    if (path.endsWith('/calls')) return {'call': callJson(callState)};
    if (path.endsWith('/accept')) return {'call': callJson('active')};
    if (path.contains('/block')) {
      return {
        'relationship': {
          'id': 'rel-block-1',
          'from': personJson('me'),
          'to': personJson('other'),
          'state': 'blocked',
        },
      };
    }
    return {};
  }

  @override
  Future<Map<String, dynamic>> upload(String path, Uint8List bytes) async =>
      throw UnimplementedError();
  @override
  Future<Uint8List> download(String path) async => Uint8List(0);
  @override
  void close() {}
}

class FakeFiles implements UserFilesService {
  Future<SelectedFile?> Function()? onPick;
  @override
  Future<SelectedFile?> pick() async => onPick?.call();
  @override
  Future<void> save(String name, Uint8List bytes, String mime) async {}
}

class FakeSocket implements WebSocketChannel {
  final controller = StreamController<dynamic>();
  late final FakeSink output = FakeSink(controller);
  @override
  Stream<dynamic> get stream => controller.stream;
  @override
  WebSocketSink get sink => output;
  @override
  Future<void> get ready async {}
  @override
  int? closeCode;
  @override
  String? get closeReason => null;
  @override
  String? get protocol => null;
  void emit(Map<String, dynamic> event) => controller.add(jsonEncode(event));
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeSink implements WebSocketSink {
  FakeSink(this.controller);
  final StreamController<dynamic> controller;
  @override
  Future<void> close([int? closeCode, String? closeReason]) async {
    if (!controller.isClosed) unawaited(controller.close());
  }

  @override
  void add(dynamic data) {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeMedia extends MediaService {
  final volumes = <String, double>{};
  @override
  double participantVolume(String id) => volumes[id] ?? 1;
  @override
  Future<void> setParticipantVolume(String id, double volume) async {
    volumes[id] = volume;
    notifyListeners();
  }

  final join = Completer<void>();
  bool waitForConnect = false, closed = false;
  int closeCount = 0;
  String? sharedSourceId;
  @override
  bool connected = false,
      disconnected = false,
      microphone = true,
      camera = false,
      sharing = false;
  List<MediaParticipant> people = [];
  bool deaf = false;
  @override
  bool get deafened => deaf;
  @override
  Future<void> setDeafened(bool enabled) async {
    deaf = enabled;
    notifyListeners();
  }

  @override
  List<MediaParticipant> get participants => people;
  @override
  Future<void> connect(MediaAccess access) async {
    if (waitForConnect) await join.future;
    if (!closed) connected = true;
  }

  @override
  Future<void> setMicrophone(bool enabled) async {
    microphone = enabled;
    notifyListeners();
  }

  @override
  Future<void> setCamera(bool enabled) async {
    camera = enabled;
    notifyListeners();
  }

  @override
  Future<void> setSharing(
    bool enabled, {
    String? sourceId,
    StreamQualityPreset quality = StreamQualityPreset.fhd30,
  }) async {
    sharedSourceId = sourceId;
    sharing = enabled;
    notifyListeners();
  }

  void disconnect() {
    connected = false;
    disconnected = true;
    notifyListeners();
  }

  @override
  Future<void> close() async {
    closeCount++;
    closed = true;
    sharing = false;
    connected = false;
  }
}
