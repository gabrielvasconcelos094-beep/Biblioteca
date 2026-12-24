import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_logo.dart';
import '../../core/cloth.dart';
import '../../core/poster.dart';
import '../../core/prefs.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../data/library_store.dart';
import '../../domain/reading_calendar.dart';
import '../../domain/stats.dart';
import 'calendar_page.dart';
import 'month_grid.dart';

/// O mês de leitura em imagem, do jeito que está no calendário.
class CalendarSharePage extends StatefulWidget {
  final DateTime month;
  const CalendarSharePage({super.key, required this.month});
  @override
  State<CalendarSharePage> createState() => _CalendarSharePageState();
}

class _CalendarSharePageState extends State<CalendarSharePage> {
  final _key = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final p = context.pal;
    final m = widget.month;
    final days = dayRecords(s, DateRange.month(m.year, m.month)).values;
    final books = days.fold<int>(0, (a, d) => a + d.finished.length), pages = days.fold<int>(0, (a, d) => a + d.pages);
    final sum = [
      if (books > 0) plural(books, 'livro', 'livros'),
      if (pages > 0) '${Fmt.number(pages)} ${pages == 1 ? 'página' : 'páginas'}',
      plural(days.length, 'dia de leitura', 'dias de leitura'),
    ];
    final text = sum.length == 1 ? sum.single : '${sum.sublist(0, sum.length - 1).join(', ')} e ${sum.last}';
    return Scaffold(
      appBar: ClothBar(title: const Text('O mês em imagem')),
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Center(
                child: DecoratedBox(
                  decoration: const BoxDecoration(boxShadow: [BoxShadow(color: Color(0x40000000), blurRadius: 18, offset: Offset(0, 6))]),
                  child: Poster(
                    boundary: _key,
                    color: p.primaryDark,
                    height: null,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 26, 20, 22),
                      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${monthName(m)} de ${m.year}',
                            style: context.display(const TextStyle(color: Colors.white, fontSize: 27, height: 1.1, fontWeight: FontWeight.w600))),
                        const SizedBox(height: 4),
                        Text('$text.', style: const TextStyle(color: Color(0xCCFFFFFF), fontSize: 14)),
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.fromLTRB(8, 12, 8, 5),
                          decoration: BoxDecoration(color: p.card, borderRadius: BorderRadius.circular(18)),
                          child: Column(mainAxisSize: MainAxisSize.min, children: [
                            WeekHeader(color: p.muted),
                            const SizedBox(height: 6),
                            MonthGrid(month: m, surface: p.card),
                          ]),
                        ),
                        const SizedBox(height: 14),
                        Align(
                          alignment: Alignment.centerRight,
                          child: DefaultTextStyle.merge(style: const TextStyle(color: Color(0xCCFFFFFF)), child: const BiblioSignature()),
                        ),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
            child: OverflowBar(alignment: MainAxisAlignment.end, spacing: 8, overflowSpacing: 4, overflowAlignment: OverflowBarAlignment.center, children: [
              TextButton.icon(
                onPressed: () => savePoster(context, _key, 'leitura-${m.year}-${m.month.toString().padLeft(2, '0')}'),
                icon: const Icon(Icons.download, size: 20),
                label: const Text('Guardar na galeria'),
              ),
              FilledButton.icon(
                onPressed: () => sharePoster(context, _key, 'leitura-${m.year}-${m.month.toString().padLeft(2, '0')}'),
                icon: const Icon(Icons.share, size: 20),
                label: const Text('Enviar'),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}
