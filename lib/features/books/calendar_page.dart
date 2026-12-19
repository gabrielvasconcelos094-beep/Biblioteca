import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/prefs.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/stats.dart';
import 'book_detail_page.dart';

/// Calendário de leitura. Cada dia mostra a capa (e a nota) do livro concluído;
/// dias só de leitura ganham cor proporcional ao tempo lido e o tempo escrito.
/// Deslize para trocar de mês, toque no mês para saltar, toque num dia para ver o que aconteceu.
class CalendarPage extends StatefulWidget {
  /// Mês aberto inicialmente (padrão: o atual).
  final DateTime? initialMonth;
  const CalendarPage({super.key, this.initialMonth});
  @override
  State<CalendarPage> createState() => _CalendarPageState();
}

DateTime _monthOf(int page) => DateTime(2000, 1 + page);
int _pageOf(DateTime d) => (d.year - 2000) * 12 + d.month - 1;

class _CalendarPageState extends State<CalendarPage> {
  late final PageController _pager;
  late int _page;
  final int _nowPage = _pageOf(DateTime.now());

  @override
  void initState() {
    super.initState();
    _page = widget.initialMonth == null ? _nowPage : _pageOf(widget.initialMonth!);
    _pager = PageController(initialPage: _page);
  }

  @override
  void dispose() {
    _pager.dispose();
    super.dispose();
  }

  void _goto(int page) => _pager.animateToPage(page, duration: const Duration(milliseconds: 280), curve: Curves.easeOutCubic);

  Future<void> _pickMonth() async {
    final cur = _monthOf(_page);
    final picked = await showModalBottomSheet<DateTime>(
      context: context,
      showDragHandle: true,
      builder: (_) => _MonthPicker(initial: cur),
    );
    if (picked != null) _goto(_pageOf(picked));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final store = context.watch<LibraryStore>();
    final fmt = Fmt.of(store);
    final month = _monthOf(_page);
    final r = DateRange(month, DateTime(month.year, month.month + 1));
    final s = store.snap;
    final done = finishedByDay(s, r);
    final secs = secondsPerDay(s, r);
    var pages = 0;
    for (final ses in s.sessions) {
      if (r.contains(ses.startedAt) && ses.endPage > ses.startPage) pages += ses.endPage - ses.startPage;
    }
    final books = done.values.fold<int>(0, (a, b) => a + b.length);
    final total = secs.values.fold<int>(0, (a, b) => a + b);
    final name = fmt.monthYear(month);

    return Scaffold(
      backgroundColor: p.background,
      body: Column(children: [
        Stack(clipBehavior: Clip.none, children: [
          ClipPath(
            clipper: const HeaderShape(drop: 30),
            child: Container(
              color: p.primary,
              padding: EdgeInsets.fromLTRB(4, MediaQuery.of(context).padding.top + 4, 4, 70),
              child: Row(children: [
                IconButton(icon: const Icon(Icons.arrow_back, color: Colors.white), onPressed: () => Navigator.of(context).maybePop()),
                IconButton(icon: const Icon(Icons.chevron_left, color: Colors.white, size: 30), tooltip: 'Mês anterior', onPressed: () => _goto(_page - 1)),
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: _pickMonth,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Flexible(
                          child: Text(name[0].toUpperCase() + name.substring(1),
                              maxLines: 1, overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700)),
                        ),
                        const Icon(Icons.arrow_drop_down, color: Colors.white70),
                      ]),
                    ),
                  ),
                ),
                IconButton(icon: const Icon(Icons.chevron_right, color: Colors.white, size: 30), tooltip: 'Próximo mês', onPressed: () => _goto(_page + 1)),
                SizedBox(
                  width: 48,
                  child: _page == _nowPage
                      ? null
                      : IconButton(icon: const Icon(Icons.today, color: Colors.white), tooltip: 'Ir para hoje', onPressed: () => _goto(_nowPage)),
                ),
              ]),
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: -34,
            child: SoftCard(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
              child: Row(children: [
                _Stat('$books', books == 1 ? 'livro' : 'livros'),
                _Stat('$pages', 'páginas'),
                _Stat(total == 0 ? '0' : Fmt.duration(total), 'lendo'),
                _Stat('${secs.length}', secs.length == 1 ? 'dia' : 'dias'),
              ]),
            ),
          ),
        ]),
        const SizedBox(height: 44),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(children: [
            for (var i = 0; i < 7; i++)
              Expanded(
                child: Center(
                  child: Text(const ['seg', 'ter', 'qua', 'qui', 'sex', 'sáb', 'dom'][i],
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: i == 6 ? _sunday : p.muted)),
                ),
              ),
          ]),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: PageView.builder(
            controller: _pager,
            onPageChanged: (i) => setState(() => _page = i),
            itemBuilder: (_, i) => _MonthGrid(month: _monthOf(i)),
          ),
        ),
      ]),
    );
  }
}

const _sunday = Color(0xFFD0543F);

class _Stat extends StatelessWidget {
  final String value, label;
  const _Stat(this.value, this.label);
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Expanded(
      child: Column(children: [
        Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.primary)),
        Text(label, style: TextStyle(fontSize: 12, color: p.muted)),
      ]),
    );
  }
}

class _MonthGrid extends StatelessWidget {
  final DateTime month;
  const _MonthGrid({required this.month});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final p = context.pal;
    final r = DateRange(month, DateTime(month.year, month.month + 1));
    final done = finishedByDay(s, r);
    final secs = secondsPerDay(s, r);
    final lead = month.weekday - 1; // segunda = 0
    final days = DateTime(month.year, month.month + 1, 0).day;
    final rows = ((lead + days) / 7).ceil();
    final goal = (store.dailyGoalMinutes <= 0 ? 30 : store.dailyGoalMinutes) * 60;
    final today = dayOf(DateTime.now());

    return LayoutBuilder(builder: (_, c) {
      final cw = (c.maxWidth - 32) / 7;
      final coverW = cw - 8;
      final cellH = 24 + coverW * 1.45 + 16;
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
        child: Container(
          decoration: BoxDecoration(
            color: p.card,
            borderRadius: BorderRadius.circular(20),
            boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 8, offset: Offset(0, 2))],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(children: [
            for (var row = 0; row < rows; row++)
              Container(
                decoration: BoxDecoration(border: row == 0 ? null : Border(top: BorderSide(color: p.muted.withValues(alpha: .18)))),
                child: Row(children: [
                  for (var col = 0; col < 7; col++)
                    Builder(builder: (_) {
                      final d = row * 7 + col - lead + 1;
                      if (d < 1 || d > days) return SizedBox(width: cw, height: cellH);
                      final day = DateTime(month.year, month.month, d);
                      final books = done[day] ?? const <BookRow>[];
                      final sec = secs[day] ?? 0;
                      return _DayCell(
                        width: cw,
                        height: cellH,
                        coverW: coverW,
                        day: day,
                        books: books,
                        seconds: sec,
                        heat: goal == 0 ? 0 : (sec / goal).clamp(0, 1).toDouble(),
                        isToday: day == today,
                        isFuture: day.isAfter(today),
                        sunday: col == 6,
                        onTap: (books.isEmpty && sec == 0) ? null : () => _openDay(context, day),
                      );
                    }),
                ]),
              ),
          ]),
        ),
      );
    });
  }
}

class _DayCell extends StatelessWidget {
  final double width, height, coverW, heat;
  final DateTime day;
  final List<BookRow> books;
  final int seconds;
  final bool isToday, isFuture, sunday;
  final VoidCallback? onTap;
  const _DayCell({
    required this.width,
    required this.height,
    required this.coverW,
    required this.day,
    required this.books,
    required this.seconds,
    required this.heat,
    required this.isToday,
    required this.isFuture,
    required this.sunday,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final numColor = isToday ? Colors.white : (sunday ? _sunday : p.text).withValues(alpha: isFuture ? .4 : 1);
    return SizedBox(
      width: width,
      height: height,
      child: Material(
        color: seconds > 0 ? p.primary.withValues(alpha: .07 + .20 * heat) : Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Column(children: [
            const SizedBox(height: 4),
            Container(
              width: 22,
              height: 22,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: isToday ? p.primary : Colors.transparent, shape: BoxShape.circle),
              child: Text('${day.day}', style: TextStyle(fontSize: 13, fontWeight: isToday ? FontWeight.w800 : FontWeight.w500, color: numColor)),
            ),
            const SizedBox(height: 2),
            if (books.isNotEmpty) ...[
              Stack(clipBehavior: Clip.none, children: [
                Container(
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(3), boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 3, offset: Offset(0, 1))]),
                  child: CoverImage(books.first, width: coverW, height: coverW * 1.45, radius: 3),
                ),
                if (books.length > 1)
                  Positioned(
                    right: -3,
                    top: -3,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                      decoration: BoxDecoration(color: p.primaryDark, borderRadius: BorderRadius.circular(8)),
                      child: Text('+${books.length - 1}', style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w700)),
                    ),
                  ),
              ]),
              const SizedBox(height: 2),
              _Stars(books.first.rating ?? 0, width: coverW),
            ] else if (seconds > 0)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(Fmt.duration(seconds), textAlign: TextAlign.center, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: p.primaryDark)),
              ),
          ]),
        ),
      ),
    );
  }
}

class _Stars extends StatelessWidget {
  final double rating, width;
  const _Stars(this.rating, {required this.width});
  @override
  Widget build(BuildContext context) {
    if (rating <= 0) return SizedBox(height: 10, width: width);
    final size = (width / 5).clamp(6.0, 11.0);
    return SizedBox(
      height: 10,
      width: width,
      child: FittedBox(
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 1; i <= 5; i++)
            Icon(rating >= i ? Icons.star : (rating >= i - .5 ? Icons.star_half : Icons.star_border), size: size, color: BibliotecaColors.secondary),
        ]),
      ),
    );
  }
}

void _openDay(BuildContext context, DateTime day) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _DaySheet(day: day),
  );
}

class _DaySheet extends StatelessWidget {
  final DateTime day;
  const _DaySheet({required this.day});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final p = context.pal;
    final fmt = Fmt.of(store);
    final r = DateRange(day, day.add(const Duration(days: 1)));
    final finished = finishedByDay(s, r)[day] ?? const <BookRow>[];
    final sessions = s.sessions.where((x) => r.contains(x.startedAt)).toList()..sort((a, b) => a.startedAt.compareTo(b.startedAt));
    final total = sessions.fold<int>(0, (a, b) => a + b.seconds);
    void open(int id) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => BookDetailPage(bookId: id)));
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * .75),
      child: ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 28), shrinkWrap: true, children: [
        Text(fmt.date(day), style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: p.text)),
        Text(total == 0 ? 'Sem sessões de leitura' : 'Você leu ${Fmt.duration(total)} neste dia', style: TextStyle(color: p.muted)),
        if (finished.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(finished.length == 1 ? 'Livro concluído' : 'Livros concluídos', style: TextStyle(fontWeight: FontWeight.w700, color: p.text)),
          for (final b in finished)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: CoverImage(b, width: 40, radius: 4),
              title: Text(b.title, maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: b.rating == null ? null : _Stars(b.rating!, width: 70),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => open(b.id),
            ),
        ],
        if (sessions.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text('Sessões', style: TextStyle(fontWeight: FontWeight.w700, color: p.text)),
          for (final x in sessions)
            Builder(builder: (_) {
              final b = s.book(x.bookId);
              final pg = x.endPage > x.startPage ? ' • ${x.endPage - x.startPage} págs.' : '';
              return ListTile(
                contentPadding: EdgeInsets.zero,
                leading: b == null ? null : CoverImage(b, width: 40, radius: 4),
                title: Text(b?.title ?? 'Livro removido', maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text('${fmt.time(x.startedAt)} • ${Fmt.duration(x.seconds)}$pg'),
                trailing: b == null ? null : const Icon(Icons.chevron_right),
                onTap: b == null ? null : () => open(b.id),
              );
            }),
        ],
      ]),
    );
  }
}

class _MonthPicker extends StatefulWidget {
  final DateTime initial;
  const _MonthPicker({required this.initial});
  @override
  State<_MonthPicker> createState() => _MonthPickerState();
}

class _MonthPickerState extends State<_MonthPicker> {
  late int _year = widget.initial.year;
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final fmt = Fmt('dd/MM/yyyy', true);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          IconButton(icon: const Icon(Icons.chevron_left), onPressed: () => setState(() => _year--)),
          SizedBox(width: 90, child: Text('$_year', textAlign: TextAlign.center, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700))),
          IconButton(icon: const Icon(Icons.chevron_right), onPressed: () => setState(() => _year++)),
        ]),
        const SizedBox(height: 8),
        Wrap(spacing: 10, runSpacing: 10, children: [
          for (var m = 1; m <= 12; m++)
            ChoiceChip(
              label: SizedBox(width: 44, child: Text(fmt.monthShort(m), textAlign: TextAlign.center)),
              selected: _year == widget.initial.year && m == widget.initial.month,
              selectedColor: p.primary,
              labelStyle: TextStyle(color: _year == widget.initial.year && m == widget.initial.month ? Colors.white : p.text),
              onSelected: (_) => Navigator.of(context).pop(DateTime(_year, m)),
            ),
        ]),
      ]),
    );
  }
}
