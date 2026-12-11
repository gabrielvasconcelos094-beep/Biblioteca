import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/prefs.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/book_repository.dart';
import '../../data/library_store.dart';
import '../../domain/snapshot.dart';
import '../../domain/stats.dart';
import '../add_book/add_book_flow.dart';
import '../books/book_detail_page.dart';
import '../books/book_list_page.dart';
import '../books/calendar_page.dart';
import '../books/random_draw_page.dart';
import '../books/rewind_page.dart';
import '../diagnostics/diagnostics_page.dart';
import '../organize/organize_pages.dart';
import '../shelves/locator_page.dart';
import '../shelves/shelves_page.dart';
import '../stats/stats_page.dart';
import '../timer/reading_timer_page.dart';

/// Ids dos cards (usados também nas configurações do Início).
const kHomeCards = <String, String>{
  'reading': 'Lendo agora',
  'daily': 'Meta de hoje',
  'yearly': 'Meta do ano',
  'streak': 'Sequência de leitura',
  'lists': 'Minhas listas',
  'organize': 'Coleções, séries e tags',
  'shelves': 'Estantes e Localizador',
  'extras': 'Calendário, sorteio e retrospectiva',
};

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _taps = 0;
  Timer? _tapReset;

  /// 5 toques no título abrem o diagnóstico do leitor (útil em teste de campo).
  void _titleTap() {
    _tapReset?.cancel();
    _tapReset = Timer(const Duration(seconds: 2), () => _taps = 0);
    if (++_taps >= 5) {
      _taps = 0;
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const DiagnosticsPage()));
    }
  }

  void _go(Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final hidden = store.hiddenHomeCards;
    final now = DateTime.now();
    final p = context.pal;

    final reading = s.withStatus(BookStatus.reading);
    final children = <Widget>[
      if (s.books.isEmpty)
        EmptyState(
          icon: Icons.menu_book_outlined,
          text: 'Sua biblioteca está vazia.\nToque no botão + para ler o código de barras de um livro.',
        ),
      StreamBuilder<int>(
        stream: context.read<BookRepository>().watchPendingCount(),
        builder: (_, snap) => (snap.data ?? 0) == 0 ? const SizedBox.shrink() : _PendingBanner(count: snap.data!),
      ),
      if (!hidden.contains('reading') && s.books.isNotEmpty) ...[
        const SectionTitle('Lendo agora'),
        if (reading.isEmpty)
          Card(
            child: ListTile(
              leading: Icon(Icons.auto_stories, color: p.primary),
              title: const Text('Nenhum livro em leitura'),
              subtitle: const Text('Abra um livro e toque em “Começar a ler”.'),
              onTap: () => _go(const BookListPage(filter: BookFilter(status: BookStatus.notStarted), title: 'Não iniciados')),
            ),
          )
        else
          _ReadingPager(books: reading, onOpen: (b) => _go(BookDetailPage(bookId: b.id)), onRead: (b) => _go(ReadingTimerPage(bookId: b.id))),
      ],
      if (!hidden.contains('daily') && s.books.isNotEmpty) _DailyCard(onTap: () => _go(const StatsPage())),
      if (!hidden.contains('yearly') && s.books.isNotEmpty) _YearlyCard(year: now.year, onTap: () => _go(const StatsPage())),
      if (!hidden.contains('streak') && s.books.isNotEmpty) _StreakCard(now: now, onTap: () => _go(const CalendarPage())),
      if (!hidden.contains('lists') && s.books.isNotEmpty) ...[
        const SectionTitle('Minhas listas'),
        _ListsGrid(go: _go),
      ],
      if (!hidden.contains('organize') && s.books.isNotEmpty) ...[
        const SectionTitle('Organizar'),
        Card(
          child: Column(children: [
            ListTile(
              leading: Icon(Icons.collections_bookmark_outlined, color: p.primary),
              title: const Text('Coleções'),
              trailing: Text('${s.collections.length}'),
              onTap: () => _go(const CollectionsPage()),
            ),
            ListTile(
              leading: Icon(Icons.format_list_numbered, color: p.primary),
              title: const Text('Séries'),
              trailing: Text('${s.series.length}'),
              onTap: () => _go(const SeriesPage()),
            ),
            ListTile(
              leading: Icon(Icons.sell_outlined, color: p.primary),
              title: const Text('Tags'),
              trailing: Text('${s.tags.length}'),
              onTap: () => _go(const TagsPage()),
            ),
          ]),
        ),
      ],
      if (!hidden.contains('shelves') && s.books.isNotEmpty) ...[
        const SectionTitle('Onde está cada livro'),
        Card(
          child: Column(children: [
            ListTile(
              leading: Icon(Icons.search, color: p.primary),
              title: const Text('Localizador'),
              subtitle: const Text('Busque por título, autor ou ISBN'),
              onTap: () => _go(const LocatorPage()),
            ),
            ListTile(
              leading: Icon(Icons.shelves, color: p.primary),
              title: const Text('Estantes e prateleiras'),
              trailing: Text('${s.bookcases.length}'),
              onTap: () => _go(const ShelvesPage()),
            ),
          ]),
        ),
      ],
      if (!hidden.contains('extras') && s.books.isNotEmpty) ...[
        const SectionTitle('Mais'),
        Card(
          child: Column(children: [
            ListTile(
              leading: Icon(Icons.calendar_month_outlined, color: p.primary),
              title: const Text('Calendário de leitura'),
              onTap: () => _go(const CalendarPage()),
            ),
            ListTile(
              leading: Icon(Icons.casino_outlined, color: p.primary),
              title: const Text('Sortear o próximo livro'),
              onTap: () => _go(const RandomDrawPage()),
            ),
            ListTile(
              leading: Icon(Icons.auto_awesome_outlined, color: p.primary),
              title: const Text('Retrospectiva do ano'),
              onTap: () => _go(RewindPage(year: now.year)),
            ),
          ]),
        ),
      ],
    ];

    return Column(children: [
      CurvedHeader(
        title: 'Biblioteca',
        subtitle: reading.isEmpty ? 'O que você leu hoje?' : 'Continue de onde parou',
        onTitleTap: _titleTap,
        actions: [
          IconButton(
            tooltip: 'Buscar',
            icon: const Icon(Icons.search),
            onPressed: () => _go(const BookListPage(filter: BookFilter(), title: 'Todos os livros', autofocusSearch: true)),
          ),
          IconButton(
            tooltip: 'Estatísticas',
            icon: const Icon(Icons.bar_chart),
            onPressed: () => _go(const StatsPage()),
          ),
        ],
      ),
      Expanded(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
          children: [for (final w in children) Padding(padding: const EdgeInsets.only(bottom: 10), child: w)],
        ),
      ),
    ]);
  }
}

class _ReadingPager extends StatefulWidget {
  final List<BookRow> books;
  final ValueChanged<BookRow> onOpen;
  final ValueChanged<BookRow> onRead;
  const _ReadingPager({required this.books, required this.onOpen, required this.onRead});
  @override
  State<_ReadingPager> createState() => _ReadingPagerState();
}

class _ReadingPagerState extends State<_ReadingPager> {
  final _ctl = PageController(viewportFraction: .94);
  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    return SizedBox(
      height: 176,
      child: PageView.builder(
        controller: _ctl,
        itemCount: widget.books.length,
        itemBuilder: (_, i) {
          final b = widget.books[i];
          final page = s.currentPage(b);
          final remain = (b.pageCount != null) ? (b.pageCount! - page) : null;
          final minutes = remain == null ? null : (remain / store.pagesPerHour * 60).round();
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Card(
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => widget.onOpen(b),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(children: [
                    CoverImage(b, width: 80),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(b.title, maxLines: 2, overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                        const SizedBox(height: 6),
                        LinearProgressIndicator(
                          value: s.progress(b),
                          minHeight: 8,
                          borderRadius: BorderRadius.circular(6),
                          backgroundColor: context.pal.muted.withValues(alpha: .18),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          b.pageCount == null ? 'Página $page' : 'Página $page de ${b.pageCount}  •  ${(s.progress(b) * 100).round()}%',
                          style: TextStyle(fontSize: 12, color: context.pal.muted),
                        ),
                        if (store.showRemainingTime && minutes != null && minutes > 0)
                          Text('Faltam ~${Fmt.duration(minutes * 60)}',
                              style: TextStyle(fontSize: 12, color: context.pal.muted)),
                        const Spacer(),
                        Align(
                          alignment: Alignment.centerRight,
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8)),
                            onPressed: () => widget.onRead(b),
                            icon: const Icon(Icons.timer_outlined, size: 18),
                            label: const Text('Ler agora'),
                          ),
                        ),
                      ]),
                    ),
                  ]),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _DailyCard extends StatelessWidget {
  final VoidCallback onTap;
  const _DailyCard({required this.onTap});
  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final secs = secondsToday(store.snap, DateTime.now());
    final goal = store.dailyGoalMinutes * 60;
    final v = goal == 0 ? 0.0 : secs / goal;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(children: [
            RingProgress(
              value: v,
              size: 72,
              color: v >= 1 ? BibliotecaColors.ok : null,
              child: Text('${(v * 100).round()}%', style: const TextStyle(fontWeight: FontWeight.w800)),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Meta de hoje', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                Text(goal == 0
                    ? 'Hoje: ${Fmt.duration(secs)} (sem meta definida)'
                    : '${Fmt.duration(secs)} de ${Fmt.duration(goal)}'),
                if (v >= 1) const Text('Meta batida! 🎉'),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class _YearlyCard extends StatelessWidget {
  final int year;
  final VoidCallback onTap;
  const _YearlyCard({required this.year, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final done = booksDoneInYear(store.snap, year);
    final goal = store.yearlyGoalBooks;
    final v = goal == 0 ? 0.0 : done / goal;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(children: [
            RingProgress(
              value: v,
              size: 72,
              color: v >= 1 ? BibliotecaColors.ok : null,
              child: Text('$done', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 20)),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Meta de $year', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                Text(goal == 0 ? '$done livros lidos (sem meta definida)' : '$done de $goal livros'),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class _StreakCard extends StatelessWidget {
  final DateTime now;
  final VoidCallback onTap;
  const _StreakCard({required this.now, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final st = streak(context.watch<LibraryStore>().snap, now);
    return Card(
      child: ListTile(
        onTap: onTap,
        leading: Icon(Icons.local_fire_department, color: st.current > 0 ? Colors.deepOrange : context.pal.muted, size: 32),
        title: Text(st.current == 0 ? 'Sem sequência ativa' : '${st.current} ${st.current == 1 ? 'dia' : 'dias'} seguidos',
            style: const TextStyle(fontWeight: FontWeight.w800)),
        subtitle: Text('Melhor sequência: ${st.best} ${st.best == 1 ? 'dia' : 'dias'}'),
        trailing: const Icon(Icons.chevron_right),
      ),
    );
  }
}

class _ListsGrid extends StatelessWidget {
  final void Function(Widget) go;
  const _ListsGrid({required this.go});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    int n(BookStatus st) => s.withStatus(st).length;
    final items = <(String, IconData, int, BookFilter)>[
      ('Todos', Icons.menu_book, s.books.length, const BookFilter()),
      ('Lidos', Icons.check_circle_outline, n(BookStatus.done), const BookFilter(status: BookStatus.done)),
      ('Lendo', Icons.auto_stories, n(BookStatus.reading), const BookFilter(status: BookStatus.reading)),
      ('Não iniciados', Icons.bookmark_border, n(BookStatus.notStarted), const BookFilter(status: BookStatus.notStarted)),
      ('Quero ler', Icons.favorite_border, n(BookStatus.wishlist), const BookFilter(status: BookStatus.wishlist)),
      ('Pausados', Icons.pause_circle_outline, n(BookStatus.paused), const BookFilter(status: BookStatus.paused)),
      ('Abandonados', Icons.cancel_outlined, n(BookStatus.gaveUp), const BookFilter(status: BookStatus.gaveUp)),
      ('Comprados', Icons.shopping_bag_outlined, s.books.where((b) => b.acquisition == 'purchased').length, const BookFilter(acquisition: 'purchased')),
      ('Alugados', Icons.event_repeat, s.books.where((b) => b.acquisition == 'rented' || b.acquisition == 'borrowed').length, const BookFilter(acquisition: 'rented')),
    ];
    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      childAspectRatio: 1.15,
      children: [
        for (final it in items)
          Card(
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => go(BookListPage(filter: it.$4, title: it.$1)),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(it.$2, color: context.pal.primary),
                const SizedBox(height: 4),
                Text('${it.$3}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
                Text(it.$1, style: TextStyle(fontSize: 11, color: context.pal.muted), textAlign: TextAlign.center),
              ]),
            ),
          ),
      ],
    );
  }
}

class _PendingBanner extends StatefulWidget {
  final int count;
  const _PendingBanner({required this.count});
  @override
  State<_PendingBanner> createState() => _PendingBannerState();
}

class _PendingBannerState extends State<_PendingBanner> {
  bool _busy = false;
  @override
  Widget build(BuildContext context) => Card(
        color: BibliotecaColors.secondary.withValues(alpha: .35),
        child: ListTile(
          leading: Icon(Icons.cloud_sync, color: Colors.brown.shade700),
          title: Text(widget.count == 1 ? '1 livro com dados pendentes' : '${widget.count} livros com dados pendentes',
              style: const TextStyle(color: Colors.black87)),
          subtitle: const Text('Foram salvos só com o ISBN.', style: TextStyle(color: Colors.black54)),
          trailing: _busy
              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
              : TextButton(
                  onPressed: () async {
                    final flow = context.read<AddBookFlow>();
                    final messenger = ScaffoldMessenger.of(context);
                    setState(() => _busy = true);
                    final n = await flow.completePending(force: true);
                    if (!mounted) return;
                    setState(() => _busy = false);
                    messenger.showSnackBar(SnackBar(
                        content: Text(n > 0
                            ? '$n livro(s) completado(s).'
                            : 'Ainda sem resposta dos serviços — tente de novo mais tarde.')));
                  },
                  child: const Text('Completar'),
                ),
        ),
      );
}
