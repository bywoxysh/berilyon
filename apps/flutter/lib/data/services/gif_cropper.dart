import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show visibleForTesting;
import '../models/image_edit_failure.dart';
import '../../core/media/encoded_image_size.dart';
export '../models/image_edit_failure.dart';

/// Crops an animated GIF frame by frame to the region the user picked and
/// writes it back as a new GIF. No external package: the frames are decoded and
/// drawn by the engine, then quantised and LZW-compressed here.
class GifCropper {
  const GifCropper();

  static const _steps = [1, 2, 3];
  static const _maxFrames = 400;

  /// [crop], [offset], [turns] and [scale] are the editor geometry; the result
  /// is square, animated and no larger than [maxBytes].
  Future<Uint8List> crop(
    Uint8List source, {
    required double crop,
    required ui.Offset offset,
    required int turns,
    required double scale,
    double? cropHeight,
    List<int> widths = const [256, 192, 128],
    int maxBytes = 1000000,
  }) async {
    final height = cropHeight ?? crop;
    final ui.Codec codec;
    try {
      codec = await ui.instantiateImageCodec(source);
    } catch (_) {
      throw const GifCropException('GIF açılamadı.');
    }
    final frames = <ui.Image>[];
    final delays = <int>[]; // centiseconds
    try {
      if (codec.frameCount > _maxFrames) {
        throw const GifCropException('GIF çok uzun (en fazla 400 kare).');
      }
      final dimensions = encodedImageSize(source);
      if (dimensions == null ||
          dimensions.width * dimensions.height * codec.frameCount > 32000000) {
        throw const GifCropException('GIF toplam kare boyutu çok büyük.');
      }
      for (var i = 0; i < codec.frameCount; i++) {
        final info = await codec.getNextFrame();
        frames.add(info.image);
        final cs = (info.duration.inMilliseconds / 10).round();
        // Browsers play 0/1 cs frames at 10 cs; do the same.
        delays.add(cs < 2 ? 10 : cs);
        await Future<void>.delayed(Duration.zero);
      }
      for (final width in widths) {
        final size = width;
        final outHeight = math.max(1, (width * height / crop).round());
        final pixels = <Uint8List>[];
        var transparent = false;
        for (final image in frames) {
          final rgba = await _render(
            image,
            size,
            outHeight,
            crop,
            height,
            offset,
            turns,
            scale,
          );
          transparent = transparent || _hasTransparency(rgba);
          pixels.add(rgba);
          await Future<void>.delayed(Duration.zero);
        }
        final quantizer = _Quantizer(pixels, transparent);
        final indexed = [for (final p in pixels) quantizer.map(p)];
        for (final step in _steps) {
          final kept = <Uint8List>[];
          final keptDelays = <int>[];
          for (var i = 0; i < indexed.length; i += step) {
            kept.add(indexed[i]);
            var total = 0;
            for (var j = i; j < math.min(i + step, delays.length); j++) {
              total += delays[j];
            }
            keptDelays.add(math.max(2, total));
          }
          final gif = _writeGif(
            width: size,
            height: outHeight,
            frames: kept,
            delays: keptDelays,
            palette: quantizer.palette,
            transparent: transparent,
          );
          if (gif.length <= maxBytes) return gif;
          await Future<void>.delayed(Duration.zero);
        }
      }
      throw const GifCropException(
        'GIF çok büyük; daha kısa veya daha küçük bir GIF seç.',
      );
    } finally {
      for (final image in frames) {
        image.dispose();
      }
      codec.dispose();
    }
  }

  /// Same transform as the editor's `paintCrop`, so the result matches the
  /// window the user saw.
  Future<Uint8List> _render(
    ui.Image image,
    int width,
    int outHeight,
    double crop,
    double cropHeight,
    ui.Offset offset,
    int turns,
    double scale,
  ) async {
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder)
      ..save()
      ..scale(width / crop)
      ..clipRect(ui.Rect.fromLTWH(0, 0, crop, cropHeight))
      ..translate(crop / 2 + offset.dx, cropHeight / 2 + offset.dy)
      ..rotate(turns * math.pi / 2)
      ..scale(scale)
      ..drawImage(
        image,
        ui.Offset(-image.width / 2, -image.height / 2),
        ui.Paint()..filterQuality = ui.FilterQuality.medium,
      )
      ..restore();
    final picture = recorder.endRecording();
    final output = await picture.toImage(width, outHeight);
    try {
      final data = await output.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (data == null) {
        throw const GifCropException('GIF hazırlanamadı.');
      }
      return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    } finally {
      output.dispose();
      picture.dispose();
    }
  }

  bool _hasTransparency(Uint8List rgba) {
    for (var i = 3; i < rgba.length; i += 4) {
      if (rgba[i] < 128) return true;
    }
    return false;
  }
}

/// Median-cut palette (at most 255 colours, index 255 stays free for
/// transparency) plus a cached nearest-colour lookup.
class _Quantizer {
  _Quantizer(List<Uint8List> frames, this.transparent) {
    _buildPalette(frames);
  }

  final bool transparent;
  final palette = Uint8List(256 * 3);
  final _cache = Int16List(32768)..fillRange(0, 32768, -1);
  int _colors = 1;

  void _buildPalette(List<Uint8List> frames) {
    var totalPixels = 0;
    for (final f in frames) {
      totalPixels += f.length ~/ 4;
    }
    final stride = math.max(1, totalPixels ~/ 60000);
    final samples = <int>[];
    var counter = 0;
    for (final f in frames) {
      for (var i = 0; i < f.length; i += 4) {
        if (counter++ % stride != 0 || f[i + 3] < 128) continue;
        samples
          ..add(f[i])
          ..add(f[i + 1])
          ..add(f[i + 2]);
      }
    }
    if (samples.isEmpty) samples.addAll(const [0, 0, 0]);

    final boxes = [_Box(Uint8List.fromList(samples))];
    final limit = transparent ? 255 : 256;
    while (boxes.length < limit) {
      var best = -1;
      var bestRange = 0;
      for (var i = 0; i < boxes.length; i++) {
        if (boxes[i].count > 1 && boxes[i].range > bestRange) {
          bestRange = boxes[i].range;
          best = i;
        }
      }
      if (best < 0) break;
      final halves = boxes[best].split();
      if (halves == null) break;
      boxes
        ..removeAt(best)
        ..addAll(halves);
    }
    _colors = boxes.length;
    for (var i = 0; i < boxes.length; i++) {
      final c = boxes[i].average;
      palette[i * 3] = c[0];
      palette[i * 3 + 1] = c[1];
      palette[i * 3 + 2] = c[2];
    }
  }

  Uint8List map(Uint8List rgba) {
    final out = Uint8List(rgba.length ~/ 4);
    for (var i = 0, j = 0; i < rgba.length; i += 4, j++) {
      if (rgba[i + 3] < 128) {
        out[j] = 255;
        continue;
      }
      final r = rgba[i], g = rgba[i + 1], b = rgba[i + 2];
      final key = (r >> 3) << 10 | (g >> 3) << 5 | (b >> 3);
      var index = _cache[key];
      if (index < 0) {
        index = _nearest(r, g, b);
        _cache[key] = index;
      }
      out[j] = index;
    }
    return out;
  }

  int _nearest(int r, int g, int b) {
    var best = 0;
    var bestDistance = 1 << 30;
    for (var i = 0; i < _colors; i++) {
      final dr = r - palette[i * 3];
      final dg = g - palette[i * 3 + 1];
      final db = b - palette[i * 3 + 2];
      final d = dr * dr + dg * dg + db * db;
      if (d < bestDistance) {
        bestDistance = d;
        best = i;
        if (d == 0) break;
      }
    }
    return best;
  }
}

class _Box {
  _Box(this._rgb) {
    var lo = [255, 255, 255], hi = [0, 0, 0];
    for (var i = 0; i < _rgb.length; i += 3) {
      for (var c = 0; c < 3; c++) {
        lo[c] = math.min(lo[c], _rgb[i + c]);
        hi[c] = math.max(hi[c], _rgb[i + c]);
      }
    }
    _lo = lo;
    _hi = hi;
    for (var c = 0; c < 3; c++) {
      if (hi[c] - lo[c] > _spread) {
        _spread = hi[c] - lo[c];
        _channel = c;
      }
    }
  }

  final Uint8List _rgb;
  late final List<int> _lo, _hi;
  int _spread = 0, _channel = 0;

  int get count => _rgb.length ~/ 3;
  int get range => _spread;

  List<_Box>? split() {
    final cut = (_lo[_channel] + _hi[_channel]) ~/ 2;
    final low = <int>[], high = <int>[];
    for (var i = 0; i < _rgb.length; i += 3) {
      (_rgb[i + _channel] <= cut ? low : high)
        ..add(_rgb[i])
        ..add(_rgb[i + 1])
        ..add(_rgb[i + 2]);
    }
    if (low.isEmpty || high.isEmpty) return null;
    return [_Box(Uint8List.fromList(low)), _Box(Uint8List.fromList(high))];
  }

  List<int> get average {
    var r = 0, g = 0, b = 0;
    for (var i = 0; i < _rgb.length; i += 3) {
      r += _rgb[i];
      g += _rgb[i + 1];
      b += _rgb[i + 2];
    }
    final n = math.max(1, count);
    return [r ~/ n, g ~/ n, b ~/ n];
  }
}

Uint8List _writeGif({
  required int width,
  required int height,
  required List<Uint8List> frames,
  required List<int> delays,
  required Uint8List palette,
  required bool transparent,
}) {
  final out = BytesBuilder(copy: false);
  void u16(int v) => out
    ..addByte(v & 0xff)
    ..addByte(v >> 8 & 0xff);

  out.add('GIF89a'.codeUnits);
  u16(width);
  u16(height);
  out
    ..addByte(0xF7) // global colour table, 256 entries
    ..addByte(0)
    ..addByte(0)
    ..add(palette)
    // NETSCAPE2.0: loop forever.
    ..add(const [0x21, 0xFF, 11])
    ..add('NETSCAPE2.0'.codeUnits)
    ..add(const [3, 1, 0, 0, 0]);
  for (var f = 0; f < frames.length; f++) {
    out
      ..add(const [0x21, 0xF9, 4])
      // Disposal 2 keeps transparent frames from piling up; 1 for opaque.
      ..addByte(((transparent ? 2 : 1) << 2) | (transparent ? 1 : 0));
    u16(delays[f]);
    out
      ..addByte(255)
      ..addByte(0)
      ..addByte(0x2C);
    u16(0);
    u16(0);
    u16(width);
    u16(height);
    out
      ..addByte(0)
      ..addByte(8);
    final data = _lzw(frames[f]);
    for (var i = 0; i < data.length; i += 255) {
      final n = math.min(255, data.length - i);
      out
        ..addByte(n)
        ..add(Uint8List.sublistView(data, i, i + n));
    }
    out.addByte(0);
  }
  out.addByte(0x3B);
  return out.takeBytes();
}

/// GIF-flavoured LZW with variable code width (9..12 bits).
Uint8List _lzw(Uint8List pixels) {
  const clear = 256, end = 257, slots = 8192;
  final out = BytesBuilder(copy: false);
  final keys = Int32List(slots)..fillRange(0, slots, -1);
  final codes = Int16List(slots);
  var width = 9, next = 258, acc = 0, bits = 0;

  void emit(int code) {
    acc |= code << bits;
    bits += width;
    while (bits >= 8) {
      out.addByte(acc & 0xff);
      acc >>= 8;
      bits -= 8;
    }
  }

  emit(clear);
  var prefix = pixels[0];
  for (var i = 1; i < pixels.length; i++) {
    final byte = pixels[i];
    final key = (prefix << 8) | byte;
    var slot = (key * 2654435761) & (slots - 1);
    var found = -1;
    while (keys[slot] != -1) {
      if (keys[slot] == key) {
        found = codes[slot];
        break;
      }
      slot = (slot + 1) & (slots - 1);
    }
    if (found >= 0) {
      prefix = found;
      continue;
    }
    emit(prefix);
    keys[slot] = key;
    codes[slot] = next++;
    // The decoder lags one entry behind, so widen one entry later.
    if (next > (1 << width) && width < 12) width++;
    if (next == 4096) {
      emit(clear);
      keys.fillRange(0, slots, -1);
      next = 258;
      width = 9;
    }
    prefix = byte;
  }
  emit(prefix);
  emit(end);
  if (bits > 0) out.addByte(acc & 0xff);
  return out.takeBytes();
}

/// Quantises and writes [rgbaFrames] (each `size`x`size`) as a looping GIF.
/// Exposed so tests can round-trip the encoder through the engine's decoder.
@visibleForTesting
Uint8List encodeGifFrames(
  List<Uint8List> rgbaFrames,
  int size,
  List<int> delays,
) {
  var transparent = false;
  for (final f in rgbaFrames) {
    for (var i = 3; i < f.length && !transparent; i += 4) {
      transparent = f[i] < 128;
    }
  }
  final quantizer = _Quantizer(rgbaFrames, transparent);
  return _writeGif(
    width: size,
    height: size,
    frames: [for (final f in rgbaFrames) quantizer.map(f)],
    delays: delays,
    palette: quantizer.palette,
    transparent: transparent,
  );
}
