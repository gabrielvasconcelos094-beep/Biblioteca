import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../domain/epochs.dart';

/// As cores de uma época: o céu (fundo do quadro), a terra onde ficam os textos, a
/// pedra do monumento, o lado dela que pega luz, e o astro.
typedef EpochInk = ({Color sky, Color soil, Color stone, Color lit, Color star});

EpochInk epochInk(Epoch e) {
  const c = Color.new;
  return switch (e) {
    Epoch.tablets => (sky: c(0xFFC4632D), soil: c(0xFF4A2110), stone: c(0xFF7E3A1A), lit: c(0xFFE8A35A), star: c(0xFFFFE0A3)),
    Epoch.philosophers => (sky: c(0xFF1F6E8C), soil: c(0xFF153B3A), stone: c(0xFFC9B892), lit: c(0xFFF7ECD2), star: c(0xFFFFD98A)),
    Epoch.wall => (sky: c(0xFF9C3B2E), soil: c(0xFF2F1A1C), stone: c(0xFF6B4A3A), lit: c(0xFFD9A777), star: c(0xFFFFCF7A)),
    Epoch.rome => (sky: c(0xFF7B2437), soil: c(0xFF35141E), stone: c(0xFFB9805C), lit: c(0xFFF0C79A), star: c(0xFFFFDDA6)),
    Epoch.wisdom => (sky: c(0xFF163A5F), soil: c(0xFF0C1F35), stone: c(0xFF2F7F86), lit: c(0xFFE7C873), star: c(0xFFFFF0C2)),
    Epoch.cathedrals => (sky: c(0xFF3B2A5C), soil: c(0xFF1C1430), stone: c(0xFF6E5B93), lit: c(0xFFB9A6D8), star: c(0xFFFFD27A)),
    Epoch.renaissance => (sky: c(0xFF1C6A63), soil: c(0xFF0D3640), stone: c(0xFF6B3A1F), lit: c(0xFFFBF0D9), star: c(0xFFFFD77D)),
    Epoch.baroque => (sky: c(0xFF7A4A18), soil: c(0xFF33200E), stone: c(0xFFE9D3A8), lit: c(0xFFFFF3D6), star: c(0xFFFFC76B)),
    Epoch.enlightenment => (sky: c(0xFF2E5FA3), soil: c(0xFF1B2F57), stone: c(0xFFD9C7A3), lit: c(0xFFFFE9B8), star: c(0xFFFFD86B)),
    Epoch.revolutions => (sky: c(0xFF6B2A2A), soil: c(0xFF2A1414), stone: c(0xFF1E1A22), lit: c(0xFFE0B87A), star: c(0xFFFFD9A8)),
    Epoch.steam => (sky: c(0xFF4B4F63), soil: c(0xFF1F2230), stone: c(0xFF2C3042), lit: c(0xFFF2C46B), star: c(0xFFFFE7B0)),
    Epoch.belleEpoque => (sky: c(0xFF0F6B72), soil: c(0xFF0B353D), stone: c(0xFF14545B), lit: c(0xFFFFF4DA), star: c(0xFFFFB871)),
    Epoch.modernists => (sky: c(0xFF1F2A4D), soil: c(0xFF10162B), stone: c(0xFF3A4A7D), lit: c(0xFFFFCB5C), star: c(0xFFF2E6C8)),
    Epoch.space => (sky: c(0xFF231A4A), soil: c(0xFF110C29), stone: c(0xFFE9E4F5), lit: c(0xFFFF8A5C), star: c(0xFFFFF1C9)),
    Epoch.millennium => (sky: c(0xFF5A1F66), soil: c(0xFF260D2E), stone: c(0xFF7D3A8C), lit: c(0xFFFFC46B), star: c(0xFFFFE3F2)),
    Epoch.screens => (sky: c(0xFF0E4C5E), soil: c(0xFF0A2430), stone: c(0xFF11303C), lit: c(0xFFF4EFE2), star: c(0xFF9BE7E0)),
  };
}

/// A paisagem de uma época: astro, colinas ao fundo e o monumento que a lembra, sobre a
/// linha do chão. [t] vai de 0 a 1: o astro sobe, e o monumento se ergue da terra.
class EpochPainter extends CustomPainter {
  final Epoch epoch;
  final double t;
  const EpochPainter(this.epoch, this.t);

  /// O desenho é feito numa caixa de 360 por 200, com o chão embaixo.
  static const w = 360.0, h = 200.0;

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / w;
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..translate(0, size.height)
      ..scale(k)
      ..translate(0, -h);
    final c = epochInk(epoch), p = _Pen(canvas, c);
    final up = Curves.easeOutCubic.transform((t * 1.6).clamp(0, 1).toDouble());
    // O astro, com o halo.
    final night = switch (epoch) { Epoch.wisdom || Epoch.cathedrals || Epoch.modernists || Epoch.space || Epoch.millennium || Epoch.screens => true, _ => false };
    final sun = Offset(night ? 292 : 274, ui.lerpDouble(150, night ? 34 : 58, up)!), r = night ? 17.0 : 34.0;
    if (night) {
      final rnd = math.Random(epoch.index);
      for (var i = 0; i < 46; i++) {
        canvas.drawCircle(Offset(rnd.nextDouble() * w, rnd.nextDouble() * 130 - 30), .5 + rnd.nextDouble() * .9, Paint()..color = c.star.withValues(alpha: (.35 + rnd.nextDouble() * .5) * up));
      }
    }
    canvas
      ..drawCircle(sun, r * 2.5, Paint()..color = c.star.withValues(alpha: .08))
      ..drawCircle(sun, r * 1.6, Paint()..color = c.star.withValues(alpha: .13))
      ..drawCircle(sun, r, Paint()..color = c.star);
    // Colinas ao longe, exceto onde o fundo é mar ou cidade.
    if (!const [Epoch.renaissance, Epoch.modernists, Epoch.millennium, Epoch.screens, Epoch.belleEpoque].contains(epoch)) {
      p.hills(Color.lerp(c.sky, c.soil, .35)!, 158, 20, 0);
      p.hills(Color.lerp(c.sky, c.soil, .62)!, 180, 13, 2);
    }
    canvas
      ..save()
      ..clipRect(const Rect.fromLTRB(0, -200, w, h))
      ..translate(0, (1 - Curves.easeOutCubic.transform(((t - .15) / .85).clamp(0, 1).toDouble())) * 190);
    switch (epoch) {
      case Epoch.tablets:
        p.pyramid(118, 128, 190);
        p.pyramid(226, 78, 118);
        p.pyramid(38, 52, 84);
      case Epoch.philosophers:
        p.temple();
      case Epoch.wall:
        p.greatWall();
      case Epoch.rome:
        p.aqueduct();
      case Epoch.wisdom:
        p.domes();
      case Epoch.cathedrals:
        p.cathedral();
      case Epoch.renaissance:
        p.caravel();
      case Epoch.baroque:
        p.windmill(112, 1, t);
        p.windmill(214, .66, t + .2);
        p.windmill(28, .5, t + .5);
      case Epoch.enlightenment:
        p.balloon();
      case Epoch.revolutions:
        p.train();
      case Epoch.steam:
        p.tower();
      case Epoch.belleEpoque:
        p.flight();
      case Epoch.modernists:
        p.deco();
      case Epoch.space:
        p.rocket();
      case Epoch.millennium:
        p.city();
      case Epoch.screens:
        p.reader();
    }
    canvas
      ..restore()
      ..restore();
  }

  @override
  bool shouldRepaint(EpochPainter o) => o.t != t || o.epoch != epoch;
}

class _Pen {
  final Canvas g;
  final EpochInk c;
  _Pen(this.g, this.c);
  static const h = EpochPainter.h, w = EpochPainter.w;

  Paint _f(Color x) => Paint()..color = x;
  Paint _s(Color x, double width) => Paint()
    ..color = x
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  void box(double l, double t, double r, double b, Color x) => g.drawRect(Rect.fromLTRB(l, t, r, b), _f(x));
  void poly(List<(double, double)> pts, Color x) => g.drawPath(Path()..addPolygon([for (final (a, b) in pts) Offset(a, b)], true), _f(x));

  /// Um vão de arco: reto embaixo, redondo em cima.
  void arch(double l, double t, double r, double b, Color x) {
    final wide = r - l;
    g.drawRRect(RRect.fromRectAndCorners(Rect.fromLTRB(l, t, r, b), topLeft: Radius.circular(wide / 2), topRight: Radius.circular(wide / 2)), _f(x));
  }

  /// O gótico: dois arcos que se encontram em ponta.
  void lancet(double l, double t, double r, double b, Color x) {
    final m = (l + r) / 2, s = t + (r - l) * .9;
    g.drawPath(
        Path()
          ..moveTo(l, b)
          ..lineTo(l, s)
          ..quadraticBezierTo(l, t + 2, m, t)
          ..quadraticBezierTo(r, t + 2, r, s)
          ..lineTo(r, b)
          ..close(),
        _f(x));
  }

  void hills(Color x, double y, double wave, double shift) {
    final p = Path()..moveTo(0, h);
    for (var i = 0.0; i <= w; i += 6) {
      p.lineTo(i, y - math.sin(i / 52 + shift) * wave - math.sin(i / 23 + shift * 3) * wave * .25);
    }
    g.drawPath(
        p
          ..lineTo(w, h)
          ..close(),
        _f(x));
  }

  void pyramid(double x, double tall, double wide) {
    final top = (x, h - tall), foot = x + wide * .12;
    poly([top, (x - wide / 2, h), (foot, h)], c.lit);
    poly([top, (foot, h), (x + wide / 2, h)], c.stone);
    for (var i = 1; i < 7; i++) {
      final f = i / 7;
      g.drawLine(Offset(x - wide / 2 * f, h - tall * (1 - f)), Offset(x + (foot - x) * f, h - tall * (1 - f)), _s(c.stone.withValues(alpha: .25), 1));
    }
  }

  void temple() {
    // A colina onde ele fica.
    g.drawPath(Path()..moveTo(20, h)..quadraticBezierTo(60, 166, 96, 164)..lineTo(262, 164)..quadraticBezierTo(300, 168, 350, h)..close(), _f(Color.lerp(c.soil, c.sky, .25)!));
    for (final (i, l) in [(0, 84.0), (1, 90.0), (2, 96.0)]) {
      box(l, 164.0 - (i + 1) * 5, 360 - l - 2, 164.0 - i * 5, i.isEven ? c.stone : c.lit);
    }
    box(102, 84, 256, 149, Color.lerp(c.sky, c.soil, .7)!);
    for (var i = 0; i < 7; i++) {
      final x = 103 + i * 23.0;
      box(x, 84, x + 13, 149, c.lit);
      box(x + 8.5, 84, x + 13, 149, c.stone);
      box(x - 2, 80, x + 15, 85, c.lit);
      box(x - 2, 146, x + 15, 149, c.stone);
    }
    box(94, 70, 264, 80, c.lit);
    box(94, 77, 264, 80, c.stone);
    poly([(88, 70), (270, 70), (179, 34)], c.stone);
    poly([(110, 66), (248, 66), (179, 40)], c.lit);
  }

  void greatWall() {
    double y(double x) => 138 - math.sin(x / 60 + .5) * 34 - x * .1;
    final back = Path()..moveTo(-10, h);
    for (var x = -10.0; x <= 370; x += 5) {
      back.lineTo(x, y(x) + 26);
    }
    g.drawPath(back..lineTo(370, h)..close(), _f(Color.lerp(c.soil, c.sky, .22)!));
    final wall = Path();
    for (var x = -10.0; x <= 370; x += 5) {
      x < 0 ? wall.moveTo(x, y(x)) : wall.lineTo(x, y(x));
    }
    for (var x = 370.0; x >= -10; x -= 5) {
      wall.lineTo(x, y(x) + 30);
    }
    g.drawPath(wall..close(), _f(c.stone));
    for (var x = -8.0; x < 370; x += 9) {
      box(x, y(x) - 5, x + 5, y(x) + 3, c.lit);
    }
    for (var x = 0.0; x < 370; x += 5) {
      g.drawLine(Offset(x, y(x) + 3), Offset(x + 5, y(x + 5) + 3), _s(c.lit, 2));
    }
    for (final (x, k) in [(60.0, 1.0), (196.0, .82), (316.0, .66)]) {
      final top = y(x) - 34 * k, half = 21 * k;
      poly([(x - half, top), (x + half, top), (x + half * 1.18, y(x) + 34), (x - half * 1.18, y(x) + 34)], c.lit);
      poly([(x + half * .3, top), (x + half, top), (x + half * 1.18, y(x) + 34), (x + half * .3, y(x) + 34)], c.stone);
      for (var i = 0; i < 4; i++) {
        final l = x - half * 1.15 + i * half * .66;
        box(l, top - 7 * k, l + half * .36, top, c.lit);
      }
      arch(x - half * .62, top + 13 * k, x - half * .14, top + 27 * k, c.soil);
    }
  }

  void aqueduct() {
    void tier(double top, double bottom, double step, double gap) {
      box(-4, top, 364, bottom, c.lit);
      box(-4, top, 364, top + 5, c.stone);
      for (var x = -step / 2; x < 370; x += step) {
        arch(x + gap, top + 13, x + step - gap, bottom, c.sky);
        g.drawPath(Path()..addRect(Rect.fromLTRB(x + step - gap, top + 13 + step / 3, x + step - gap + 4, bottom)), _f(c.stone));
      }
    }

    tier(104, h, 72, 9);
    tier(58, 104, 36, 5);
    box(-4, 52, 364, 58, c.stone);
    // Os morros aparecem por baixo dos arcos.
    for (var x = -36.0; x < 370; x += 72) {
      g.save();
      g.clipRect(Rect.fromLTRB(x + 9, 160, x + 63, h));
      hills(Color.lerp(c.sky, c.soil, .55)!, 180, 9, 1);
      g.restore();
    }
  }

  void _dome(double x, double base, double r, double tall, Color body, Color shine) {
    g
      ..drawPath(
          Path()
            ..moveTo(x - r, base)
            ..cubicTo(x - r * 1.25, base - tall * .55, x - r * .35, base - tall * .8, x, base - tall)
            ..cubicTo(x + r * .35, base - tall * .8, x + r * 1.25, base - tall * .55, x + r, base)
            ..close(),
          _f(body))
      ..drawPath(
          Path()
            ..moveTo(x - r * .62, base)
            ..cubicTo(x - r * .85, base - tall * .5, x - r * .3, base - tall * .72, x - r * .06, base - tall * .9)
            ..cubicTo(x - r * .3, base - tall * .6, x - r * .45, base - tall * .4, x - r * .3, base)
            ..close(),
          _f(shine.withValues(alpha: .55)))
      ..drawLine(Offset(x, base - tall), Offset(x, base - tall - r * .45), _s(shine, 2))
      ..drawCircle(Offset(x, base - tall - r * .5), 2.6, _f(shine));
  }

  void domes() {
    final wall = Color.lerp(c.stone, c.soil, .45)!, shade = Color.lerp(c.stone, c.soil, .62)!;
    for (final x in [34.0, 326.0]) {
      box(x - 6, 72, x + 6, h, shade);
      box(x - 9, 100, x + 9, 105, c.lit);
      _dome(x, 72, 8, 20, c.stone, c.lit);
    }
    for (final x in [92.0, 268.0]) {
      box(x - 38, 142, x + 38, h, wall);
      _dome(x, 142, 27, 42, c.stone, c.lit);
      box(x - 30, 139, x + 30, 143, c.lit);
      for (final d in [-22.0, 0.0, 22.0]) {
        lancet(x + d - 7, 158, x + d + 7, h, c.lit.withValues(alpha: .85));
      }
    }
    box(126, 122, 234, h, shade);
    _dome(180, 116, 45, 76, c.stone, c.lit);
    box(130, 112, 230, 122, c.lit);
    lancet(156, 134, 204, h, c.lit);
    lancet(163, 143, 197, h, c.soil);
    for (final x in [134.0, 212.0]) {
      lancet(x, 138, x + 14, 164, c.lit.withValues(alpha: .85));
    }
  }

  void cathedral() {
    final dark = Color.lerp(c.stone, c.soil, .5)!;
    // Os arcobotantes.
    for (final s in [-1.0, 1.0]) {
      for (final (a, b) in [(74.0, 142.0), (96.0, 158.0)]) {
        g.drawPath(Path()..moveTo(180 + s * 48, b - 34)..quadraticBezierTo(180 + s * a, b - 30, 180 + s * (a + 14), h), _s(dark, 5));
      }
    }
    poly([(180, 62), (134, 104), (134, h), (226, h), (226, 104)], c.stone);
    for (final x in [116.0, 208.0]) {
      box(x, 62, x + 36, h, c.stone);
      box(x + 25, 62, x + 36, h, dark);
      poly([(x - 3, 63), (x + 39, 63), (x + 18, -4)], c.lit);
      poly([(x + 18, -4), (x + 39, 63), (x + 24, 63)], c.stone);
      g.drawLine(Offset(x + 18, -4), Offset(x + 18, -14), _s(c.lit, 2));
      for (final y in [74.0, 116.0]) {
        lancet(x + 8, y, x + 16, y + 28, c.star);
        lancet(x + 20, y, x + 28, y + 28, c.star);
      }
      box(x - 2, 106, x + 38, 110, c.lit);
    }
    // A rosácea.
    g
      ..drawCircle(const Offset(180, 119), 21, _f(c.lit))
      ..drawCircle(const Offset(180, 119), 18, _f(c.soil));
    for (var i = 0; i < 12; i++) {
      final a = i * math.pi / 6;
      g.drawCircle(Offset(180 + math.cos(a) * 12, 119 + math.sin(a) * 12), 3, _f(i.isEven ? c.star : const Color(0xFFE77E9B)));
    }
    g.drawCircle(const Offset(180, 119), 5.5, _f(c.star));
    lancet(161, 150, 199, h, c.lit);
    lancet(167, 159, 193, h, c.soil);
  }

  void caravel() {
    // A vela enche para a esquerda, e o mar é o próprio chão.
    void sail(double x, double top, double wide, double tall) {
      final p = Path()
        ..moveTo(x, top)
        ..lineTo(x + wide, top)
        ..quadraticBezierTo(x + wide * 1.3, top + tall * .55, x + wide, top + tall)
        ..quadraticBezierTo(x + wide * .5, top + tall * .84, x, top + tall)
        ..quadraticBezierTo(x + wide * .26, top + tall * .5, x, top)
        ..close();
      g
        ..drawPath(p, _f(c.lit))
        ..save()
        ..clipPath(p);
      g.drawPath(Path()..addRect(Rect.fromLTRB(x + wide * .84, top, x + wide * 1.4, top + tall)), _f(c.stone.withValues(alpha: .16)));
      final m = Offset(x + wide * .64, top + tall * .46), a = math.min(wide, tall) * .24;
      g
        ..drawLine(m.translate(-a, 0), m.translate(a, 0), Paint()..color = const Color(0xFFB5372B)..strokeWidth = a * .45)
        ..drawLine(m.translate(0, -a), m.translate(0, a), Paint()..color = const Color(0xFFB5372B)..strokeWidth = a * .45)
        ..restore();
    }

    for (final (x, top) in [(128.0, 22.0), (190.0, 4.0), (240.0, 44.0)]) {
      g.drawLine(Offset(x, top), Offset(x, 150), _s(c.stone, 4));
      poly([(x + 2, top), (x + 24, top + 6), (x + 2, top + 12)], const Color(0xFFD9573F));
    }
    sail(104, 40, 48, 44);
    sail(100, 90, 56, 40);
    sail(163, 24, 54, 42);
    sail(156, 72, 68, 54);
    poly([(243, 58), (243, 126), (282, 126)], c.lit);
    g.drawPath(
        Path()
          ..moveTo(70, 134)
          ..quadraticBezierTo(98, 150, 130, 148)
          ..lineTo(228, 148)
          ..lineTo(236, 128)
          ..lineTo(288, 124)
          ..quadraticBezierTo(282, 172, 250, 190)
          ..lineTo(112, 190)
          ..quadraticBezierTo(84, 172, 70, 134)
          ..close(),
        _f(c.stone));
    g
      ..drawLine(const Offset(92, 156), const Offset(272, 156), _s(c.star.withValues(alpha: .8), 2.5))
      ..drawLine(const Offset(70, 134), const Offset(38, 116), _s(c.stone, 4));
    for (var i = 0; i < 6; i++) {
      g.drawCircle(Offset(124 + i * 23, 167), 3.4, _f(c.star));
    }
    for (final (y, amp, s, x) in [(172.0, 5.0, 0.0, Color.lerp(c.soil, c.sky, .55)!), (182.0, 5.0, 1.6, Color.lerp(c.soil, c.sky, .28)!), (193.0, 4.0, 3.1, c.soil)]) {
      final p = Path()..moveTo(0, h + 2);
      for (var i = 0.0; i <= w; i += 4) {
        p.lineTo(i, y + math.sin(i / 17 + s) * amp);
      }
      g.drawPath(p..lineTo(w, h + 2)..close(), _f(x));
    }
  }

  void windmill(double x, double k, double t) {
    g
      ..save()
      ..translate(x, h)
      ..scale(k);
    poly([(-23, 0), (23, 0), (16, -84), (-16, -84)], c.stone);
    poly([(6, 0), (23, 0), (16, -84), (5, -84)], Color.lerp(c.stone, c.soil, .3)!);
    g.drawPath(Path()..moveTo(-19, -83)..quadraticBezierTo(0, -122, 19, -83)..close(), _f(c.soil));
    arch(-7, -24, 7, 0, c.soil);
    arch(-4, -58, 4, -46, c.soil);
    g
      ..translate(0, -92)
      ..rotate(.5 + t * 1.4);
    for (var i = 0; i < 4; i++) {
      g
        ..rotate(math.pi / 2)
        ..drawLine(Offset.zero, const Offset(0, -66), _s(c.soil, 3));
      box(1.5, -64, 15, -16, c.lit.withValues(alpha: .92));
      for (var y = -56.0; y < -16; y += 10) {
        g.drawLine(Offset(1.5, y), Offset(15, y), _s(c.soil.withValues(alpha: .5), 1));
      }
    }
    g
      ..drawCircle(Offset.zero, 4.5, _f(c.soil))
      ..restore();
  }

  void balloon() {
    // O palácio embaixo, pequeno: quem manda no quadro é o balão.
    box(196, 158, 344, h, c.stone);
    box(196, 158, 344, 162, c.lit);
    box(246, 144, 294, h, c.lit);
    poly([(242, 144), (298, 144), (270, 126)], c.stone);
    for (var x = 204.0; x < 340; x += 14) {
      if (x > 240 && x < 292) continue;
      arch(x, 168, x + 7, 182, c.soil);
    }
    for (final x in [252.0, 266.5, 281.0]) {
      arch(x, 154, x + 7, 180, c.soil);
    }
    const o = Offset(108, 58);
    final b = Path()
      ..moveTo(o.dx, o.dy - 58)
      ..cubicTo(o.dx + 74, o.dy - 58, o.dx + 66, o.dy + 28, o.dx + 17, o.dy + 62)
      ..lineTo(o.dx - 17, o.dy + 62)
      ..cubicTo(o.dx - 66, o.dy + 28, o.dx - 74, o.dy - 58, o.dx, o.dy - 58)
      ..close();
    g
      ..drawPath(b, _f(c.lit))
      ..save()
      ..clipPath(b);
    for (final (i, x) in [-46.0, -15.0, 16.0, 47.0].indexed) {
      g.drawOval(Rect.fromCenter(center: Offset(o.dx + x, o.dy), width: 15, height: 150), _f(i.isEven ? const Color(0xFFC2403A) : const Color(0xFF274C87)));
    }
    box(30, o.dy - 5, 190, o.dy + 11, c.star);
    g.restore();
    for (var i = 0; i < 6; i++) {
      g.drawCircle(Offset(o.dx - 50 + i * 20, o.dy + 3), 3.4, _f(const Color(0xFFC2403A)));
    }
    for (final s in [-1.0, 1.0]) {
      g.drawLine(Offset(o.dx + s * 16, o.dy + 62), Offset(o.dx + s * 12, o.dy + 82), _s(c.lit, 1.4));
    }
    g.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(o.dx, o.dy + 90), width: 32, height: 16), const Radius.circular(4)), _f(const Color(0xFF7A4A1F)));
    for (final x in [-6.0, 6.0]) {
      g.drawCircle(Offset(o.dx + x, o.dy + 77), 3.6, _f(c.soil));
      box(o.dx + x - 3.4, o.dy + 79, o.dx + x + 3.4, o.dy + 86, c.soil);
    }
  }

  void _wheel(double x, double r) {
    g
      ..drawCircle(Offset(x, 192 - r), r, _f(c.lit))
      ..drawCircle(Offset(x, 192 - r), r - 3, _f(c.stone))
      ..drawCircle(Offset(x, 192 - r), 3.2, _f(c.lit));
    for (var i = 0; i < 4; i++) {
      final a = i * math.pi / 4 + .3, d = Offset(math.cos(a), math.sin(a)) * (r - 2);
      g.drawLine(Offset(x, 192 - r) - d, Offset(x, 192 - r) + d, _s(c.lit, 1.6));
    }
  }

  void train() {
    // A fumaça.
    for (final (x, y, r, a) in [(92.0, 58.0, 11.0, .8), (112.0, 42.0, 15.0, .62), (142.0, 28.0, 19.0, .46), (182.0, 18.0, 23.0, .32), (230.0, 12.0, 26.0, .2)]) {
      g.drawCircle(Offset(x, y), r, _f(c.lit.withValues(alpha: a)));
    }
    box(0, 192, w, 195, c.lit);
    box(0, 195, w, h, c.stone);
    g.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(66, 108, 178, 152), const Radius.circular(12)), _f(c.stone));
    for (final x in [98.0, 124.0, 150.0]) {
      box(x, 108, x + 3, 152, c.lit);
    }
    poly([(80, 108), (100, 108), (97, 78), (83, 78)], c.stone);
    box(78, 72, 102, 80, c.lit);
    g.drawPath(Path()..addArc(const Rect.fromLTRB(122, 92, 146, 124), math.pi, math.pi), _f(c.lit));
    box(170, 84, 216, 164, c.stone);
    box(164, 78, 222, 86, c.lit);
    box(178, 94, 206, 118, c.star);
    box(66, 150, 218, 166, c.stone);
    poly([(66, 160), (46, 190), (70, 190)], c.lit);
    g.drawCircle(const Offset(68, 128), 7, _f(c.star));
    for (final l in [232.0, 316.0]) {
      box(l, 104, l + 74, 170, Color.lerp(c.sky, c.lit, .35)!);
      box(l - 3, 99, l + 77, 106, c.stone);
      for (final x in [8.0, 30.0, 52.0]) {
        box(l + x, 114, l + x + 15, 134, c.star);
      }
      box(l, 146, l + 74, 150, c.lit);
      _wheel(l + 16, 11);
      _wheel(l + 58, 11);
    }
    box(216, 158, 320, 163, c.stone);
    _wheel(98, 20);
    _wheel(144, 20);
    _wheel(194, 15);
    g.drawLine(const Offset(98, 176), const Offset(144, 176), _s(c.star, 4));
  }

  void tower() {
    // Telhados e chaminés de um lado e do outro; a torre no meio.
    final roof = Color.lerp(c.stone, c.soil, .4)!;
    for (final (l, t, r) in [(0.0, 148.0, 44.0), (38.0, 160.0, 92.0), (262.0, 156.0, 312.0), (304.0, 140.0, 364.0)]) {
      box(l, t, r, h, roof);
      poly([(l - 3, t), (r + 3, t), (r - 6, t - 13), (l + 6, t - 13)], c.stone);
      for (var x = l + 8; x < r - 10; x += 13) {
        for (var y = t + 9; y < h - 8; y += 16) {
          box(x, y, x + 6, y + 9, ((x + y) ~/ 7).isEven ? c.lit : c.soil);
        }
      }
    }
    for (final (x, t) in [(14.0, 104.0), (336.0, 96.0)]) {
      poly([(x - 5, t), (x + 5, t), (x + 8, 140), (x - 8, 140)], c.stone);
      for (final (i, r) in [7.0, 10.0, 14.0].indexed) {
        g.drawCircle(Offset(x + (x < 100 ? 1 : -1) * (6 + i * 15), t - 9 - i * 9), r, _f(c.lit.withValues(alpha: .26 - i * .06)));
      }
    }
    final p = Path()
      ..moveTo(176, -8)
      ..quadraticBezierTo(170, 88, 116, h)
      ..lineTo(148, h)
      ..quadraticBezierTo(180, 138, 212, h)
      ..lineTo(244, h)
      ..quadraticBezierTo(190, 88, 184, -8)
      ..close();
    g
      ..drawPath(p, _f(c.lit))
      ..save()
      ..clipPath(p);
    for (var y = 4.0; y < h; y += 13) {
      final half = 4.0 + math.pow(y / h, 2.1) * 62.0;
      g
        ..drawLine(Offset(180 - half, y), Offset(180 + half, y + 13), _s(c.stone.withValues(alpha: .55), 1.4))
        ..drawLine(Offset(180 + half, y), Offset(180 - half, y + 13), _s(c.stone.withValues(alpha: .55), 1.4));
    }
    g.restore();
    box(158, 88, 202, 94, c.stone);
    box(138, 140, 222, 148, c.stone);
    box(179, -26, 181, -8, c.lit);
  }

  void flight() {
    // O Pão de Açúcar, a baía, e a máquina de voar de asas em caixa.
    void rock(double l, double r, double top, Color x) => g.drawPath(
        Path()
          ..moveTo(l, h)
          ..cubicTo(l + (r - l) * .16, top + 10, l + (r - l) * .3, top, l + (r - l) * .48, top)
          ..cubicTo(l + (r - l) * .72, top, l + (r - l) * .84, top + 34, r, h)
          ..close(),
        _f(x));
    rock(-60, 120, 150, Color.lerp(c.sky, c.stone, .5)!);
    rock(270, 420, 138, Color.lerp(c.sky, c.stone, .5)!);
    rock(196, 306, 92, c.stone);
    rock(120, 228, 152, c.stone);
    box(0, 188, w, h, Color.lerp(c.soil, c.sky, .4)!);
    for (final (x, y, l) in [(20.0, 192.0, 40.0), (96.0, 196.0, 30.0), (150.0, 191.0, 22.0), (300.0, 194.0, 38.0)]) {
      g.drawLine(Offset(x, y), Offset(x + l, y), _s(c.star.withValues(alpha: .6), 1.6));
    }
    g
      ..save()
      ..translate(118, 62)
      ..rotate(-.1)
      ..scale(1.12);
    final stay = _s(c.lit, 1.6), cloth = c.lit;
    for (final y in [-26.0, 8.0]) {
      g.drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(-10, y, 88, y + 5), const Radius.circular(2.5)), _f(cloth));
    }
    for (final x in [-6.0, 18.0, 42.0, 66.0, 84.0]) {
      g.drawLine(Offset(x, -24), Offset(x, 10), stay);
    }
    for (final x in [-6.0, 42.0, 66.0]) {
      poly([(x, -21), (x + 18, -21), (x + 18, 8), (x, 8)], cloth.withValues(alpha: .28));
    }
    g
      ..drawLine(const Offset(-8, -6), const Offset(-72, -14), _s(c.lit, 3))
      ..drawLine(const Offset(-8, 8), const Offset(-72, -6), stay);
    box(-92, -28, -70, -24, cloth);
    box(-92, -4, -70, 0, cloth);
    g
      ..drawLine(const Offset(-90, -26), const Offset(-90, -2), stay)
      ..drawLine(const Offset(-72, -26), const Offset(-72, -2), stay);
    poly([(-90, -24), (-72, -24), (-72, -4), (-90, -4)], cloth.withValues(alpha: .28));
    // O piloto, de chapéu, e a hélice atrás.
    g.drawCircle(const Offset(8, -12), 4, _f(c.soil));
    box(1, -18.5, 15, -16.5, c.soil);
    box(4, -22, 12, -17, c.soil);
    box(5, -8, 11, 7, c.soil);
    g
      ..drawOval(const Rect.fromLTRB(92, -30, 97, 14), _f(c.star.withValues(alpha: .75)))
      ..drawLine(const Offset(84, -6), const Offset(95, -7), _s(c.lit, 3));
    for (final x in [22.0, 50.0]) {
      g
        ..drawLine(Offset(x, 12), Offset(x, 22), stay)
        ..drawCircle(Offset(x, 27), 6, _s(c.lit, 2));
    }
    g.restore();
  }

  /// Janelas acesas aqui e ali, sempre as mesmas.
  void _windows(double l, double t, double r, double b, double dx, double dy, Color x, {int seed = 1}) {
    final rnd = math.Random(seed);
    for (var y = t; y < b; y += dy) {
      for (var i = l; i + dx * .5 <= r; i += dx) {
        if (rnd.nextDouble() < .6) box(i, y, i + dx * .45, y + dy * .52, x.withValues(alpha: .55 + rnd.nextDouble() * .45));
      }
    }
  }

  void deco() {
    final far = Color.lerp(c.sky, c.stone, .45)!, mid = Color.lerp(c.stone, c.soil, .25)!;
    // Fachos de luz, como nos cartazes da época.
    for (final a in [-.5, -.12, .3]) {
      g
        ..save()
        ..translate(180, 60)
        ..rotate(a);
      poly([(-3, 0), (3, 0), (34, -240), (-34, -240)], c.lit.withValues(alpha: .07));
      g.restore();
    }
    for (final (l, t, r) in [(0.0, 128.0, 40.0), (34.0, 104.0, 66.0), (94.0, 116.0, 128.0), (238.0, 98.0, 272.0), (300.0, 112.0, 364.0)]) {
      box(l, t, r, h, far);
    }
    for (final (l, t, r, s) in [(8.0, 146.0, 58.0, 3), (62.0, 132.0, 106.0, 4), (256.0, 126.0, 300.0, 5), (296.0, 148.0, 352.0, 6)]) {
      box(l, t, r, h, mid);
      box(l + 8, t - 9, r - 8, t, mid);
      _windows(l + 6, t + 8, r - 4, h - 6, 9, 12, c.lit, seed: s);
    }
    for (final (half, t) in [(46.0, 112.0), (36.0, 80.0), (26.0, 50.0), (17.0, 28.0), (9.0, 12.0)]) {
      box(180 - half, t, 180 + half, h, c.stone);
      box(180 - half, t, 180 + half, t + 2.5, c.lit);
    }
    for (final x in [-20.0, -10.0, 0.0, 10.0, 20.0]) {
      box(180 + x - 1.6, x.abs() > 16 ? 88 : (x.abs() > 6 ? 58 : 34), 180 + x + 1.6, h, c.lit.withValues(alpha: .7));
    }
    poly([(174, 12), (186, 12), (180.6, -26), (179.4, -26)], c.lit);
    _windows(140, 122, 154, h - 4, 7, 10, c.lit, seed: 8);
    _windows(210, 122, 224, h - 4, 7, 10, c.lit, seed: 9);
  }

  void rocket() {
    // A fumaça da partida, a torre de lançamento e o foguete.
    for (final x in [78.0, 86.0]) {
      box(x, 26, x + 2.5, h, c.star.withValues(alpha: .65));
    }
    for (var y = 28.0; y < h; y += 11) {
      g.drawLine(Offset(79, y), Offset(87, y + 11), _s(c.star.withValues(alpha: .5), 1.2));
    }
    box(88, 52, 122, 55, c.star.withValues(alpha: .65));
    box(88, 96, 118, 99, c.star.withValues(alpha: .65));
    poly([(132, 146), (168, 146), (160, 184), (150, 200), (140, 184)], c.lit);
    poly([(140, 146), (160, 146), (150, 184)], c.star);
    for (final (x, y, r) in [(94.0, 196.0, 18.0), (118.0, 188.0, 17.0), (148.0, 194.0, 20.0), (180.0, 188.0, 18.0), (208.0, 196.0, 20.0), (236.0, 200.0, 14.0), (66.0, 202.0, 14.0)]) {
      g.drawCircle(Offset(x, y), r, _f(Color.lerp(c.stone, c.sky, .2)!));
    }
    g.drawPath(
        Path()
          ..moveTo(150, -10)
          ..cubicTo(172, 12, 176, 46, 172, 140)
          ..lineTo(128, 140)
          ..cubicTo(124, 46, 128, 12, 150, -10)
          ..close(),
        _f(c.stone));
    g.drawPath(
        Path()
          ..moveTo(150, -10)
          ..cubicTo(172, 12, 176, 46, 172, 140)
          ..lineTo(158, 140)
          ..cubicTo(164, 60, 162, 14, 150, -10)
          ..close(),
        _f(Color.lerp(c.stone, c.sky, .28)!));
    g.drawPath(Path()..moveTo(150, -10)..cubicTo(158, -2, 164, 8, 167.5, 21)..lineTo(132.5, 21)..cubicTo(136, 8, 142, -2, 150, -10)..close(), _f(c.lit));
    poly([(128, 100), (108, 134), (108, 152), (129, 140)], c.lit);
    poly([(172, 100), (192, 134), (192, 152), (171, 140)], c.lit);
    g
      ..drawCircle(const Offset(150, 48), 10, _f(c.lit))
      ..drawCircle(const Offset(150, 48), 7, _f(c.sky))
      ..drawCircle(const Offset(147.5, 45.5), 2.2, _f(c.star));
    box(129, 140, 171, 147, c.sky);
    // Um satélite de antenas para trás.
    g
      ..drawCircle(const Offset(240, 66), 8, _f(c.star))
      ..drawCircle(const Offset(237, 63), 2.6, _f(Colors.white));
    for (final (x, y) in [(34.0, 8.0), (38.0, 17.0), (31.0, -1.0)]) {
      g.drawLine(const Offset(244, 66), Offset(240 + x, 66 + y), _s(c.star, 1.5));
    }
  }

  void city() {
    final far = Color.lerp(c.sky, c.stone, .5)!, near = Color.lerp(c.stone, c.soil, .55)!;
    for (final (l, t, r) in [(0.0, 120.0, 34.0), (46.0, 88.0, 74.0), (110.0, 102.0, 140.0), (222.0, 84.0, 254.0), (286.0, 108.0, 324.0), (330.0, 92.0, 364.0)]) {
      box(l, t, r, h, far);
    }
    // Duas torres de vidro iguais, com a ponte no alto.
    for (final x in [150.0, 192.0]) {
      box(x, 44, x + 26, h, c.stone);
      box(x + 4, 32, x + 22, 44, c.stone);
      box(x + 9, 20, x + 17, 32, c.stone);
      box(x + 12, -6, x + 14, 20, c.lit);
      _windows(x + 4, 52, x + 26, h - 4, 6, 8, c.lit, seed: x.round());
    }
    box(176, 98, 192, 104, c.lit);
    for (final (l, t, r, s) in [(16.0, 142.0, 62.0, 1), (66.0, 124.0, 104.0, 2), (102.0, 150.0, 148.0, 3), (220.0, 136.0, 262.0, 4), (258.0, 152.0, 306.0, 5), (302.0, 134.0, 348.0, 6)]) {
      box(l, t, r, h, near);
      _windows(l + 6, t + 8, r - 4, h - 6, 9, 11, c.lit, seed: s);
    }
    // A parabólica no telhado.
    g
      ..drawLine(const Offset(84, 124), const Offset(84, 112), _s(c.star, 2.5))
      ..drawPath(Path()..moveTo(70, 100)..quadraticBezierTo(74, 118, 94, 114)..close(), _f(c.star))
      ..drawLine(const Offset(80, 109), const Offset(90, 98), _s(c.star, 1.5));
    for (final (i, r) in [9.0, 16.0, 23.0].indexed) {
      g.drawArc(Rect.fromCircle(center: const Offset(90, 98), radius: r), -math.pi * .42, math.pi * .34, false, _s(c.lit.withValues(alpha: .8 - i * .2), 2));
    }
  }

  void reader() {
    // Um leitor digital em pé na linha do horizonte; das bordas saem as redes.
    final net = [const Offset(28, 74), const Offset(62, 124), const Offset(22, 160), const Offset(100, 60), const Offset(108, 150), const Offset(256, 118), const Offset(300, 90), const Offset(334, 136), const Offset(270, 164), const Offset(318, 176), const Offset(68, 26)];
    for (final a in net) {
      for (final b in net) {
        if (a != b && (a - b).distance < 82) g.drawLine(a, b, _s(c.star.withValues(alpha: .28), 1));
      }
    }
    for (final (i, o) in net.indexed) {
      g.drawCircle(o, i % 3 == 0 ? 4.5 : 3, _f(c.star.withValues(alpha: .9)));
    }
    g
      ..drawRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(122, 8, 242, 226), const Radius.circular(13)), _f(c.stone))
      ..drawRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(122, 8, 242, 226), const Radius.circular(13)), _s(c.star.withValues(alpha: .5), 1.6));
    box(133, 21, 231, h, c.lit);
    final ink = c.soil;
    g.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(145, 36, 203, 43), const Radius.circular(3)), _f(ink));
    final rnd = math.Random(4);
    for (var y = 56.0; y < 196; y += 11) {
      final short = ((y - 56) ~/ 11) % 5 == 4;
      g.drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(145, y, short ? 178 + rnd.nextDouble() * 14 : 219, y + 4), const Radius.circular(2)), _f(ink.withValues(alpha: .62)));
    }
    box(145, 76, 196, 84, const Color(0xFFFFCB45).withValues(alpha: .55));
  }
}
