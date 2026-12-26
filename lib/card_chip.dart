// شريحة البطاقة مرسومة، مش مستطيل أصفر: الشريحة الذهبية بخطوط التلامس
// السبعة، وعلامة الاتصال اللاتلامسي جنبها. الرسم نسبي لحجم الشريحة، فبيطلع
// نضيف على أي مقاس.
import 'package:flutter/material.dart';

class ChipGlyph extends StatelessWidget {
  const ChipGlyph({super.key, this.width = 44});

  final double width;

  @override
  Widget build(BuildContext context) {
    final double w = width;
    final double h = w * 0.74;
    return SizedBox(
      width: w,
      height: h,
      child: CustomPaint(painter: _ChipPainter()),
    );
  }
}

class _ChipPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final RRect body = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(size.width * 0.16),
    );

    // جسم الشريحة: ذهبي بدرجتين زي شريحة حقيقية.
    final Paint bodyPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[
          Color(0xFFF6E27A),
          Color(0xFFD8B24A),
          Color(0xFFB9922F),
        ],
        stops: <double>[0.0, 0.55, 1.0],
      ).createShader(Offset.zero & size);
    canvas.drawRRect(body, bodyPaint);

    // حد رفيع أغمق شوية.
    canvas.drawRRect(
      body.deflate(0.4),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width * 0.02
        ..color = const Color(0x66805F14),
    );

    final Paint line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.045
      ..color = const Color(0x99704F10)
      ..strokeCap = StrokeCap.round;

    // خطوط التلامس: خطين أفقيين + خط رأسي في النص.
    final double inset = size.width * 0.14;
    canvas.drawLine(
      Offset(inset, size.height * 0.34),
      Offset(size.width - inset, size.height * 0.34),
      line,
    );
    canvas.drawLine(
      Offset(inset, size.height * 0.66),
      Offset(size.width - inset, size.height * 0.66),
      line,
    );
    canvas.drawLine(
      Offset(size.width * 0.5, size.height * 0.2),
      Offset(size.width * 0.5, size.height * 0.8),
      line,
    );

    // لمعة خفيفة على الحرف العلوي.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          size.width * 0.12,
          size.height * 0.1,
          size.width * 0.5,
          size.height * 0.16,
        ),
        Radius.circular(size.width * 0.08),
      ),
      Paint()..color = const Color(0x40FFFFFF),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// علامة الاتصال اللاتلامسي: أربع قوسات.
class ContactlessGlyph extends StatelessWidget {
  const ContactlessGlyph({
    super.key,
    this.size = 20,
    this.color = Colors.white70,
  });

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _ContactlessPainter(color)),
    );
  }
}

class _ContactlessPainter extends CustomPainter {
  _ContactlessPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = size.width * 0.1
      ..color = color;
    final Offset center = Offset(size.width * 0.2, size.height * 0.5);
    for (var i = 1; i <= 3; i++) {
      final double r = size.width * 0.18 * i;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: r),
        -0.9,
        1.8,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ContactlessPainter oldDelegate) =>
      oldDelegate.color != color;
}
