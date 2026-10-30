import 'dart:typed_data';

abstract class ApiTransport {
  Future<Map<String, dynamic>> get(String path);
  Future<Map<String, dynamic>> post(String path, Map<String, dynamic> body);
  Future<Map<String, dynamic>> upload(String path, Uint8List bytes);
  Future<Uint8List> download(String path);
  void close();
}
