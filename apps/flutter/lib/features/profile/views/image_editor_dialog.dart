import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../../core/media/encoded_image_size.dart';
import '../../../data/models/app_preferences.dart';
import '../../../data/models/image_edit_failure.dart';
import '../view_models/image_editor_view_model.dart';
import '../../../ui/core/theme/berilyon_style.dart';

const _outputSize = 512;
const _maxCrop = 340.0;
const _toolbarWidth = 56.0;
const _panelPadding = 24.0;

/// Dark margin around the avatar window, like Discord's editor.
const _areaPad = 16.0;

/// Side panel to crop, zoom and rotate a picked image. Returns a 512x512 PNG,
/// or null when the user cancels or the image cannot be used.
///
/// [aspect] is the window's width/height (1 = avatar, 3 = banner), and
/// [outputWidth] the result's width in pixels.
Future<Uint8List?> showImageEditor(
  BuildContext context,
  Uint8List source, {
  double aspect = 1,
  int outputWidth = _outputSize,
  String title = 'Görsel Düzenle',
  String subtitle =
      'Profil görselini kırp, yakınlaştır ve dilediğin gibi ayarla.',
}) {
  final instant = MediaQuery.of(context).disableAnimations;
  return showGeneralDialog<Uint8List>(
    context: context,
    barrierLabel: 'Kapat',
    barrierColor: Colors.black.withValues(alpha: 0.5),
    transitionDuration: instant
        ? Duration.zero
        : const Duration(milliseconds: 200),
    pageBuilder: (_, _, _) => _ImageEditor(
      source: source,
      aspect: aspect,
      outputWidth: outputWidth,
      title: title,
      subtitle: subtitle,
    ),
    transitionBuilder: (_, animation, _, child) => SlideTransition(
      position: Tween(
        begin: const Offset(1, 0),
        end: Offset.zero,
      ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic)),
      child: child,
    ),
  );
}

/// Shared by the live preview and the export so both crop identically.
void paintCrop({
  required Canvas canvas,
  required ui.Image image,
  required double crop,
  required double k,
  required Offset offset,
  required int turns,
  required double scale,
  double? cropHeight,
}) {
  final height = cropHeight ?? crop;
  canvas
    ..save()
    ..scale(k)
    ..clipRect(Rect.fromLTWH(0, 0, crop, height))
    ..translate(crop / 2 + offset.dx, height / 2 + offset.dy)
    ..rotate(turns * math.pi / 2)
    ..scale(scale)
    ..drawImage(
      image,
      Offset(-image.width / 2, -image.height / 2),
      Paint()..filterQuality = FilterQuality.high,
    )
    ..restore();
}

class _ImageEditor extends StatefulWidget {
  const _ImageEditor({
    required this.source,
    required this.aspect,
    required this.outputWidth,
    required this.title,
    required this.subtitle,
  });

  final Uint8List source;
  final double aspect;
  final int outputWidth;
  final String title, subtitle;

  @override
  State<_ImageEditor> createState() => _ImageEditorState();
}

class _ImageEditorState extends State<_ImageEditor> {
  ui.Image? _image;
  int _gifW = 0, _gifH = 0;
  String? _error;
  bool _loading = true, _exporting = false;
  double _zoom = 1;
  int _turns = 0;
  Offset _offset = Offset.zero;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  void _fail(String message) {
    if (!mounted) return;
    setState(() {
      _error = message;
      _loading = false;
      _exporting = false;
    });
  }

  bool get _isGif => isGifImage(widget.source);

  Future<void> _load() async {
    if (widget.source.isEmpty || widget.source.length > 10 * 1024 * 1024) {
      return _fail('Görsel çok büyük (en fazla 10 MB).');
    }
    final info = encodedImageSize(widget.source);
    if (info == null) {
      return _fail(
        'Bu dosya biçimi desteklenmiyor. PNG, JPEG, WebP veya GIF seç.',
      );
    }
    // The editor shrinks big pictures while decoding, so it accepts more than
    // the 4096 px guard used for ready-made avatars; it only bounds memory.
    if (info.width <= 0 ||
        info.height <= 0 ||
        info.width > 8192 ||
        info.height > 8192 ||
        info.width * info.height > 36000000) {
      return _fail(
        'Görsel çok büyük (${info.width}×${info.height}). '
        'En fazla 8192 piksel kenarlı bir görsel seç.',
      );
    }
    if (_isGif) {
      // Cropped frame by frame on apply, so the input may be larger than the
      // 1 MB result; bound it so decoding stays cheap.
      if (widget.source.length > 8 * 1024 * 1024) {
        return _fail('GIF en fazla 8 MB olabilir.');
      }
      if (info.width > 1280 || info.height > 1280) {
        return _fail('GIF en fazla 1280×1280 piksel olabilir.');
      }
      setState(() {
        _gifW = info.width;
        _gifH = info.height;
        _loading = false;
      });
      return;
    }
    ui.Codec? codec;
    try {
      codec = await ui.instantiateImageCodec(
        widget.source,
        targetWidth: info.width >= info.height
            ? math.min(info.width, 2048)
            : null,
        targetHeight: info.height > info.width
            ? math.min(info.height, 2048)
            : null,
      );
      final frame = await codec.getNextFrame();
      if (!mounted) {
        frame.image.dispose();
        return;
      }
      setState(() {
        _image = frame.image;
        _loading = false;
      });
    } catch (_) {
      _fail('Görsel açılamadı.');
    } finally {
      codec?.dispose();
    }
  }

  /// Scale and the largest allowed pan for the given state.
  ({double scale, double maxX, double maxY}) _geometry(
    int turns,
    double zoom,
    double crop,
  ) {
    final iw = (_image?.width ?? _gifW).toDouble();
    final ih = (_image?.height ?? _gifH).toDouble();
    final w = turns.isOdd ? ih : iw;
    final h = turns.isOdd ? iw : ih;
    final windowH = crop / widget.aspect;
    final scale = math.max(crop / w, windowH / h) * zoom;
    return (
      scale: scale,
      maxX: math.max(0, (w * scale - crop) / 2),
      maxY: math.max(0, (h * scale - windowH) / 2),
    );
  }

  void _update(double crop, {double? zoom, int? turns, Offset? pan}) {
    if (_image == null && !_isGif) return;
    final nextZoom = (zoom ?? _zoom).clamp(1.0, 4.0).toDouble();
    final nextTurns = turns ?? _turns;
    final g = _geometry(nextTurns, nextZoom, crop);
    final raw = _offset + (pan ?? Offset.zero);
    setState(() {
      _zoom = nextZoom;
      _turns = nextTurns;
      _offset = Offset(
        raw.dx.clamp(-g.maxX, g.maxX).toDouble(),
        raw.dy.clamp(-g.maxY, g.maxY).toDouble(),
      );
    });
  }

  Future<void> _applyGif(double crop) async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final bytes = await ImageEditorViewModel().cropGif(
        widget.source,
        crop: crop,
        dx: _offset.dx,
        dy: _offset.dy,
        turns: _turns,
        scale: _geometry(_turns, _zoom, crop).scale,
        cropHeight: crop / widget.aspect,
        widths: widget.aspect == 1
            ? const [256, 192, 128]
            : [
                for (final f in const [1.0, .75, .5])
                  (widget.outputWidth * f).round(),
              ],
      );
      if (!mounted) return;
      Navigator.pop(context, bytes);
    } on GifCropException catch (e) {
      _fail(e.message);
    } catch (_) {
      _fail('GIF hazırlanamadı.');
    }
  }

  Future<void> _apply(double crop) async {
    if (_isGif) return _applyGif(crop);
    final image = _image;
    if (image == null || _exporting) return;
    setState(() => _exporting = true);
    try {
      final windowH = crop / widget.aspect;
      final scale = _geometry(_turns, _zoom, crop).scale;
      // Photos can make a wide PNG exceed the upload limit; retry smaller.
      for (final factor in const [1.0, .75, .5]) {
        final width = (widget.outputWidth * factor).round();
        final height = math.max(1, (width / widget.aspect).round());
        final recorder = ui.PictureRecorder();
        paintCrop(
          canvas: Canvas(recorder),
          image: image,
          crop: crop,
          cropHeight: windowH,
          k: width / crop,
          offset: _offset,
          turns: _turns,
          scale: scale,
        );
        final picture = recorder.endRecording();
        final output = await picture.toImage(width, height);
        final data = await output.toByteData(format: ui.ImageByteFormat.png);
        output.dispose();
        picture.dispose();
        if (!mounted) return;
        if (data == null) return _fail('Görsel hazırlanamadı.');
        if (data.lengthInBytes > 1000000 && factor > .5) continue;
        Navigator.pop(
          context,
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        );
        return;
      }
    } catch (_) {
      _fail('Görsel hazırlanamadı.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final style = BerilyonStyle.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final panelWidth = math.min(480.0, width);
    final crop = math.max(
      120.0,
      math.min(
        _maxCrop,
        panelWidth - 2 * _panelPadding - _toolbarWidth - 12 - 2 * _areaPad,
      ),
    );
    final ready = _error == null && (_isGif ? !_loading : _image != null);
    return Align(
      alignment: Alignment.centerRight,
      child: Material(
        color: style.panel,
        borderRadius: width > 600
            ? BorderRadius.horizontal(left: Radius.circular(style.radius))
            : BorderRadius.zero,
        child: SizedBox(
          width: panelWidth,
          height: double.infinity,
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(_panelPadding),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _header(style),
                  const SizedBox(height: 24),
                  if (_loading)
                    const Padding(
                      padding: EdgeInsets.all(48),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (_error != null)
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: style.panelAlt,
                        borderRadius: style.borderRadius,
                      ),
                      child: Text(
                        _error!,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: style.text),
                      ),
                    )
                  else
                    _editor(style, crop),
                  const SizedBox(height: 24),
                  if (ready && widget.aspect == 1) ...[
                    _avatarPreview(style, crop),
                    const SizedBox(height: 16),
                  ],
                  if (ready) _zoomRow(style, crop),
                  _actions(style, crop, ready),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  double _panelWidth() => math.min(480.0, MediaQuery.sizeOf(context).width);

  /// The wide dark area: the image slides behind a fixed avatar-shaped window.
  Widget _area(double crop, double width, BerilyonStyle style, Widget content) =>
      SizedBox(
        width: width,
        height: crop / widget.aspect + 2 * _areaPad,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: ColoredBox(
            color: Colors.black.withValues(alpha: 0.35),
            child: Stack(
              fit: StackFit.expand,
              children: [
                content,
                _AvatarMask(
                  shape: style.avatarShape,
                  window: crop,
                  aspect: widget.aspect,
                ),
              ],
            ),
          ),
        ),
      );

  /// The animated GIF placed with the same transform the static painters use,
  /// so pan, zoom and rotate behave identically for both kinds of image.
  Widget _gifLayer(double crop, double k) {
    final scale = _geometry(_turns, _zoom, crop).scale * k;
    final w = _gifW.toDouble(), h = _gifH.toDouble();
    return ClipRect(
      child: OverflowBox(
        minWidth: w,
        maxWidth: w,
        minHeight: h,
        maxHeight: h,
        child: Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..translateByDouble(_offset.dx * k, _offset.dy * k, 0, 1)
            ..rotateZ(_turns * math.pi / 2)
            ..scaleByDouble(scale, scale, 1, 1),
          child: Image.memory(
            widget.source,
            width: w,
            height: h,
            fit: BoxFit.fill,
            gaplessPlayback: true,
            filterQuality: FilterQuality.medium,
          ),
        ),
      ),
    );
  }

  /// Shows the exact result at the real avatar sizes and shape, so the user
  /// sees how the picture (or GIF) will look before applying.
  Widget _avatarPreview(BerilyonStyle style, double crop) {
    final image = _image;
    if (_isGif) {
      return _AvatarPreviewRow(
        style: style,
        content: (size) => _gifLayer(crop, size / crop),
      );
    }
    if (image == null) return const SizedBox.shrink();
    final scale = _geometry(_turns, _zoom, crop).scale;
    return _AvatarPreviewRow(
      style: style,
      content: (size) => CustomPaint(
        size: Size.square(size),
        painter: _PreviewPainter(
          image: image,
          crop: crop,
          offset: _offset,
          turns: _turns,
          scale: scale,
          size: size,
        ),
      ),
    );
  }

  Widget _header(BerilyonStyle style) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.title,
              style: TextStyle(
                color: style.text,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              widget.subtitle,
              style: TextStyle(color: style.text2, fontSize: 14),
            ),
          ],
        ),
      ),
      IconButton(
        tooltip: 'Kapat',
        onPressed: _exporting ? null : () => Navigator.pop(context),
        icon: Icon(Icons.close, color: style.text),
      ),
    ],
  );

  Widget _editor(BerilyonStyle style, double crop) {
    final scale = _geometry(_turns, _zoom, crop).scale;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Listener(
          onPointerSignal: (event) {
            if (event is PointerScrollEvent) {
              _update(crop, zoom: _zoom - event.scrollDelta.dy / 600);
            }
          },
          child: GestureDetector(
            onPanUpdate: (d) => _update(crop, pan: d.delta),
            child: _area(
              crop,
              _panelWidth() - 2 * _panelPadding - _toolbarWidth - 12,
              style,
              _isGif
                  ? _gifLayer(crop, 1)
                  : CustomPaint(
                      painter: _ViewportPainter(
                        image: _image!,
                        offset: _offset,
                        turns: _turns,
                        scale: scale,
                      ),
                    ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        SizedBox(
          width: _toolbarWidth - 12,
          child: Column(
            children: [
              IconButton(
                tooltip: 'Yakınlaştır',
                onPressed: () => _update(crop, zoom: _zoom + 0.25),
                icon: Icon(Icons.add, color: style.text),
              ),
              SizedBox(
                height: math.max(60, crop - 220),
                child: RotatedBox(
                  quarterTurns: 3,
                  child: Slider(
                    value: _zoom,
                    min: 1,
                    max: 4,
                    onChanged: (v) => _update(crop, zoom: v),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Uzaklaştır',
                onPressed: () => _update(crop, zoom: _zoom - 0.25),
                icon: Icon(Icons.remove, color: style.text),
              ),
              Divider(color: style.border, height: 16),
              IconButton(
                tooltip: 'Sola döndür',
                onPressed: () => _update(crop, turns: (_turns + 3) % 4),
                icon: Icon(Icons.rotate_left, color: style.text),
              ),
              IconButton(
                tooltip: 'Sağa döndür',
                onPressed: () => _update(crop, turns: (_turns + 1) % 4),
                icon: Icon(Icons.rotate_right, color: style.text),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _zoomRow(BerilyonStyle style, double crop) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Yakınlaştır',
                style: TextStyle(color: style.text, fontSize: 14),
              ),
            ),
            Text(
              '${(_zoom * 100).round()}%',
              style: TextStyle(color: style.text2, fontSize: 14),
            ),
            const SizedBox(width: 12),
            TextButton(
              onPressed: () => setState(() {
                _zoom = 1;
                _turns = 0;
                _offset = Offset.zero;
              }),
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: const Size(0, 30),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                'Sıfırla',
                style: TextStyle(color: style.accent, fontSize: 13),
              ),
            ),
          ],
        ),
        Row(
          children: [
            IconButton(
              tooltip: 'Uzaklaştır',
              onPressed: () => _update(crop, zoom: _zoom - 0.1),
              icon: Icon(Icons.remove, color: style.text),
            ),
            Expanded(
              child: Slider(
                value: _zoom,
                min: 1,
                max: 4,
                onChanged: (v) => _update(crop, zoom: v),
              ),
            ),
            IconButton(
              tooltip: 'Yakınlaştır',
              onPressed: () => _update(crop, zoom: _zoom + 0.1),
              icon: Icon(Icons.add, color: style.text),
            ),
          ],
        ),
      ],
    ),
  );

  Widget _actions(BerilyonStyle style, double crop, bool ready) {
    final shape = RoundedRectangleBorder(borderRadius: style.borderRadius);
    const padding = EdgeInsets.symmetric(vertical: 16);
    return Row(
      children: [
        Expanded(
          child: OutlinedButton(
            onPressed: _exporting ? null : () => Navigator.pop(context),
            style: OutlinedButton.styleFrom(
              foregroundColor: style.text,
              side: BorderSide(color: style.border),
              padding: padding,
              shape: shape,
            ),
            child: const Text('İptal'),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: FilledButton(
            onPressed: ready && !_exporting ? () => _apply(crop) : null,
            style: FilledButton.styleFrom(
              backgroundColor: style.accent,
              foregroundColor: Theme.of(context).colorScheme.onPrimary,
              padding: padding,
              shape: shape,
            ),
            child: _exporting
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.check, size: 18),
                      SizedBox(width: 8),
                      Text('Uygula'),
                    ],
                  ),
          ),
        ),
      ],
    );
  }
}

/// Paints the image centred in the wide area, unclipped to the window so the
/// part outside it stays visible (dimmed by the mask), as in Discord.
class _ViewportPainter extends CustomPainter {
  const _ViewportPainter({
    required this.image,
    required this.offset,
    required this.turns,
    required this.scale,
  });

  final ui.Image image;
  final double scale;
  final Offset offset;
  final int turns;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..clipRect(Offset.zero & size)
      ..translate(size.width / 2 + offset.dx, size.height / 2 + offset.dy)
      ..rotate(turns * math.pi / 2)
      ..scale(scale)
      ..drawImage(
        image,
        Offset(-image.width / 2, -image.height / 2),
        Paint()..filterQuality = FilterQuality.high,
      );
  }

  @override
  bool shouldRepaint(_ViewportPainter old) =>
      old.image != image ||
      old.offset != offset ||
      old.turns != turns ||
      old.scale != scale;
}

class _AvatarPreviewRow extends StatelessWidget {
  const _AvatarPreviewRow({required this.style, required this.content});

  final BerilyonStyle style;
  final Widget Function(double size) content;

  static const _sizes = [(72.0, 'Profil'), (40.0, 'Sohbet'), (28.0, 'Liste')];

  /// Same corner rule as the real Avatar widget.
  double _radius(double size) => switch (style.avatarShape) {
    AvatarShape.circle => size / 2,
    AvatarShape.rounded => size * .3,
    AvatarShape.square => 3.0,
  };

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: style.panelAlt,
      border: Border.all(color: style.border),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Profilde böyle görünecek',
          style: TextStyle(
            color: style.text2,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < _sizes.length; i++) ...[
              if (i > 0) const SizedBox(width: 20),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(_radius(_sizes[i].$1)),
                    child: SizedBox.square(
                      dimension: _sizes[i].$1,
                      child: content(_sizes[i].$1),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _sizes[i].$2,
                    style: TextStyle(color: style.text2, fontSize: 11),
                  ),
                ],
              ),
            ],
          ],
        ),
      ],
    ),
  );
}

class _PreviewPainter extends CustomPainter {
  const _PreviewPainter({
    required this.image,
    required this.crop,
    required this.offset,
    required this.turns,
    required this.scale,
    required this.size,
  });

  final ui.Image image;
  final double crop, scale, size;
  final Offset offset;
  final int turns;

  @override
  void paint(Canvas canvas, Size canvasSize) => paintCrop(
    canvas: canvas,
    image: image,
    crop: crop,
    k: size / crop,
    offset: offset,
    turns: turns,
    scale: scale,
  );

  @override
  bool shouldRepaint(_PreviewPainter old) =>
      old.image != image ||
      old.crop != crop ||
      old.offset != offset ||
      old.turns != turns ||
      old.scale != scale ||
      old.size != size;
}

/// Dims everything outside the avatar-shaped window, like Discord's editor, so
/// what the user sees inside the outline is exactly what the avatar will show.
class _AvatarMask extends StatelessWidget {
  const _AvatarMask({
    required this.shape,
    required this.window,
    required this.aspect,
  });

  final AvatarShape shape;
  final double window, aspect;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: CustomPaint(
      painter: _MaskPainter(
        window: window,
        height: window / aspect,
        // Wide windows (banners) always get a small corner radius.
        radius: aspect != 1
            ? 10
            : switch (shape) {
                AvatarShape.circle => window / 2,
                AvatarShape.rounded => window * .3,
                AvatarShape.square => 3.0,
              },
      ),
    ),
  );
}

class _MaskPainter extends CustomPainter {
  const _MaskPainter({
    required this.window,
    required this.height,
    required this.radius,
  });

  final double window, height, radius;

  @override
  void paint(Canvas canvas, Size size) {
    final frame = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: size.center(Offset.zero),
        width: window,
        height: height,
      ),
      Radius.circular(radius),
    );
    canvas
      ..drawPath(
        Path.combine(
          PathOperation.difference,
          Path()..addRect(Offset.zero & size),
          Path()..addRRect(frame),
        ),
        Paint()..color = Colors.black.withValues(alpha: 0.55),
      )
      ..drawRRect(
        frame,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
  }

  @override
  bool shouldRepaint(_MaskPainter old) =>
      old.window != window || old.height != height || old.radius != radius;
}
