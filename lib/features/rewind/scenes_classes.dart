import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/book_tint.dart';
import '../../core/countries.dart';
import '../../core/languages.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../data/app_database.dart';
import '../../domain/classes.dart';
import '../../domain/origins.dart';
import '../../domain/rewind.dart';
import '../../domain/snapshot.dart';
import '../shelves/spines.dart';
import '../stats/charts.dart' show number;
import 'stage.dart';

/// Os quadros que nascem das classificações. Cada um tem a sua imagem, tirada do
/// mundo dos livros: a estante, a correnteza, o fio da costura, dois livros de
/// frente um para o outro, a voz de quem conta, a porta e a ficha da biblioteca.

TextStyle _face(BuildContext c, double size, Color color, {double height = 1.1, FontWeight weight = FontWeight.w700, FontStyle? style}) =>
    c.display(TextStyle(fontSize: size, height: height, letterSpacing: size > 30 ? -size / 48 : 0, fontWeight: weight, color: color, fontStyle: style));

String _books(int n) => plural(n, 'livro', 'livros');

/// No meio da frase a inicial é minúscula, menos nas siglas e nos nomes próprios.
String inText(String t) => t.length > 1 && t[1] == t[1].toUpperCase() && t[1] != t[1].toLowerCase() ? t : t.replaceFirst(t[0], t[0].toLowerCase());

/// Uma prateleira para cada forma, com os livros do ano de pé.
class ShelvesScene extends StatelessWidget {
  final YearStory y;
  const ShelvesScene(this.y, {super.key});

  static const _wood = Color(0xFFE3B27A), _gap = 1.5;

  /// Os livros de cada fileira, com a altura [h] e a largura [w].
  static List<List<BookRow>> _rows(List<BookRow> books, double h, double w) {
    final out = <List<BookRow>>[[]];
    var x = 0.0;
    for (final b in books) {
      final d = BookSpine.widthOf(b, h) + _gap;
      if (x + d > w && out.last.isNotEmpty) {
        out.add([]);
        x = 0;
      }
      out.last.add(b);
      x += d;
    }
    return out;
  }

  /// Onde sobra lugar, os livros ficam de frente, como nas livrarias: os de maior
  /// nota primeiro, depois das lombadas.
  static List<(BookRow, bool)> _facing(List<BookRow> books, double h, double w) {
    final cover = h * .92 / 1.46 + 11;
    var free = w - books.fold(0.0, (a, b) => a + BookSpine.widthOf(b, h) + _gap);
    final best = [...books]..sort((a, b) => (b.rating ?? 0).compareTo(a.rating ?? 0));
    final front = <int>{};
    for (final b in best) {
      final more = cover - BookSpine.widthOf(b, h) - _gap;
      if (b.coverFile == null || more > free) continue;
      free -= more;
      front.add(b.id);
    }
    return [for (final b in books) if (!front.contains(b.id)) (b, false), for (final b in best) if (front.contains(b.id)) (b, true)];
  }

  @override
  Widget build(BuildContext context) {
    final st = Stage.of(context);
    final all = y.classes.shelves;
    final shown = all.length <= 5 ? all : all.take(4).toList();
    final rest = [for (final t in all.skip(shown.length)) ...t.books];
    final units = [for (final t in shown) (t.tag.name, t.books), if (rest.isNotEmpty) ('Outras formas', rest)];
    final top = all.first, tie = all.length > 1 && all[1].books.length == top.books.length;
    return Inside(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Headline('A estante do ano', size: 40),
        const SizedBox(height: 4),
        Say(tie
            ? 'Nela couberam ${all.length} formas de escrever, sem que uma mandasse nas outras.'
            : 'Nela couberam ${all.length} formas de escrever. O que mais houve foi ${inText(top.tag.name)}: ${_books(top.books.length)}.'),
        const SizedBox(height: 14),
        Expanded(
          child: LayoutBuilder(builder: (context, box) {
            const plank = 25.0, bare = 9.0;
            final w = box.maxWidth - 16;
            var h = 112.0;
            late List<(String?, List<BookRow>, int)> rows;
            for (; h >= 22; h -= 3) {
              rows = [
                for (final (name, books) in units)
                  if (_rows(books, h, w) case final l)
                    for (final (i, r) in l.indexed) (i == l.length - 1 ? name : null, r, books.length),
              ];
              if (rows.fold(0.0, (a, r) => a + h + 6 + (r.$1 == null ? bare : plank)) <= box.maxHeight) break;
            }
            return Align(
              alignment: Alignment.bottomCenter,
              child: SingleChildScrollView(
                physics: const NeverScrollableScrollPhysics(),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  for (final (i, (name, books, n)) in rows.indexed) ...[
                    const SizedBox(height: 6),
                    SizedBox(
                      height: h,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                          for (final (k, (b, front)) in _facing(books, h, w).indexed)
                            Padding(
                              padding: EdgeInsets.only(right: front ? 7 : _gap, left: front && k > 0 ? 4 : 0),
                              child: Enter(
                                from: .4 + i * .22 + math.min(k * .05, .9),
                                dur: .45,
                                shift: const Offset(46, 0),
                                child: ExcludeSemantics(child: front ? Cover(b, h * .92 / 1.46) : BookSpine(b, height: h)),
                              ),
                            ),
                        ]),
                      ),
                    ),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(2),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color.lerp(_wood, Colors.white, .3)!, _wood, Color.lerp(_wood, Colors.black, .18)!],
                          stops: const [0, .18, 1],
                        ),
                        boxShadow: const [BoxShadow(color: Color(0x59000000), blurRadius: 7, offset: Offset(0, 5))],
                      ),
                      child: SizedBox(
                        height: name == null ? bare : plank,
                        child: name == null
                            ? null
                            : Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 12),
                                child: MediaQuery.withNoTextScaling(
                                  child: Row(children: [
                                    Expanded(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: _face(context, 15, const Color(0xFF3A1F0C), height: 1.2))),
                                    Text(_books(n), style: const TextStyle(fontSize: 13.5, height: 1.2, color: Color(0xFF3A1F0C))),
                                  ]),
                                ),
                              ),
                      ),
                    ),
                  ],
                ]),
              ),
            );
          }),
        ),
        SizedBox(height: st.insets.bottom > 60 ? 8 : 0),
      ]),
    );
  }
}

/// Os movimentos como correntes d'água, do mais antigo ao mais novo. A largura de
/// cada uma é o tanto de livros.
class CurrentsScene extends StatelessWidget {
  final YearStory y;
  const CurrentsScene(this.y, {super.key});

  static const tints = [Color(0xFFF6CE6B), Color(0xFFF39A5B), Color(0xFFDD6157), Color(0xFFA9446D), Color(0xFF6F3A72), Color(0xFF402B5B)];

  @override
  Widget build(BuildContext context) {
    final st = Stage.of(context);
    final l = y.classes.currents;
    final n = y.classes.currentCount;
    final top = [...l]..sort((a, b) => b.books.length.compareTo(a.books.length));
    final alone = top[0].books.length > top[1].books.length;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: EdgeInsets.fromLTRB(26, st.insets.top, 26, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            CountUp(n, text: (v) => '$v', style: _face(context, 86, st.pop, height: .95)),
            const SizedBox(width: 14),
            Expanded(child: Enter(from: .4, child: Fit(child: Text('correntes literárias\nlevaram o seu ano', style: _face(context, 25, st.ink, height: 1.15, weight: FontWeight.w600))))),
          ]),
          const SizedBox(height: 6),
          Say(alone
              ? 'A mais funda foi ${top.first.tag.name}, com ${_books(top.first.books.length)}.${n > l.length ? ' Aqui, as ${l.length} maiores.' : ''}'
              : 'Da mais antiga à mais nova: ${l.first.tag.name} primeiro, ${l.last.tag.name} por último.'
              '${n > l.length ? ' Aqui, as ${l.length} maiores.' : ''}'),
        ]),
      ),
      const SizedBox(height: 18),
      Expanded(
        child: LayoutBuilder(builder: (context, box) {
          final foot = st.insets.bottom - 6;
          final room = box.maxHeight - foot;
          final sum = l.fold(0, (a, t) => a + t.books.length);
          // Toda corrente tem altura para o seu nome; o resto se divide pelos livros.
          final least = math.min(50.0, room / l.length);
          final heights = [for (final t in l) least + (room - least * l.length) * t.books.length / sum];
          final color = [for (var i = 0; i < l.length; i++) tints[i + tints.length - l.length]];
          var at = 0.0;
          return Stack(clipBehavior: Clip.none, children: [
            for (final (i, t) in l.indexed)
              if ((at += heights[i]) case final end)
                Positioned(
                  left: 0,
                  right: 0,
                  top: end - heights[i] - 12,
                  bottom: 0,
                  child: Beat(
                    from: .3 + i * .22,
                    dur: 1,
                    builder: (_, v, child) => FractionalTranslation(translation: Offset(0, 1 - v), child: child),
                    child: AnimatedBuilder(
                      animation: st.drift,
                      builder: (_, child) => CustomPaint(painter: _Wave(color[i], st.drift.value * (.5 + i * .07) + i * 2.1), child: child),
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: Container(
                          height: heights[i] + 12,
                          padding: const EdgeInsets.fromLTRB(26, 14, 26, 0),
                          alignment: Alignment.center,
                          child: _name(context, t, color[i], i, heights[i]),
                        ),
                      ),
                    ),
                  ),
                ),
          ]);
        }),
      ),
    ]);
  }

  Widget _name(BuildContext context, TagCount t, Color ground, int i, double h) {
    final ink = inkOn(ground) == Colors.white || ThemeData.estimateBrightnessForColor(ground) == Brightness.dark ? paper : const Color(0xFF33170C);
    return Enter(
      from: 1 + i * .22,
      child: Row(children: [
        Expanded(child: Fit(child: Text(t.tag.name, style: _face(context, h > 74 ? 32 : 25, ink)))),
        const SizedBox(width: 14),
        Text(_books(t.books.length), style: TextStyle(fontSize: 16, color: ink)),
      ]),
    );
  }
}

class _Wave extends CustomPainter {
  final Color color;
  final double at;
  const _Wave(this.color, this.at);

  Path _line(Size size, double lift, double phase) {
    final p = Path();
    for (var x = 0.0; x <= size.width + 4; x += 4) {
      final y = lift + 7 + math.sin(x / 52 + phase) * 5 + math.sin(x / 23 - phase * .8) * 2;
      x == 0 ? p.moveTo(x, y) : p.lineTo(x, y);
    }
    return p;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final body = _line(size, 0, at)
      ..lineTo(size.width + 4, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(body, Paint()..color = color);
    // Um fio de espuma logo abaixo da crista.
    canvas.drawPath(
        _line(size, 7, at + .5),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = Color.lerp(color, Colors.white, .45)!.withValues(alpha: .7));
  }

  @override
  bool shouldRepaint(_Wave o) => o.at != at || o.color != color;
}

/// O tema que mais voltou, costurado pelas capas do ano na ordem da leitura.
class ThreadScene extends StatelessWidget {
  final YearStory y;
  const ThreadScene(this.y, {super.key});

  @override
  Widget build(BuildContext context) {
    final st = Stage.of(context);
    final t = y.classes.thread!;
    final on = {for (final b in t.books) b.id};
    final along = [for (final b in y.books) if (on.contains(b.id)) b];
    final also = y.classes.alongside.take(5).toList();
    return Inside(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Say('Um fio atravessou o seu ano', from: .1, size: 19),
        const SizedBox(height: 2),
        Enter(from: .3, child: Fit(child: Text(t.tag.name, style: _face(context, 54, st.pop, height: 1.2)))),
        const SizedBox(height: 4),
        Say('Passa por ${along.length} dos ${y.books.length} livros, de ${along.first.title} a ${along.last.title}.', from: .6, size: 16),
        const SizedBox(height: 16),
        Expanded(
          child: LayoutBuilder(builder: (context, box) {
            const ratio = 1.46, gap = 9.0;
            final n = y.books.length;
            var cols = 3, w = 0.0;
            for (var c = 3; c <= 14; c++) {
              final rows = (n / c).ceil();
              final x = math.min((box.maxWidth - gap * (c - 1)) / c, ((box.maxHeight - gap * (rows - 1)) / rows) / ratio);
              if (x > w) (cols, w) = (c, x);
            }
            final h = w * ratio, rows = (n / cols).ceil();
            final left = (box.maxWidth - cols * w - (cols - 1) * gap) / 2, top = (box.maxHeight - rows * h - (rows - 1) * gap) / 2;
            Offset place(int i) => Offset(left + i % cols * (w + gap), top + i ~/ cols * (h + gap));
            final points = [for (final (i, b) in y.books.indexed) if (on.contains(b.id)) place(i) + Offset(w / 2, h * .56)];
            return Stack(clipBehavior: Clip.none, children: [
              for (final (i, b) in y.books.indexed)
                Positioned(
                  left: place(i).dx,
                  top: place(i).dy,
                  child: Enter(
                    from: .5 + i / n * .7,
                    dur: .5,
                    child: Beat(
                      from: 1.3,
                      dur: .8,
                      child: Cover(b, w),
                      builder: (_, v, c) => Opacity(opacity: on.contains(b.id) ? 1 : 1 - .72 * v, child: c),
                    ),
                  ),
                ),
              Positioned.fill(
                child: Beat(
                  from: 1.4,
                  dur: 2.2,
                  curve: Curves.easeInOut,
                  // Sai na altura do último livro, longe do texto.
                  builder: (_, v, _) => CustomPaint(painter: _Thread(points, v, st.pop, const Offset(-30, -26), Offset(box.maxWidth + 30, points.last.dy + 12))),
                ),
              ),
            ]);
          }),
        ),
        if (also.isNotEmpty) ...[
          const SizedBox(height: 14),
          Say('Também ${also.length == 1 ? 'voltou' : 'voltaram'} ${joinWords([for (final x in also) inText(x.tag.name)])}.', from: 2.4, size: 16, strong: true),
        ],
      ]),
    );
  }
}

class _Thread extends CustomPainter {
  final List<Offset> points;
  final double sweep;
  final Color color;
  final Offset from, to;
  const _Thread(this.points, this.sweep, this.color, this.from, this.to);

  @override
  void paint(Canvas canvas, Size size) {
    if (sweep <= 0) return;
    // Curvas que passam por todos os pontos, com a folga de uma linha solta.
    final l = [from, ...points, to];
    final path = Path()..moveTo(l.first.dx, l.first.dy);
    for (var i = 0; i < l.length - 1; i++) {
      final p0 = l[math.max(0, i - 1)], p1 = l[i], p2 = l[i + 1], p3 = l[math.min(l.length - 1, i + 2)];
      final slack = Offset(0, math.min(18, (p2 - p1).distance * .1));
      final a = p1 + (p2 - p0) / 5 + slack, b = p2 - (p3 - p1) / 5 + slack;
      path.cubicTo(a.dx, a.dy, b.dx, b.dy, p2.dx, p2.dy);
    }
    final m = path.computeMetrics().first;
    final run = m.extractPath(0, m.length * sweep);
    Paint line(Color c, double w) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = w
      ..color = c;
    canvas.drawPath(run.shift(const Offset(1.5, 4)), line(const Color(0x59000000), 3.4));
    canvas.drawPath(run, line(color, 3.4));
    canvas.drawPath(run, line(Color.lerp(color, Colors.white, .35)!, 1));
    final tip = m.length * sweep;
    // O nó aparece quando a linha chega.
    for (final p in points) {
      var near = double.infinity, at = 0.0;
      for (var d = 0.0; d <= tip; d += 6) {
        final q = (m.getTangentForOffset(d)!.position - p).distance;
        if (q < near) (near, at) = (q, d);
      }
      if (near > 8 || at > tip) continue;
      canvas.drawCircle(p + const Offset(1, 2.5), 6.5, Paint()..color = const Color(0x59000000));
      canvas.drawCircle(p, 6.5, Paint()..color = paper);
      canvas.drawCircle(p, 4.2, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_Thread o) => o.sweep != sweep || o.color != color || o.points.length != points.length || o.to != to;
}

/// Dois livros que nunca se encontrariam, de frente um para o outro.
class EncounterScene extends StatelessWidget {
  final YearStory y;
  const EncounterScene(this.y, {super.key});

  @override
  Widget build(BuildContext context) {
    final st = Stage.of(context);
    final e = y.classes.encounter!;
    final years = e.years ?? 0;
    String where(BookRow b) => [if (b.originCountry != null) countryName(b.originCountry!), if (b.originalYear != null) originalYearText(b.originalYear!)].join(', ');
    Widget side(BookRow b, {required bool first}) => Expanded(
          child: Column(children: [
            Expanded(
              child: LayoutBuilder(
                builder: (_, box) => Align(
                  alignment: const Alignment(0, .35),
                  child: Beat(
                    from: first ? .3 : .55,
                    dur: 1,
                    curve: Curves.easeOutBack,
                    child: Cover(b, math.min(box.maxWidth * .88, box.maxHeight / 1.52)),
                    builder: (_, v, c) => Opacity(
                      opacity: v.clamp(0.0, 1.0),
                      child: Transform.translate(
                        offset: Offset((first ? -120 : 120) * (1 - v), 0),
                        // Um inclinado para o outro, como quem escuta.
                        child: Transform.rotate(angle: (first ? .07 : -.07) * v, child: c),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Enter(
              from: 1,
              child: Text(b.title, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: _face(context, 17, st.ink, height: 1.2, weight: FontWeight.w600)),
            ),
            if (where(b).isNotEmpty) Enter(from: 1.1, child: Text(where(b), maxLines: 2, textAlign: TextAlign.center, style: TextStyle(fontSize: 14.5, height: 1.3, color: st.soft))),
          ]),
        );
    return Inside(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Enter(from: .1, child: Text('Uma conversa que só aconteceu com você', style: _face(context, 31, st.ink, height: 1.15))),
        const SizedBox(height: 16),
        Expanded(child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [side(e.a, first: true), const SizedBox(width: 12), side(e.b, first: false)])),
        const SizedBox(height: 18),
        Say(years >= 30 ? 'Há $years anos entre um e outro, e os dois falam de' : 'Vieram de lugares diferentes, e os dois falam de', from: 1.4, align: TextAlign.center),
        const SizedBox(height: 2),
        for (final (i, t) in e.about.indexed)
          Enter(
            from: 1.8 + i * .3,
            scale: .9,
            child: Fit(align: Alignment.center, child: Text(inText(t.name), textAlign: TextAlign.center, style: _face(context, const [50.0, 34.0, 28.0][i], st.pop, height: 1.22))),
          ),
      ]),
    );
  }
}

/// Os jeitos de contar, cada nome escrito do jeito que ele é.
class VoicesScene extends StatelessWidget {
  final YearStory y;
  const VoicesScene(this.y, {super.key});

  @override
  Widget build(BuildContext context) {
    final st = Stage.of(context);
    final l = y.classes.voices;
    return Inside(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Headline('Como lhe contaram', size: 38),
        const SizedBox(height: 4),
        const Say('Os jeitos de narrar que mais apareceram.'),
        const SizedBox(height: 10),
        Expanded(
          child: Column(mainAxisAlignment: MainAxisAlignment.spaceEvenly, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final (i, t) in l.indexed)
              Flexible(
                child: Enter(
                  from: .6 + i * .3,
                  shift: Offset(i.isEven ? -34 : 34, 0),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Semantics(label: t.tag.name, excludeSemantics: true, child: _Voice(t.tag)),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 308),
                        child: Text(t.books.length == 1 ? 'em ${t.books.single.title}' : 'em ${_books(t.books.length)}',
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15, height: 1.4, color: st.soft)),
                      ),
                    ]),
                  ),
                ),
              ),
          ]),
        ),
      ]),
    );
  }
}

/// O nome de um jeito de narrar, escrito como ele. Quem não tem um jeito próprio
/// de se escrever sai em letra comum.
class _Voice extends StatelessWidget {
  final TagRow tag;
  const _Voice(this.tag);

  @override
  Widget build(BuildContext context) {
    final st = Stage.of(context);
    final name = tag.name, w = name.split(' ');
    const size = 35.0;
    TextStyle f([double s = size, Color? c, FontStyle? i, FontWeight? b]) => _face(context, s, c ?? st.ink, height: 1.15, style: i, weight: b ?? FontWeight.w700);
    Text plain(String t, [TextStyle? style]) => Text(t, maxLines: 1, softWrap: false, style: style ?? f());
    Widget wide(Widget child) => SizedBox(width: 308, child: Fit(child: child));
    final ordinary = wide(plain(name));
    // Se a pessoa trocou o nome, o truque pode não servir mais.
    final words = w.length;
    return switch (tag.code) {
      // Não para nem respira.
      'fluxo' => SizedBox(
          width: 308,
          child: ClipRect(
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (r) => const LinearGradient(colors: [Colors.black, Colors.black, Colors.transparent], stops: [0, .55, 1]).createShader(r),
              child: SizedBox(
                height: size * 1.3,
                child: OverflowBox(
                  maxWidth: double.infinity,
                  alignment: Alignment.centerLeft,
                  child: plain('${name.toLowerCase()} e mais ${name.toLowerCase()} e mais ${name.toLowerCase()}', f(30, null, FontStyle.italic, FontWeight.w500)),
                ),
              ),
            ),
          ),
        ),
      // A palavra que faltava, posta à mão por cima.
      'nao_confiavel' when words == 3 => wide(Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          plain('${w[0]} '),
          Transform.translate(offset: const Offset(0, -13), child: Transform.rotate(angle: -.14, child: plain(w[1], f(26, st.pop, FontStyle.italic)))),
          plain(' ${w[2]}'),
        ])),
      'fragmentada' => wide(Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (final (i, piece) in _pieces(name).indexed)
            Padding(
              padding: const EdgeInsets.only(right: 5),
              child: Transform.translate(offset: Offset(0, const [0.0, -7.0, 4.0, -3.0, 6.0, -5.0][i % 6]), child: Transform.rotate(angle: const [-.05, .07, -.03, .06, -.08, .03][i % 6], child: plain(piece))),
            ),
        ])),
      // Fora de ordem, com a ordem anotada.
      'nao_linear' when words == 3 => wide(Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final i in const [2, 0, 1]) ...[
            plain(i == 0 ? w[i].toLowerCase() : w[i]),
            Padding(padding: const EdgeInsets.only(left: 2, right: 11), child: plain('${i + 1}', f(17, st.pop))),
          ],
        ])),
      'metaficcao' || 'moldura' => wide(Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (final (i, s) in const [1.0, .72, .5].indexed) plain('${i == 0 ? name : name.toLowerCase()}${i < 2 ? ' (' : '))'}', f(size * s, i == 0 ? null : st.pop)),
        ])),
      'satira' || 'parodia' || 'humor' => Transform.rotate(angle: -.05, alignment: Alignment.centerLeft, child: wide(plain('$name!', f(size + 3, st.pop, FontStyle.italic)))),
      'ironia' => wide(plain('“$name”', f(size + 3, null, FontStyle.italic))),
      // O que se vê e o que se quer dizer.
      'alegoria' || 'duplo' => SizedBox(
          width: 308,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            plain(name, f(size + 3)),
            SizedBox(
              height: 21,
              child: ClipRect(
                child: OverflowBox(
                  maxHeight: 60,
                  alignment: Alignment.topLeft,
                  child: Transform.translate(offset: const Offset(0, -9), child: Transform.flip(flipY: true, child: plain(name, f(size + 3, st.pop.withValues(alpha: .55))))),
                ),
              ),
            ),
          ]),
        ),
      'oral' => wide(plain('— $name…', f(size, null, FontStyle.italic))),
      'monologo' => wide(plain('(${name.toLowerCase()})', f(size - 4, null, FontStyle.italic, FontWeight.w500))),
      // O mesmo nome, de três lugares.
      'perspectivas' || 'polifonia' || 'narrador_coletivo' => SizedBox(
          width: 308,
          child: Stack(children: [
            for (final (dx, dy, a) in const [(10.0, 12.0, .28), (5.0, 6.0, .5), (0.0, 0.0, 1.0)])
              Padding(padding: EdgeInsets.only(left: dx, top: dy), child: SizedBox(width: 296, child: Fit(child: plain(name, f(size, a == 1 ? st.ink : st.pop.withValues(alpha: a)))))),
          ]),
        ),
      // Quebra o verso.
      'prosa_poetica' when words == 2 => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          plain(w[0], f(size, null, FontStyle.italic, FontWeight.w500)),
          Padding(padding: const EdgeInsets.only(left: 74), child: plain(w[1].toLowerCase(), f(size, st.pop, FontStyle.italic, FontWeight.w500))),
        ]),
      'autobiografica' || 'primeira_pessoa' => wide(Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
          plain('eu, ', f(size + 6, st.pop, FontStyle.italic)),
          plain(name.toLowerCase(), f(size - 5)),
        ])),
      'indireto_livre' when words == 3 => wide(Text.rich(TextSpan(children: [
          TextSpan(text: '${w[0]} ', style: f()),
          TextSpan(text: '${w[1]} ${w[2]}', style: f(size, st.pop, FontStyle.italic, FontWeight.w500)),
        ]), maxLines: 1, softWrap: false)),
      'experimentalismo' => wide(Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (final (i, c) in name.characters.indexed) Transform.translate(offset: Offset(0, math.sin(i * 1.7) * 7), child: plain(c == ' ' ? ' ' : c, f(size - 3, i % 3 == 1 ? st.pop : null))),
        ])),
      'onirica' => wide(plain(name, f(size, null, FontStyle.italic, FontWeight.w400).copyWith(shadows: [Shadow(color: st.pop, blurRadius: 14)]))),
      'segunda_pessoa' => wide(plain('$name, você', f(size))),
      _ => ordinary,
    };
  }

  /// Em pedaços de três a cinco letras.
  static List<String> _pieces(String t) => [
        for (final w in t.split(' '))
          for (var i = 0; i < w.length; i += 4)
            if (w.length - i > 1) w.substring(i, w.length - i - 4 == 1 ? w.length : math.min(w.length, i + 4)),
      ];
}

/// As portas que o ano abriu, com o livro que abriu cada uma.
class DoorsScene extends StatelessWidget {
  final YearStory y;
  const DoorsScene(this.y, {super.key});

  static const _paints = [Color(0xFFD9513C), Color(0xFF2F8F83), Color(0xFFE0A030), Color(0xFF7C5BB5)];

  @override
  Widget build(BuildContext context) {
    final st = Stage.of(context);
    final l = y.classes.doors;
    final rows = [for (var i = 0; i < l.length; i += 2) l.sublist(i, math.min(l.length, i + 2))];
    return Inside(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Headline('${l.length} portas novas', size: 40, color: st.pop),
        const SizedBox(height: 4),
        const Say('O que apareceu pela primeira vez entre as suas leituras guardadas aqui.'),
        const SizedBox(height: 16),
        for (final (r, row) in rows.indexed)
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(top: r == 0 ? 0 : 14),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (final (k, d) in row.indexed) ...[
                  if (k > 0) const SizedBox(width: 16),
                  Flexible(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 160), child: _door(context, d.tag, d.book, r * 2 + k))),
                ],
              ]),
            ),
          ),
      ]),
    );
  }

  Widget _door(BuildContext context, TagRow tag, BookRow book, int i) {
    final st = Stage.of(context);
    final paint = _paints[i % _paints.length];
    return Column(children: [
      Expanded(
        child: LayoutBuilder(builder: (_, box) {
          final h = box.maxHeight, w = math.min(box.maxWidth * .74, h * .62);
          return Center(
            child: SizedBox(
              width: w + 12,
              height: h,
              child: DecoratedBox(
                decoration: BoxDecoration(border: Border.all(color: const Color(0xFFF1DDB8), width: 4), borderRadius: const BorderRadius.vertical(top: Radius.circular(4))),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
                  child: Stack(fit: StackFit.expand, clipBehavior: Clip.none, children: [
                    // O clarão do outro lado, e o livro nele.
                    const DecoratedBox(decoration: BoxDecoration(gradient: RadialGradient(radius: .95, colors: [Color(0xFFFFF4CE), Color(0xFFFFCB62)]))),
                    Align(alignment: const Alignment(.45, 1), child: Padding(padding: const EdgeInsets.only(bottom: 6), child: Cover(book, math.min(w * .62, (h - 24) / 1.5)))),
                    Beat(
                      from: .7 + i * .35,
                      dur: 1.2,
                      curve: Curves.easeInOutCubic,
                      child: _leaf(paint),
                      builder: (_, v, leaf) => Transform(
                        alignment: Alignment.centerLeft,
                        transform: Matrix4.identity()
                          ..setEntry(3, 2, .0026)
                          ..rotateY(-1.12 * v), // para dentro: a folha não sai do batente
                        child: leaf,
                      ),
                    ),
                  ]),
                ),
              ),
            ),
          );
        }),
      ),
      const SizedBox(height: 8),
      Enter(
        from: 1.1 + i * .35,
        child: Column(children: [
          // Um nome curto guarda a altura do comprido: as portas ficam do mesmo tamanho.
          Container(
            constraints: BoxConstraints(minHeight: MediaQuery.textScalerOf(context).scale(18) * 1.15 * 2),
            alignment: Alignment.bottomCenter,
            child: Text(tag.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                // "latino-americana" não cabe na largura de uma porta em letra grande.
                style: _face(context, tag.name.split(' ').any((w) => w.length > 13) ? 15 : 18, st.ink, height: 1.15)),
          ),
          Text(book.title, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: TextStyle(fontSize: 14, height: 1.35, color: st.soft)),
        ]),
      ),
    ]);
  }

  Widget _leaf(Color c) => Container(
        decoration: BoxDecoration(
          color: c,
          gradient: LinearGradient(colors: [Color.lerp(c, Colors.black, .16)!, c]),
          boxShadow: const [BoxShadow(color: Color(0x59000000), blurRadius: 8, offset: Offset(3, 0))],
        ),
        padding: const EdgeInsets.all(9),
        child: Column(children: [
          for (final flex in const [3, 4])
            Expanded(
              flex: flex,
              child: Container(
                margin: const EdgeInsets.symmetric(vertical: 4),
                decoration: BoxDecoration(border: Border.all(color: Color.lerp(c, Colors.black, .3)!, width: 2), color: Color.lerp(c, Colors.white, .08)),
                alignment: flex == 4 ? const Alignment(.96, -.9) : null,
                child: flex == 4 ? Container(width: 8, height: 8, decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFFFE08A))) : null,
              ),
            ),
        ]),
      );
}

/// O perfil do ano, como a ficha de um livro no fichário da biblioteca.
class CardScene extends StatelessWidget {
  final YearStory y;
  final Snapshot s;
  final String reader;
  const CardScene(this.y, this.s, {super.key, required this.reader});

  static const _roman = ['I', 'II', 'III', 'IV'];

  @override
  Widget build(BuildContext context) {
    final st = Stage.of(context);
    final c = y.classes.card!;
    const ink = Color(0xFF2A2118), red = Color(0xFFB3402E), white = Color(0xFFFCF6E8);
    final f = c.fiction;
    final nature = f == null
        ? null
        : f >= .95
            ? 'Ficção'
            : f <= .05
                ? 'Não-ficção'
                : f >= .5
                    ? 'Ficção (${(f * 100).round()}%) e não-ficção'
                    : 'Não-ficção (${((1 - f) * 100).round()}%) e ficção';
    final forms = joinWords([for (final t in c.forms) inText(t.name)]);
    final what = [
      if (nature != null) '$nature${forms.isEmpty ? '' : ', sobretudo $forms'}.' else if (forms.isNotEmpty) '${toSentence(forms)}.',
      if (c.movements.isNotEmpty) '${[for (final t in c.movements) t.name].join('; ')}.',
    ].join(' ');
    final size = [
      _books(y.books.length),
      if (y.totals.pages > 0) '${number(y.totals.pages)} páginas',
      if (y.languages.length > 1) '${y.languages.length} idiomas' else if (y.languages.isNotEmpty) 'em ${languageLabel(y.languages.first.code).toLowerCase()}',
    ].join(' ; ');
    // Quem mais apareceu; com um livro de cada, os dos favoritos.
    final by = <String, int>{};
    for (final b in y.books) {
      for (final a in s.authorsOf(b)) {
        by[a] = (by[a] ?? 0) + 1;
      }
    }
    final often = [for (final e in by.entries) if (e.value > 1) e.key]..sort((a, b) => by[b]!.compareTo(by[a]!));
    final names = {...often, for (final b in y.favorites) ...s.authorsOf(b)}.take(3).toList();
    final body = _face(context, 17.5, ink, height: 1.42, weight: FontWeight.w400);
    final bold = body.copyWith(fontWeight: FontWeight.w700);
    Widget para(double from, Widget child, {double left = 0}) =>
        Enter(from: from, shift: const Offset(0, 8), child: Padding(padding: EdgeInsets.only(left: left, bottom: 10), child: child));

    final sheet = Container(
      width: 308,
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
      decoration: const BoxDecoration(color: white, borderRadius: BorderRadius.vertical(top: Radius.circular(6), bottom: Radius.circular(3)), boxShadow: [BoxShadow(color: Color(0x73000000), blurRadius: 24, offset: Offset(0, 10))]),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        if (reader.isNotEmpty) para(.7, Text('$reader.', style: bold)),
        Enter(from: .7, shift: Offset.zero, child: Container(height: 1.6, color: red, margin: const EdgeInsets.only(bottom: 12))),
        para(.9, Text.rich(TextSpan(children: [
          TextSpan(text: 'O meu ano de leitura', style: bold),
          TextSpan(text: ' : ${y.year}${reader.isEmpty ? '' : ' / $reader'}.'),
        ]), style: body), left: 18),
        para(1.1, Text('$size.', style: body), left: 18),
        if (what.isNotEmpty) para(1.3, Text(what, style: body), left: 18),
        para(
            1.6,
            Text.rich(
              TextSpan(children: [
                for (final (i, t) in c.subjects.indexed) ...[TextSpan(text: '${i + 1}.\u00A0', style: body.copyWith(color: red)), TextSpan(text: '${t.name}. ')],
                for (final (i, n) in names.indexed) ...[TextSpan(text: '${_roman[i]}.\u00A0', style: body.copyWith(color: red)), TextSpan(text: '${n.endsWith('.') ? n.substring(0, n.length - 1) : n}. ')],
              ]),
              style: body,
            )),
        // O furo por onde passa a vareta da gaveta.
        Center(child: Container(width: 17, height: 17, margin: const EdgeInsets.only(top: 4), decoration: BoxDecoration(shape: BoxShape.circle, color: Color.lerp(st.pop, Colors.black, .62)))),
      ]),
    );
    return Inside(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Headline('Se o seu ano fosse um livro,', size: 25),
        Say('esta seria a ficha dele na biblioteca.', from: .3, size: 18),
        const SizedBox(height: 14),
        Expanded(
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Stack(clipBehavior: Clip.none, alignment: Alignment.topCenter, children: [
                // As vizinhas, na gaveta.
                for (final (dy, w, t) in const [(-16.0, 280.0, .2), (-8.0, 294.0, .1)])
                  Positioned(top: dy, width: w, height: 80, child: DecoratedBox(decoration: BoxDecoration(color: Color.lerp(white, const Color(0xFF6B5A33), t), borderRadius: BorderRadius.circular(6)))),
                Padding(padding: const EdgeInsets.only(top: 0), child: Enter(from: .2, dur: .8, shift: const Offset(0, 120), child: sheet)),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}
