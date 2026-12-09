import 'package:flutter/material.dart';

/// Google's multicolour "G" mark used on the sign-in buttons.
///
/// The web app renders the Font Awesome Google glyph; the app draws the same
/// mark with the brand colours so no extra icon font is required.
class GoogleLogo extends StatelessWidget {
  const GoogleLogo({super.key, this.size = 16});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size * 1.1,
      height: size * 1.1,
      child: CustomPaint(painter: _GoogleLogoPainter()),
    );
  }
}

class _GoogleLogoPainter extends CustomPainter {
  static const _blue = Color(0xFF4285F4);
  static const _red = Color(0xFFEA4335);
  static const _yellow = Color(0xFFFBBC05);
  static const _green = Color(0xFF34A853);

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.26;
    final rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: (size.width - stroke) / 2,
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    // Four brand-coloured arcs around the ring.
    canvas.drawArc(rect, -0.35, 1.05, false, paint..color = _red);
    canvas.drawArc(rect, 0.70, 1.05, false, paint..color = _yellow);
    canvas.drawArc(rect, 1.75, 1.05, false, paint..color = _green);
    canvas.drawArc(rect, 2.80, 1.45, false, paint..color = _blue);

    // The blue bar that turns the ring into a "G".
    final barPaint = Paint()..color = _blue;
    canvas.drawRect(
      Rect.fromLTWH(
        size.width * 0.5,
        size.height * 0.43,
        size.width * 0.5,
        stroke,
      ),
      barPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _GoogleLogoPainter oldDelegate) => false;
}
