import 'dart:math';

import 'package:flutter/material.dart';

/// The four-colour Google "G", drawn in code (no image asset needed).
class GoogleLogo extends StatelessWidget {
  const GoogleLogo({super.key, this.size = 22});
  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _GooglePainter());
}

class _GooglePainter extends CustomPainter {
  static const _blue = Color(0xFF4285F4);
  static const _red = Color(0xFFEA4335);
  static const _yellow = Color(0xFFFBBC05);
  static const _green = Color(0xFF34A853);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final stroke = s * 0.22;
    final c = Offset(s / 2, s / 2);
    final r = (s - stroke) / 2;
    final rect = Rect.fromCircle(center: c, radius: r);
    double rad(double deg) => deg * pi / 180;

    Paint pen(Color color) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt
      ..isAntiAlias = true;

    // Angles go clockwise from 3 o'clock. The G is open at the upper right.
    canvas.drawArc(rect, rad(-45), rad(-95), false, pen(_red)); // top
    canvas.drawArc(rect, rad(-140), rad(-80), false, pen(_yellow)); // left
    canvas.drawArc(rect, rad(140), rad(-95), false, pen(_green)); // bottom
    canvas.drawArc(rect, rad(45), rad(-45), false, pen(_blue)); // lower right

    // The blue crossbar, from the middle out to the right edge.
    canvas.drawRect(
      Rect.fromLTRB(
          s / 2, s / 2 - stroke / 2, s - stroke * 0.02, s / 2 + stroke / 2),
      Paint()..color = _blue,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
