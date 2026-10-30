import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:qubecord_flutter/data/services/gif_cropper.dart';

Uint8List _solid(int size, int r, int g, int b) {
  final out = Uint8List(size * size * 4);
  for (var i = 0; i < out.length; i += 4) {
    out[i] = r;
    out[i + 1] = g;
    out[i + 2] = b;
    out[i + 3] = 255;
  }
  return out;
}

Future<List<ui.Image>> _decode(Uint8List gif) async {
  final codec = await ui.instantiateImageCodec(gif);
  final frames = <ui.Image>[];
  for (var i = 0; i < codec.frameCount; i++) {
    frames.add((await codec.getNextFrame()).image);
  }
  codec.dispose();
  return frames;
}

Future<List<int>> _center(ui.Image image) async {
  final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  final x = image.width ~/ 2, y = image.height ~/ 2;
  final o = (y * image.width + x) * 4;
  return [data!.getUint8(o), data.getUint8(o + 1), data.getUint8(o + 2)];
}

void main() {
  // The engine's decoder is the judge of the encoder: if the LZW stream or the
  // code widths were wrong, frames would fail to decode or come back garbled.
  test('encoded GIF decodes to the same frames, size and colours', () async {
    final gif = encodeGifFrames(
      [_solid(64, 255, 0, 0), _solid(64, 0, 255, 0), _solid(64, 0, 0, 255)],
      64,
      [10, 10, 10],
    );
    final frames = await _decode(gif);
    expect(frames, hasLength(3));
    expect(frames.first.width, 64);
    final colours = [for (final f in frames) await _center(f)];
    expect(colours[0][0], greaterThan(200));
    expect(colours[1][1], greaterThan(200));
    expect(colours[2][2], greaterThan(200));
  });

  test('a busy image (many colours) survives the LZW round trip', () async {
    final size = 96;
    final noisy = Uint8List(size * size * 4);
    for (var i = 0; i < size * size; i++) {
      noisy[i * 4] = (i * 7) & 255;
      noisy[i * 4 + 1] = (i * 13) & 255;
      noisy[i * 4 + 2] = (i * 29) & 255;
      noisy[i * 4 + 3] = 255;
    }
    final gif = encodeGifFrames([noisy], size, [10]);
    final frames = await _decode(gif);
    expect(frames, hasLength(1));
    expect(frames.first.width, size);
    expect(frames.first.height, size);
  });

  test('cropping keeps every frame, loops and stays under the limit', () async {
    final source = encodeGifFrames(
      [_solid(64, 255, 0, 0), _solid(64, 0, 255, 0), _solid(64, 0, 0, 255)],
      64,
      [10, 10, 10],
    );
    final cropped = await const GifCropper().crop(
      source,
      crop: 100,
      offset: ui.Offset.zero,
      turns: 0,
      scale: 100 / 64,
    );
    expect(cropped.length, lessThan(1000000));
    final frames = await _decode(cropped);
    expect(frames, hasLength(3));
    expect(frames.first.width, 256);
    expect(frames.first.height, 256);
    expect((await _center(frames[1]))[1], greaterThan(200));
  });

  test('a limit that cannot be met is reported, not ignored', () async {
    final source = encodeGifFrames([_solid(64, 255, 0, 0)], 64, [10]);
    expect(
      () => const GifCropper().crop(
        source,
        crop: 100,
        offset: ui.Offset.zero,
        turns: 0,
        scale: 100 / 64,
        maxBytes: 100,
      ),
      throwsA(isA<GifCropException>()),
    );
  });
}

