// حلقة تصنيفات المصروفات على لوحة اليوم. اتقالت من lib/main.dart في
// بند ٥٦ مرحلة ٥ زي ما هي، وmain بيعمل import+export.

import 'dart:math' as math;

import 'package:flutter/material.dart';

class CategoryRingPainter extends CustomPainter {
  final List<double> percentages;
  final List<Color> colors;

  CategoryRingPainter({required this.percentages, required this.colors});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width / 2, size.height / 2) - 10;
    const strokeWidth = 16.0;
    double startAngle = -math.pi / 2;

    final bgPaint = Paint()
      ..color = Colors.grey.withOpacity(0.15)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawCircle(center, radius, bgPaint);

    for (int i = 0; i < percentages.length; i++) {
      if (percentages[i] <= 0) continue;
      final sweepAngle = 2 * math.pi * percentages[i];
      final paint = Paint()
        ..color = colors[i]
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle + 0.03,
        math.max(0.02, sweepAngle - 0.06),
        false,
        paint,
      );
      startAngle += sweepAngle;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
