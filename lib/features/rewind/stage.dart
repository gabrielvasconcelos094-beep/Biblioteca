import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';

const paper = Color(0xFFFFFBF3);
const night = Color(0xFF231A12);
const gold = Color(0xFFFFCB45);

/// O palco de um quadro da retrospectiva: 360 de largura, a altura que a tela
/// tiver, e o relógio da entrada em segundos.
class Stage extends InheritedWidget {
  /// Segundos desde que o quadro entrou; [end] = tudo no lugar.
  final Animation<double> clock;

  /// Movimento que não termina (as capas da abertura), em segundos.
  final Animation<double> drift;
  final EdgeInsets insets;

  /// Cor do texto e a que chama atenção.
  final Color ink, pop;
  const Stage({super.key, required this.clock, required this.drift, required this.insets, required this.ink, required this.pop, required super.child});

  static const width = 360.0;
  static const end = 4.0;
  static Stage of(BuildContext c) => c.dependOnInheritedWidgetOfExactType<Stage>()!;

  Color get soft => ink.withValues(alpha: .8);

  @override
  bool updateShouldNotify(Stage o) => o.clock != clock || o.drift != drift || o.insets != insets || o.ink != ink || o.pop != pop;
}

/// Andamento de 0 a 1 de um trecho da entrada.
double beat(double t, double from, double dur, [Curve curve = Curves.easeOutCubic]) => curve.transform(((t - from) / dur).clamp(0.0, 1.0));

/// Reconstrói com o relógio do quadro.
class Beat extends StatelessWidget {
  final double from, dur;
  final Curve curve;
  final Widget? child;
  final Widget Function(BuildContext, double, Widget?) builder;
  const Beat({super.key, this.from = 0, this.dur = .7, this.curve = Curves.easeOutCubic, this.child, required this.builder});
  @override
  Widget build(BuildContext context) {
    final clock = Stage.of(context).clock;
    return AnimatedBuilder(animation: clock, child: child, builder: (c, w) => builder(c, beat(clock.value, from, dur, curve), w));
  }
}

/// Aparece vindo de [shift] (em pontos), com o tamanho [scale] no começo.
class Enter extends StatelessWidget {
  final double from, dur, scale, turn;
  final Offset shift;
  final Curve curve;
  final Widget child;
  const Enter({super.key, this.from = 0, this.dur = .6, this.shift = const Offset(0, 22), this.scale = 1, this.turn = 0, this.curve = Curves.easeOutCubic, required this.child});
  @override
  Widget build(BuildContext context) => Beat(
        from: from,
        dur: dur,
        curve: curve,
        child: child,
        builder: (_, v, w) => Opacity(
          opacity: v.clamp(0.0, 1.0),
          child: Transform(
            alignment: Alignment.center,
            transform: Matrix4.translationValues(shift.dx * (1 - v), shift.dy * (1 - v), 0)
              ..rotateZ(turn * (1 - v))
              ..scaleByDouble(scale + (1 - scale) * v, scale + (1 - scale) * v, 1, 1),
            child: w,
          ),
        ),
      );
}

/// Número que sobe até o valor.
class CountUp extends StatelessWidget {
  final int value;
  final double from, dur;
  final String Function(int) text;
  final TextStyle style;
  final TextAlign? align;
  const CountUp(this.value, {super.key, required this.text, required this.style, this.from = .2, this.dur = 1.3, this.align});
  @override
  Widget build(BuildContext context) => Beat(
        from: from,
        dur: dur,
        builder: (_, v, _) => Text(text((value * v).round()), semanticsLabel: text(value), textAlign: align, style: style),
      );
}

/// Margens do quadro: longe dos comandos e das bordas.
class Inside extends StatelessWidget {
  final Widget child;
  final double side;
  const Inside({super.key, required this.child, this.side = 26});
  @override
  Widget build(BuildContext context) {
    final i = Stage.of(context).insets;
    return Padding(padding: EdgeInsets.fromLTRB(side, i.top, side, i.bottom), child: child);
  }
}

/// Título do quadro.
class Headline extends StatelessWidget {
  final String text;
  final double size, from;
  final Color? color;
  const Headline(this.text, {super.key, this.size = 38, this.from = .1, this.color});
  @override
  Widget build(BuildContext context) => Enter(
        from: from,
        child: Fit(child: Text(text, maxLines: 1, style: context.display(TextStyle(fontSize: size, height: 1.2, fontWeight: FontWeight.w700, letterSpacing: -.5, color: color ?? Stage.of(context).ink)))),
      );
}

class Say extends StatelessWidget {
  final String text;
  final double size, from;
  final TextAlign? align;
  final bool strong;
  const Say(this.text, {super.key, this.size = 17, this.from = .5, this.align, this.strong = false});
  @override
  Widget build(BuildContext context) {
    final s = Stage.of(context);
    return Enter(
      from: from,
      shift: const Offset(0, 10),
      child: Text(text, textAlign: align, style: TextStyle(fontSize: size, height: 1.38, color: strong ? s.ink : s.soft, fontWeight: strong ? FontWeight.w600 : null)),
    );
  }
}

/// Palavra ou número que encolhe para caber na largura, em vez de quebrar.
class Fit extends StatelessWidget {
  final Widget child;
  final Alignment align;
  const Fit({super.key, required this.child, this.align = Alignment.centerLeft});
  @override
  Widget build(BuildContext context) => FittedBox(fit: BoxFit.scaleDown, alignment: align, child: child);
}

/// Capa com sombra.
class Cover extends StatelessWidget {
  final BookRow book;
  final double width;
  const Cover(this.book, this.width, {super.key});
  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(width * .045),
          boxShadow: [BoxShadow(color: const Color(0x59000000), blurRadius: width * .13, offset: Offset(0, width * .055))],
        ),
        child: CoverImage(book, width: width, radius: width * .045),
      );
}

/// Papéis marmorizados, como os das guardas dos livros antigos.
class PaperMarble {
  final String name;
  final Color ground;
  final List<Color> veins;
  const PaperMarble(this.name, this.ground, this.veins);
}

const kMarbles = [
  PaperMarble('Coral', Color(0xFFB9361F), [Color(0xFFFFC857), Color(0xFFF5E9D3), Color(0xFF7A1C12)]),
  PaperMarble('Azul', Color(0xFF1D3F8F), [Color(0xFF8FC1F2), Color(0xFFF5E9D3), Color(0xFF0F2459)]),
  PaperMarble('Verde', Color(0xFF14614D), [Color(0xFF9BD3A9), Color(0xFFFFD98A), Color(0xFF093C30)]),
  PaperMarble('Ameixa', Color(0xFF5B2167), [Color(0xFFF2A3B8), Color(0xFFF7D9A8), Color(0xFF361040)]),
  PaperMarble('Ocre', Color(0xFFA65E0E), [Color(0xFFFFDC8C), Color(0xFFFBF0DA), Color(0xFF6B3706)]),
  PaperMarble('Petróleo', Color(0xFF0B5564), [Color(0xFFF7A072), Color(0xFFCDEBE6), Color(0xFF053541)]),
  PaperMarble('Rosa', Color(0xFFAF3560), [Color(0xFFFFC4CF), Color(0xFFFFE7B8), Color(0xFF751A3C)]),
  PaperMarble('Grafite', Color(0xFF2B2B33), [Color(0xFFC8A96A), Color(0xFF6C7280), Color(0xFF15151A)]),
];

/// O papel de cada ano: muda de um para o outro, e é sempre o mesmo.
PaperMarble marbleOf(int year) => kMarbles[year % kMarbles.length];

/// O desenho "pente": veios de tinta puxados para baixo e para cima.
class MarblePainter extends CustomPainter {
  final PaperMarble m;

  /// 0 = tinta em faixas retas; 1 = penteada.
  final double comb;
  const MarblePainter(this.m, [this.comb = 1]);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = m.ground);
    const tooth = 30.0, gap = 8.5;
    final r = math.Random(5);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    var i = 0;
    for (var y = -60.0; y < size.height + 60; y += gap, i++) {
      final c = m.veins[const [0, 2, 1, 2, 0, 2, 2, 1][i % 8] % m.veins.length];
      paint
        ..color = c.withValues(alpha: .82)
        ..strokeWidth = const [3.4, 2.2, 1.6, 4.2, 2.0, 1.4, 3.0, 2.4][i % 8] * (.85 + r.nextDouble() * .3);
      final path = Path();
      final wob = r.nextDouble() * 6;
      for (var x = -tooth; x <= size.width + tooth; x += 3) {
        // Dente de serra arredondado: desce num dente, sobe no outro.
        final u = x / tooth;
        final f = (u - u.floor()) * 2 - 1;
        final tri = 1 - f.abs();
        final a = 30 * math.pow(tri, 1.6) * (u.floor().isEven ? 1 : -.75);
        final yy = y + comb * (a + math.sin(x / 47 + i * .35) * 4) + math.sin(x / 90 + wob) * 3;
        x == -tooth ? path.moveTo(x, yy) : path.lineTo(x, yy);
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(MarblePainter o) => o.m != m || o.comb != comb;
}

/// Traço de marca-texto atrás de um trecho, que corre da esquerda para a direita.
class MarkerPainter extends CustomPainter {
  final Color color;
  final double sweep;
  final int seed;
  const MarkerPainter(this.color, this.sweep, this.seed);
  @override
  void paint(Canvas canvas, Size size) {
    if (sweep <= 0) return;
    final r = math.Random(seed);
    final w = (size.width + 4) * sweep, h = size.height;
    final a = h * (.18 + r.nextDouble() * .06), b = h * (.90 + r.nextDouble() * .06), tilt = (r.nextDouble() - .5) * 4;
    final p = Path()
      ..moveTo(-2, a + tilt)
      ..quadraticBezierTo(w / 2, a - 2, w - 2, a - tilt)
      ..lineTo(w - 1, b - tilt)
      ..quadraticBezierTo(w / 2, b + 2, -1, b + tilt)
      ..close();
    canvas.drawPath(p, Paint()..color = color);
  }

  @override
  bool shouldRepaint(MarkerPainter o) => o.sweep != sweep || o.color != color;
}

/// Contorno tracejado: a vaga de um livro.
class DashedSlot extends CustomPainter {
  final Color color;
  final double radius;
  const DashedSlot(this.color, [this.radius = 4]);
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..addRRect(RRect.fromRectAndRadius((Offset.zero & size).deflate(.8), Radius.circular(radius)));
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    for (final m in path.computeMetrics()) {
      final n = (m.length / 7).round();
      for (var i = 0; i < n; i++) {
        canvas.drawPath(m.extractPath(i * m.length / n, (i + .55) * m.length / n), paint);
      }
    }
  }

  @override
  bool shouldRepaint(DashedSlot o) => o.color != color;
}
