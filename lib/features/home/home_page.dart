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
import '../../domain/goals.dart';
import '../../domain/stats.dart';
import '../add_book/add_book_flow.dart';
import '../add_book/add_book_launcher.dart';
import '../books/book_detail_page.dart';
import '../books/book_list_page.dart';
import '../books/calendar_page.dart';
import '../books/random_draw_page.dart';
import '../books/rewind_page.dart';
import '../diagnostics/diagnostics_page.dart';
import '../goals/goal_widgets.dart';
import '../../domain/reading_plan.dart';
import '../goals/goals_page.dart';
import '../goals/plan_page.dart';
import '../notes/note_edit_page.dart';
import '../organize/organize_pages.dart';
import '../settings/settings_page.dart';
import '../shelves/locator_page.dart';
import '../shelves/shelves_page.dart';
import '../stats/stats_page.dart';
import '../timer/reading_timer_page.dart';

/// Ids dos cards (usados também nas configurações do Início).
const kHomeCards = <String, String>{
  'reading': 'Livros em leitura',
  'later': 'Livros para ler mais tarde',
  'lists': 'Lista de desejos e comprados',
  'calendar': 'Calendário de livros',
  'streak': 'Série (dias seguidos)',
  'daily': 'Estatísticas diárias',
  'yearly': 'Estatísticas anuais',
  'language': 'Estatísticas por idioma',
  'rewind': 'Rebobinar',
  'tags': 'Estatísticas de tags',
  'collections': 'Coleções',
  'series': 'Séries',
  'paused': 'Pausados e abandonados',
  'shelves': 'Estantes e Localizador',
  'extras': 'Sortear próximo livro',
};

class HomePage extends StatefulWidget {
  /// Relógio injetável (testes do convite de meta).
  final DateTime? now;
  const HomePage({super.key, this.now});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _taps = 0;
  Timer? _tapReset;
  final _pager = PageController(viewportFraction: .88);
  int _page = 0;

  @override
  void dispose() {
    _tapReset?.cancel();
    _pager.dispose();
    super.dispose();
  }

  /// 5 toques no título abrem o diagnóstico do leitor (útil em teste de campo).
  void _titleTap() {
    _tapReset?.cancel();
    _tapReset = Timer(const Duration(seconds: 2), () => _taps = 0);
    if (++_taps >= 5) {
      _taps = 0;
      _go(const DiagnosticsPage());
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
    final later = s.withStatus(BookStatus.notStarted);
    final paused = s.withStatus(BookStatus.paused);
    final gaveUp = s.withStatus(BookStatus.gaveUp);
    final wish = s.withStatus(BookStatus.wishlist);
    final purchased = s.books.where((b) => b.acquisition == 'purchased').toList();
    final pageIdx = _page.clamp(0, reading.length);
    final focus = (pageIdx >= 1 && pageIdx <= reading.length) ? reading[pageIdx - 1] : null;

    Widget row2(Widget a, Widget b) => IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(child: a),
            const SizedBox(width: 12),
            Expanded(child: b),
          ]),
        );

    final body = <Widget>[
      StreamBuilder<int>(
        stream: context.read<BookRepository>().watchPendingCount(),
        builder: (_, snap) => (snap.data ?? 0) == 0 ? const SizedBox.shrink() : _PendingBanner(count: snap.data!),
      ),
      if (goalPromptYear(s.settings, widget.now ?? now) case final y?) _GoalPromptCard(year: y, now: widget.now ?? now),
      if (!hidden.contains('reading') && reading.isNotEmpty)
        SoftCard(
          onTap: () => _go(const BookListPage(filter: BookFilter(status: BookStatus.reading), title: 'Lendo')),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          child: Row(children: [
            Expanded(child: Text('Você está lendo ${reading.length} ${reading.length == 1 ? 'livro' : 'livros'}.', style: TextStyle(fontSize: 17, color: p.text))),
            _OverlapCovers(books: reading.take(3).toList()),
          ]),
        ),
      if (!hidden.contains('later')) ...[
        HighlightTitle('Livros para ler mais tarde', onMore: () => _go(const BookListPage(filter: BookFilter(status: BookStatus.notStarted), title: 'Para ler mais tarde'))),
        _LaterRow(books: later, onAdd: () => showAddBookMenu(context), onOpen: (b) => _go(BookDetailPage(bookId: b.id))),
      ],
      if (!hidden.contains('lists'))
        row2(
          _CountCard(title: 'Lista de Desejos', n: wish.length, unit: 'livros', icon: Icons.favorite, onTap: () => _go(const BookListPage(filter: BookFilter(status: BookStatus.wishlist), title: 'Lista de Desejos'))),
          _CountCard(title: 'Livros comprados', n: purchased.length, unit: 'livros', icon: Icons.payments_outlined, onTap: () => _go(const BookListPage(filter: BookFilter(acquisition: 'purchased'), title: 'Livros comprados'))),
        ),
      if (!hidden.contains('calendar'))
        SoftCard(
          onTap: () => _go(const CalendarPage()),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Calendário de livros', style: TextStyle(fontSize: 20, color: p.text)),
                Text('Quanto você leu este mês?', style: TextStyle(color: p.muted)),
              ]),
            ),
            Icon(Icons.calendar_month, size: 42, color: p.muted.withValues(alpha: .35)),
          ]),
        ),
      if (!hidden.contains('streak')) _StreakCard(now: now, onTap: () => _go(const CalendarPage())),
      if (!hidden.contains('daily')) _DailyCard(onTap: () => _go(const StatsPage())),
      if (!hidden.contains('yearly')) _YearlyCard(year: now.year, onTap: () => _go(const StatsPage())),
      if (!hidden.contains('language'))
        SoftCard(
          onTap: () => _go(const StatsPage()),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Estatísticas por idioma', style: TextStyle(fontSize: 20, color: p.text)),
                Text('Livros, páginas e horas por idioma', style: TextStyle(color: p.muted)),
              ]),
            ),
            Icon(Icons.translate, size: 38, color: p.muted.withValues(alpha: .35)),
          ]),
        ),
      if (!hidden.contains('rewind')) ...[
        const HighlightTitle('Rebobinar'),
        _RewindRow(onTap: (y) => _go(RewindPage(year: y))),
      ],
      if (!hidden.contains('tags'))
        SoftCard(
          onTap: () => _go(const TagsPage()),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Estatísticas de tags', style: TextStyle(fontSize: 20, color: p.text)),
                Text('${s.tags.length} Tag', style: TextStyle(color: p.muted)),
              ]),
            ),
            Icon(Icons.tag, size: 42, color: p.muted.withValues(alpha: .35)),
          ]),
        ),
      if (!hidden.contains('collections')) ...[
        HighlightTitle('Coleções', onMore: () => _go(const CollectionsPage())),
        _CollectionsRow(),
      ],
      if (!hidden.contains('series')) ...[
        HighlightTitle('Séries', onMore: () => _go(const SeriesPage())),
        s.series.isEmpty
            ? Padding(padding: const EdgeInsets.only(left: 4, bottom: 4), child: Text('Não há séries.', style: TextStyle(color: p.muted)))
            : SizedBox(
                height: 64,
                child: ListView(scrollDirection: Axis.horizontal, children: [
                  for (final e in (s.series.entries.toList()..sort((a, b) => a.key.compareTo(b.key))).take(8))
                    Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: SoftCard(
                        onTap: () => _go(BookListPage(filter: BookFilter(series: e.key), title: e.key)),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(e.key, style: TextStyle(color: p.text, fontSize: 15)),
                          Text('${e.value.length} livros', style: TextStyle(color: p.muted, fontSize: 12)),
                        ]),
                      ),
                    ),
                ]),
              ),
      ],
      if (!hidden.contains('paused'))
        row2(
          _CountCard(title: 'livros pausados', n: paused.length, unit: 'livros', icon: Icons.pause, onTap: () => _go(const BookListPage(filter: BookFilter(status: BookStatus.paused), title: 'Livros pausados'))),
          _CountCard(title: 'Livros que desisti de ler', n: gaveUp.length, unit: 'livros', icon: Icons.flag_outlined, onTap: () => _go(const BookListPage(filter: BookFilter(status: BookStatus.gaveUp), title: 'Desisti de ler'))),
        ),
      if (!hidden.contains('shelves'))
        row2(
          _CountCard(title: 'Localizador', n: s.locations.length, unit: 'com lugar', icon: Icons.search, onTap: () => _go(const LocatorPage())),
          _CountCard(title: 'Estantes', n: s.bookcases.length, unit: 'estantes', icon: Icons.shelves, onTap: () => _go(const ShelvesPage())),
        ),
      if (!hidden.contains('extras'))
        SoftCard(
          onTap: () => _go(const RandomDrawPage()),
          child: Row(children: [
            Expanded(child: Text('Sortear o próximo livro', style: TextStyle(fontSize: 20, color: p.text))),
            Icon(Icons.casino_outlined, size: 38, color: p.muted.withValues(alpha: .35)),
          ]),
        ),
      SoftCard(
        onTap: () => _go(const BookListPage(filter: BookFilter(), title: 'Minha biblioteca')),
        padding: const EdgeInsets.all(20),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Minha biblioteca', style: TextStyle(fontSize: 22, color: p.text)),
              Text('${s.books.length} livros', style: TextStyle(color: p.muted)),
            ]),
          ),
          Icon(Icons.menu_book, size: 44, color: p.muted.withValues(alpha: .3)),
        ]),
      ),
    ];

    final reads = focus == null ? null : s.latestRead(focus.id);
    final day = reads == null ? null : (DateTime.now().difference(reads.startedAt).inDays + 1);

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        SizedBox(
          height: 392,
          child: Stack(children: [
            ClipPath(
              clipper: const HeaderShape(drop: 38),
              child: Container(height: 330, color: p.primary),
            ),
            Positioned(
              left: 22,
              top: MediaQuery.of(context).padding.top + 14,
              right: 8,
              child: Row(children: [
                Expanded(
                  child: GestureDetector(
                    onTap: _titleTap,
                    behavior: HitTestBehavior.opaque,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('Bem-vindo :)', style: TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w700)),
                      Text(s.books.isEmpty ? 'Primeiro, adicione um livro.' : 'Que livro você leu hoje?',
                          style: const TextStyle(color: Colors.white70, fontSize: 14)),
                    ]),
                  ),
                ),
                IconButton(icon: const Icon(Icons.search, color: Colors.white), tooltip: 'Buscar', onPressed: () => _go(const BookListPage(filter: BookFilter(), title: 'Minha biblioteca', autofocusSearch: true))),
                IconButton(icon: const Icon(Icons.tune, color: Colors.white), tooltip: 'Configurações do Início', onPressed: () => _go(const HomeSettings())),
              ]),
            ),
            if (focus != null)
              Positioned(
                left: 28,
                right: 28,
                top: MediaQuery.of(context).padding.top + 84,
                child: Row(children: [
                  Text('Dia $day', style: const TextStyle(color: BibliotecaColors.secondary, fontSize: 21, fontWeight: FontWeight.w800)),
                  const Spacer(),
                  GestureDetector(
                    onTap: () async {
                      final v = await askNumber(context, 'Página atual', initial: s.currentPage(focus), max: focus.pageCount);
                      if (v != null) await store.setCurrentPage(focus.id, v);
                    },
                    child: Text.rich(TextSpan(children: [
                      TextSpan(text: 'p.${s.currentPage(focus)}', style: const TextStyle(color: BibliotecaColors.secondary, fontSize: 21, fontWeight: FontWeight.w800)),
                      if (focus.pageCount != null) TextSpan(text: ' / ${focus.pageCount}', style: const TextStyle(color: Colors.white54, fontSize: 14)),
                      const WidgetSpan(child: Padding(padding: EdgeInsets.only(left: 4), child: Icon(Icons.edit, size: 15, color: Colors.white54))),
                    ])),
                  ),
                ]),
              ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 250,
              child: PageView.builder(
                controller: _pager,
                clipBehavior: Clip.none,
                itemCount: reading.length + 1,
                onPageChanged: (i) => setState(() => _page = i),
                itemBuilder: (_, i) => i == 0
                    ? _AddBookCard(onTap: () => showAddBookMenu(context))
                    : _ReadingCard(
                        book: reading[i - 1],
                        onOpen: () => _go(BookDetailPage(bookId: reading[i - 1].id)),
                        onTimer: () => _go(ReadingTimerPage(bookId: reading[i - 1].id)),
                        onNote: () => _go(NoteEditPage(bookId: reading[i - 1].id)),
                      ),
              ),
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 110),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final w in body) Padding(padding: const EdgeInsets.only(bottom: 12), child: w),
          ]),
        ),
      ],
    );
  }
}

class _AddBookCard extends StatelessWidget {
  final VoidCallback onTap;
  const _AddBookCard({required this.onTap});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 6, 6, 44),
      child: Material(
        color: p.card,
        elevation: 3,
        shadowColor: Colors.black38,
        borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(16), topRight: Radius.circular(16), bottomLeft: Radius.circular(16), bottomRight: Radius.circular(90)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Stack(children: [
            Positioned(right: 18, bottom: 14, child: Icon(Icons.add, size: 120, color: p.primary.withValues(alpha: .9))),
            Positioned(right: 110, top: 18, child: Icon(Icons.add, size: 44, color: p.primary.withValues(alpha: .08))),
            Positioned(right: 40, top: 70, child: Icon(Icons.add, size: 60, color: p.primary.withValues(alpha: .08))),
            Padding(
              padding: const EdgeInsets.all(22),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Adicionar um livro', style: TextStyle(fontSize: 24, color: p.text.withValues(alpha: .75))),
                const SizedBox(height: 6),
                SizedBox(width: 200, child: Text('Tem algum livro que você está lendo?', style: TextStyle(color: p.muted))),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class _ReadingCard extends StatelessWidget {
  final BookRow book;
  final VoidCallback onOpen, onTimer, onNote;
  const _ReadingCard({required this.book, required this.onOpen, required this.onTimer, required this.onNote});
  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final p = context.pal;
    final fmt = Fmt.of(store);
    final r = s.latestRead(book.id);
    final n = s.readsOf(book.id).length;
    final notes = s.notes.where((x) => x.bookId == book.id).length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 6, 6, 8),
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(
          bottom: 28,
          child: Material(
            color: p.card,
            elevation: 3,
            shadowColor: Colors.black38,
            borderRadius: BorderRadius.circular(18),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onOpen,
              child: Column(children: [
                Container(height: 12, color: BibliotecaColors.secondary.withValues(alpha: .55)),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(book.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 18, color: p.text)),
                  ),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(18, 0, 18, 14),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      CoverImage(book, width: 70, height: 100, radius: 8),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          if (r != null) Text('Desde ${fmt.date(r.startedAt)}', style: TextStyle(color: p.muted, fontSize: 15)),
                          Text(n <= 1 ? 'Primeira leitura' : 'Leitura nº $n', style: TextStyle(color: p.muted, fontSize: 15)),
                          const SizedBox(height: 10),
                          Row(children: [
                            Icon(Icons.sticky_note_2_outlined, size: 18, color: p.muted),
                            const SizedBox(width: 4),
                            Text('$notes ${notes == 1 ? 'nota' : 'notas'}', style: TextStyle(color: p.muted)),
                          ]),
                        ]),
                      ),
                    ]),
                  ),
                ),
              ]),
            ),
          ),
        ),
        // marcador de livro
        Positioned(
          left: 130,
          top: -4,
          child: CustomPaint(size: const Size(22, 28), painter: _BookmarkPainter()),
        ),
        Positioned(
          right: 12,
          bottom: 0,
          child: Material(
            color: p.primary,
            elevation: 4,
            borderRadius: BorderRadius.circular(30),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(onPressed: onTimer, tooltip: 'Cronômetro', icon: const Icon(Icons.timer_outlined, color: Colors.white70, size: 26)),
              Container(width: 1, height: 24, color: Colors.white24),
              IconButton(onPressed: onNote, tooltip: 'Nova nota', icon: const Icon(Icons.note_add_outlined, color: Colors.white70, size: 26)),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _BookmarkPainter extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(s.width, 0)
      ..lineTo(s.width, s.height)
      ..lineTo(s.width / 2, s.height - 8)
      ..lineTo(0, s.height)
      ..close();
    c.drawPath(path, Paint()..color = BibliotecaColors.secondary);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

class _OverlapCovers extends StatelessWidget {
  final List<BookRow> books;
  const _OverlapCovers({required this.books});
  @override
  Widget build(BuildContext context) => SizedBox(
        width: 34.0 + (books.length - 1) * 26,
        height: 38,
        child: Stack(children: [
          for (var i = books.length - 1; i >= 0; i--)
            Positioned(
              left: i * 26.0,
              child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: context.pal.card, width: 2)),
                child: ClipOval(child: CoverImage(books[i], width: 38, height: 38, radius: 0)),
              ),
            ),
        ]),
      );
}

class _LaterRow extends StatelessWidget {
  final List<BookRow> books;
  final VoidCallback onAdd;
  final ValueChanged<BookRow> onOpen;
  const _LaterRow({required this.books, required this.onAdd, required this.onOpen});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(color: p.card.withValues(alpha: .6), borderRadius: BorderRadius.circular(34)),
      child: ListView(scrollDirection: Axis.horizontal, children: [
        Center(
          child: GestureDetector(
            onTap: onAdd,
            child: Container(
              width: 52,
              height: 52,
              margin: const EdgeInsets.only(right: 8),
              decoration: BoxDecoration(color: p.card, shape: BoxShape.circle, boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 4)]),
              child: Icon(Icons.add, color: p.muted, size: 30),
            ),
          ),
        ),
        for (final b in books)
          Center(
            child: GestureDetector(
              onTap: () => onOpen(b),
              child: Container(
                width: 52,
                height: 52,
                margin: const EdgeInsets.only(right: 8),
                decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 4)]),
                child: ClipOval(child: CoverImage(b, width: 52, height: 52, radius: 0)),
              ),
            ),
          ),
      ]),
    );
  }
}

class _CountCard extends StatelessWidget {
  final String title, unit;
  final int n;
  final IconData icon;
  final VoidCallback onTap;
  const _CountCard({required this.title, required this.n, required this.unit, required this.icon, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return SoftCard(
      onTap: onTap,
      padding: EdgeInsets.zero,
      child: Stack(children: [
        Positioned(right: 8, bottom: 6, child: Icon(icon, size: 44, color: p.muted.withValues(alpha: .28))),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: TextStyle(fontSize: 18, color: p.text, height: 1.15)),
            const SizedBox(height: 10),
            Text(n == 0 ? 'Não há livros' : '$n $unit', style: TextStyle(color: p.muted)),
          ]),
        ),
      ]),
    );
  }
}

class _StreakCard extends StatelessWidget {
  final DateTime now;
  final VoidCallback onTap;
  const _StreakCard({required this.now, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final st = streak(s, now);
    final p = context.pal;
    final days = activeDays(s);
    final monday = dayOf(now).subtract(Duration(days: now.weekday - 1));
    const names = ['seg.', 'ter.', 'qua.', 'qui.', 'sex.', 'sáb.', 'dom.'];
    return SoftCard(
      onTap: onTap,
      child: Column(children: [
        Row(children: [
          Icon(Icons.local_fire_department, size: 34, color: st.current > 0 ? Colors.deepOrange : Colors.redAccent.shade100),
          const SizedBox(width: 8),
          Text('Série', style: TextStyle(fontSize: 20, color: p.text)),
          const Spacer(),
          Text('${st.current} ${st.current == 1 ? 'Dia' : 'Dias'}', style: TextStyle(fontSize: 18, color: p.muted)),
        ]),
        const SizedBox(height: 12),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          for (var i = 0; i < 7; i++)
            Builder(builder: (_) {
              final d = monday.add(Duration(days: i));
              final read = days.contains(d);
              final today = d == dayOf(now);
              return Column(children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: read ? p.primary : Colors.transparent,
                    border: Border.all(color: read ? p.primary : p.muted.withValues(alpha: .5), width: 1.4),
                  ),
                  child: read ? const Icon(Icons.check, size: 18, color: Colors.white) : null,
                ),
                const SizedBox(height: 4),
                Text(names[i], style: TextStyle(fontSize: 12, color: today ? p.primary : p.muted, fontWeight: today ? FontWeight.w800 : FontWeight.w400)),
              ]);
            }),
        ]),
      ]),
    );
  }
}

class _DailyCard extends StatelessWidget {
  final VoidCallback onTap;
  const _DailyCard({required this.onTap});
  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final fmt = Fmt.of(store);
    final p = context.pal;
    final secs = secondsToday(store.snap, DateTime.now());
    final goal = store.dailyGoalMinutes * 60;
    final v = goal == 0 ? 0.0 : secs / goal;
    return SoftCard(
      onTap: onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Estatísticas diárias', style: TextStyle(fontSize: 21, color: p.text)),
              Text(fmt.date(DateTime.now()), style: TextStyle(color: p.muted)),
            ]),
          ),
          RingProgress(
            value: v,
            size: 52,
            color: v >= 1 ? BibliotecaColors.ok : null,
            child: Text('${(v * 100).round()}%', style: TextStyle(fontWeight: FontWeight.w700, color: p.primary, fontSize: 13)),
          ),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Icon(secs == 0 ? Icons.folder_open : Icons.timer_outlined, size: 18, color: p.muted),
          const SizedBox(width: 6),
          Text(secs == 0 ? 'Não há registros de leitura.' : 'Hoje você leu ${Fmt.duration(secs)}${goal == 0 ? '' : ' de ${Fmt.duration(goal)}'}.', style: TextStyle(color: p.muted)),
        ]),
      ]),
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
    final s = store.snap;
    final p = context.pal;
    final done = booksDoneInYear(s, year);
    final goal = store.yearGoal(year)?.books ?? 0;
    final v = goal == 0 ? 0.0 : done / goal;
    final pace = goal == 0 ? null : goalPace(s, year, goal, DateTime.now());
    final yg = store.yearGoal(year);
    final plan = yg == null ? null : buildPlan(s, yg, DateTime.now(), pagesPerHour: store.pagesPerHour);
    final months = [for (var m = 1; m <= 12; m++) totals(s, DateRange.month(year, m)).books];
    final max = months.fold<int>(1, (a, b) => b > a ? b : a);
    final cur = DateTime.now().month;
    return SoftCard(
      onTap: onTap,
      child: Column(children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Estatísticas anuais', style: TextStyle(fontSize: 21, color: p.text)),
              Text('$done ${done == 1 ? 'livro lido' : 'livros lidos'}${goal == 0 ? '.' : ' de $goal.'}', style: TextStyle(color: p.muted)),
              if (plan != null && plan.started && !plan.finished)
                Text(
                  plan.todayLeft > 0 ? 'Hoje: ${plan.todayLeft} págs · ${plan.statusLabel.toLowerCase()}' : 'Hoje: feito ✓ · ${plan.statusLabel.toLowerCase()}',
                  style: TextStyle(color: p.primary, fontSize: 13, fontWeight: FontWeight.w600),
                )
              else if (pace != null)
                Text(pace.label, style: TextStyle(color: p.primary, fontSize: 13, fontWeight: FontWeight.w600)),
            ]),
          ),
          GestureDetector(
            onTap: () => yg != null
                ? openReadingPlan(context, year)
                : Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const GoalsPage())),
            child: goal == 0
                ? Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(border: Border.all(color: p.primary), borderRadius: BorderRadius.circular(20)),
                    child: Text('Definir meta', style: TextStyle(color: p.primary, fontWeight: FontWeight.w700)),
                  )
                : RingProgress(
                    value: v,
                    size: 52,
                    color: v >= 1 ? BibliotecaColors.ok : null,
                    child: Text('${(v * 100).round()}%', style: TextStyle(fontWeight: FontWeight.w700, color: p.primary, fontSize: 13)),
                  ),
          ),
        ]),
        const SizedBox(height: 14),
        SizedBox(
          height: 130,
          child: Stack(alignment: Alignment.bottomCenter, children: [
            Container(height: 16, decoration: BoxDecoration(color: p.muted.withValues(alpha: .25), borderRadius: BorderRadius.circular(8))),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                for (var m = 1; m <= 12; m++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: Container(
                        height: months[m - 1] == 0 ? 3 : 8 + (months[m - 1] / max) * 112,
                        decoration: BoxDecoration(
                          color: m == cur ? p.primary : const Color(0xFF858585),
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(5)),
                        ),
                      ),
                    ),
                  ),
              ]),
            ),
          ]),
        ),
      ]),
    );
  }
}

class _RewindRow extends StatelessWidget {
  final ValueChanged<int> onTap;
  const _RewindRow({required this.onTap});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final p = context.pal;
    final now = DateTime.now().year;
    final years = {...activityYears(s), now}.toList()..sort((a, b) => b.compareTo(a));
    const tones = [Color(0xFF4CAF50), Color(0xFFB05A9B), Color(0xFF3F8F4F), Color(0xFF5B6FB5), Color(0xFF7BAA3E)];
    return SizedBox(
      height: 76,
      child: ListView(scrollDirection: Axis.horizontal, children: [
        for (var i = 0; i < years.length; i++)
          GestureDetector(
            onTap: () => onTap(years[i]),
            child: Container(
              width: 68,
              height: 68,
              margin: const EdgeInsets.only(right: 12),
              decoration: BoxDecoration(
                color: p.card,
                shape: BoxShape.circle,
                border: Border.all(color: tones[i % tones.length], width: 4),
                boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 4)],
              ),
              alignment: Alignment.center,
              child: Text('${years[i]}', style: TextStyle(fontWeight: FontWeight.w800, color: p.text)),
            ),
          ),
      ]),
    );
  }
}

class _CollectionsRow extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final p = context.pal;
    if (s.collections.isEmpty) {
      return Padding(padding: const EdgeInsets.only(left: 4), child: Text('Não há coleções.', style: TextStyle(color: p.muted)));
    }
    return SizedBox(
      height: 150,
      child: ListView(scrollDirection: Axis.horizontal, children: [
        for (final c in s.collections)
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: SizedBox(
              width: 170,
              child: SoftCard(
                onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => BookListPage(filter: BookFilter(collectionId: c.id), title: c.name))),
                padding: const EdgeInsets.all(12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  SizedBox(
                    height: 70,
                    child: Stack(children: [
                      for (var i = s.booksInCollection(c.id).take(3).length - 1; i >= 0; i--)
                        Positioned(
                          left: i * 34.0,
                          top: i == 1 ? 4 : 0,
                          child: Transform.rotate(
                              angle: (i - 1) * .12, child: CoverImage(s.booksInCollection(c.id)[i], width: 48, height: 68, radius: 4)),
                        ),
                    ]),
                  ),
                  const Spacer(),
                  Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w700, color: p.text)),
                  Text('${s.booksInCollection(c.id).length} livros', style: TextStyle(color: p.muted, fontSize: 12)),
                ]),
              ),
            ),
          ),
      ]),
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


/// Convite sazonal: em dezembro para o ano seguinte, em janeiro para o ano corrente.
class _GoalPromptCard extends StatelessWidget {
  final int year;
  final DateTime now;
  const _GoalPromptCard({required this.year, required this.now});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final days = DateTime(year).difference(DateTime(now.year, now.month, now.day)).inDays;
    final text = days > 1
        ? 'Faltam $days dias para $year. Olhe para o seu ano, escolha o número e sele sua ficha de compromisso.'
        : days == 1
            ? 'Amanhã começa $year. Que tal selar sua meta hoje?'
            : '$year começou! Defina quantos livros você quer ler este ano.';
    return Material(
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      elevation: 3,
      shadowColor: Colors.black38,
      child: InkWell(
        onTap: () => openGoalCeremony(context, year),
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [p.primaryDark, p.primary], begin: Alignment.bottomLeft, end: Alignment.topRight),
          ),
          child: Stack(children: [
            Positioned(
              right: -18,
              top: -10,
              child: Text('$year',
                  style: TextStyle(fontSize: 92, fontWeight: FontWeight.w900, color: Colors.white.withValues(alpha: .08), letterSpacing: -4)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const Icon(Icons.approval, color: GoalColors.gold),
                  const SizedBox(width: 8),
                  Text('Sua meta de $year', style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
                ]),
                const SizedBox(height: 8),
                Text(text, style: const TextStyle(color: Colors.white70, height: 1.35)),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                  decoration: BoxDecoration(color: GoalColors.gold, borderRadius: BorderRadius.circular(22)),
                  child: Text(days >= 1 ? 'Planejar $year' : 'Definir meta de $year',
                      style: const TextStyle(color: GoalColors.ink, fontWeight: FontWeight.w800)),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
