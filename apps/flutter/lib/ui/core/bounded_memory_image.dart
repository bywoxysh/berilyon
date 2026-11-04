import 'dart:async' show unawaited;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../core/media/encoded_image_size.dart';

/// Hareketli GIF'in ne zaman oynayacağı.
enum GifPlayback {
  /// Her zaman oynar (profil penceresi, düzenleme önizlemesi).
  always,

  /// Durağan ilk kare görünür; fare üstüne gelince oynar (Discord gibi).
  hover,
}

class BoundedMemoryImage extends StatefulWidget {
  const BoundedMemoryImage({
    super.key,
    required this.bytes,
    required this.fallback,
    this.width,
    this.height,
    this.cacheWidth,
    this.fit = BoxFit.contain,
    this.playback = GifPlayback.always,
    this.playNow = false,
  });
  final Uint8List bytes;
  final Widget fallback;
  final double? width, height;
  final int? cacheWidth;
  final BoxFit fit;

  /// Yalnızca hareketli GIF'leri etkiler; diğer görseller her zaman aynıdır.
  final GifPlayback playback;

  /// [GifPlayback.hover] iken bile oynatır (örneğin görüşmede konuşan kişi).
  final bool playNow;

  @override
  State<BoundedMemoryImage> createState() => _BoundedMemoryImageState();
}

class _BoundedMemoryImageState extends State<BoundedMemoryImage> {
  bool _hover = false;
  ui.Image? _still;
  Uint8List? _stillFor;
  int _token = 0;

  bool get _isGif => isGifImage(widget.bytes);
  bool get _animated =>
      widget.playback == GifPlayback.always || widget.playNow || _hover;

  // Durağan ilk kare bir kez çözülür ve saklanır; fare çıkınca hemen geri döner.
  void _ensureStill() {
    if (!_isGif || _animated) return;
    if (identical(_stillFor, widget.bytes)) return;
    _stillFor = widget.bytes;
    final old = _still;
    _still = null;
    if (old != null) {
      SchedulerBinding.instance.addPostFrameCallback((_) => old.dispose());
    }
    unawaited(_decode(++_token, widget.bytes));
  }

  Future<void> _decode(int token, Uint8List bytes) async {
    try {
      final codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: widget.cacheWidth,
      );
      final frame = await codec.getNextFrame();
      codec.dispose();
      if (!mounted || token != _token) {
        frame.image.dispose();
        return;
      }
      setState(() => _still = frame.image);
    } catch (_) {
      // Çözülemezse yedek görünüm (baş harf vb.) kalır.
    }
  }

  @override
  void dispose() {
    _token++;
    _still?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (encodedImageSize(widget.bytes)?.allowed != true) return widget.fallback;
    final animated = Image.memory(
      widget.bytes,
      width: widget.width,
      height: widget.height,
      cacheWidth: widget.cacheWidth,
      fit: widget.fit,
      errorBuilder: (_, _, _) => widget.fallback,
    );
    if (!_isGif || widget.playback == GifPlayback.always) return animated;
    _ensureStill();
    final shown = _animated
        ? animated
        : (_still == null
              ? widget.fallback
              : RawImage(
                  image: _still,
                  width: widget.width,
                  height: widget.height,
                  fit: widget.fit,
                  filterQuality: FilterQuality.medium,
                ));
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: shown,
    );
  }
}
