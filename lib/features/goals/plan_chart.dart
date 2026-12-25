import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../core/when.dart';
import '../../core/widgets.dart';
import '../../domain/days.dart';
import '../../domain/reading_plan.dart';
import 'plan_widgets.dart' show fmtN;

/// Páginas lidas contra a linha do plano, dia a dia, com a projeção no ritmo
/// atual. Passar o dedo mostra os dois números de qualquer dia.
class PlanChart extends StatefulWidget {
  final YearPlan plan;
  const PlanChart(this.plan, {super.key});
  @override
  State<PlanChart> createState() => _PlanChartState();
}

class _PlanChartState extends State<PlanChart> {
  int? _day; // dia apontado, desde o início do plano

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final plan = widget.plan;
    final line = p.mark;
    final span = daysBetween(plan.start, plan.end);
    final today = plan.cumulative.length - 1;
    // Antes de começar não há hoje no gráfico: mostra aonde o plano chega.
    final d = (_day ?? (plan.started ? today : span - 1)).clamp(0, span - 1);
    final when = addDays(plan.start, d);
    final read = d <= today ? plan.cumulative[d] : null;
    final now = when == dayOf(plan.now);
    // O dia de hoje ainda não acabou: a mesma conta do "atrás do plano", acima.
    final due = now ? plan.expectedPages : _due(plan, d);
    final name = now ? 'Hoje' : dayMonth(when);
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Páginas ao longo do ano', style: context.display(TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: p.text))),
        const SizedBox(height: 4),
        Text.rich(
          TextSpan(children: [
            TextSpan(text: '$name: ', style: TextStyle(color: p.muted)),
            if (read != null) TextSpan(text: '${fmtN(read)} lidas, ', style: TextStyle(color: p.text, fontWeight: FontWeight.w700)),
            TextSpan(text: '${fmtN(due.round())} no plano', style: TextStyle(color: p.muted)),
          ]),
          style: const TextStyle(height: 1.35),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(builder: (context, box) {
          void point(Offset at) {
            final x = ((at.dx - _ChartPainter.left) / (box.maxWidth - _ChartPainter.left) * span).floor().clamp(0, span - 1);
            if (x != _day) setState(() => _day = x);
          }

          return Semantics(
            label: 'Gráfico: ${fmtN(plan.readPages)} páginas lidas de ${fmtN(plan.totalPages)}. O plano esperava ${fmtN(plan.expectedPages.round())} até hoje.',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (e) => point(e.localPosition),
              onHorizontalDragStart: (e) => point(e.localPosition),
              onHorizontalDragUpdate: (e) => point(e.localPosition),
              child: CustomPaint(
                size: Size(box.maxWidth, 190),
                painter: _ChartPainter(
                  plan: plan,
                  day: _day,
                  line: line,
                  text: p.text,
                  muted: p.muted,
                  grid: p.hairline,
                  surface: p.card,
                  font: DefaultTextStyle.of(context).style.fontFamily,
                ),
              ),
            ),
          );
        }),
        const SizedBox(height: 10),
        Wrap(spacing: 16, runSpacing: 6, children: [
          if (plan.started) _Key(color: line, label: 'lidas'),
          _Key(color: p.muted, label: 'plano', dashed: true),
          if (!plan.over && plan.remainingPages > 0 && plan.pace > 0) _Key(color: line, label: 'no seu ritmo', dotted: true),
        ]),
      ]),
    );
  }
}

/// Páginas que o plano espera no fim do dia [d].
double _due(YearPlan plan, int d) => plan.totalPages * plan.days.count(plan.start, addDays(plan.start, d + 1)) / plan.planDays;

class _Key extends StatelessWidget {
  final Color color;
  final String label;
  final bool dashed, dotted;
  const _Key({required this.color, required this.label, this.dashed = false, this.dotted = false});
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        CustomPaint(size: const Size(20, 3), painter: _KeyPainter(color, dashed, dotted)),
        const SizedBox(width: 7),
        Text(label, style: TextStyle(color: context.pal.muted, fontSize: 13)),
      ]);
}

class _KeyPainter extends CustomPainter {
  final Color color;
  final bool dashed, dotted;
  _KeyPainter(this.color, this.dashed, this.dotted);
  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final paint = Paint()
      ..color = color
      ..strokeWidth = dashed ? 1.6 : 2.4
      ..strokeCap = StrokeCap.round;
    if (!dashed && !dotted) return canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    final on = dotted ? .1 : 5.0, off = dotted ? 5.0 : 4.0;
    for (var x = 1.0; x < size.width; x += on + off) {
      canvas.drawLine(Offset(x, y), Offset(math.min(size.width, x + on), y), paint);
    }
  }

  @override
  bool shouldRepaint(_KeyPainter old) => old.color != color;
}

class _ChartPainter extends CustomPainter {
  final YearPlan plan;
  final int? day;
  final Color line, text, muted, grid, surface;
  final String? font;
  _ChartPainter({
    required this.plan,
    required this.day,
    required this.line,
    required this.text,
    required this.muted,
    required this.grid,
    required this.surface,
    required this.font,
  });

  static const left = 38.0, _bottom = 18.0, _top = 8.0;

  void _label(Canvas c, String s, Offset at, {double align = 0, FontWeight weight = FontWeight.w500, Color? color}) {
    final t = TextPainter(
      text: TextSpan(text: s, style: TextStyle(fontFamily: font, fontSize: 11, height: 1.1, color: color ?? muted, fontWeight: weight)),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    t.paint(c, at - Offset(t.width * align, 0));
    t.dispose();
  }

  /// 1, 2 ou 5 vezes uma potência de dez: de duas a quatro linhas de grade.
  static int _tick(double top) {
    final raw = top / 3;
    final p = math.pow(10, (math.log(math.max(1, raw)) / math.ln10).floor()).toInt();
    for (final m in [1, 2, 5, 10]) {
      if (p * m >= raw) return p * m;
    }
    return p * 10;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final span = daysBetween(plan.start, plan.end);
    final read = plan.cumulative.isEmpty ? 0 : plan.cumulative.last;
    final top = math.max(plan.totalPages, read) * 1.02;
    if (top <= 0) return;
    final w = size.width - left, h = size.height - _bottom - _top;
    double x(num d) => left + w * d / span;
    double y(num v) => _top + h - h * v / top;

    final step = _tick(top);
    final hair = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var v = 0; v <= top; v += step) {
      canvas.drawLine(Offset(left, y(v)), Offset(size.width, y(v)), hair);
      if (v > 0) _label(canvas, fmtN(v), Offset(left - 6, y(v) - 6), align: 1);
    }
    for (var m = plan.start.month; m <= 12; m++) {
      final a = m == plan.start.month ? 0 : daysBetween(plan.start, DateTime(plan.year, m));
      final b = daysBetween(plan.start, DateTime(plan.year, m + 1));
      final here = plan.started && !plan.over && plan.now.month == m;
      _label(canvas, 'JFMAMJJASOND'[m - 1], Offset((x(a) + x(b)) / 2, size.height - 12),
          align: .5, weight: here ? FontWeight.w800 : FontWeight.w500, color: here ? text : muted);
    }

    // A linha do plano: sobe só nos dias de leitura.
    final due = Path()..moveTo(x(0), y(0));
    for (var d = 0; d < span; d++) {
      due.lineTo(x(d + 1), y(_due(plan, d)));
    }
    _strokeDashed(canvas, due, 5, 4, Paint()
      ..color = muted
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke);

    final n = plan.cumulative.length;
    // No seu ritmo: de hoje até fechar o plano ou o ano.
    if (!plan.over && plan.remainingPages > 0 && plan.pace > 0) {
      final go = Path()..moveTo(x(n), y(read));
      var v = read.toDouble();
      for (var d = n; d < span && v < plan.totalPages; d++) {
        if (plan.days.on(addDays(plan.start, d))) v = math.min(plan.totalPages.toDouble(), v + plan.pace);
        go.lineTo(x(d + 1), y(v));
      }
      _strokeDashed(canvas, go, .1, 5, Paint()
        ..color = line
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke);
    }
    final path = Path()..moveTo(x(0), y(0));
    for (var d = 0; d < n; d++) {
      path.lineTo(x(d + 1), y(plan.cumulative[d]));
    }
    if (n > 0) {
      canvas.drawPath(
        Path.from(path)
          ..lineTo(x(n), y(0))
          ..close(),
        Paint()..color = line.withValues(alpha: .12),
      );
    }
    canvas.drawPath(path, Paint()
      ..color = line
      ..strokeWidth = 2.2
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round);

    void dot(Offset at, Color c) {
      canvas.drawCircle(at, 6, Paint()..color = surface);
      canvas.drawCircle(at, 4, Paint()..color = c);
    }

    final d = day;
    if (d == null) {
      if (!plan.over && n > 0) dot(Offset(x(n), y(read)), line);
      return;
    }
    canvas.drawLine(Offset(x(d + .5), _top), Offset(x(d + .5), y(0)), Paint()
      ..color = text
      ..strokeWidth = 1);
    dot(Offset(x(d + .5), y(_due(plan, d))), muted);
    if (d < n) dot(Offset(x(d + .5), y(plan.cumulative[d])), line);
  }

  void _strokeDashed(Canvas canvas, Path path, double on, double off, Paint paint) {
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += on + off) {
        canvas.drawPath(m.extractPath(d, math.min(m.length, d + on)), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ChartPainter old) => true;
}
