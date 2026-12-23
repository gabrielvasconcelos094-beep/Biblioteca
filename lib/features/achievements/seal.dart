import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../domain/medals.dart';

IconData medalIcon(MedalKind k) => switch (k) {
      MedalKind.books => Icons.auto_stories,
      MedalKind.pages => Icons.description,
      MedalKind.hours => Icons.hourglass_bottom,
      MedalKind.streak => Icons.local_fire_department,
      MedalKind.sitting => Icons.weekend,
      MedalKind.thick => Icons.menu_book,
      MedalKind.marathon => Icons.speed,
      MedalKind.reread => Icons.replay,
      MedalKind.series => Icons.format_list_numbered,
      MedalKind.goal => Icons.flag,
      MedalKind.languages => Icons.translate,
      MedalKind.notes => Icons.edit_note,
      MedalKind.recall => Icons.psychology,
      MedalKind.owned => Icons.shelves,
      MedalKind.placed => Icons.place,
    };

/// O que vai gravado no selo: um número, quando é ele que conta a história.
String? _engraved(Medal m) => switch (m.kind) {
      MedalKind.books || MedalKind.hours || MedalKind.streak || MedalKind.owned || MedalKind.languages => '${m.goal}',
      MedalKind.pages => '${m.goal ~/ 1000} mil',
      MedalKind.notes when m.goal > 1 => '${m.goal}',
      MedalKind.thick || MedalKind.marathon => '${m.goal}',
      _ => null,
    };

/// O selo metálico dos prêmios literários, como os que se colam nas capas:
/// borda recortada, folha de bronze, prata ou ouro e gravação em relevo.
/// Ainda não conquistado, é só o molde, com o quanto falta na volta.
class MedalSeal extends StatelessWidget {
  final Medal medal;
  final double size;
  final bool done;
  final double progress;
  const MedalSeal(this.medal, {super.key, this.size = 56, this.done = true, this.progress = 0});
  MedalSeal.of(MedalState m, {super.key, this.size = 56})
      : medal = m.medal,
        done = m.done,
        progress = m.progress;

  static const _metals = [
    (Color(0xFFF1C9A2), Color(0xFFC88954), Color(0xFF6B3D1C)),
    (Color(0xFFF2F5F7), Color(0xFFB4BCC4), Color(0xFF48525C)),
    (Color(0xFFFBE7A8), Color(0xFFE0B040), Color(0xFF6A4A08)),
  ];

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final (light, base, dark) = _metals[medal.tier];
    final ink = done ? dark : p.muted;
    final shine = done ? [Shadow(color: light, offset: Offset(0, size * .014))] : null;
    final number = _engraved(medal);
    // O número gravado repete o nome da medalha, que vem sempre ao lado.
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _SealPainter(
            light: light,
            base: base,
            dark: dark,
            done: done,
            progress: progress,
            blank: p.sunken,
            line: p.muted.withValues(alpha: .45),
            arc: p.mark,
          ),
          child: Padding(
            padding: EdgeInsets.all(size * .23),
            child: number == null
                ? Icon(medalIcon(medal.kind), size: size * .42, color: ink, shadows: shine)
                : Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(number,
                            textScaler: TextScaler.noScaling,
                            style: context.display(
                                TextStyle(fontSize: size * .34, height: 1.05, fontWeight: FontWeight.w700, color: ink, shadows: shine))),
                      ),
                    ),
                    if (size >= 44) Icon(medalIcon(medal.kind), size: size * .17, color: ink, shadows: shine),
                  ]),
          ),
        ),
      ),
    );
  }
}

class _SealPainter extends CustomPainter {
  final Color light, base, dark, blank, line, arc;
  final bool done;
  final double progress;
  const _SealPainter(
      {required this.light,
      required this.base,
      required this.dark,
      required this.done,
      required this.progress,
      required this.blank,
      required this.line,
      required this.arc});

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero), r = size.width / 2;
    final edge = Path();
    const teeth = 22, steps = teeth * 8;
    for (var i = 0; i <= steps; i++) {
      final a = i * 2 * math.pi / steps, d = r * (.955 + .04 * math.cos(a * teeth));
      final o = c + Offset(math.cos(a), math.sin(a)) * d;
      i == 0 ? edge.moveTo(o.dx, o.dy) : edge.lineTo(o.dx, o.dy);
    }
    edge.close();
    final thin = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1, r * .035);
    if (!done) {
      canvas.drawPath(edge, Paint()..color = blank);
      canvas.drawPath(edge, thin..color = line);
      if (progress > 0) {
        canvas.drawArc(Rect.fromCircle(center: c, radius: r * .8), -math.pi / 2, 2 * math.pi * progress, false,
            Paint()
              ..color = arc
              ..style = PaintingStyle.stroke
              ..strokeCap = StrokeCap.round
              ..strokeWidth = math.max(2, r * .09));
      }
      return;
    }
    canvas.drawPath(edge.shift(Offset(0, r * .05)), Paint()
      ..color = Colors.black38
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .06));
    // A folha de metal brilha em faixas que giram em torno do centro.
    canvas.drawPath(
        edge,
        Paint()
          ..shader = SweepGradient(
            transform: const GradientRotation(-.6),
            colors: [base, light, base, Color.lerp(base, dark, .22)!, base, light, base, Color.lerp(base, dark, .22)!, base],
          ).createShader(Rect.fromCircle(center: c, radius: r)));
    canvas.drawCircle(c, r * .74, Paint()..color = base.withValues(alpha: .55));
    canvas.drawCircle(c + Offset(0, r * .02), r * .74, thin..color = light.withValues(alpha: .9));
    canvas.drawCircle(c, r * .74, thin..color = dark.withValues(alpha: .55));
  }

  @override
  bool shouldRepaint(_SealPainter o) => o.done != done || o.progress != progress || o.base != base || o.blank != blank || o.arc != arc;
}
