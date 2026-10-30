import 'dart:typed_data';
import 'dart:ui' as ui;

import '../services/gif_cropper.dart';

class ImageEditorRepository {
  Future<Uint8List> cropGif(
    Uint8List source, {
    required double crop,
    required double dx,
    required double dy,
    required int turns,
    required double scale,
    required double cropHeight,
    required List<int> widths,
  }) => const GifCropper().crop(
    source,
    crop: crop,
    offset: ui.Offset(dx, dy),
    turns: turns,
    scale: scale,
    cropHeight: cropHeight,
    widths: widths,
  );
}
