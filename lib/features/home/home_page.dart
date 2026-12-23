import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/prefs.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/book_repository.dart';
import '../../data/library_store.dart';
import '../../domain/goals.dart';
import '../books/book_list_page.dart';
import '../books/rewind_page.dart';
import '../diagnostics/diagnostics_page.dart';
import '../organize/index_page.dart';
import '../settings/settings_page.dart';
import '../../domain/stats.dart';
import 'home_books.dart';
import 'home_invites.dart';
import 'home_numbers.dart';

/// Ids dos cards (usados também nas configurações do Início). Ids antigos que
/// saíram daqui (guardados como ocultos) são ignorados.
const kHomeCards = <String, String>{
  'streak': 'Hoje: sequência, minutos e páginas',
  'yearly': 'Livros e meta do ano',
  'later': 'Próximos livros',
  'shelves': 'Onde está…?',
  'calendar': 'Páginas por dia do mês',
  'lists': 'Desejos, emprestados, pausados…',
  'collections': 'Coleções',
  'tags': 'Autores, séries, tags e idiomas',
  'rewind': 'Retrospectivas',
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

  @override
  void dispose() {
    _tapReset?.cancel();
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

  static String greeting(DateTime now, String name) {
    final g = now.hour < 5 ? 'Boa noite' : (now.hour < 12 ? 'Bom dia' : (now.hour < 18 ? 'Boa tarde' : 'Boa noite'));
    final first = name.trim().split(RegExp(r'\s+')).first;
    return first.isEmpty ? g : '$g, $first';
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final hidden = store.hiddenHomeCards;
    final now = widget.now ?? DateTime.now();
    final p = context.pal;
    final top = MediaQuery.paddingOf(context).top;
    final empty = s.books.isEmpty;

    final cards = <Widget>[
      StreamBuilder<int>(
        stream: context.read<BookRepository>().watchPendingCount(),
        builder: (_, snap) => (snap.data ?? 0) == 0 ? const SizedBox.shrink() : PendingBanner(count: snap.data!),
      ),
      if (goalPromptYear(s.settings, now) case final y? when !empty) GoalPromptCard(year: y, now: now),
      if (!empty) ...[
        if (!hidden.contains('streak')) TodayCard(now: now),
        if (!hidden.contains('yearly')) YearCard(now: now),
        if (!hidden.contains('later')) NextBooks(now: now),
        if (!hidden.contains('shelves')) const WhereIsCard(),
        if (!hidden.contains('calendar')) MonthCard(now: now),
        if (!hidden.contains('lists')) const ShortLists(),
        if (!hidden.contains('collections')) const CollectionsStrip(),
        if (!hidden.contains('tags'))
          _Pills(title: 'Explorar por', items: [
            for (final k in LibraryIndex.values)
              if (indexEntries(k, s).length case final n when n > 0) (k.label, '$n', () => _go(IndexPage(start: k))),
          ]),
        if (!hidden.contains('rewind'))
          _Pills(title: 'Retrospectivas', items: [
            for (final y in {...activityYears(s), now.year}.toList()..sort((a, b) => b.compareTo(a)))
              ('$y', '${booksDoneInYear(s, y)}', () => _go(RewindPage(year: y))),
          ]),
      ],
    ];

    final hero = ReadingPager(now: now);
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        Stack(children: [
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            bottom: hero.belowHeader,
            child: ClipPath(clipper: const HeaderShape(drop: 34), child: ColoredBox(color: p.primary)),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: EdgeInsets.fromLTRB(22, top + 14, 8, 12),
              child: Row(children: [
                Expanded(
                  child: GestureDetector(
                    onTap: _titleTap,
                    behavior: HitTestBehavior.opaque,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(greeting(now, store.readerName),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.display(const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w600, height: 1.15))),
                      Text(
                        toBeginningOfSentenceCase(DateFormat("EEEE, d 'de' MMMM", 'pt_BR').format(now)),
                        style: const TextStyle(color: Colors.white70, fontSize: 14),
                      ),
                    ]),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.search, color: Colors.white),
                  tooltip: 'Buscar',
                  onPressed: () =>
                      _go(const BookListPage(filter: BookFilter(), title: 'Minha biblioteca', autofocusSearch: true)),
                ),
                IconButton(
                  icon: const Icon(Icons.tune, color: Colors.white),
                  tooltip: 'Escolher os cards do Início',
                  onPressed: () => _go(const HomeSettings()),
                ),
              ]),
            ),
            empty ? const FirstSteps() : hero,
          ]),
        ]),
        Padding(
          padding: EdgeInsets.fromLTRB(16, 10, 16, MediaQuery.paddingOf(context).bottom + 88),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final w in cards) Padding(padding: const EdgeInsets.only(bottom: 14), child: w),
          ]),
        ),
      ],
    );
  }
}

/// Atalhos em pílulas com a contagem ao lado.
class _Pills extends StatelessWidget {
  final String title;
  final List<(String, String, VoidCallback)> items;
  const _Pills({required this.title, required this.items});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    if (items.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      HomeTitle(title),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final (label, n, go) in items)
          Material(
            color: p.card,
            elevation: 1,
            shadowColor: Colors.black26,
            shape: const StadiumBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: go,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 11, 16, 11),
                child: Text.rich(TextSpan(children: [
                  TextSpan(text: label, style: TextStyle(color: p.text, fontWeight: FontWeight.w600)),
                  TextSpan(text: '  $n', style: TextStyle(color: p.muted)),
                ])),
              ),
            ),
          ),
      ]),
    ]);
  }
}
