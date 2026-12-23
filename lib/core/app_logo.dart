import 'dart:math' as math;

import 'package:flutter/material.dart';

/// O desenho do ícone do app (o mesmo de `ic_launcher_foreground.xml`): quatro
/// lombadas numa prateleira, uma sendo puxada.
class AppLogo extends StatelessWidget {
  final double size;
  const AppLogo({super.key, this.size = 56});
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(size * .24),
          child: CustomPaint(size: Size.square(size), painter: const _LogoPainter()),
        ),
      );
}

class _LogoPainter extends CustomPainter {
  const _LogoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFF007A7B));
    // A arte do ícone adaptável ocupa o miolo de um quadro de 108: aqui, sem a
    // margem que o Android corta.
    canvas.scale(size.width / 66);
    canvas.translate(-21, -21);
    void book(double l, double t, double r, double b, Color cover, Color band) {
      canvas.drawRRect(RRect.fromLTRBR(l, t, r, b, const Radius.circular(1.15)), Paint()..color = cover);
      final p = Paint()..color = band;
      canvas.drawRect(Rect.fromLTWH(l, t + 4.58, r - l, 1.49), p);
      canvas.drawRect(Rect.fromLTWH(l, b - 6.51, r - l, 1.49), p);
    }

    book(32.44, 46.08, 40.54, 72.04, const Color(0xFFF7EFDC), const Color(0xFFC9B78E));
    book(41.86, 32.88, 50.66, 64.56, const Color(0xFFFDC500), const Color(0xFFB98600));
    book(51.98, 42.56, 60.25, 72.04, const Color(0xFFA9DCD7), const Color(0xFF4FA39F));
    canvas
      ..save()
      ..translate(66.57, 58.58)
      ..rotate(-13 * math.pi / 180)
      ..translate(-66.57, -58.58);
    book(62.96, 45.60, 70.18, 71.56, const Color(0xFFF7EFDC), const Color(0xFFC9B78E));
    canvas.restore();
    canvas.drawRRect(RRect.fromLTRBR(29.36, 72.04, 78.64, 75.91, const Radius.circular(.7)), Paint()..color = const Color(0xFFE3C9A0));
  }

  @override
  bool shouldRepaint(_LogoPainter old) => false;
}
