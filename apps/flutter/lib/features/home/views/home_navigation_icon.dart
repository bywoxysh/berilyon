import 'package:flutter/material.dart';

import '../../../ui/core/theme/berilyon_style.dart';

enum HomeDestination { home, chats, friends, groups }

/// First-party vector icons shared with the Berilyon navigation design.
class HomeNavigationIcon extends StatelessWidget {
  const HomeNavigationIcon(
    this.destination, {
    super.key,
    this.selected = false,
  });
  final HomeDestination destination;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final style = BerilyonStyle.of(context);
    return SizedBox.square(
      dimension: 32,
      child: CustomPaint(
        painter: _NavigationPainter(
          destination,
          selected ? style.accent : style.text2,
        ),
      ),
    );
  }
}

class _NavigationPainter extends CustomPainter {
  const _NavigationPainter(this.destination, this.color);
  final HomeDestination destination;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 32, size.height / 32);
    final pen = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    void draw(Path path, {bool fill = false}) {
      if (fill) {
        canvas.drawPath(path, Paint()..color = color.withValues(alpha: .13));
      }
      canvas.drawPath(path, pen);
    }

    switch (destination) {
      case HomeDestination.home:
        draw(
          Path()
            ..moveTo(4.5, 13)
            ..lineTo(16, 4)
            ..lineTo(27.5, 13),
        );
        draw(
          Path()
            ..moveTo(7, 12)
            ..lineTo(7, 25)
            ..quadraticBezierTo(7, 27, 9, 27)
            ..lineTo(14, 27)
            ..lineTo(14, 19)
            ..lineTo(18, 19)
            ..lineTo(18, 27)
            ..lineTo(23, 27)
            ..quadraticBezierTo(25, 27, 25, 25)
            ..lineTo(25, 12),
          fill: true,
        );
      case HomeDestination.chats:
        draw(
          Path()
            ..moveTo(24, 7)
            ..quadraticBezierTo(28, 7, 28, 11)
            ..lineTo(28, 18)
            ..quadraticBezierTo(28, 22, 24, 22),
        );
        draw(
          Path()
            ..moveTo(8, 7)
            ..lineTo(19, 7)
            ..quadraticBezierTo(23, 7, 23, 11)
            ..lineTo(23, 19)
            ..quadraticBezierTo(23, 23, 19, 23)
            ..lineTo(11, 23)
            ..lineTo(5, 27)
            ..lineTo(5, 21)
            ..quadraticBezierTo(4, 20, 4, 18)
            ..lineTo(4, 11)
            ..quadraticBezierTo(4, 7, 8, 7)
            ..close(),
          fill: true,
        );
        draw(
          Path()
            ..moveTo(10, 13)
            ..lineTo(17, 13)
            ..moveTo(10, 18)
            ..lineTo(14, 18),
        );
      case HomeDestination.friends:
        canvas.drawCircle(const Offset(12, 11), 4.5, pen);
        draw(
          Path()
            ..moveTo(20, 7)
            ..cubicTo(26, 7, 26, 15, 20, 15)
            ..moveTo(5, 26)
            ..lineTo(5, 24)
            ..cubicTo(5, 15, 19, 15, 19, 24)
            ..lineTo(19, 26)
            ..moveTo(23, 19)
            ..quadraticBezierTo(27, 20, 27, 24)
            ..lineTo(27, 26),
        );
      case HomeDestination.groups:
        canvas.drawCircle(const Offset(16, 9), 4, pen);
        draw(
          Path()
            ..moveTo(10, 26)
            ..lineTo(10, 23)
            ..cubicTo(10, 15, 22, 15, 22, 23)
            ..lineTo(22, 26)
            ..moveTo(6, 10)
            ..cubicTo(1, 10, 1, 17, 6, 17)
            ..moveTo(3, 26)
            ..lineTo(3, 23)
            ..quadraticBezierTo(3, 19, 7, 18)
            ..moveTo(26, 10)
            ..cubicTo(31, 10, 31, 17, 26, 17)
            ..moveTo(29, 26)
            ..lineTo(29, 23)
            ..quadraticBezierTo(29, 19, 25, 18),
        );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_NavigationPainter oldDelegate) =>
      oldDelegate.destination != destination || oldDelegate.color != color;
}
