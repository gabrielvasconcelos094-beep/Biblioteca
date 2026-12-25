import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import 'theme.dart';

/// As estrelas da nota: um desenho só em todo o app, de pontas arredondadas, com
/// ouro que clareia no alto. A vazia é o contorno da mesma estrela.

/// O caminho da estrela num quadrado de lado 1.
final Path _unit = () {
  const outer = .515, inner = .275;
  final pts = [
    for (var i = 0; i < 10; i++)
      Offset(.5, .5 + .035) + Offset.fromDirection(-math.pi / 2 + i * math.pi / 5, i.isEven ? outer : inner),
  ];
  final path = Path();
  for (var i = 0; i < 10; i++) {
    final at = pts[i], before = pts[(i + 9) % 10], after = pts[(i + 1) % 10];
    // As pontas de fora bem redondas; os cantos de dentro, só amaciados.
    final k = i.isEven ? .34 : .2;
    final a = Offset.lerp(at, before, k)!, b = Offset.lerp(at, after, k)!;
    i == 0 ? path.moveTo(a.dx, a.dy) : path.lineTo(a.dx, a.dy);
    path.quadraticBezierTo(at.dx, at.dy, b.dx, b.dy);
  }
  return path..close();
}();

/// O brilho no alto, à esquerda.
final Path _shine = Path()
  ..moveTo(.30, .47)
  ..quadraticBezierTo(.40, .41, .455, .24)
  ..quadraticBezierTo(.475, .19, .50, .19)
  ..quadraticBezierTo(.49, .40, .30, .47)
  ..close();

/// As cores de uma estrela conforme o que há atrás dela.
class StarInk {
  /// Do alto ao pé.
  final List<Color> fill;
  final Color rim, hollow, outline;
  final bool shine;
  const StarInk._(this.fill, this.rim, this.hollow, this.outline, {this.shine = true});

  /// Sobre a capa e nos temas escuros.
  static const onDark = StarInk._(
      [Color(0xFFFFEBA6), Color(0xFFF7C93B), Color(0xFFE59E17)], Color(0x59825000), Color(0x1FFFFFFF), Color(0x80FFFFFF));

  /// Sobre o papel: o mesmo ouro, com a borda que o separa do creme.
  static const onPaper = StarInk._(
      [Color(0xFFFFDC7A), Color(0xFFF2B72A), Color(0xFFD48806)], Color(0xFFA86A00), Color(0x14A86A00), Color(0xB3A8803A));

  /// Pequena, sobre o papel: escura o bastante para se ler.
  static const smallOnPaper = StarInk._([Color(0xFFD9A010), Color(0xFFB97F00)], Color(0x00000000), Color(0x00000000), Color(0xFFB97F00), shine: false);
  static const smallOnDark = StarInk._([Color(0xFFFFDB70), Color(0xFFF0B22A)], Color(0x00000000), Color(0x00000000), Color(0xCCF3C11D), shine: false);

  /// De uma cor só, a do cartaz em que está.
  StarInk.flat(Color c) : this._([c, c], const Color(0x00000000), const Color(0x00000000), c, shine: false);
}

/// Desenha uma estrela de lado [size] em [at], cheia até [part] (0 a 1).
void paintStar(Canvas canvas, Offset at, double size, double part, StarInk ink) {
  canvas.save();
  canvas.translate(at.dx, at.dy);
  canvas.scale(size);
  final thin = (size < 20 ? 1.1 : 1.5) / size;
  if (part < 1) {
    canvas.drawPath(_unit, Paint()..color = ink.hollow);
    canvas.drawPath(
        _unit,
        Paint()
          ..color = ink.outline
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = thin);
  }
  if (part > 0) {
    if (part < 1) canvas.clipRect(Rect.fromLTRB(-1, -1, part, 2));
    canvas.drawPath(
        _unit,
        Paint()
          ..shader = LinearGradient(begin: const Alignment(-.35, -1), end: const Alignment(.35, 1), colors: ink.fill)
              .createShader(const Rect.fromLTWH(0, 0, 1, 1)));
    if (ink.rim.a > 0) {
      canvas.drawPath(
          _unit,
          Paint()
            ..color = ink.rim
            ..style = PaintingStyle.stroke
            ..strokeJoin = StrokeJoin.round
            ..strokeWidth = thin * .75);
    }
    if (ink.shine) canvas.drawPath(_shine, Paint()..color = const Color(0x8CFFFFFF));
  }
  canvas.restore();
}

/// Uma estrela só, no lugar de um ícone.
class StarGlyph extends StatelessWidget {
  final double size, part;

  /// Nulo = o ouro do app.
  final Color? color;
  const StarGlyph({super.key, this.size = 16, this.part = 1, this.color});
  @override
  Widget build(BuildContext context) => CustomPaint(
      size: Size.square(size),
      painter: _RowPainter(part, 1, color != null ? StarInk.flat(color!) : (context.pal.dark ? StarInk.smallOnDark : StarInk.smallOnPaper)));
}

/// Nota em estrelas pequenas, só leitura.
class MiniStars extends StatelessWidget {
  final double value, size;

  /// Nulo = o ouro do app.
  final Color? color;
  const MiniStars(this.value, {super.key, this.size = 13, this.color});
  @override
  Widget build(BuildContext context) => CustomPaint(
      size: Size(size * 5, size),
      painter: _RowPainter(value, 5, color != null ? StarInk.flat(color!) : (context.pal.dark ? StarInk.smallOnDark : StarInk.smallOnPaper)));
}

/// Quanto da estrela [i] (a partir de 1) está cheio na nota [v]: nada, meia ou toda.
double _part(double v, int i) => v >= i ? 1 : (v >= i - .5 ? .5 : 0);

class _RowPainter extends CustomPainter {
  final double value;
  final int count;
  final StarInk ink;
  const _RowPainter(this.value, this.count, this.ink);
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width / count;
    for (var i = 0; i < count; i++) {
      paintStar(canvas, Offset(i * w + w * .03, (size.height - w * .94) / 2), w * .94, _part(value, i + 1), ink);
    }
  }

  @override
  bool shouldRepaint(_RowPainter old) => old.value != value || old.ink != ink || old.count != count;
}

/// Uma faísca que sai da estrela.
class _Spark {
  final Offset from, to;
  final double born, life, size, spin;
  final Color color;
  const _Spark(this.from, this.to, this.born, this.life, this.size, this.spin, this.color);
}

/// A nota de meia em meia estrela. Toque numa estrela (metade esquerda = meia) ou
/// arraste o dedo sobre elas; tocar de novo na mesma nota tira a nota. Enquanto o
/// dedo passa, a estrela debaixo dele cresce; ao dar a nota, elas saltam em onda,
/// com faíscas, e as cinco juntas fazem festa. Com as animações do sistema
/// desligadas, só o desenho muda. No leitor de tela é um controle de ajustar.
class StarRating extends StatefulWidget {
  final double? value;
  final ValueChanged<double?>? onChanged;
  final double size;

  /// Sobre a capa ou outro fundo escuro; nulo = conforme o tema.
  final bool? onDark;
  const StarRating({super.key, required this.value, this.onChanged, this.size = 28, this.onDark});
  @override
  State<StarRating> createState() => StarRatingState();
}

@visibleForTesting
class StarRatingState extends State<StarRating> with SingleTickerProviderStateMixin {
  /// A nota sob o dedo, enquanto ele arrasta (0 = sem nota).
  double? _drag;

  /// A nota que se acabou de dar, até ela voltar guardada (0 = sem nota).
  double? _given;

  late final Ticker _ticker;
  final _frame = _Frame();
  final _rnd = math.Random();
  Duration _last = Duration.zero;

  /// O dedo está nas estrelas?
  bool _held = false;

  /// A nota que se vê: a do dedo, ou a guardada.
  @visibleForTesting
  double get shown => _drag ?? _given ?? widget.value ?? 0;

  /// Ainda há algo se mexendo?
  @visibleForTesting
  bool get moving => _ticker.isActive;

  bool get _still => MediaQuery.disableAnimationsOf(context);

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
  }

  @override
  void didUpdateWidget(StarRating oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) _given = null;
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  void _wake() {
    if (_still || _ticker.isActive) return;
    _last = Duration.zero;
    unawaited(_ticker.start());
  }

  void _tick(Duration t) {
    final dt = math.min((t - _last).inMicroseconds / 1e6, .05);
    _last = t;
    if (!_frame.step(dt, held: _held)) return;
    _ticker.stop();
    // Se não foi guardada, volta a valer a que está.
    if (_given != null) setState(() => _given = null);
  }

  /// O dedo em [dx].
  void _hold(double dx) {
    if (_still) return;
    _held = true;
    _frame.finger = dx;
    _wake();
  }

  void _release() => _held = false;

  /// Faíscas em volta da estrela [i] (a partir de 1).
  void _sparkle(int i, int n, {double reach = 1, double delay = 0}) {
    final s = widget.size, c = Offset((i - .5) * s, s * .5);
    final turn = _rnd.nextDouble() * math.pi;
    for (var k = 0; k < n; k++) {
      final dir = Offset.fromDirection(turn + (k + _rnd.nextDouble() * .5) * 2 * math.pi / n);
      final far = s * reach * (.72 + _rnd.nextDouble() * .5);
      _frame.sparks.add(_Spark(c + dir * s * .38, c + dir * far, _frame.now + delay, .42 + _rnd.nextDouble() * .22, s * (.07 + _rnd.nextDouble() * .07),
          _rnd.nextDouble() * 1.4 - .7, const [Color(0xFFFFE08A), Color(0xFFF7C93B), Color(0xFFE59E17)][k % 3]));
    }
  }

  void _celebrate(double from, double to) {
    if (_still) return;
    final last = to.ceil();
    _frame.lit = from.ceil();
    setState(() => _given = to);
    for (var i = 1; i <= 5; i++) {
      // Quem ganhou nota salta, um depois do outro; quem perdeu encolhe e volta.
      _frame.pops[i - 1] = i <= last ? (_frame.now + (i - 1) * .055, 1) : (i <= from.ceil() ? (_frame.now, -1) : null);
    }
    if (to == 5) {
      for (var i = 1; i <= 5; i++) {
        _sparkle(i, 6, reach: 1.15, delay: .12 + (i - 1) * .055);
      }
    } else if (to > 0) {
      _sparkle(last, 8, delay: (last - 1) * .055);
    }
    _wake();
  }

  /// A nota no ponto [dx]; antes da primeira estrela, nenhuma.
  double _at(double dx) => dx <= 0 ? 0 : ((dx / widget.size * 2).floor() + 1).clamp(1, 10) / 2;

  static String _say(double v) => v == 0 ? 'sem nota' : '${v == v.roundToDouble() ? '${v.round()}' : '$v'.replaceAll('.', ',')} de 5';

  @override
  Widget build(BuildContext context) {
    final set = widget.onChanged;
    final v = shown;
    void put(double x) {
      _celebrate(widget.value ?? 0, x);
      set!(x == 0 ? null : x);
    }

    final stars = CustomPaint(
      size: Size(widget.size * 5, widget.size),
      painter: _LivePainter(v, (widget.onDark ?? context.pal.dark) ? StarInk.onDark : StarInk.onPaper, _frame),
    );
    return Semantics(
      container: true,
      label: 'Nota',
      value: _say(v),
      increasedValue: set == null || v >= 5 ? null : _say(v + .5),
      decreasedValue: set == null || v <= 0 ? null : _say(v - .5),
      onIncrease: set == null || v >= 5 ? null : () => put(v + .5),
      onDecrease: set == null || v <= 0 ? null : () => put(v - .5),
      excludeSemantics: true,
      child: set == null
          ? stars
          : GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => _hold(d.localPosition.dx),
              onTapCancel: _release,
              onTapUp: (d) {
                _release();
                final x = _at(d.localPosition.dx), to = x == widget.value ? 0.0 : x;
                unawaited(to == 5 ? HapticFeedback.mediumImpact() : HapticFeedback.lightImpact());
                put(to);
              },
              onHorizontalDragUpdate: (d) {
                final x = _at(d.localPosition.dx);
                _hold(d.localPosition.dx);
                if (x == _drag) return;
                unawaited(HapticFeedback.selectionClick());
                // Ao ganhar mais uma meia estrela, uma faísca.
                if (!_still && x > shown) _sparkle(x.ceil(), 3, reach: .85);
                setState(() => _drag = x);
              },
              onHorizontalDragEnd: (_) {
                _release();
                if (_drag case final x?) {
                  if (x == 5) unawaited(HapticFeedback.mediumImpact());
                  put(x);
                }
                setState(() => _drag = null);
              },
              onHorizontalDragCancel: () {
                _release();
                setState(() => _drag = null);
              },
              child: stars,
            ),
    );
  }
}

/// O que se mexe nas estrelas neste instante.
class _Frame extends ChangeNotifier {
  double now = 0;

  /// Onde está o dedo e o quanto as estrelas já se ergueram para ele (0 a 1).
  double finger = 0, lift = 0;

  /// De cada estrela: quando começou o salto, e se é de alegria (1) ou de volta (-1).
  final List<(double, int)?> pops = List.filled(5, null);
  final List<_Spark> sparks = [];
  static const _pop = .46;

  /// Avança [dt] segundos; `true` quando não há mais nada a mexer.
  bool step(double dt, {required bool held}) {
    now += dt;
    final to = held ? 1.0 : 0.0;
    lift += (to - lift) * (1 - math.exp(-dt * 16));
    if ((lift - to).abs() < .01) lift = to;
    for (var i = 0; i < pops.length; i++) {
      if (pops[i] case (final at, _) when now > at + _pop) pops[i] = null;
    }
    sparks.removeWhere((x) => now > x.born + x.life);
    notifyListeners();
    // Dedo parado: nada a desenhar até ele se mover ou sair.
    return lift == to && sparks.isEmpty && pops.every((x) => x == null);
  }

  /// Tamanho, giro e subida da estrela [i] (a partir de 0), de lado [size].
  (double, double, double) pose(int i, double size) {
    var scale = 1.0, turn = 0.0, up = 0.0;
    if (lift > 0) {
      final d = (finger / size - (i + .5)).abs(), near = math.exp(-d * d * 1.3) * lift;
      scale += .3 * near;
      up += .13 * near;
    }
    if (pops[i] case (final at, final kind) when now >= at) {
      final t = ((now - at) / _pop).clamp(0.0, 1.0);
      // Um salto que passa do ponto e assenta.
      final swing = math.sin(t * math.pi * 2) * math.pow(1 - t, 1.4);
      if (kind > 0) {
        scale += .42 * swing;
        turn = .3 * swing;
        up += .18 * math.max(0, swing);
      } else {
        scale -= .3 * math.sin(t * math.pi) * (1 - t);
      }
    }
    return (scale, turn, up);
  }

  /// Quantas já estavam acesas antes desta nota.
  int lit = 0;

  /// Uma estrela que vai acender espera a onda chegar.
  bool waits(int i) => i >= lit && switch (pops[i]) { (final at, final kind) => kind > 0 && now < at, null => false };
}

class _LivePainter extends CustomPainter {
  final double value;
  final StarInk ink;
  final _Frame frame;
  _LivePainter(this.value, this.ink, this.frame) : super(repaint: frame);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.height, side = s * .94;
    // A maior por cima das vizinhas.
    final order = [0, 1, 2, 3, 4]..sort((a, b) => frame.pose(a, s).$1.compareTo(frame.pose(b, s).$1));
    for (final i in order) {
      final (scale, turn, up) = frame.pose(i, s);
      canvas.save();
      canvas.translate((i + .5) * s, s / 2 - up * s);
      canvas.rotate(turn);
      canvas.scale(scale);
      paintStar(canvas, Offset(-side / 2, -side / 2), side, frame.waits(i) ? 0 : _part(value, i + 1), ink);
      canvas.restore();
    }
    for (final x in frame.sparks) {
      final t = (frame.now - x.born) / x.life;
      if (t < 0 || t > 1) continue;
      final at = Offset.lerp(x.from, x.to, Curves.easeOutCubic.transform(t))! + Offset(0, s * .16 * t * t);
      final r = x.size * (t < .25 ? .5 + t * 2 : 1 - (t - .25) / .75 * .8);
      canvas.save();
      canvas.translate(at.dx, at.dy);
      canvas.rotate(x.spin * t);
      canvas.drawPath(_glint(r), Paint()..color = x.color.withValues(alpha: 1 - t * t));
      canvas.restore();
    }
  }

  /// Um lampejo de quatro pontas.
  static Path _glint(double r) {
    final p = Path()..moveTo(0, -r * 1.5);
    for (final o in [Offset(r * 1.1, 0), Offset(0, r * 1.5), Offset(-r * 1.1, 0), Offset(0, -r * 1.5)]) {
      p.quadraticBezierTo(0, 0, o.dx, o.dy);
    }
    return p..close();
  }

  @override
  bool shouldRepaint(_LivePainter old) => old.value != value || old.ink != ink || old.frame != frame;
}
