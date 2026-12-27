import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/stars.dart';
import '../../core/theme.dart';
import '../../data/app_database.dart';
import '../../domain/days.dart';
import '../../domain/liking.dart';
import '../../domain/origins.dart';
import '../../domain/rewind.dart';
import '../../domain/snapshot.dart';
import '../books/liking.dart';
import 'epoch_art.dart';
import 'stage.dart';

TextStyle _face(BuildContext c, double size, Color color, {double height = 1.1}) =>
    c.display(TextStyle(fontSize: size, height: height, letterSpacing: size > 30 ? -size / 48 : 0, fontWeight: FontWeight.w700, color: color));

/// A época da humanidade de onde a pessoa parece ter saído, com a paisagem dela e o que
/// se podia ver por lá.
class EpochScene extends StatelessWidget {
  final YearStory y;
  const EpochScene(this.y, {super.key});

  @override
  Widget build(BuildContext context) {
    final st = Stage.of(context), x = y.epoch!, e = x.epoch, ink = epochInk(e);
    final n = x.books.length;
    return Stack(fit: StackFit.expand, children: [
      LayoutBuilder(builder: (context, box) {
        // O chão fica onde sobra lugar para os três acontecimentos embaixo dele.
        final below = 222.0 + st.insets.bottom, ground = box.maxHeight - below;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(
            height: ground,
            child: Stack(fit: StackFit.expand, children: [
              Beat(from: .2, dur: 2, curve: Curves.linear, builder: (_, v, _) => ExcludeSemantics(child: CustomPaint(painter: EpochPainter(e, v)))),
              // O céu volta a fechar atrás do título.
              IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [
                      ink.sky,
                      ink.sky.withValues(alpha: .8),
                      ink.sky.withValues(alpha: 0),
                    ], stops: [
                      0,
                      ((st.insets.top + 88) / ground).clamp(0.0, .9),
                      ((st.insets.top + 132) / ground).clamp(0.1, 1.0),
                    ]),
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(26, st.insets.top, 26, 0),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Say('Pelo que leu, você é', from: .1, size: 18, strong: true),
                  Enter(from: .3, child: Fit(child: Text(e.ofIt, maxLines: 1, style: _face(context, 44, st.pop, height: 1.2)))),
                  Say('${e.age}, ${e.span}', from: .5, size: 15.5),
                ]),
              ),
            ]),
          ),
          Expanded(
            child: ColoredBox(
              color: ink.soil,
              child: Padding(
                padding: EdgeInsets.fromLTRB(26, 16, 26, st.insets.bottom + 4),
                child: LayoutBuilder(
                  // Título comprido ou três acontecimentos de duas linhas: encolhe, não corta.
                  builder: (context, soil) => FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.topLeft,
                    child: SizedBox(
                      width: soil.maxWidth,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Enter(
                          from: 1.4,
                          child: Text.rich(
                            TextSpan(children: [
                              const TextSpan(text: 'Por volta de '),
                              TextSpan(text: originalYearText(x.year), style: TextStyle(color: st.pop, fontWeight: FontWeight.w800)),
                              TextSpan(text: ', o ano de ${x.anchor.title}, você teria visto'),
                            ]),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 15.5, height: 1.3, color: st.ink, fontWeight: FontWeight.w600),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Table(
                          columnWidths: const {0: IntrinsicColumnWidth(), 1: FlexColumnWidth()},
                          defaultVerticalAlignment: TableCellVerticalAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            for (final (i, m) in x.seen.indexed)
                              TableRow(children: [
                                Enter(from: 1.7 + i * .3, shift: const Offset(0, 14), child: Padding(padding: const EdgeInsets.only(right: 14, bottom: 7), child: Text(m.when, style: _face(context, 17, st.pop, height: 1.2)))),
                                Enter(from: 1.7 + i * .3, shift: const Offset(0, 14), child: Text(m.text, style: TextStyle(fontSize: 15, height: 1.25, color: st.ink))),
                              ]),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Say(
                          [
                            '$n dos seus ${x.dated} livros com ano nasceram aí.',
                            if (y.epochBefore case final b?) b == e ? 'Em ${y.year - 1}, você já era daí.' : 'Em ${y.year - 1}, você era ${b.ofIt}.' else 'Livro antigo pesa mais na conta.',
                          ].join(' '),
                          from: 2.7,
                          size: 13.5,
                        ),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ]);
      }),
    ]);
  }
}

const _gray = ColorFilter.matrix(<double>[.2, .68, .07, 0, 12, .2, .68, .07, 0, 12, .2, .68, .07, 0, 10, 0, 0, 0, 1, 0]);

/// O que foi lido no papel, em cores; e na tela, em tinta eletrônica. Quem passou pelos
/// dois aparece metade de cada jeito.
class MediumScene extends StatelessWidget {
  final YearStory y;
  const MediumScene(this.y, {super.key});

  @override
  Widget build(BuildContext context) {
    final st = Stage.of(context);
    final print = y.mediums['print'] ?? const [], screen = y.mediums['digital'] ?? const [], both = y.mediums['both'] ?? const [];
    final kindle = [...screen, ...both].every((b) => b.digital == 'kindle');
    final device = kindle ? 'no Kindle' : 'na tela';
    Widget number(int n, String where, double from) => Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            CountUp(n, from: from, dur: .9, text: (v) => '$v', style: _face(context, 66, st.pop, height: 1.05)),
            Say(where, from: from + .1, size: 17, strong: true),
          ]),
        );
    return Inside(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Headline(print.isEmpty && both.isEmpty ? 'O ano na tela' : 'Papel e tela', size: 42),
        const SizedBox(height: 6),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (print.isNotEmpty) number(print.length, 'no papel', .3),
          if (screen.isNotEmpty) number(screen.length, device, .5),
          if (both.isNotEmpty) number(both.length, 'nos dois', .7),
        ]),
        const SizedBox(height: 18),
        Expanded(
          child: LayoutBuilder(builder: (context, box) {
            final paper = [...both, ...print];
            final glass = [...both, ...screen];
            final top = paper.isEmpty ? 0.0 : box.maxHeight * .42;
            return Stack(clipBehavior: Clip.none, children: [
              if (paper.isNotEmpty) Positioned(left: 0, right: 0, top: 0, height: top, child: _Table(paper, both.toSet())),
              Positioned(left: 0, right: 0, top: paper.isEmpty ? 0 : top + 16, bottom: 4, child: Enter(from: .9, shift: const Offset(0, 90), child: _Device(glass, both.toSet()))),
            ]);
          }),
        ),
      ]),
    );
  }
}

/// Os livros de papel lado a lado, um por cima do outro quando são muitos.
class _Table extends StatelessWidget {
  final List<BookRow> books;
  final Set<BookRow> both;
  const _Table(this.books, this.both);
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final l = books.take(9).toList(), w = math.min(92.0, (box.maxHeight - 10) / 1.46);
        final step = l.length == 1 ? 0.0 : math.min(w + 10, (box.maxWidth - w) / (l.length - 1));
        return Stack(clipBehavior: Clip.none, children: [
          for (final (i, b) in l.indexed)
            Positioned(
              left: i * step,
              bottom: 0,
              child: Enter(from: .4 + i * .09, shift: const Offset(0, -60), turn: i.isEven ? -.12 : .12, child: Cover(b, w)),
            ),
        ]);
      });
}

/// O leitor digital, com as capas em tons de cinza.
class _Device extends StatelessWidget {
  final List<BookRow> books;
  final Set<BookRow> both;
  const _Device(this.books, this.both);
  @override
  Widget build(BuildContext context) {
    final st = Stage.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(13, 13, 13, 24),
      decoration: BoxDecoration(
        color: const Color(0xFF17191C),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white24),
        boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 22, offset: Offset(0, 10))],
      ),
      child: Container(
        color: const Color(0xFFE6E4DC),
        padding: const EdgeInsets.all(12),
        child: LayoutBuilder(builder: (context, box) {
          // O maior tamanho em que todas cabem.
          var per = 1, w = box.maxWidth;
          final all = books.take(24).toList();
          for (var k = 1; k <= 8; k++) {
            final x = math.min((box.maxWidth - (k - 1) * 8) / k, (box.maxHeight - ((all.length / k).ceil() - 1) * 8) / (all.length / k).ceil() / 1.46);
            if (k == 1 || x > w) (per, w) = (k, x);
          }
          w = math.min(w, 96);
          final spread = per * w + (per - 1) * 8;
          return Center(
            child: SizedBox(
              width: math.min(box.maxWidth, spread + 1),
              child: Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
                for (final (i, b) in all.indexed)
                  Enter(
                    from: 1.3 + i * .08,
                    shift: Offset.zero,
                    child: SizedBox(
                      width: w,
                      height: w * 1.46,
                      child: Stack(children: [
                        ColorFiltered(colorFilter: _gray, child: Cover(b, w)),
                        // Lido também no papel: a metade de cima guarda a cor.
                        if (both.contains(b)) ...[
                          ClipPath(clipper: const _Half(), child: Cover(b, w)),
                          CustomPaint(size: Size(w, w * 1.46), painter: _Cut(st.pop)),
                        ],
                      ]),
                    ),
                  ),
              ]),
            ),
          );
        }),
      ),
    );
  }
}

class _Half extends CustomClipper<Path> {
  const _Half();
  @override
  Path getClip(Size s) => Path()..addPolygon([Offset.zero, Offset(s.width, 0), Offset(0, s.height)], true);
  @override
  bool shouldReclip(_Half o) => false;
}

class _Cut extends CustomPainter {
  final Color color;
  const _Cut(this.color);
  @override
  void paint(Canvas canvas, Size s) => canvas.drawLine(Offset(s.width, 0), Offset(0, s.height), Paint()
    ..color = color
    ..strokeWidth = 2);
  @override
  bool shouldRepaint(_Cut o) => o.color != color;
}

/// O livro que mais mexeu com o Gostômetro.
class SwingScene extends StatelessWidget {
  final YearStory y;
  final Snapshot s;
  const SwingScene(this.y, this.s, {super.key});

  static String titleOf(LikingCurve c) {
    final d = c.points.last.liking.level - c.points.first.liking.level;
    return d >= 2 ? 'O livro que conquistou você' : (d <= -2 ? 'O livro que foi esfriando' : 'A montanha-russa do ano');
  }

  @override
  Widget build(BuildContext context) {
    final st = Stage.of(context), x = y.swing!;
    return Inside(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Enter(child: Text(titleOf(x.curve), style: _face(context, 36, st.ink))),
        const SizedBox(height: 18),
        Row(children: [
          Enter(from: .4, turn: -.2, shift: const Offset(-80, 0), curve: Curves.easeOutBack, child: Cover(x.book, 96)),
          const SizedBox(width: 18),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Enter(from: .6, child: Text(x.book.title, maxLines: 3, overflow: TextOverflow.ellipsis, style: _face(context, 22, st.ink, height: 1.15))),
              const SizedBox(height: 4),
              Say(s.authorsOf(x.book).join(', '), from: .7, size: 15),
              if (x.book.rating case final r?) ...[const SizedBox(height: 8), Enter(from: .8, child: MiniStars(r, color: st.pop, size: 20))],
            ]),
          ),
        ]),
        Expanded(
          child: Center(
            child: LayoutBuilder(
              builder: (context, box) => Beat(
                from: 1,
                dur: 1.8,
                curve: Curves.easeInOut,
                // A curva se abre da esquerda para a direita, como foi lida.
                builder: (_, v, w) => ClipRect(clipper: _Reveal(v), child: w),
                child: LikingArt(x.curve, ink: st.ink, line: st.pop, height: math.min(210, box.maxHeight - 30)),
              ),
            ),
          ),
        ),
        Say(x.curve.story, from: 2.6, size: 16.5),
      ]),
    );
  }
}

class _Reveal extends CustomClipper<Rect> {
  final double v;
  const _Reveal(this.v);
  @override
  Rect getClip(Size s) => Rect.fromLTRB(-4, -10, s.width * v + 4, s.height + 10);
  @override
  bool shouldReclip(_Reveal o) => o.v != v;
}

/// O mesmo livro, relido: a nota de antes e a de agora.
class ReunionScene extends StatelessWidget {
  final YearStory y;
  final Snapshot s;
  const ReunionScene(this.y, this.s, {super.key});

  @override
  Widget build(BuildContext context) {
    final st = Stage.of(context), x = y.reunion!;
    final a = x.before.rating!, b = x.now.rating!, then = x.before.finishedAt;
    final said = b > a ? 'Cresceu com o tempo.' : (b < a ? 'Desta vez, encantou menos.' : 'O tempo passou, e a nota ficou.');
    Widget side(String when, double rating, double from) => Expanded(
          child: Enter(
            from: from,
            child: Column(children: [
              Fit(align: Alignment.center, child: Text(when, style: _face(context, 34, st.pop))),
              const SizedBox(height: 6),
              FittedBox(child: MiniStars(rating, color: st.ink, size: 24)),
            ]),
          ),
        );
    return Inside(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Headline('Um reencontro', size: 42),
        Say('Você voltou a ${x.book.title}.', from: .3),
        Expanded(
          child: LayoutBuilder(builder: (context, box) {
            final w = math.min(150.0, (box.maxHeight - 40) / 1.46);
            // Duas vezes o mesmo livro: o de antes mais longe e apagado.
            return Stack(alignment: Alignment.center, children: [
              Enter(from: .5, shift: const Offset(40, 0), child: Transform.translate(offset: Offset(-w * .36, -8), child: Transform.rotate(angle: -.12, child: Opacity(opacity: .45, child: Cover(x.book, w * .88))))),
              Enter(from: 1, shift: const Offset(-40, 0), child: Transform.translate(offset: Offset(w * .3, 6), child: Transform.rotate(angle: .06, child: Cover(x.book, w)))),
            ]);
          }),
        ),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          side(then == null || then == kUnknownDate ? 'Antes' : '${then.year == y.year ? 'Antes' : then.year}', a, 1.4),
          const SizedBox(width: 18),
          side('${y.year}', b, 1.9),
        ]),
        const SizedBox(height: 18),
        Enter(from: 2.4, child: Text(said, textAlign: TextAlign.center, style: _face(context, 22, st.ink))),
        const SizedBox(height: 12),
      ]),
    );
  }
}
