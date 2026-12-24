import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:provider/provider.dart';

import '../../core/cloth.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/library_store.dart';
import '../../domain/reading_calendar.dart';
import '../../domain/stats.dart';

/// O ano inteiro numa tela: doze meses em miniatura. Tocar num deles volta para
/// o calendário naquele mês.
class CalendarYearPage extends StatefulWidget {
  final int year;
  const CalendarYearPage({super.key, required this.year});
  @override
  State<CalendarYearPage> createState() => _CalendarYearPageState();
}

class _CalendarYearPageState extends State<CalendarYearPage> {
  late int _year = widget.year;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final p = context.pal;
    final now = DateTime.now();
    final days = dayRecords(store.snap, DateRange.year(_year));
    final full = fullDay(days);
    final books = days.values.fold<int>(0, (a, d) => a + d.finished.length);
    final pages = days.values.fold<int>(0, (a, d) => a + d.pages);
    final accent = p.mark;
    return Scaffold(
      appBar: ClothBar(
        title: Text('$_year'),
        actions: [
          IconButton(tooltip: 'Ano anterior', icon: const Icon(Icons.chevron_left, size: 28), onPressed: () => setState(() => _year--)),
          IconButton(tooltip: 'Próximo ano', icon: const Icon(Icons.chevron_right, size: 28), onPressed: () => setState(() => _year++)),
        ],
      ),
      body: ListView(padding: EdgeInsets.fromLTRB(16, 16, 16, bottomGap(context, 32)), children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            days.isEmpty
                ? 'Nada registrado em $_year.'
                : '${plural(books, 'livro terminado', 'livros terminados')}, ${plural(pages, 'página', 'páginas')}, ${plural(days.length, 'dia', 'dias')} de leitura.',
            style: TextStyle(color: p.text, height: 1.4),
          ),
        ),
        const SizedBox(height: 14),
        LayoutBuilder(builder: (context, c) {
          final columns = c.maxWidth > 560 ? 4 : 3;
          final w = (c.maxWidth - (columns - 1) * 10) / columns;
          return Wrap(spacing: 10, runSpacing: 10, children: [
            for (var m = 1; m <= 12; m++)
              () {
                final month = DateTime(_year, m);
                final done = [for (final e in days.entries) if (e.key.month == m) e.value.finished.length].fold<int>(0, (a, b) => a + b);
                final name = toSentence(DateFormat('MMM', 'pt_BR').format(month).replaceAll('.', ''));
                return SizedBox(
                  width: w,
                  child: Semantics(
                    button: true,
                    label: '${DateFormat('MMMM', 'pt_BR').format(month)}, ${plural(done, 'livro terminado', 'livros terminados')}',
                    excludeSemantics: true,
                    onTap: () => Navigator.of(context).pop(month),
                    child: SoftCard(
                      onTap: () => Navigator.of(context).pop(month),
                      padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Expanded(
                            child: Text(name,
                                style: context.display(TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: _year == now.year && m == now.month ? p.accent : p.text))),
                          ),
                          if (done > 0) Text('$done', style: TextStyle(fontSize: 13, color: p.muted, fontWeight: FontWeight.w600)),
                        ]),
                        const SizedBox(height: 6),
                        AspectRatio(
                          aspectRatio: 7 / 6,
                          child: CustomPaint(painter: _MiniMonth(month, days, full, accent, p.text.withValues(alpha: .09), now)),
                        ),
                      ]),
                    ),
                  ),
                );
              }(),
          ]);
        }),
        const SizedBox(height: 14),
        Row(children: [
          Text('Menos páginas', style: TextStyle(fontSize: 13, color: p.muted)),
          const SizedBox(width: 6),
          for (final h in const [.12, .4, .7, 1.0])
            Container(
              width: 13,
              height: 13,
              margin: const EdgeInsets.symmetric(horizontal: 1.5),
              decoration: BoxDecoration(color: accent.withValues(alpha: .15 + .85 * h), borderRadius: BorderRadius.circular(3)),
            ),
          const SizedBox(width: 6),
          Expanded(child: Text('Mais', style: TextStyle(fontSize: 13, color: p.muted))),
        ]),
        const SizedBox(height: 6),
        Row(children: [
          Container(width: 9, height: 9, decoration: const BoxDecoration(color: BibliotecaColors.secondary, shape: BoxShape.circle)),
          const SizedBox(width: 8),
          Expanded(child: Text('Um livro terminou neste dia', style: TextStyle(fontSize: 13, color: p.muted))),
        ]),
      ]),
    );
  }
}

class _MiniMonth extends CustomPainter {
  final DateTime month, now;
  final Map<DateTime, DayRecord> days;
  final int full;
  final Color accent, empty;
  const _MiniMonth(this.month, this.days, this.full, this.accent, this.empty, this.now);

  @override
  void paint(Canvas canvas, Size size) {
    final u = size.width / 7, lead = month.weekday - 1;
    final count = DateTime(month.year, month.month + 1, 0).day;
    for (var i = 0; i < count; i++) {
      final d = DateTime(month.year, month.month, i + 1);
      final at = i + lead;
      final box = Rect.fromLTWH((at % 7) * u, (at ~/ 7) * u, u, u).deflate(u * .09);
      final rec = days[d];
      final heat = dayHeat(rec, full);
      final shape = RRect.fromRectAndRadius(box, Radius.circular(u * .22));
      canvas.drawRRect(
          shape, Paint()..color = heat > 0 ? accent.withValues(alpha: .15 + .85 * heat) : (d.isAfter(now) ? empty.withValues(alpha: empty.a * .5) : empty));
      if (rec?.finished.isNotEmpty ?? false) {
        canvas
          ..drawCircle(box.center, u * .31, Paint()..color = const Color(0x55000000))
          ..drawCircle(box.center, u * .26, Paint()..color = BibliotecaColors.secondary);
      }
    }
  }

  @override
  bool shouldRepaint(_MiniMonth old) => old.month != month || old.days != days || old.accent != accent;
}
