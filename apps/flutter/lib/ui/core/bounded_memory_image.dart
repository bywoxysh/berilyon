import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../../core/media/encoded_image_size.dart';

class BoundedMemoryImage extends StatelessWidget {
  const BoundedMemoryImage({
    super.key,
    required this.bytes,
    required this.fallback,
    this.width,
    this.height,
    this.cacheWidth,
    this.fit = BoxFit.contain,
  });
  final Uint8List bytes;
  final Widget fallback;
  final double? width, height;
  final int? cacheWidth;
  final BoxFit fit;
  @override
  Widget build(BuildContext context) {
    if (encodedImageSize(bytes)?.allowed != true) return fallback;
    return Image.memory(
      bytes,
      width: width,
      height: height,
      cacheWidth: cacheWidth,
      fit: fit,
      errorBuilder: (_, _, _) => fallback,
    );
  }
}
