import 'package:flutter/material.dart';

import '../../core/theme.dart';

enum ScanBoxState { searching, reading, accepted }

/// Moldura de enquadramento: cantos + barra animada (o original tem um widget
/// animado com `_animationController`/`_barRatio` — [F] nos símbolos; a
/// aparência exata é [H] até haver gravação de tela).
class ScanBox extends StatefulWidget {
  final ScanBoxState state;
  const ScanBox({super.key, required this.state});

  @override
  State<ScanBox> createState() => _ScanBoxState();
}

class _ScanBoxState extends State<ScanBox> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Color get _color => switch (widget.state) {
        ScanBoxState.searching => Colors.white,
        ScanBoxState.reading => BibliotecaColors.secondary,
        ScanBoxState.accepted => BibliotecaColors.ok,
      };

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, _) => CustomPaint(
          painter: _BoxPainter(
            color: _color,
            ratio: Curves.easeInOut.transform(_c.value),
            showBar: widget.state != ScanBoxState.accepted,
          ),
        ),
      );
}

class _BoxPainter extends CustomPainter {
  final Color color;
  final double ratio;
  final bool showBar;
  _BoxPainter({required this.color, required this.ratio, required this.showBar});

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    const r = 22.0;
    const l = 34.0;
    final rect = Offset.zero & size;
    for (final corner in [
      [rect.topLeft, 1.0, 1.0],
      [rect.topRight, -1.0, 1.0],
      [rect.bottomLeft, 1.0, -1.0],
      [rect.bottomRight, -1.0, -1.0],
    ]) {
      final o = corner[0] as Offset;
      final dx = corner[1] as double;
      final dy = corner[2] as double;
      final path = Path()
        ..moveTo(o.dx + dx * l, o.dy)
        ..lineTo(o.dx + dx * r, o.dy)
        ..quadraticBezierTo(o.dx, o.dy, o.dx, o.dy + dy * r)
        ..lineTo(o.dx, o.dy + dy * l);
      canvas.drawPath(path, p);
    }
    if (showBar) {
      final y = 14 + (size.height - 28) * ratio;
      canvas.drawLine(
        Offset(18, y),
        Offset(size.width - 18, y),
        Paint()
          ..color = color.withValues(alpha: .85)
          ..strokeWidth = 2.5,
      );
    }
  }

  @override
  bool shouldRepaint(_BoxPainter o) =>
      o.color != color || o.ratio != ratio || o.showBar != showBar;
}

/// Escurece fora da moldura.
class ScanScrim extends StatelessWidget {
  final Rect hole;
  const ScanScrim({super.key, required this.hole});
  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: CustomPaint(size: Size.infinite, painter: _ScrimPainter(hole)),
      );
}

class _ScrimPainter extends CustomPainter {
  final Rect hole;
  _ScrimPainter(this.hole);
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRect(Offset.zero & size)
      ..addRRect(RRect.fromRectAndRadius(hole, const Radius.circular(22)))
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(path, Paint()..color = Colors.black.withValues(alpha: .55));
  }

  @override
  bool shouldRepaint(_ScrimPainter o) => o.hole != hole;
}
