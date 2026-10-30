import 'dart:typed_data';

class EncodedImageSize {
  const EncodedImageSize(this.width, this.height);
  final int width, height;
  bool get allowed =>
      width > 0 &&
      height > 0 &&
      width <= 4096 &&
      height <= 4096 &&
      width * height <= 16777216;
}

/// Bounded header inspection, without decompressing pixels or metadata.
/// This is a preliminary client allocation guard, not full format validation.
/// PNG IHDR: w3.org/TR/png/#11IHDR; JPEG: ITU T.81 B.2.2;
/// WebP container and VP8/VP8L dimensions: RFC 9649 sections 2 and 3.
EncodedImageSize? encodedImageSize(Uint8List bytes) {
  if (bytes.length < 12 || bytes.length > 10485760) return null;
  final data = ByteData.sublistView(bytes);
  bool text(int offset, String value) {
    if (offset + value.length > bytes.length) return false;
    for (var i = 0; i < value.length; i++) {
      if (bytes[offset + i] != value.codeUnitAt(i)) return false;
    }
    return true;
  }

  int uint24(int offset) =>
      bytes[offset] | bytes[offset + 1] << 8 | bytes[offset + 2] << 16;
  try {
    if ((text(0, 'GIF87a') || text(0, 'GIF89a')) && bytes.length >= 10) {
      // GIF logical screen descriptor (GIF89a spec, section 18).
      return EncodedImageSize(
        data.getUint16(6, Endian.little),
        data.getUint16(8, Endian.little),
      );
    }
    if (bytes.length >= 33 &&
        bytes[0] == 137 &&
        text(1, 'PNG') &&
        bytes[4] == 13 &&
        bytes[5] == 10 &&
        bytes[6] == 26 &&
        bytes[7] == 10 &&
        data.getUint32(8) == 13 &&
        text(12, 'IHDR')) {
      return EncodedImageSize(data.getUint32(16), data.getUint32(20));
    }
    if (bytes[0] == 255 && bytes[1] == 216) {
      var offset = 2;
      for (var count = 0; count < 1024 && offset < bytes.length; count++) {
        if (bytes[offset++] != 255) return null;
        while (offset < bytes.length && bytes[offset] == 255) {
          offset++;
        }
        if (offset >= bytes.length) return null;
        final marker = bytes[offset++];
        if (marker == 217 || marker == 218 || marker == 0) return null;
        if (marker == 1 || marker >= 208 && marker <= 216) continue;
        final length = data.getUint16(offset);
        if (length < 2 || offset + length > bytes.length) return null;
        final sof =
            marker >= 192 && marker <= 207 && ![196, 200, 204].contains(marker);
        if (sof) {
          if (length < 8) return null;
          return EncodedImageSize(
            data.getUint16(offset + 5),
            data.getUint16(offset + 3),
          );
        }
        offset += length;
      }
      return null;
    }
    if (text(0, 'RIFF') && text(8, 'WEBP')) {
      final end = data.getUint32(4, Endian.little) + 8;
      if (end > bytes.length || end < 20) return null;
      var offset = 12;
      for (var count = 0; count < 512 && offset + 8 <= end; count++) {
        final length = data.getUint32(offset + 4, Endian.little);
        final start = offset + 8;
        if (start + length > end) return null;
        if (text(offset, 'VP8X') && length >= 10) {
          return EncodedImageSize(uint24(start + 4) + 1, uint24(start + 7) + 1);
        }
        if (text(offset, 'VP8 ') &&
            length >= 10 &&
            bytes[start + 3] == 157 &&
            bytes[start + 4] == 1 &&
            bytes[start + 5] == 42) {
          return EncodedImageSize(
            data.getUint16(start + 6, Endian.little) & 16383,
            data.getUint16(start + 8, Endian.little) & 16383,
          );
        }
        if (text(offset, 'VP8L') && length >= 5 && bytes[start] == 47) {
          final bits = data.getUint32(start + 1, Endian.little);
          return EncodedImageSize(
            (bits & 16383) + 1,
            ((bits >> 14) & 16383) + 1,
          );
        }
        offset = start + length + (length & 1);
      }
    }
  } on RangeError {
    return null;
  }
  return null;
}

/// True for GIF87a/GIF89a files. They are kept byte-for-byte so animation
/// survives; every other format is re-encoded to a bounded PNG.
bool isGifImage(Uint8List bytes) =>
    bytes.length >= 10 &&
    bytes[0] == 0x47 &&
    bytes[1] == 0x49 &&
    bytes[2] == 0x46 &&
    bytes[3] == 0x38 &&
    (bytes[4] == 0x37 || bytes[4] == 0x39) &&
    bytes[5] == 0x61;
