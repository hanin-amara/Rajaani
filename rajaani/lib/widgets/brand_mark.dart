import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// The Rajja3ni logo: a location pin whose tail curls into a "return" arrow.
/// Drawn in code so it stays crisp at any size and can be recoloured.
class BrandMark extends StatelessWidget {
  final double size;
  final Color color;
  final Color? holeColor;

  const BrandMark({
    super.key,
    this.size = 48,
    this.color = AppColors.primary,
    this.holeColor,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _MarkPainter(color, holeColor ?? Colors.white),
      ),
    );
  }
}

class _MarkPainter extends CustomPainter {
  final Color color;
  final Color hole;
  _MarkPainter(this.color, this.hole);

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width;
    final h = s.height;

    // Pin body
    final pin = Path()
      ..moveTo(w * 0.5, h * 0.96)
      ..cubicTo(w * 0.18, h * 0.62, w * 0.12, h * 0.46, w * 0.12, h * 0.38)
      ..arcToPoint(Offset(w * 0.88, h * 0.38),
          radius: Radius.circular(w * 0.38), clockwise: true)
      ..cubicTo(w * 0.88, h * 0.46, w * 0.82, h * 0.62, w * 0.5, h * 0.96)
      ..close();
    canvas.drawPath(pin, Paint()..color = color);

    // Inner "return" loop (open circle with an arrow head)
    final c = Offset(w * 0.5, h * 0.38);
    final r = w * 0.17;
    final stroke = Paint()
      ..color = hole
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.065
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(Rect.fromCircle(center: c, radius: r), -math.pi * 0.15,
        math.pi * 1.6, false, stroke);

    // Arrow head at the start of the arc
    final a = -math.pi * 0.15;
    final tip = Offset(c.dx + r * math.cos(a), c.dy + r * math.sin(a));
    final head = Path()
      ..moveTo(tip.dx + w * 0.07, tip.dy - w * 0.01)
      ..lineTo(tip.dx - w * 0.01, tip.dy - w * 0.075)
      ..lineTo(tip.dx - w * 0.035, tip.dy + w * 0.055)
      ..close();
    canvas.drawPath(head, Paint()..color = hole);
  }

  @override
  bool shouldRepaint(covariant _MarkPainter old) =>
      old.color != color || old.hole != hole;
}

/// Logo + wordmark, used in headers.
class BrandLockup extends StatelessWidget {
  final double markSize;
  final Color textColor;
  const BrandLockup(
      {super.key, this.markSize = 34, this.textColor = AppColors.ink});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        BrandMark(size: markSize),
        const SizedBox(width: 8),
        Text.rich(
          TextSpan(
            style: AppTheme.display(size: 21, color: textColor),
            children: const [
              TextSpan(text: 'Rajja'),
              TextSpan(text: '3', style: TextStyle(color: AppColors.primary)),
              TextSpan(text: 'ni'),
            ],
          ),
        ),
      ],
    );
  }
}
