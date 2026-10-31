import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import '../../core/network/api_problem.dart';
import '../../core/media/encoded_image_size.dart';

/// A client-side size/metadata boundary, not a replacement for server validation.
class ProfileImageService {
  const ProfileImageService();

  /// Banners are wide and need more pixels than a 512 px profile picture.
  Future<String> normalizeBanner(Uint8List bytes) =>
      normalize(bytes, maxSide: 1200, maxInputBytes: 10485760);

  Future<String> normalize(
    Uint8List bytes, {
    int maxSide = 512,
    int maxInputBytes = 1048576,
  }) async {
    if (bytes.isEmpty || bytes.length > maxInputBytes) {
      throw const ApiProblem(413, 'profile_image_too_large');
    }
    final size = encodedImageSize(bytes);
    if (size == null || !size.allowed) {
      throw const ApiProblem(400, 'invalid_profile_image');
    }
    if (isGifImage(bytes)) {
      // Re-encoding would flatten the animation; bound the decoded size instead.
      final gifLimit = max(1024, maxSide);
      if (size.width > gifLimit || size.height > gifLimit) {
        throw const ApiProblem(400, 'invalid_profile_image');
      }
      return 'data:image/gif;base64,${base64Encode(bytes)}';
    }
    ui.Codec? codec;
    ui.Image? image;
    try {
      final scale = min(1.0, maxSide / max(size.width, size.height));
      codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: max(1, (size.width * scale).round()),
        targetHeight: max(1, (size.height * scale).round()),
        allowUpscaling: false,
      );
      image = (await codec.getNextFrame()).image;
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      final maxPngBytes = maxSide > 512 ? 3500000 : 1100000;
      if (png == null || png.lengthInBytes > maxPngBytes) {
        throw const ApiProblem(413, 'profile_image_too_large');
      }
      return 'data:image/png;base64,${base64Encode(png.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes))}';
    } on ApiProblem {
      rethrow;
    } catch (_) {
      throw const ApiProblem(400, 'invalid_profile_image');
    } finally {
      image?.dispose();
      codec?.dispose();
    }
  }
}
