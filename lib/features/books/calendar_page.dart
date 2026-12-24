import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:provider/provider.dart';

import '../../core/book_tint.dart';
import '../../core/prefs.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/undo.dart';
import '../../core/widgets.dart';
import '../../data/library_store.dart';
import '../../domain/book_history.dart';
import '../../domain/reading_calendar.dart';
import '../../domain/snapshot.dart';
import '../../domain/stats.dart';
import '../goals/goals_page.dart' show maybeCelebrateYearGoal;
import 'book_detail_page.dart';
import 'book_list_page.dart' show pickBook;
import 'calendar_share_page.dart';
import 'calendar_year_page.dart';
import 'finish_sheet.dart';
import 'diary.dart';
import 'history_text.dart';
import 'month_grid.dart';
import 'session_sheet.dart';

/// Calendário de leitura: o caminho de cada livro pelos dias, a capa no dia em
/// que ele termina e, a um toque, o que aconteceu em cada dia. O dia esquecido
/// também se registra por aqui.
class CalendarPage extends StatefulWidget {
  /// Mês aberto inicialmente (padrão: o atual).
  final DateTime? initialMonth;
  const CalendarPage({super.key, this.initialMonth});
  @override
  State<CalendarPage> createState() => _CalendarPageState();
}

DateTime _monthOf(int page) => DateTime(2000, 1 + page);
int _pageOf(DateTime d) => (d.year - 2000) * 12 + d.month - 1;

String monthName(DateTime d) => toSentence(DateFormat('MMMM', 'pt_BR').format(d));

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

  void _goto(int page) => (page - _page).abs() > 2
      ? _pager.jumpToPage(page)
      : _pager.animateToPage(page, duration: const Duration(milliseconds: 280), curve: Curves.easeOutCubic);

  Future<void> _year() async {
    final picked = await Navigator.of(context)
        .push<DateTime>(MaterialPageRoute(builder: (_) => CalendarYearPage(year: _monthOf(_page).year)));
    if (picked != null) _goto(_pageOf(picked));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final s = context.watch<LibraryStore>().snap;
    final month = _monthOf(_page);
    return Scaffold(
      floatingActionButton: _page == _nowPage
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _goto(_nowPage), icon: const Icon(Icons.today), label: const Text('Voltar para hoje')),
      body: Column(children: [
        Stack(clipBehavior: Clip.none, children: [
          ClipPath(
            clipper: const HeaderShape(drop: 30),
            child: Container(
              color: p.header,
              padding: EdgeInsets.fromLTRB(4, MediaQuery.paddingOf(context).top + 6, 4, 72),
              child: IconTheme.merge(
                data: const IconThemeData(color: Colors.white),
                child: Row(children: [
                  IconButton(
                      tooltip: 'Voltar', color: Colors.white, icon: const Icon(Icons.arrow_back), onPressed: () => Navigator.of(context).maybePop()),
                  Expanded(
                    child: Semantics(
                      button: true,
                      hint: 'Ver o ano',
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: _year,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 6),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(monthName(month),
                                  maxLines: 1,
                                  style: context.display(const TextStyle(color: Colors.white, fontSize: 26, height: 1.1, fontWeight: FontWeight.w600))),
                            ),
                            Row(mainAxisSize: MainAxisSize.min, children: [
                              Text('${month.year}', style: TextStyle(color: p.soft, fontSize: 14)),
                              Icon(Icons.arrow_drop_down, color: p.soft, size: 20),
                            ]),
                          ]),
                        ),
                      ),
                    ),
                  ),
                  IconButton(tooltip: 'Mês anterior', color: Colors.white, icon: const Icon(Icons.chevron_left, size: 28), onPressed: () => _goto(_page - 1)),
                  IconButton(tooltip: 'Próximo mês', color: Colors.white, icon: const Icon(Icons.chevron_right, size: 28), onPressed: () => _goto(_page + 1)),
                  IconButton(
                    tooltip: 'Enviar o mês em imagem',
                    color: Colors.white,
                    icon: const Icon(Icons.share, size: 22),
                    onPressed: dayRecords(s, DateRange.month(month.year, month.month)).isEmpty
                        ? null
                        : () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => CalendarSharePage(month: month))),
                  ),
                ]),
              ),
            ),
          ),
          Positioned(left: 16, right: 16, bottom: -34, child: SoftCard(padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 8), child: MonthTotals(month))),
        ]),
        const SizedBox(height: 46),
        Expanded(
          child: PageView.builder(
            controller: _pager,
            onPageChanged: (i) => setState(() => _page = i),
            itemBuilder: (_, i) => _Month(_monthOf(i)),
          ),
        ),
      ]),
    );
  }
}

/// Livros, páginas, tempo e dias do mês.
class MonthTotals extends StatelessWidget {
  final DateTime month;
  const MonthTotals(this.month, {super.key});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final s = context.watch<LibraryStore>().snap;
    final days = dayRecords(s, DateRange.month(month.year, month.month)).values;
    final books = days.fold<int>(0, (a, d) => a + d.finished.length);
    final pages = days.fold<int>(0, (a, d) => a + d.pages);
    final secs = days.fold<int>(0, (a, d) => a + d.seconds);
    Widget stat(String value, String label) => Expanded(
          child: Column(children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(value, style: context.display(TextStyle(fontSize: 20, height: 1.2, fontWeight: FontWeight.w600, color: p.text))),
            ),
            FittedBox(fit: BoxFit.scaleDown, child: Text(label, style: TextStyle(fontSize: 12.5, color: p.muted))),
          ]),
        );
    return Row(children: [
      stat('$books', books == 1 ? 'livro' : 'livros'),
      stat(Fmt.number(pages), pages == 1 ? 'página' : 'páginas'),
      if (secs >= 60) stat(Fmt.span(secs), 'lendo'),
      stat('${days.length}', days.length == 1 ? 'dia' : 'dias'),
    ]);
  }
}

/// Iniciais dos dias da semana, alinhadas à grade.
class WeekHeader extends StatelessWidget {
  final Color color;
  const WeekHeader({super.key, required this.color});
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.25,
          child: Row(children: [
            for (final d in const ['seg', 'ter', 'qua', 'qui', 'sex', 'sáb', 'dom'])
              Expanded(child: Text(d, textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: color))),
          ]),
        ),
      );
}

class _Month extends StatelessWidget {
  final DateTime month;
  const _Month(this.month);

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final p = context.pal;
    final r = DateRange.month(month.year, month.month);
    final trails = bookTrails(s, r), colors = bookMarks([for (final t in trails) t.book], p.card);
    final now = DateTime.now();
    final past = !month.isAfter(now);
    return ListView(padding: EdgeInsets.fromLTRB(16, 0, 16, bottomGap(context, 96)), children: [
      SoftCard(
        padding: const EdgeInsets.fromLTRB(8, 12, 8, 6),
        child: Column(children: [
          WeekHeader(color: p.muted),
          const SizedBox(height: 6),
          MonthGrid(month: month, surface: p.card, onDay: (d) => openDay(context, d)),
        ]),
      ),
      const SizedBox(height: 14),
      if (trails.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          child: Text(
            past ? 'Nada registrado neste mês. Toque num dia para anotar uma leitura antiga.' : 'Este mês ainda está em branco.',
            textAlign: TextAlign.center,
            style: TextStyle(color: p.muted, height: 1.4),
          ),
        )
      else
        SoftCard(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(children: [
            for (final (i, t) in trails.indexed)
              InkWell(
                onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => BookDetailPage(bookId: t.book.id))),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 7, 14, 7),
                  child: Row(children: [
                    Container(width: 4.5, height: 44, decoration: BoxDecoration(color: colors[i], borderRadius: BorderRadius.circular(3))),
                    const SizedBox(width: 10),
                    CoverImage(t.book, width: 32, radius: 3),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(t.book.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.text, fontWeight: FontWeight.w600)),
                        Text(_note(t, r), style: TextStyle(color: p.muted, fontSize: 13, height: 1.3)),
                      ]),
                    ),
                  ]),
                ),
              ),
          ]),
        ),
    ]);
  }

  static String _note(BookTrail t, DateRange r) {
    final pages = t.pagesIn(r), days = t.daysIn(r);
    final end = t.finished;
    return [
      if (days > 0) plural(days, 'dia', 'dias'),
      if (pages > 0) plural(pages, 'página', 'páginas'),
      if (end != null && r.contains(end)) 'terminado no dia ${end.day}' else if (days == 0) 'sem registro de dias',
    ].join(', ');
  }
}

/// O que aconteceu num dia, e o que faltou anotar.
Future<void> openDay(BuildContext context, DateTime day) => showSheet<void>(
      context: context,
      builder: (_) => _DaySheet(day: day, page: context),
    );

class _DaySheet extends StatelessWidget {
  final DateTime day;

  /// A tela de baixo: é nela que continuam as folhas abertas a partir desta.
  final BuildContext page;
  const _DaySheet({required this.day, required this.page});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final p = context.pal;
    final fmt = Fmt.of(store);
    final story = dayStory(s, day);
    final rec = dayRecords(s, DateRange.day(day))[dayOf(day)];
    final date = DateFormat("d 'de' MMMM", 'pt_BR').format(day);
    final sum = [
      if ((rec?.pages ?? 0) > 0) plural(rec!.pages, 'página', 'páginas'),
      if ((rec?.seconds ?? 0) >= 60) Fmt.duration(rec!.seconds),
    ].join(' em ');
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .8),
      child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(20, 20, 20, 16), children: [
        Text(date, style: context.display(TextStyle(fontSize: 24, height: 1.15, fontWeight: FontWeight.w600, color: p.text))),
        Text(toSentence(DateFormat('EEEE', 'pt_BR').format(day)) + (sum.isEmpty ? '' : '. $sum'), style: TextStyle(color: p.muted)),
        const SizedBox(height: 12),
        if (story.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text('Nada registrado. Leu e não anotou? Dá para registrar agora.', style: TextStyle(color: p.text, height: 1.4)),
          ),
        for (final x in story)
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () {
              Navigator.pop(context);
              Navigator.of(page).push(MaterialPageRoute<void>(builder: (_) => BookDetailPage(bookId: x.book.id)));
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                CoverImage(x.book, width: 48, radius: 4),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(x.book.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.text, fontWeight: FontWeight.w700)),
                    for (final e in x.entries)
                      if (historyText(e) case (icon: final icon, text: final text, detail: final detail))
                        Padding(
                          padding: const EdgeInsets.only(top: 5),
                          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Padding(padding: const EdgeInsets.only(top: 1), child: Icon(icon, size: 17, color: p.muted)),
                            const SizedBox(width: 7),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(
                                  '$text${detail == null ? '' : '. $detail'}${e is SessionDone ? ', às ${fmt.time(e.at!)}' : ''}',
                                  style: TextStyle(color: p.text, height: 1.35),
                                ),
                                if (e.comment case final c?) DiaryComment(c, maxLines: 4),
                              ]),
                            ),
                          ]),
                        ),
                    if (x.notes > 0)
                      Padding(
                        padding: const EdgeInsets.only(top: 5),
                        child: Row(children: [
                          Icon(Icons.edit_note, size: 17, color: p.muted),
                          const SizedBox(width: 7),
                          Expanded(child: Text(plural(x.notes, 'nota escrita', 'notas escritas'), style: TextStyle(color: p.text))),
                        ]),
                      ),
                  ]),
                ),
              ]),
            ),
          ),
        const SizedBox(height: 10),
        OverflowBar(alignment: MainAxisAlignment.start, spacing: 8, overflowSpacing: 4, children: [
          FilledButton.icon(
            onPressed: () => _log(context),
            icon: const Icon(Icons.timer_outlined, size: 20),
            label: const Text('Registrar leitura'),
          ),
          TextButton(onPressed: () => _finish(context), child: const Text('Terminei um livro')),
        ]),
      ]),
    );
  }

  Future<void> _log(BuildContext context) async {
    final s = context.read<LibraryStore>().snap;
    Navigator.pop(context);
    final b = await pickBook(page, title: 'O que você leu neste dia?', where: (b) => s.statusOf(b) != BookStatus.wishlist);
    if (b != null && page.mounted) await addManualSession(page, b.id, day: day);
  }

  Future<void> _finish(BuildContext context) async {
    final store = context.read<LibraryStore>();
    Navigator.pop(context);
    final messenger = ScaffoldMessenger.of(page);
    final b = await pickBook(page,
        title: 'Qual livro terminou neste dia?', where: (b) => store.snap.statusOf(b) != BookStatus.wishlist);
    if (b == null || !page.mounted) return;
    final now = DateTime.now();
    final at = dayOf(day) == dayOf(now) ? now : DateTime(day.year, day.month, day.day, 12);
    if (const {BookStatus.reading, BookStatus.paused}.contains(store.snap.statusOf(b))) return finishBook(page, b.id, when: at);
    final undo = await store.undoable(b.id, () => store.addPastRead(b.id, finishedAt: at));
    undoSnack(messenger, 'Marcado como lido.', undo);
    if (page.mounted) await maybeCelebrateYearGoal(page);
  }
}
