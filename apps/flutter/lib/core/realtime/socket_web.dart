import 'package:web_socket_channel/web_socket_channel.dart';

WebSocketChannel createSocket(Uri uri, String origin, String? cookie) =>
    WebSocketChannel.connect(uri);
