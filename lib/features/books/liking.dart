import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/prefs.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/liking.dart';

/// A carinha de um nível, desenhada pelo app: igual em qualquer celular (os emojis
/// do sistema mudam de um para outro, e há aparelho em que o app não os mostra) e
/// nítida em qualquer tamanho.
class LikingFace extends StatelessWidget {
  final Liking liking;
  final double size;

  /// Lê o nome em voz alta (onde não há texto que já o diga).
  final bool spoken;
  const LikingFace(this.liking, {super.key, required this.size, this.spoken = false});

  @override
  Widget build(BuildContext context) => Semantics(
        label: spoken ? liking.label : null,
        child: CustomPaint(size: Size.square(size), painter: _FacePainter(liking)),
      );
}

/// Cinco carinhas de uma família só: o mesmo rosto, a mesma tinta cor de ameixa, e
/// uma cor que esquenta do lilás frio ao coral à medida que o livro agrada. Quem
/// não distingue as cores lê a boca e as sobrancelhas.
class _FacePainter extends CustomPainter {
  final Liking liking;
  const _FacePainter(this.liking);

  static const _ink = Color(0xFF43264F);

  static (Color, Color) _skin(Liking l) => switch (l) {
        Liking.hating => (const Color(0xFFC6CBEE), const Color(0xFF98A0D6)),
        Liking.notLiking => (const Color(0xFFE0D2F2), const Color(0xFFBFA6E0)),
        Liking.neutral => (const Color(0xFFFBEBC4), const Color(0xFFEBCB88)),
        Liking.liking => (const Color(0xFFFFE795), const Color(0xFFFBC24B)),
        Liking.loving => (const Color(0xFFFFD0A6), const Color(0xFFFB9A72)),
      };

  /// Tudo é calculado já no tamanho em que aparece. Desenhar pequeno e ampliar a
  /// tela deixava as bocas quebradas em retas em alguns celulares.
  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2 * .97;
    final c = size.center(Offset.zero);
    Offset at(double x, double y) => c + Offset(x, y) * r;
    final (light, deep) = _skin(liking);
    canvas.drawCircle(
        c,
        r,
        Paint()
          ..isAntiAlias = true
          ..shader = RadialGradient(center: const Alignment(-.25, -.5), radius: 1.05, colors: [light, deep]).createShader(Rect.fromCircle(center: c, radius: r)));

    final fill = Paint()..color = _ink;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * .13
      ..strokeCap = StrokeCap.round
      ..color = _ink;

    void eyes(double y, {double h = .3}) {
      for (final x in const [-.34, .34]) {
        canvas.drawOval(Rect.fromCenter(center: at(x, y), width: r * .23, height: r * h), fill);
      }
    }

    // Um arco de círculo de meia-largura [w], com as pontas em [y]; [d] é a altura,
    // para baixo (sorriso) ou, se negativa, para cima.
    void curve(double x, double y, double w, double d, {Paint? paint}) {
      final radius = (w * w + d * d) / (2 * d.abs()), half = math.asin((w / radius).clamp(-1, 1));
      final center = at(x, d > 0 ? y + d - radius : y + d + radius);
      canvas.drawArc(Rect.fromCircle(center: center, radius: radius * r), (d > 0 ? math.pi / 2 : -math.pi / 2) - half, half * 2, false, paint ?? line);
    }

    void cheeks(double y) {
      final blush = Paint()..color = const Color(0xFFEF6A6A).withValues(alpha: .32);
      for (final x in const [-.62, .62]) {
        canvas.drawOval(Rect.fromCenter(center: at(x, y), width: r * .3, height: r * .19), blush);
      }
    }

    switch (liking) {
      case Liking.hating:
        eyes(0, h: .27);
        final brow = Paint.from(line)..strokeWidth = r * .1;
        for (final x in const [-1.0, 1.0]) {
          canvas.drawLine(at(.55 * x, -.35), at(.2 * x, -.25), brow);
        }
        curve(0, .52, .29, -.15);
      case Liking.notLiking:
        eyes(-.1);
        curve(0, .43, .27, -.11);
      case Liking.neutral:
        eyes(-.1);
        canvas.drawLine(at(-.27, .37), at(.27, .37), line);
      case Liking.liking:
        eyes(-.14);
        cheeks(.2);
        curve(0, .25, .36, .2);
      case Liking.loving:
        for (final x in const [-.37, .37]) {
          canvas.drawPath(_heart(at(x, -.14), r * .27), Paint()..color = const Color(0xFFC92A56));
        }
        cheeks(.26);
        // A boca aberta: um meio círculo de cantos macios.
        final mouth = Path()
          ..moveTo(at(-.36, .24).dx, at(-.36, .24).dy)
          ..lineTo(at(.36, .24).dx, at(.36, .24).dy)
          ..arcToPoint(at(-.36, .24), radius: Radius.circular(r * .37))
          ..close();
        canvas
          ..drawPath(mouth, fill)
          ..drawPath(mouth, Paint.from(line)..strokeWidth = r * .08..strokeJoin = StrokeJoin.round);
    }
  }

  static Path _heart(Offset c, double r) => Path()
    ..moveTo(c.dx, c.dy + r)
    ..cubicTo(c.dx - r * 1.7, c.dy - r * .1, c.dx - r * .8, c.dy - r * 1.35, c.dx, c.dy - r * .4)
    ..cubicTo(c.dx + r * .8, c.dy - r * 1.35, c.dx + r * 1.7, c.dy - r * .1, c.dx, c.dy + r)
    ..close();

  @override
  bool shouldRepaint(_FacePainter old) => old.liking != liking;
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
                  child: LikingFace(l, size: l == now ? 30 : 26),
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

  /// Só esta leitura; nula = a mais recente, com a escolha das outras.
  final int? readId;
  const LikingChart(this.book, {super.key, this.brief = false, this.readId});
  @override
  State<LikingChart> createState() => _LikingChartState();
}

class _LikingChartState extends State<LikingChart> {
  int? _read, _at;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final p = context.pal;
    final all = [for (final c in likingCurves(store.snap, widget.book)) if (widget.readId == null || c.read.id == widget.readId) c];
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
                      child: ExcludeSemantics(child: Center(child: LikingFace(l, size: 16))),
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
            LikingFace(chosen.liking, size: 22),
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

/// O caminho do Gostômetro numa imagem: as carinhas, a curva e nada mais. Com um ponto
/// só, a carinha e o nome dela.
class LikingArt extends StatelessWidget {
  final LikingCurve curve;
  final Color ink;
  final Color? line;
  final double height;
  const LikingArt(this.curve, {super.key, required this.ink, this.line, required this.height});

  @override
  Widget build(BuildContext context) {
    if (!curve.draws) {
      final l = curve.points.first.liking;
      return Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        LikingFace(l, size: 30),
        const SizedBox(width: 10),
        Flexible(child: Text(l.label, style: TextStyle(fontFamily: 'Roboto', fontSize: 15, letterSpacing: 0, color: ink))),
      ]);
    }
    return Semantics(
      label: 'Gostômetro. ${curve.story}',
      child: SizedBox(
        height: height,
        child: CustomPaint(
          painter: _CurvePainter(curve,
              gutter: 28, end: 7, line: line ?? ink, low: ink, grid: ink.withValues(alpha: .16), paper: Colors.transparent),
          child: Stack(children: [
            for (final l in Liking.values)
              Positioned(left: 0, width: 18, top: _CurvePainter.y(l.level.toDouble(), height) - 9, height: 18, child: LikingFace(l, size: 16)),
          ]),
        ),
      ),
    );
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
