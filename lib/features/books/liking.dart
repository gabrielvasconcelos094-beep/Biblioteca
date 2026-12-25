import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/prefs.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/liking.dart';

/// A carinha de um nível, no tamanho pedido: quem a desenha é a fonte do sistema.
class LikingFace extends StatelessWidget {
  final Liking liking;
  final double size;

  /// Lê o nome em voz alta (onde não há texto que já o diga).
  final bool spoken;
  const LikingFace(this.liking, {super.key, required this.size, this.spoken = false});

  @override
  Widget build(BuildContext context) => Text(
        liking.emoji,
        semanticsLabel: spoken ? liking.label : '',
        textScaler: TextScaler.noScaling,
        style: TextStyle(fontSize: size, height: 1.15, fontFamilyFallback: const ['emoji']),
      );
}

/// O Gostômetro num registro: uma linha, cinco carinhas, nenhuma obrigação. Tocar
/// na que está escolhida a tira.
class LikingPicker extends StatelessWidget {
  final int? value;
  final ValueChanged<int?> onChanged;
  const LikingPicker({super.key, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final now = Liking.of(value);
    final still = MediaQuery.disableAnimationsOf(context);
    final name = Text(now?.label ?? 'Gostômetro',
        maxLines: 2,
        style: TextStyle(fontSize: 14, height: 1.2, color: now == null ? p.muted : p.text, fontWeight: now == null ? FontWeight.w400 : FontWeight.w600));
    final faces = Row(mainAxisSize: MainAxisSize.min, children: [
      for (final l in Liking.values)
        Semantics(
          button: true,
          inMutuallyExclusiveGroup: true,
          selected: l == now,
          label: l.label,
          excludeSemantics: true,
          onTap: () => onChanged(l == now ? null : l.level),
          child: Tooltip(
            message: l.label,
            excludeFromSemantics: true,
            child: InkResponse(
              radius: 24,
              onTap: () => onChanged(l == now ? null : l.level),
              child: AnimatedContainer(
                duration: Duration(milliseconds: still ? 0 : 160),
                width: 42,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(shape: BoxShape.circle, color: l == now ? p.chosen : p.chosen.withValues(alpha: 0)),
                child: AnimatedOpacity(
                  duration: Duration(milliseconds: still ? 0 : 160),
                  opacity: now == null ? .8 : (l == now ? 1 : .4),
                  child: LikingFace(l, size: l == now ? 27 : 23),
                ),
              ),
            ),
          ),
        ),
    ]);
    // Com letra grande, o nome sobe para a sua própria linha.
    if (MediaQuery.textScalerOf(context).scale(14) > 19) return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [name, faces]);
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: Row(children: [Expanded(child: name), const SizedBox(width: 6), faces]),
    );
  }
}

/// Muda o Gostômetro de um registro já feito. Nulo = desistiu; `(null,)` = tirar.
Future<(int?,)?> askLiking(BuildContext context, int? initial) => showDialog<(int?,)>(
      context: context,
      builder: (ctx) {
        var v = initial;
        return StatefulBuilder(
          builder: (ctx, setState) => AlertDialog(
            title: const Text('Gostômetro'),
            contentPadding: const EdgeInsets.fromLTRB(20, 14, 16, 4),
            content: SizedBox(width: 380, child: LikingPicker(value: v, onChanged: (x) => setState(() => v = x))),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
              FilledButton(onPressed: () => Navigator.pop(ctx, (v,)), child: const Text('Salvar')),
            ],
          ),
        );
      },
    );

/// O caminho do gosto ao longo do livro: a curva sobe e desce em torno do neutro.
/// Tocar num ponto mostra onde foi e o que se escreveu ali.
class LikingChart extends StatefulWidget {
  final BookRow book;

  /// Só o desenho e a frase, sem leituras anteriores (na despedida do livro).
  final bool brief;
  const LikingChart(this.book, {super.key, this.brief = false});
  @override
  State<LikingChart> createState() => _LikingChartState();
}

class _LikingChartState extends State<LikingChart> {
  int? _read, _at;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final p = context.pal;
    final all = likingCurves(store.snap, widget.book);
    if (all.isEmpty) return const SizedBox.shrink();
    final c = all.where((c) => c.read.id == _read).firstOrNull ?? all.last;
    final reads = store.snap.readsOf(widget.book.id);
    final chosen = _at == null || _at! >= c.points.length ? null : c.points[_at!];
    final small = TextStyle(color: p.muted, fontSize: 12.5);
    String x(double at) => c.inPercent ? '${(at * 100).round()}%' : thousands((c.pages * at).round());
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (!widget.brief)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text('Gostômetro', style: context.display(TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600, color: p.text))),
        ),
      if (!widget.brief && all.length > 1)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Wrap(spacing: 8, children: [
            for (final e in all)
              ChoiceChip(
                label: Text('${reads.indexWhere((r) => r.id == e.read.id) + 1}ª leitura'),
                showCheckmark: false,
                selected: e == c,
                onSelected: (_) => setState(() {
                  _read = e.read.id;
                  _at = null;
                }),
              ),
          ]),
        ),
      Semantics(
        label: 'Gostômetro. ${c.story}',
        child: SizedBox(
          height: widget.brief ? 118 : 142,
          child: LayoutBuilder(builder: (context, box) {
            const gutter = 30.0, end = 12.0;
            final wide = box.maxWidth - gutter - end;
            void pick(Offset o) {
              final at = (o.dx - gutter) / wide;
              var best = 0;
              for (var i = 1; i < c.points.length; i++) {
                if ((c.points[i].x - at).abs() < (c.points[best].x - at).abs()) best = i;
              }
              if (best != _at) setState(() => _at = best);
            }

            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: widget.brief ? null : (d) => pick(d.localPosition),
              onHorizontalDragUpdate: widget.brief ? null : (d) => pick(d.localPosition),
              child: CustomPaint(
                size: Size.infinite,
                painter: _CurvePainter(c, gutter: gutter, end: end, line: p.mark, low: p.muted, grid: p.muted.withValues(alpha: .2), paper: p.card, chosen: _at),
                child: Stack(children: [
                  for (final l in Liking.values)
                    Positioned(
                      left: 0,
                      width: 24,
                      top: _CurvePainter.y(l.level.toDouble(), box.maxHeight) - 10,
                      height: 20,
                      child: ExcludeSemantics(child: Center(child: LikingFace(l, size: 14))),
                    ),
                ]),
              ),
            );
          }),
        ),
      ),
      ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.only(left: 26, right: 4, top: 2),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(c.inPercent ? '0%' : 'Página 0', style: small),
            Text(x(.5), style: small),
            Text(x(1), style: small),
          ]),
        ),
      ),
      const SizedBox(height: 8),
      if (chosen == null)
        Text(c.story, textAlign: widget.brief ? TextAlign.center : null, style: TextStyle(color: p.text, height: 1.35))
      else
        Semantics(
          liveRegion: true,
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            LikingFace(chosen.liking, size: 20),
            const SizedBox(width: 9),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${chosen.liking.label}, ${chosen.percent != null ? 'em' : 'na'} ${chosen.place}', style: TextStyle(color: p.text, fontWeight: FontWeight.w600)),
                Text(Fmt.of(store).date(chosen.at), style: small),
                if (chosen.comment case final t?)
                  Text(t, maxLines: 3, overflow: TextOverflow.ellipsis, style: context.display(TextStyle(fontSize: 15, height: 1.35, color: p.text))),
              ]),
            ),
          ]),
        ),
    ]);
  }
}

class _CurvePainter extends CustomPainter {
  final LikingCurve curve;
  final double gutter, end;
  final Color line, low, grid, paper;
  final int? chosen;
  _CurvePainter(this.curve, {required this.gutter, required this.end, required this.line, required this.low, required this.grid, required this.paper, this.chosen});

  /// A altura de um nível, de 1 (embaixo) a 5 (em cima).
  static double y(double level, double height) => 12 + (5 - level) / 4 * (height - 24);

  @override
  void paint(Canvas canvas, Size size) {
    final wide = size.width - gutter - end;
    final pts = [for (final p in curve.points) Offset(gutter + p.x * wide, y(p.liking.level.toDouble(), size.height))];
    final zero = y(3, size.height);
    for (final l in Liking.values) {
      final h = y(l.level.toDouble(), size.height);
      canvas.drawLine(Offset(gutter, h), Offset(size.width - end, h), Paint()..color = l == Liking.neutral ? grid.withValues(alpha: math.min(1, grid.a * 2.4)) : grid);
    }
    final path = smooth(pts);
    // A área até a linha do neutro: acima, gostando; abaixo, não.
    final area = Path.from(path)
      ..lineTo(pts.last.dx, zero)
      ..lineTo(pts.first.dx, zero)
      ..close();
    canvas
      ..save()
      ..clipRect(Rect.fromLTRB(0, 0, size.width, zero))
      ..drawPath(area, Paint()..color = line.withValues(alpha: .2))
      ..restore()
      ..save()
      ..clipRect(Rect.fromLTRB(0, zero, size.width, size.height))
      ..drawPath(area, Paint()..color = low.withValues(alpha: .24))
      ..restore()
      ..drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.5
            ..strokeCap = StrokeCap.round
            ..color = line);
    // Muitos pontos juntos viram mancha: aí só ficam o escolhido e os das pontas.
    final dense = pts.length > wide / 14;
    for (final (i, o) in pts.indexed) {
      if (dense && i != chosen && i != 0 && i != pts.length - 1) continue;
      final r = i == chosen ? 7.0 : 4.5;
      canvas
        ..drawCircle(o, r + 2, Paint()..color = paper)
        ..drawCircle(o, r, Paint()..color = line);
    }
  }

  /// Passa por todos os pontos sem inventar picos entre eles: entre dois registros
  /// a curva nunca sobe acima do maior nem desce abaixo do menor.
  static Path smooth(List<Offset> pts) {
    final n = pts.length;
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    if (n < 2) return path;
    final d = [for (var i = 0; i < n - 1; i++) (pts[i + 1].dy - pts[i].dy) / (pts[i + 1].dx - pts[i].dx)];
    final m = [
      for (var i = 0; i < n; i++)
        if (i == 0) d.first else if (i == n - 1) d.last else if (d[i - 1] * d[i] <= 0) 0.0 else 2 * d[i - 1] * d[i] / (d[i - 1] + d[i]),
    ];
    for (var i = 0; i < n - 1; i++) {
      final h = (pts[i + 1].dx - pts[i].dx) / 3;
      path.cubicTo(pts[i].dx + h, pts[i].dy + m[i] * h, pts[i + 1].dx - h, pts[i + 1].dy - m[i + 1] * h, pts[i + 1].dx, pts[i + 1].dy);
    }
    return path;
  }

  @override
  bool shouldRepaint(_CurvePainter old) => old.curve != curve || old.chosen != chosen || old.line != line || old.paper != paper;
}
