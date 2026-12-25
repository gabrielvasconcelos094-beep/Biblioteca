import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'app_logo.dart';
import 'theme.dart';

/// O desenho do tecido que encaderna cada tema. Aparece nos cabeçalhos e nos
/// cartões de destaque, sempre num tom mais fundo que a própria cor: o texto
/// branco por cima só ganha contraste.
enum Weave {
  none, fans, blotches, tooling, leaves, waves, marble, flowers, ribbons, suns, grid, moons, lamps, deco, tufted, tiles, woodcut, constellations, glass, beth
}

/// O tecido do tema, do tamanho que lhe derem, com [child] por cima.
class Cloth extends StatelessWidget {
  /// Por cima de um degradê, em vez da cor lisa do cabeçalho.
  final bool rich;

  /// Quanto do desenho já apareceu acima: dois tecidos encostados se emendam.
  final double above;
  final Widget? child;
  const Cloth({super.key, this.rich = false, this.above = 0, this.child});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return DecoratedBox(
      decoration: rich
          ? BoxDecoration(gradient: LinearGradient(colors: [p.primary, p.primaryDark], begin: Alignment.topLeft, end: Alignment.bottomRight))
          : BoxDecoration(color: p.header),
      child: CustomPaint(painter: ClothPainter(p.weave, p.clothInk(rich ? p.primaryDark : p.header), above), child: child),
    );
  }
}

/// Cartão de destaque encadernado: o do plano de hoje, os convites para a meta.
class ClothCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  const ClothCard({super.key, required this.child, this.padding = const EdgeInsets.fromLTRB(20, 18, 20, 18), this.onTap});

  @override
  Widget build(BuildContext context) => Material(
        color: context.pal.primary,
        elevation: 3,
        shadowColor: Colors.black45,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: Cloth(rich: true, child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child))),
      );
}

/// A barra de título das telas internas, encadernada com o tecido do tema.
class ClothBar extends AppBar {
  ClothBar({super.key, super.title, super.actions, super.bottom, super.leading, super.titleSpacing, super.automaticallyImplyLeading})
      : super(
          flexibleSpace: const ClipRRect(
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(26)),
            child: SizedBox.expand(child: Cloth()),
          ),
        );
}

class ClothPainter extends CustomPainter {
  final Weave weave;
  final Color ink;
  final double above;
  const ClothPainter(this.weave, this.ink, [this.above = 0]);

  @override
  bool shouldRepaint(ClothPainter o) => o.weave != weave || o.ink != ink || o.above != above;

  @override
  void paint(Canvas canvas, Size size) {
    if (weave == Weave.none || size.isEmpty) return;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.translate(0, -above);
    // Tudo num traçado só (e num só preenchimento): barato de redesenhar.
    final line = Path(), fill = Path();
    final w = _lines(Size(size.width, size.height + above), line, fill);
    canvas
      ..drawPath(fill, Paint()..color = ink)
      ..drawPath(
          line,
          Paint()
            ..color = ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = w
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round);
    canvas.restore();
  }

  /// Repete o motivo numa malha de [dx] por [dy]; com [brick], uma linha sim e
  /// outra não anda meio passo.
  static void _repeat(Size s, double dx, double dy, void Function(Offset c, int col, int row) motif, {bool brick = false}) {
    for (var r = -1; r * dy < s.height + dy; r++) {
      final shift = brick && r.isOdd ? dx / 2 : 0.0;
      for (var c = -1; c * dx + shift < s.width + dx; c++) {
        motif(Offset(c * dx + shift, r * dy), c, r);
      }
    }
  }

  static void _poly(Path p, Iterable<Offset> pts, {bool close = true}) => p.addPolygon(pts.toList(), close);

  static List<Offset> _star(Offset c, double r, int points, double inner, [double turn = -math.pi / 2]) => [
        for (var i = 0; i < points * 2; i++) c + Offset.fromDirection(turn + i * math.pi / points, i.isEven ? r : r * inner),
      ];

  /// Põe os motivos nos traçados e devolve a grossura da linha.
  double _lines(Size s, Path line, Path fill) {
    switch (weave) {
      case Weave.none:
        return 0;
      case Weave.fans: // leques de papel, como escamas
        _repeat(s, 44, 22, brick: true, (c, _, _) {
          for (final r in const [22.0, 15.0, 8.0]) {
            line.addArc(Rect.fromCircle(center: c + const Offset(0, 22), radius: r), math.pi, math.pi);
          }
        });
        return 1.4;
      case Weave.waves: // ondas em círculos, de carta náutica
        _repeat(s, 52, 13, brick: true, (c, _, _) {
          for (final r in const [26.0, 20.5, 15.0]) {
            line.addArc(Rect.fromCircle(center: c + const Offset(0, 26), radius: r), math.pi * 1.17, math.pi * .66);
          }
        });
        return 1.5;
      case Weave.blotches: // a capa salpicada do caderno
        final rnd = math.Random(7);
        final n = (s.width * s.height / 210).clamp(0, 900).round();
        for (var i = 0; i < n; i++) {
          final c = Offset(rnd.nextDouble() * 1400 % s.width, rnd.nextDouble() * s.height);
          final r = 2.0 + rnd.nextDouble() * 5;
          _poly(fill, [for (var k = 0; k < 6; k++) c + Offset.fromDirection(k * math.pi / 3 + rnd.nextDouble() * .7, r * (.45 + rnd.nextDouble() * .8))]);
        }
        return 0;
      case Weave.tooling: // ferros a seco no couro
        _repeat(s, 34, 17, brick: true, (c, _, _) {
          _poly(line, [c - const Offset(17, 0), c - const Offset(0, 17), c + const Offset(17, 0), c + const Offset(0, 17)]);
          fill.addOval(Rect.fromCircle(center: c - const Offset(17, 0), radius: 2.4));
          for (final d in const [Offset(0, 5), Offset(5, 0), Offset(0, -5), Offset(-5, 0)]) {
            fill.addOval(Rect.fromCircle(center: c + d, radius: 1.5));
          }
        });
        return 1.1;
      case Weave.leaves: // ramos com folhas aos pares
        _repeat(s, 46, 30, (c, col, row) {
          final up = col.isEven ? 0.0 : 15.0;
          final o = c + Offset(0, up);
          line
            ..moveTo(o.dx, o.dy)
            ..lineTo(o.dx, o.dy + 30);
          for (final side in const [-1.0, 1.0]) {
            final a = o + Offset(0, 22), b = o + Offset(side * 17, 6);
            fill
              ..moveTo(a.dx, a.dy)
              ..quadraticBezierTo(a.dx + side * 1, b.dy + 1, b.dx, b.dy)
              ..quadraticBezierTo(b.dx + side * 1, a.dy - 2, a.dx, a.dy)
              ..close();
          }
        });
        return 1.3;
      case Weave.marble: // papel marmorizado, penteado
        for (var y = -40.0; y < s.height + 50; y += 9) {
          line.moveTo(-20, y);
          for (var x = -20.0; x < s.width + 40; x += 40) {
            line
              ..cubicTo(x + 9, y + 2, x + 13, y + 30, x + 20, y + 30)
              ..cubicTo(x + 27, y + 30, x + 31, y + 2, x + 40, y);
          }
        }
        return 2.6;
      case Weave.flowers: // florzinhas soltas de papel de carta
        _repeat(s, 40, 26, brick: true, (c, col, row) {
          final big = (col + row).isEven;
          final r = big ? 4.0 : 2.3;
          for (var i = 0; i < 5; i++) {
            fill.addOval(Rect.fromCircle(center: c + Offset.fromDirection(-math.pi / 2 + i * math.pi * .4, r * 1.35), radius: r * .82));
          }
          if (big) {
            line
              ..moveTo(c.dx + 6, c.dy + 7)
              ..quadraticBezierTo(c.dx + 13, c.dy + 9, c.dx + 15, c.dy + 17);
          }
        });
        return 1.2;
      case Weave.ribbons: // fitas de cetim, largas e finas
        for (var x = 8.0; x < s.width; x += 36) {
          fill.addRect(Rect.fromLTWH(x, 0, 12, s.height));
          line
            ..moveTo(x + 20, 0)
            ..lineTo(x + 20, s.height)
            ..moveTo(x + 28, 0)
            ..lineTo(x + 28, s.height);
        }
        return 1;
      case Weave.suns: // girassóis em duas alturas
        _repeat(s, 62, 34, brick: true, (c, _, _) {
          fill.addOval(Rect.fromCircle(center: c, radius: 5));
          for (var i = 0; i < 14; i++) {
            final a = i * math.pi / 7;
            final from = c + Offset.fromDirection(a, 7.5), tip = c + Offset.fromDirection(a, 16);
            final side = Offset.fromDirection(a + math.pi / 2, 2.6), mid = c + Offset.fromDirection(a, 11);
            fill
              ..moveTo(from.dx, from.dy)
              ..quadraticBezierTo(mid.dx + side.dx, mid.dy + side.dy, tip.dx, tip.dy)
              ..quadraticBezierTo(mid.dx - side.dx, mid.dy - side.dy, from.dx, from.dy)
              ..close();
          }
        });
        return 0;
      case Weave.grid: // caderno quadriculado
        for (var x = 6.0; x < s.width; x += 13) {
          line
            ..moveTo(x, 0)
            ..lineTo(x, s.height);
        }
        for (var y = 6.0; y < s.height; y += 13) {
          line
            ..moveTo(0, y)
            ..lineTo(s.width, y);
        }
        return 1;
      case Weave.moons: // luas em todas as fases
        _repeat(s, 54, 36, brick: true, (c, col, row) {
          final k = (col * 2 + row) % 4;
          final disc = Path()..addOval(Rect.fromCircle(center: c, radius: 9));
          if (k == 3) {
            _poly(fill, _star(c, 5, 4, .32));
          } else {
            fill.addPath(
                k == 0 ? disc : Path.combine(PathOperation.difference, disc, Path()..addOval(Rect.fromCircle(center: c + Offset(k == 1 ? 5 : -5, -1.5), radius: 8.4))),
                Offset.zero);
          }
        });
        return 0;
      case Weave.lamps: // a luz do abajur, em anéis
        final c = Offset(s.width * .86, -6);
        for (var r = 22.0; r < s.width * 1.1 + s.height; r += 15) {
          line.addOval(Rect.fromCircle(center: c, radius: r));
        }
        return 5;
      case Weave.deco: // leques art déco
        _repeat(s, 56, 28, brick: true, (c, _, _) {
          final base = c + const Offset(0, 28);
          line.addArc(Rect.fromCircle(center: base, radius: 28), math.pi, math.pi);
          for (var i = 1; i < 8; i++) {
            final a = math.pi + i * math.pi / 8;
            final from = base + Offset.fromDirection(a, 8), to = base + Offset.fromDirection(a, 23);
            line
              ..moveTo(from.dx, from.dy)
              ..lineTo(to.dx, to.dy);
          }
        });
        return 1.4;
      case Weave.tufted: // capitonê, com os botões
        _repeat(s, 48, 24, brick: true, (c, _, _) {
          line
            ..moveTo(c.dx, c.dy)
            ..quadraticBezierTo(c.dx + 9, c.dy + 15, c.dx + 24, c.dy + 24)
            ..moveTo(c.dx, c.dy)
            ..quadraticBezierTo(c.dx - 9, c.dy + 15, c.dx - 24, c.dy + 24);
          fill.addOval(Rect.fromCircle(center: c, radius: 3.6));
        });
        return 1.8;
      case Weave.tiles: // azulejo: quatro folhas, círculo e cantos
        _repeat(s, 44, 44, (c, _, _) {
          for (var i = 0; i < 4; i++) {
            final a = i * math.pi / 2 + math.pi / 4;
            final tip = c + Offset.fromDirection(a, 19), l = c + Offset.fromDirection(a - .55, 11), r = c + Offset.fromDirection(a + .55, 11);
            fill
              ..moveTo(c.dx, c.dy)
              ..quadraticBezierTo(l.dx, l.dy, tip.dx, tip.dy)
              ..quadraticBezierTo(r.dx, r.dy, c.dx, c.dy)
              ..close();
          }
          final q = c + const Offset(22, 22);
          line
            ..addOval(Rect.fromCircle(center: q, radius: 13))
            ..addRect(Rect.fromCenter(center: c, width: 44, height: 44));
          _poly(fill, _star(q, 8, 4, .42, 0));
        });
        return 1.2;
      case Weave.woodcut: // xilogravura: sol, mandacaru, estrela
        _repeat(s, 50, 38, brick: true, (c, col, row) {
          switch ((col + row * 2) % 3) {
            case 0:
              fill.addOval(Rect.fromCircle(center: c, radius: 5.5));
              for (var i = 0; i < 10; i++) {
                final a = i * math.pi / 5;
                _poly(fill, [c + Offset.fromDirection(a - .14, 8), c + Offset.fromDirection(a, 14), c + Offset.fromDirection(a + .14, 8)]);
              }
            case 1:
              RRect arm(double x, double y, double w, double h) => RRect.fromRectAndRadius(Rect.fromLTWH(c.dx + x, c.dy + y, w, h), const Radius.circular(2.4));
              fill
                ..addRRect(arm(-2.5, -14, 5, 28))
                ..addRRect(arm(-11, -7, 4.6, 12))
                ..addRRect(arm(-11, 1, 9, 4.4))
                ..addRRect(arm(6.4, -11, 4.6, 12))
                ..addRRect(arm(2, -3, 9, 4.4));
            default:
              _poly(fill, _star(c, 8, 5, .42));
          }
        });
        return 0;
      case Weave.constellations: // pontos ligados, com brilhos soltos
        const pts = [Offset(8, 60), Offset(34, 40), Offset(66, 50), Offset(88, 26), Offset(122, 18), Offset(134, 46), Offset(108, 64), Offset(168, 70)];
        _repeat(s, 176, 84, brick: true, (c, _, _) {
          for (final (a, b) in const [(0, 1), (1, 2), (2, 3), (3, 4), (4, 5), (5, 6), (6, 2)]) {
            final u = pts[b] - pts[a], d = u / u.distance * 5;
            _poly(line, [c + pts[a] + d, c + pts[b] - d], close: false);
          }
          for (final (i, p) in pts.indexed) {
            if (i % 3 == 0) {
              _poly(fill, _star(c + p, 5.5, 4, .3));
            } else {
              fill.addOval(Rect.fromCircle(center: c + p, radius: 2));
            }
          }
        });
        return 1.1;
      case Weave.beth: // a letra do logotipo, em fileiras desencontradas
        _repeat(s, 46, 30, brick: true, (c, _, _) {
          line.addPolygon([for (final p in Beth.points) c + (p - Beth.box.center) * .3], false);
        });
        return Beth.width * .3;
      case Weave.glass: // o chumbo de um vitral
        final rnd = math.Random(4);
        const dx = 40.0, dy = 34.0;
        final cols = (s.width / dx).ceil() + 2, rows = (s.height / dy).ceil() + 2;
        final at = [
          for (var r = 0; r < rows; r++)
            [for (var c = 0; c < cols; c++) Offset((c - .5 + rnd.nextDouble() * .7) * dx - 12, (r - .5 + rnd.nextDouble() * .7) * dy - 10)],
        ];
        for (var r = 0; r + 1 < rows; r++) {
          for (var c = 0; c + 1 < cols; c++) {
            final a = at[r][c], b = at[r][c + 1], d = at[r + 1][c], e = at[r + 1][c + 1];
            _poly(line, [d, a, b], close: false);
            final cut = rnd.nextInt(3);
            if (cut == 0) _poly(line, [a, e], close: false);
            if (cut == 1) _poly(line, [b, d], close: false);
            if (rnd.nextInt(4) == 0) _poly(fill, cut == 1 ? [a, b, d] : [a, b, e]);
          }
        }
        return 2;
    }
  }
}
