import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/book_tint.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/when.dart';
import '../../data/app_database.dart';
import '../../domain/reading_plan.dart';
import '../shelves/spines.dart' show woodOf;
import 'goal_widgets.dart' show GoalColors, paceColor;

/// Um pedaço da prateleira: um livro (ou uma vaga), do tamanho das páginas dele.
class _Piece {
  final BookRow? book;
  final double pages, read;
  final PlanEntry? entry;
  final DateTime? done;
  double x = 0, w = 0; // na tela
  _Piece({this.book, required this.pages, this.read = 0, this.entry, this.done});
}

/// O ano deitado numa prateleira: cada livro ocupa as páginas que tem, da
/// esquerda para a direita, na ordem em que foi (ou vai ser) lido. A fita marca
/// até onde se leu; a linha, onde o plano esperava estar hoje. A distância entre
/// as duas é a vantagem ou o atraso. Tocar puxa o livro e diz quando ele entra.
class YearShelf extends StatefulWidget {
  final YearPlan plan;

  /// Sobre o fundo escuro da cerimônia.
  final bool onDark;

  /// Mostra "hoje", a fita e a distância entre as duas.
  final bool markers;
  const YearShelf(this.plan, {super.key, this.onDark = false, this.markers = true});

  @override
  State<YearShelf> createState() => _YearShelfState();
}

class _YearShelfState extends State<YearShelf> {
  int? _held; // peça puxada

  List<_Piece> _pieces() {
    final plan = widget.plan;
    final done = <_Piece>[
      for (final e in plan.entries)
        if (e.state == EntryState.done)
          // lido antes de a meta existir não soma páginas ao plano, mas tem lombada
          _Piece(book: e.book, pages: math.max(e.planPages + 0.0, plan.avgPages * .3), read: math.max(e.planPages + 0.0, plan.avgPages * .3), entry: e, done: e.finishedAt),
      // Livro sem páginas conhecidas ainda merece uma lombada, fina.
      for (final f in plan.filled) _Piece(book: f.book, pages: math.max(f.pages + 0.0, plan.avgPages * .3), read: math.max(f.pages + 0.0, plan.avgPages * .3), done: f.at),
    ]..sort((a, b) => (a.done ?? plan.start).compareTo(b.done ?? plan.start));
    return [
      ...done,
      for (final e in plan.entries)
        if (e.state == EntryState.gaveUp && e.read > 0) _Piece(book: e.book, pages: e.read + 0.0, read: e.read + 0.0, entry: e),
      for (final e in plan.queue.where((e) => e.state == EntryState.reading)) _Piece(book: e.book, pages: e.planPages + 0.0, read: e.read + 0.0, entry: e),
      for (final x in plan.taken) _Piece(book: x.book, pages: math.max(x.pages + 0.0, plan.avgPages * .1), read: x.read + 0.0),
      for (final e in plan.queue.where((e) => e.state != EntryState.reading)) _Piece(book: e.book, pages: e.planPages + 0.0, read: e.read + 0.0, entry: e),
      for (var i = 0; i < plan.emptySlots; i++) _Piece(pages: plan.avgPages + 0.0, read: 0),
    ];
  }

  String _about(_Piece x) {
    final e = x.entry;
    if (x.book == null) return 'Vaga para qualquer livro, contada com ${widget.plan.avgPages} páginas';
    if (e?.state == EntryState.gaveUp) return 'Largado na página ${e!.currentPage}';
    if (x.done != null || e?.state == EntryState.done) return x.done == null ? 'Lido' : 'Terminado ${onDay(x.done!, now: widget.plan.now)}';
    if (e == null) return 'Em leitura, fora da lista: ${plural(x.pages.round(), 'página', 'páginas')} na meta';
    if (e.from == null) return plural(x.pages.round(), 'página', 'páginas');
    final span = e.state == EntryState.reading ? 'para terminar até ${dayMonth(e.until!)}' : spanOfDays(e.from!, e.until!);
    return e.state == EntryState.reading ? 'Na página ${e.currentPage} de ${e.pages}, $span' : '${plural(x.pages.round(), 'página', 'páginas')}, $span';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final plan = widget.plan;
    final text = widget.onDark ? Colors.white : p.text;
    final muted = widget.onDark ? p.soft : p.muted;
    final pieces = _pieces();
    final total = pieces.fold<double>(0, (a, x) => a + x.pages);
    if (total <= 0) return const SizedBox.shrink();
    final marks = widget.markers && plan.started;
    final held = _held != null && _held! < pieces.length ? pieces[_held!] : null;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      LayoutBuilder(builder: (context, box) {
        var x = 0.0;
        for (final it in pieces) {
          it.x = x;
          it.w = box.maxWidth * it.pages / total;
          x += it.w;
        }
        void hold(double at) {
          final i = pieces.indexWhere((it) => at < it.x + it.w);
          final next = i < 0 ? pieces.length - 1 : i;
          if (next != _held) setState(() => _held = next);
        }

        return Semantics(
          label: _spoken(pieces),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) => hold(d.localPosition.dx),
            onHorizontalDragStart: (d) => hold(d.localPosition.dx),
            onHorizontalDragUpdate: (d) => hold(d.localPosition.dx),
            child: CustomPaint(
              size: Size(box.maxWidth, marks ? 158 : 126),
              painter: _YearShelfPainter(
                plan: plan,
                pieces: pieces,
                total: total,
                held: _held,
                marks: marks,
                wood: woodOf(p),
                text: text,
                muted: muted,
                good: widget.onDark ? const Color(0xFF9BE3C3) : paceColor(p, 1),
                bad: widget.onDark ? const Color(0xFFFFB199) : paceColor(p, -1),
                title: context.display(const TextStyle(fontWeight: FontWeight.w600, height: 1)),
                font: DefaultTextStyle.of(context).style.fontFamily,
              ),
            ),
          ),
        );
      }),
      AnimatedSize(
        duration: const Duration(milliseconds: 160),
        alignment: Alignment.topCenter,
        child: held == null
            ? const SizedBox(width: double.infinity)
            : Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text.rich(
                  TextSpan(children: [
                    if (held.book != null) TextSpan(text: '${held.book!.title}. ', style: TextStyle(fontWeight: FontWeight.w700, color: text)),
                    TextSpan(text: '${_about(held)}.', style: TextStyle(color: held.book == null ? text : muted)),
                  ]),
                  style: const TextStyle(height: 1.35),
                ),
              ),
      ),
    ]);
  }

  String _spoken(List<_Piece> pieces) {
    final plan = widget.plan;
    final names = [
      for (final x in pieces)
        if (x.book != null && x.done == null) x.book!.title,
    ];
    return [
      'O ano em livros: ${plural(plan.booksDone, 'lido', 'lidos')} de ${plan.goal.books}',
      if (names.isNotEmpty) 'pela frente: ${names.take(6).join(', ')}',
      if (plan.emptySlots > 0) plural(plan.emptySlots, 'vaga livre', 'vagas livres'),
    ].join('. ');
  }
}

class _YearShelfPainter extends CustomPainter {
  final YearPlan plan;
  final List<_Piece> pieces;
  final double total;
  final int? held;
  final bool marks;
  final Color wood, text, muted, good, bad;
  final TextStyle title;
  final String? font;
  _YearShelfPainter({
    required this.plan,
    required this.pieces,
    required this.total,
    required this.held,
    required this.marks,
    required this.wood,
    required this.text,
    required this.muted,
    required this.good,
    required this.bad,
    required this.title,
    required this.font,
  });

  static const _top = 18.0, _thick = 7.0;
  double get _board => marks ? 112 : 98; // onde começa a tábua

  double _height(_Piece x) {
    final id = x.book?.id ?? 0;
    return 62 + 20 * ((x.pages - 80) / 700).clamp(0.0, 1.0) + const [0, 5, 2, 8, 3][id * 7 % 5];
  }

  void _label(Canvas c, String s, Offset at, {required Color color, double size = 11, FontWeight weight = FontWeight.w500, double align = .5, double? max, required double width}) {
    final t = TextPainter(
      text: TextSpan(text: s, style: TextStyle(fontFamily: font, fontSize: size, color: color, fontWeight: weight, height: 1.1)),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: max ?? double.infinity);
    t.paint(c, Offset((at.dx - t.width * align).clamp(0.0, math.max(0.0, width - t.width)), at.dy));
    t.dispose();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final begun = plan.started;
    double atDay(DateTime d) => w * plan.days.count(plan.start, d) / plan.planDays;

    for (var i = 0; i < pieces.length; i++) {
      final x = pieces[i];
      final up = i == held ? 6.0 : 0.0;
      final gap = x.w > 6 ? 1.5 : .6;
      final r = Rect.fromLTRB(x.x + gap / 2, _board - _height(x) - up, x.x + x.w - gap / 2, _board - up);
      final shape = RRect.fromRectAndCorners(r, topLeft: const Radius.circular(2.5), topRight: const Radius.circular(2.5));
      if (x.book == null) {
        final part = x.pages <= 0 ? 0.0 : (x.read / x.pages).clamp(0.0, 1.0);
        if (part > 0) {
          canvas.save();
          canvas.clipRect(Rect.fromLTRB(r.left, r.top, r.left + r.width * part, r.bottom));
          canvas.drawRRect(shape, Paint()..color = muted.withValues(alpha: .35));
          canvas.restore();
        }
        // Estreita, a vaga tracejada vira chuvisco: um vulto claro diz o mesmo.
        if (r.width < 24) {
          canvas
            ..drawRRect(shape, Paint()..color = muted.withValues(alpha: i == held ? .4 : .16))
            ..drawRRect(shape, Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = .8
              ..color = muted.withValues(alpha: i == held ? 1 : .5));
        } else {
          _dashed(canvas, shape, muted.withValues(alpha: i == held ? 1 : .6));
        }
        continue;
      }
      final base = bookColor(x.book!);
      final part = !begun ? 1.0 : (x.pages <= 0 ? 0.0 : (x.read / x.pages).clamp(0.0, 1.0));
      // O que falta ler fica desbotado; a parte lida enche a lombada.
      canvas.drawRRect(shape, Paint()..color = base.withValues(alpha: .26));
      if (part > 0) {
        canvas.save();
        canvas.clipRect(Rect.fromLTRB(r.left, r.top, r.left + r.width * part, r.bottom));
        canvas.drawRRect(
          shape,
          Paint()
            ..shader = LinearGradient(colors: [
              Color.lerp(base, Colors.black, .2)!,
              Color.lerp(base, Colors.white, .12)!,
              base,
              Color.lerp(base, Colors.black, .18)!,
            ], stops: const [0, .22, .6, 1]).createShader(r),
        );
        canvas.restore();
      }
      canvas.drawRRect(
        shape,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = i == held ? 2 : .8
          ..color = i == held ? BibliotecaColors.secondary : Color.lerp(base, muted, .4)!.withValues(alpha: .8),
      );
      if (r.width < 13) continue;
      // Meio lido, o título muda de tinta onde a lombada muda de cor.
      final edge = r.left + r.width * part;
      for (final (ink, from, to) in [(inkOn(base), r.left, edge), (text.withValues(alpha: .85), edge, r.right)]) {
        if (to - from < .5) continue;
        final t = TextPainter(
          text: TextSpan(text: x.book!.title, style: title.copyWith(fontSize: (r.width * .5).clamp(8.0, 11.0), height: r.width >= 28 ? 1.15 : 1, color: ink)),
          textDirection: TextDirection.ltr,
          textAlign: TextAlign.center,
          maxLines: r.width >= 46 ? 3 : (r.width >= 28 ? 2 : 1),
          ellipsis: '…',
        )..layout(maxWidth: r.height - 10);
        canvas
          ..save()
          ..clipRect(Rect.fromLTRB(from, r.top, to, r.bottom))
          ..translate(r.center.dx, r.center.dy)
          ..rotate(-math.pi / 2);
        t.paint(canvas, Offset(-t.width / 2, -t.height / 2));
        canvas.restore();
        t.dispose();
      }
    }

    // A tábua.
    final board = Rect.fromLTWH(0, _board, w, _thick);
    canvas.drawRRect(
      RRect.fromRectAndRadius(board, const Radius.circular(2)),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color.lerp(wood, Colors.white, .22)!, wood, Color.lerp(wood, Colors.black, .3)!],
          stops: const [0, .25, 1],
        ).createShader(board),
    );

    // Os meses sob a tábua.
    for (var m = plan.start.month; m <= 12; m++) {
      final a = m == plan.start.month ? 0.0 : atDay(DateTime(plan.year, m));
      final b = m == 12 ? w : atDay(DateTime(plan.year, m + 1));
      if (m != plan.start.month) {
        canvas.drawLine(Offset(a, _board + _thick), Offset(a, _board + _thick + 4), Paint()..color = muted.withValues(alpha: .5));
      }
      final here = begun && !plan.over && plan.now.month == m;
      _label(canvas, 'JFMAMJJASOND'[m - 1], Offset((a + b) / 2, size.height - 13),
          color: here ? text : muted, weight: here ? FontWeight.w800 : FontWeight.w500, width: w);
    }

    if (!marks) return;
    final read = (w * plan.readPages / total).clamp(0.0, w);
    if (!plan.over) {
      final today = atDay(plan.now).clamp(0.0, w);
      canvas.drawLine(Offset(today, _top - 3), Offset(today, _board + _thick + 7), Paint()
        ..color = text
        ..strokeWidth = 1.6);
      _label(canvas, 'hoje', Offset(today, 0), color: text, weight: FontWeight.w700, width: w);
      // A distância entre a fita e hoje, com o tamanho dela em dias.
      final d = plan.aheadDays, c = d < 0 ? bad : good, y = _board + _thick + 13;
      if (d != 0 && !plan.finished && (today - read).abs() > 6) {
        final a = math.min(today, read), b = math.max(today, read);
        canvas.drawLine(Offset(a, y), Offset(b, y), Paint()
          ..color = c
          ..strokeWidth = 2.4
          ..strokeCap = StrokeCap.round);
        if (b - a > 62) {
          final t = plural(d.abs(), 'dia', 'dias');
          final bg = Rect.fromCenter(center: Offset((a + b) / 2, y), width: 7.0 * t.length + 4, height: 14);
          canvas.drawRRect(RRect.fromRectAndRadius(bg, const Radius.circular(7)), Paint()..color = c);
          _label(canvas, t, Offset(bg.center.dx, bg.top + 1.5),
              color: c.computeLuminance() > .4 ? const Color(0xFF1E1A16) : Colors.white, size: 10.5, weight: FontWeight.w700, width: w);
        }
      }
    }
    // A fita, onde a leitura parou.
    final fx = read.clamp(4.5, w - 4.5);
    final ribbon = Path()
      ..moveTo(fx - 4.5, _board - 3)
      ..lineTo(fx + 4.5, _board - 3)
      ..lineTo(fx + 4.5, _board + _thick + 13)
      ..lineTo(fx, _board + _thick + 8)
      ..lineTo(fx - 4.5, _board + _thick + 13)
      ..close();
    canvas.drawPath(ribbon, Paint()..color = GoalColors.gold);
  }

  void _dashed(Canvas canvas, RRect shape, Color c) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..color = c;
    for (final m in (Path()..addRRect(shape)).computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 6) {
        canvas.drawPath(m.extractPath(d, math.min(m.length, d + 3)), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _YearShelfPainter old) => true;
}
