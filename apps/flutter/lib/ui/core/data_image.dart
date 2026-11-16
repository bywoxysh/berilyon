import 'dart:convert';
import 'dart:typed_data';

final _dataImage = RegExp(r'^data:image/(png|jpe?g|webp|gif);base64,');

/// Decodes a banner up to the same 10 MiB accepted by profile uploads.
Uint8List? decodeBannerImage(String? value) =>
    decodeDataImage(value, maxBytes: 10485760);

/// Decodes an image data URL (PNG, JPEG, WebP or GIF) into bytes, or null when
/// the value is missing, too large or malformed. Initials/fallbacks stay
/// visible in that case.
Uint8List? decodeDataImage(String? value, {int maxBytes = 3500000}) {
  final maxEncodedLength = 4 * ((maxBytes + 2) ~/ 3) + 32;
  if (value == null ||
      value.length > maxEncodedLength ||
      !_dataImage.hasMatch(value)) {
    return null;
  }
  try {
    final bytes = base64Decode(value.substring(value.indexOf(',') + 1));
    return bytes.length <= maxBytes ? bytes : null;
  } catch (_) {
    return null;
  }
}
