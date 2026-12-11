import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/prefs.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/library_store.dart';
import '../../domain/stats.dart';
import 'book_detail_page.dart';

/// Calendário de leitura: capas dos livros concluídos no dia e marcação dos
/// dias com sessões de leitura.
class CalendarPage extends StatefulWidget {
  const CalendarPage({super.key});
  @override
  State<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends State<CalendarPage> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final fmt = Fmt.of(store);
    final r = DateRange(_month, DateTime(_month.year, _month.month + 1));
    final done = finishedByDay(s, r);
    final secs = secondsPerDay(s, r);
    final first = _month.weekday % 7; // domingo = 0
    final days = DateTime(_month.year, _month.month + 1, 0).day;
    final st = streak(s, DateTime.now());
    final p = context.pal;
    return Scaffold(
      appBar: AppBar(title: const Text('Calendário de leitura')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Card(
          child: ListTile(
            leading: const Icon(Icons.local_fire_department, color: Colors.deepOrange),
            title: Text('${st.current} dia(s) seguidos • melhor: ${st.best}'),
          ),
        ),
        const SizedBox(height: 10),
        Row(children: [
          IconButton(onPressed: () => setState(() => _month = DateTime(_month.year, _month.month - 1)), icon: const Icon(Icons.chevron_left)),
          Expanded(child: Text(fmt.monthYear(_month), textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18))),
          IconButton(onPressed: () => setState(() => _month = DateTime(_month.year, _month.month + 1)), icon: const Icon(Icons.chevron_right)),
        ]),
        Row(children: [
          for (final d in ['D', 'S', 'T', 'Q', 'Q', 'S', 'S']) Expanded(child: Center(child: Text(d, style: TextStyle(color: p.muted, fontSize: 12)))),
        ]),
        const SizedBox(height: 6),
        GridView.count(
          crossAxisCount: 7,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: .62,
          mainAxisSpacing: 4,
          crossAxisSpacing: 4,
          children: [
            for (var i = 0; i < first; i++) const SizedBox.shrink(),
            for (var d = 1; d <= days; d++)
              Builder(builder: (_) {
                final day = DateTime(_month.year, _month.month, d);
                final books = done[day] ?? const [];
                final read = (secs[day] ?? 0) > 0;
                final today = dayOf(DateTime.now()) == day;
                return InkWell(
                  onTap: books.isEmpty ? null : () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => BookDetailPage(bookId: books.first.id))),
                  child: Container(
                    decoration: BoxDecoration(
                      color: read ? p.primary.withValues(alpha: .18) : p.card,
                      borderRadius: BorderRadius.circular(8),
                      border: today ? Border.all(color: p.primary, width: 2) : null,
                    ),
                    child: Column(children: [
                      Text('$d', style: TextStyle(fontSize: 11, fontWeight: read ? FontWeight.w800 : FontWeight.w400)),
                      Expanded(
                        child: books.isEmpty
                            ? const SizedBox.shrink()
                            : Padding(padding: const EdgeInsets.fromLTRB(2, 0, 2, 2), child: CoverImage(books.first, width: 30, radius: 4)),
                      ),
                    ]),
                  ),
                );
              }),
          ],
        ),
        const SizedBox(height: 10),
        Text('Dias marcados em azul tiveram sessão de leitura; a capa mostra o livro concluído no dia.', style: TextStyle(fontSize: 12, color: p.muted)),
      ]),
    );
  }
}
