import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'splash_effects.dart';

// Arka plan 1600x900'dür; dönen halka resmin üstünde, eski yerinde durur ve
// pencere büyüyüp küçülürken resimle birlikte ölçeklenir.
const _splashWidth = 1600.0, _splashHeight = 900.0;
const _spinnerLeft = 749.0, _spinnerTop = 644.0, _spinnerSize = 102.0;

/// Açılış / yüklenme ekranı: tilki logolu arka plan ve dönen halka. [failed]
/// iken halkanın yerine hata metni ve "Yeniden dene" düğmesi çıkar.
class SplashView extends StatefulWidget {
  const SplashView({super.key, this.failed = false, this.onRetry});

  final bool failed;
  final VoidCallback? onRetry;

  @override
  State<SplashView> createState() => _SplashViewState();
}

class _SplashViewState extends State<SplashView> with TickerProviderStateMixin {
  late final AnimationController _spin;
  late final Ticker _ticker;
  final _time = ValueNotifier<double>(0);

  @override
  void initState() {
    super.initState();
    _spin = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    _ticker = createTicker((d) => _time.value = d.inMicroseconds / 1e6);
    if (!widget.failed) {
      _spin.repeat();
      _ticker.start();
    }
  }

  @override
  void didUpdateWidget(covariant SplashView old) {
    super.didUpdateWidget(old);
    if (widget.failed) {
      _spin.stop();
      _ticker.stop();
    } else if (!_spin.isAnimating) {
      _spin.repeat();
      _ticker.start();
    }
  }

  @override
  void dispose() {
    _spin.dispose();
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0xFF140B33),
    child: Stack(
      fit: StackFit.expand,
      children: [
        FittedBox(
          fit: BoxFit.cover,
          clipBehavior: Clip.hardEdge,
          child: SizedBox(
            width: _splashWidth,
            height: _splashHeight,
            child: Stack(
              children: [
                Positioned.fill(
                  child: Image.asset(
                    'assets/branding/splash-plate.jpg',
                    fit: BoxFit.fill,
                  ),
                ),
                Positioned.fill(
                  child: IgnorePointer(
                    child: RepaintBoundary(child: SplashSparkles(time: _time)),
                  ),
                ),
                Positioned.fill(
                  child: IgnorePointer(
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: SplashShootingStarPainter(_time),
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: IgnorePointer(
                    child: RepaintBoundary(
                      child: CustomPaint(painter: SplashEyeGlowPainter(_time)),
                    ),
                  ),
                ),
                if (!widget.failed)
                  Positioned(
                    left: _spinnerLeft,
                    top: _spinnerTop,
                    width: _spinnerSize,
                    height: _spinnerSize,
                    child: Semantics(
                      label: 'Yükleniyor',
                      child: RotationTransition(
                        turns: _spin,
                        child: Image.asset(
                          'assets/branding/splash-spinner.png',
                          filterQuality: FilterQuality.medium,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (widget.failed)
          Align(
            alignment: const Alignment(0, 0.6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'QubeCord’a bağlanılamadı.',
                  style: TextStyle(color: Colors.white, fontSize: 16),
                ),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: widget.onRetry,
                  child: const Text('Yeniden dene'),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}
