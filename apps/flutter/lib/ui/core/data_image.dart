import 'dart:convert';
import 'dart:typed_data';

final _dataImage = RegExp(r'^data:image/(png|jpe?g|webp|gif);base64,');

/// Decodes an image data URL (PNG, JPEG, WebP or GIF) into bytes, or null when
/// the value is missing, too large or malformed. Initials/fallbacks stay
/// visible in that case.
Uint8List? decodeDataImage(String? value) {
  if (value == null || value.length >= 5000000 || !_dataImage.hasMatch(value)) {
    return null;
  }
  try {
    return base64Decode(value.substring(value.indexOf(',') + 1));
  } catch (_) {
    return null;
  }
}
