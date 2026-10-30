import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

WebSocketChannel createSocket(Uri uri, String origin, String? cookie) =>
    IOWebSocketChannel.connect(
      uri,
      headers: {'Origin': origin, 'Cookie': ?cookie},
    );
