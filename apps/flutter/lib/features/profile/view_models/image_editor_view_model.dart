import 'dart:typed_data';

import '../../../data/repositories/image_editor_repository.dart';

class ImageEditorViewModel {
  ImageEditorViewModel({ImageEditorRepository? repository})
    : _repository = repository ?? ImageEditorRepository();
  final ImageEditorRepository _repository;
  Future<Uint8List> cropGif(
    Uint8List source, {
    required double crop,
    required double dx,
    required double dy,
    required int turns,
    required double scale,
    required double cropHeight,
    required List<int> widths,
  }) => _repository.cropGif(
    source,
    crop: crop,
    dx: dx,
    dy: dy,
    turns: turns,
    scale: scale,
    cropHeight: cropHeight,
    widths: widths,
  );
}
