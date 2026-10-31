import 'dart:typed_data';

class ScreenSource {
  const ScreenSource({
    required this.id,
    required this.name,
    required this.isScreen,
    this.thumbnail,
  });
  final String id, name;
  final bool isScreen;
  final Uint8List? thumbnail;
}
