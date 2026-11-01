import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/widgets.dart';

// Koordinatlar 1600x900'lük yüklenme resmine göredir.
const splashEye = Offset(809, 281);

/// Resimdeki parıltılar, arka plandan ayrılmış üç şeffaf katman olarak durur
/// ve her biri farklı hızda akar (derinlik hissi). Akış sağ üst çaprazdan sol
/// alt çaprazadır; fırça izleriyle aynı doğrultudadır.
const splashSparkleAssets = [
  'assets/branding/splash-fx-0.png',
  'assets/branding/splash-fx-1.png',
  'assets/branding/splash-fx-2.png',
];
const _speeds = [11.0, 19.0, 29.0]; // piksel/sn
const _twinklePhase = [0.0, 2.1, 4.2];
const _angle = 0.55; // yataydan aşağı doğru, radyan

// Parıltıların üstünden geçmemesi gereken yerler: logo, yazı, dönen halka.
class _Blob {
  const _Blob(this.center, this.rx, this.ry, this.solid);
  final Offset center;
  final double rx, ry, solid;
}

const _protected = [
  _Blob(Offset(800, 296), 140, 140, .72),
  _Blob(Offset(800, 428), 135, 52, .6),
  _Blob(Offset(800, 695), 100, 100, .7),
];

/// [layer] katmanının [t] anındaki kayması (1600x900 içinde sarılır).
Offset sparkleOffset(int layer, double t) {
  final d = _speeds[layer] * t;
  return Offset((-cos(_angle) * d) % 1600, (sin(_angle) * d) % 900);
}

/// Gözün ışıma gücü, 0–1 arası (yaklaşık 2,8 sn'de bir nefes alır).
double eyeGlow(double t) => .5 + .5 * sin(t * 2 * pi / 2.8);

/// Akan parıltı katmanlarını çizer. Logo, yazı ve halkanın üstünde yumuşakça
/// kaybolurlar; resmin düzenini bozmaz.
class SplashSparklesPainter extends CustomPainter {
  SplashSparklesPainter(this.time, this.layers) : super(repaint: time);

  final ValueListenable<double> time;
  final List<ui.Image> layers;

  @override
  void paint(Canvas canvas, Size size) {
    if (layers.isEmpty) return;
    final t = time.value;
    canvas.saveLayer(Offset.zero & size, Paint());
    for (var i = 0; i < layers.length; i++) {
      final o = sparkleOffset(i, t);
      final twinkle = .82 + .18 * sin(t * .8 + _twinklePhase[i]);
      final paint = Paint()
        ..filterQuality = FilterQuality.medium
        ..color = Color.fromRGBO(255, 255, 255, twinkle);
      for (final dx in const [-1.0, 0.0]) {
        for (final dy in const [-1.0, 0.0]) {
          canvas.drawImage(
            layers[i],
            Offset(o.dx + dx * 1600, o.dy + dy * 900),
            paint,
          );
        }
      }
    }
    // Korunan yerlerde parıltıları yumuşakça sil.
    for (final b in _protected) {
      canvas.save();
      canvas.translate(b.center.dx, b.center.dy);
      canvas.scale(b.rx, b.ry);
      canvas.drawCircle(
        Offset.zero,
        1,
        Paint()
          ..blendMode = BlendMode.dstOut
          ..shader = ui.Gradient.radial(
            Offset.zero,
            1,
            const [Color(0xFF000000), Color(0xFF000000), Color(0x00000000)],
            [0, b.solid, 1],
          ),
      );
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant SplashSparklesPainter old) =>
      old.time != time || old.layers != layers;
}

/// Tilkinin gözünde hafif, nefes alan ışıma.
class SplashEyeGlowPainter extends CustomPainter {
  SplashEyeGlowPainter(this.time) : super(repaint: time);

  final ValueListenable<double> time;

  @override
  void paint(Canvas canvas, Size size) {
    final g = eyeGlow(time.value);
    final shader = ui.Gradient.radial(
      splashEye,
      20,
      [
        const Color(0xFFE6F4FF).withValues(alpha: .20 + .38 * g),
        const Color(0xFF8FC2FF).withValues(alpha: .10 + .16 * g),
        const Color(0x00000000),
      ],
      const [0, .4, 1],
    );
    canvas.save();
    canvas.translate(splashEye.dx, splashEye.dy);
    canvas.scale(1.25, .8); // göz yatay bir elips
    canvas.translate(-splashEye.dx, -splashEye.dy);
    canvas.drawCircle(
      splashEye,
      20,
      Paint()
        ..shader = shader
        ..blendMode = BlendMode.plus,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant SplashEyeGlowPainter old) => old.time != time;
}

// Kayan yıldız: arada bir, hızlıca sağ üstten sol alta doğru çizgi çeker.
const _starPeriod = 6.5; // saniye: her dönemde en fazla bir yıldız
const _starDuration = 1.15;
const _starSpeed = 980.0; // piksel/sn
const _starAngle = .68; // yataydan aşağı doğru, radyan
const _starTail = 210.0;

/// [t] anında görünen kayan yıldızın durumu; yoksa null.
({Offset head, Offset dir, double alpha, int index})? shootingStar(double t) {
  final k = (t / _starPeriod).floor();
  final rnd = Random(k * 7919 + 13);
  final offset = .6 + rnd.nextDouble() * 3.4;
  final local = t - k * _starPeriod - offset;
  if (local < 0 || local > _starDuration) return null;
  // Başlangıç: ekranın üst kenarı boyunca ya da sağ kenarında.
  final fromTop = rnd.nextDouble() < .7;
  final start = fromTop
      ? Offset(520 + rnd.nextDouble() * 1000, -40)
      : Offset(1640, 40 + rnd.nextDouble() * 360);
  final dir = Offset(-cos(_starAngle), sin(_starAngle));
  final head = start + dir * (_starSpeed * local);
  double smooth(double v) {
    final x = v.clamp(0.0, 1.0);
    return x * x * (3 - 2 * x);
  }

  final alpha = smooth(local / .12) * smooth((_starDuration - local) / .35);
  // Logo, yazı ve halkanın üstünden geçerken sönükleşir.
  var keep = 1.0;
  for (final b in _protected) {
    final dx = (head.dx - b.center.dx) / b.rx;
    final dy = (head.dy - b.center.dy) / b.ry;
    keep *= smooth((sqrt(dx * dx + dy * dy) - .55) / .5);
  }
  return (head: head, dir: dir, alpha: alpha * keep, index: k);
}

/// Kayan yıldızı çizer.
class SplashShootingStarPainter extends CustomPainter {
  SplashShootingStarPainter(this.time) : super(repaint: time);

  final ValueListenable<double> time;

  @override
  void paint(Canvas canvas, Size size) {
    final star = shootingStar(time.value);
    if (star == null || star.alpha <= .01) return;
    final tint = [
      const Color(0xFFE8F6FF),
      const Color(0xFFD9F3FF),
      const Color(0xFFFFE3FB),
    ][star.index % 3];
    final tail = star.head - star.dir * (_starTail * star.alpha.clamp(.4, 1));
    final line = ui.Gradient.linear(star.head, tail, [
      tint.withValues(alpha: star.alpha),
      tint.withValues(alpha: 0),
    ]);
    final soft = ui.Gradient.linear(star.head, tail, [
      tint.withValues(alpha: star.alpha * .45),
      tint.withValues(alpha: 0),
    ]);
    canvas.drawLine(
      star.head,
      tail,
      Paint()
        ..shader = soft
        ..strokeWidth = 7
        ..strokeCap = StrokeCap.round
        ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 4),
    );
    canvas.drawLine(
      star.head,
      tail,
      Paint()
        ..shader = line
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(
      star.head,
      9,
      Paint()
        ..color = tint.withValues(alpha: star.alpha * .35)
        ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 5),
    );
    canvas.drawCircle(
      star.head,
      2.6,
      Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: star.alpha),
    );
  }

  @override
  bool shouldRepaint(covariant SplashShootingStarPainter old) =>
      old.time != time;
}

/// Parıltı katmanlarını bir kez yükler ve akıtır.
class SplashSparkles extends StatefulWidget {
  const SplashSparkles({super.key, required this.time});
  final ValueListenable<double> time;
  @override
  State<SplashSparkles> createState() => _SplashSparklesState();
}

class _SplashSparklesState extends State<SplashSparkles> {
  List<ui.Image> _layers = const [];
  bool _disposed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final images = <ui.Image>[];
      for (final path in splashSparkleAssets) {
        final data = await rootBundle.load(path);
        final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
        images.add((await codec.getNextFrame()).image);
      }
      if (_disposed) {
        for (final i in images) {
          i.dispose();
        }
        return;
      }
      setState(() => _layers = images);
    } catch (_) {
      // Parıltılar süstür; yüklenemezse ekran onlarsız da çalışır.
    }
  }

  @override
  void dispose() {
    _disposed = true;
    for (final i in _layers) {
      i.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: SplashSparklesPainter(widget.time, _layers),
    size: Size.infinite,
  );
}
