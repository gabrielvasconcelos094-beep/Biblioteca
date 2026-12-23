import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/book_tint.dart';
import '../../core/prefs.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/when.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/reading_calendar.dart';
import '../../domain/stats.dart';

/// O mês em semanas. Cada livro risca, embaixo dos dias, o caminho que fez:
/// traço cheio nos dias em que foi lido, claro nos que ficaram no meio. Onde
/// ele termina, a capa ocupa o dia.
class MonthGrid extends StatelessWidget {
  final DateTime month;
  final ValueChanged<DateTime>? onDay;

  /// Cor atrás da grade: os traços se ajustam a ela.
  final Color surface;
  const MonthGrid({super.key, required this.month, required this.surface, this.onDay});

  /// Faixas de livros por semana; mais que isso vira ruído.
  static const maxLanes = 4;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final r = DateRange.month(month.year, month.month);
    final days = dayRecords(s, r);
    final full = fullDay(dayRecords(s, DateRange.year(month.year)));
    final trails = bookTrails(s, r);
    final lanes = trailLanes(trails), colors = bookMarks([for (final t in trails) t.book], surface);
    final count = daysBetween(r.start!, r.end!), lead = month.weekday - 1; // segunda = 0
    final today = dayOf(DateTime.now());

    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.25,
      child: LayoutBuilder(builder: (context, c) {
        final w = c.maxWidth / 7;
        return Column(children: [
          for (var first = 1 - lead; first <= count; first += 7)
            () {
              final week = [for (var i = 0; i < 7; i++) first + i >= 1 && first + i <= count ? DateTime(month.year, month.month, first + i) : null];
              final tall = week.any((d) => days[d]?.finished.isNotEmpty ?? false);
              final h = tall ? (w - 6) * 1.45 : math.max(38.0, w * .84);
              final from = week.nonNulls.first, to = week.nonNulls.last;
              final here = [
                for (final (i, t) in trails.indexed)
                  if (lanes[i] < maxLanes && !t.from.isAfter(to) && !t.to.isBefore(from)) (t, lanes[i], colors[i]),
              ];
              final rows = here.fold<int>(0, (a, x) => math.max(a, x.$2 + 1));
              return Padding(
                padding: const EdgeInsets.only(bottom: 9),
                child: Column(children: [
                  Row(children: [
                    for (final d in week)
                      SizedBox(
                        width: w,
                        height: h,
                        child: d == null
                            ? null
                            : _Day(
                                day: d,
                                record: days[d],
                                heat: dayHeat(days[d], full, pagesPerHour: store.pagesPerHour.toDouble()),
                                today: d == today,
                                future: d.isAfter(today),
                                onTap: onDay == null || d.isAfter(today) ? null : () => onDay!(d),
                              ),
                      ),
                  ]),
                  if (rows > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: CustomPaint(
                        size: Size(c.maxWidth, rows * _TrailPainter.pitch),
                        painter: _TrailPainter(week, here),
                      ),
                    ),
                ]),
              );
            }(),
        ]);
      }),
    );
  }
}

class _Day extends StatelessWidget {
  final DateTime day;
  final DayRecord? record;
  final double heat;
  final bool today, future;
  final VoidCallback? onTap;
  const _Day({required this.day, required this.record, required this.heat, required this.today, required this.future, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final accent = p.dark ? p.primaryLight : p.primary;
    final done = record?.finished ?? const <BookRow>[];
    final read = record == null
        ? null
        : record!.pages > 0
            ? '${record!.pages}'
            : record!.seconds >= 60
                ? Fmt.duration(record!.seconds)
                : null;
    final shape = BorderRadius.circular(done.isEmpty ? 10 : 4);
    final number = Text('${day.day}',
        style: TextStyle(
          fontSize: 12,
          height: 1.1,
          fontWeight: today ? FontWeight.w800 : FontWeight.w600,
          color: done.isNotEmpty ? Colors.white : (today ? accent : p.text.withValues(alpha: future ? .38 : (record == null ? .6 : 1))),
        ));
    return Semantics(
      button: onTap != null,
      label: [
        dayName(day),
        if ((record?.pages ?? 0) > 0) plural(record!.pages, 'página', 'páginas'),
        if (done.isNotEmpty) 'terminou ${done.map((b) => b.title).join(' e ')}',
      ].join(', '),
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.all(2.5),
        child: Stack(fit: StackFit.expand, clipBehavior: Clip.none, children: [
          if (done.length > 1)
            Positioned(left: 5, right: -3, top: 4, bottom: -1, child: _Cover(done[1], radius: shape)),
          DecoratedBox(
            decoration: BoxDecoration(
              color: heat > 0 ? accent.withValues(alpha: .1 + .3 * heat) : null,
              borderRadius: shape,
              border: today ? Border.all(color: accent, width: 1.6) : null,
            ),
          ),
          if (done.isNotEmpty) ...[
            _Cover(done.first, radius: shape),
            Positioned(
              left: 0,
              top: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                decoration: BoxDecoration(
                    color: const Color(0xB3000000), borderRadius: BorderRadius.only(topLeft: shape.topLeft, bottomRight: const Radius.circular(8))),
                child: number,
              ),
            ),
            if (done.length > 2)
              Positioned(
                right: -2,
                bottom: 2,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: BoxDecoration(color: BibliotecaColors.secondary, borderRadius: BorderRadius.circular(9)),
                  child: Text('+${done.length - 1}',
                      style: const TextStyle(color: Color(0xFF1E1E1E), fontSize: 10, fontWeight: FontWeight.w800)),
                ),
              ),
          ] else
            Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    number,
                    if (read != null) Text(read, maxLines: 1, style: TextStyle(fontSize: 11, height: 1.25, color: p.text.withValues(alpha: .72))),
                  ]),
                ),
              ),
            ),
          if (onTap != null) Material(type: MaterialType.transparency, child: InkWell(onTap: onTap, borderRadius: shape)),
        ]),
      ),
    );
  }
}

class _Cover extends StatelessWidget {
  final BookRow book;
  final BorderRadius radius;
  const _Cover(this.book, {required this.radius});
  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(borderRadius: radius, boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 3, offset: Offset(0, 1))]),
        child: LayoutBuilder(builder: (_, c) => CoverImage(book, width: c.maxWidth, height: c.maxHeight, radius: radius.topLeft.x)),
      );
}

class _TrailPainter extends CustomPainter {
  static const pitch = 7.0, thick = 4.5;
  final List<DateTime?> week;
  final List<(BookTrail, int, Color)> trails;
  const _TrailPainter(this.week, this.trails);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width / 7;
    final first = week.indexWhere((d) => d != null), last = week.lastIndexWhere((d) => d != null);
    for (final (t, lane, color) in trails) {
      final y = lane * pitch;
      bool within(int i) => i >= first && i <= last && !week[i]!.isBefore(t.from) && !week[i]!.isAfter(t.to);
      final a = [for (var i = 0; i < 7; i++) if (within(i)) i];
      if (a.isEmpty) continue;
      void bar(int from, int to, Paint paint) {
        // O traço só arredonda onde a leitura começa ou acaba de verdade.
        final opens = week[from] == t.from, closes = week[to] == t.to;
        canvas.drawRRect(
          RRect.fromLTRBAndCorners(
            from * w + (opens ? 4 : 0), y, (to + 1) * w - (closes ? 4 : 0), y + thick,
            topLeft: Radius.circular(opens ? 3 : 0),
            bottomLeft: Radius.circular(opens ? 3 : 0),
            topRight: Radius.circular(closes ? 3 : 0),
            bottomRight: Radius.circular(closes ? 3 : 0),
          ),
          paint,
        );
      }

      bar(a.first, a.last, Paint()..color = color.withValues(alpha: .3));
      final solid = Paint()..color = color;
      for (var i = a.first; i <= a.last; i++) {
        if (!t.days.containsKey(week[i])) continue;
        var j = i;
        while (j < a.last && t.days.containsKey(week[j + 1])) {
          j++;
        }
        bar(i, j, solid);
        i = j;
      }
    }
  }

  @override
  bool shouldRepaint(_TrailPainter old) => true;
}
