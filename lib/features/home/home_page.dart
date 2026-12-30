import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/cloth.dart';
import '../../core/prefs.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/library_store.dart';
import '../../domain/classes.dart' show classCounts;
import '../../domain/goals.dart';
import '../../domain/review.dart';
import '../books/book_list_page.dart';
import '../classes/explore_page.dart';
import '../diagnostics/diagnostics_page.dart';
import '../feed/feed_card.dart';
import '../notes/day_note_card.dart';
import '../organize/author_check_page.dart';
import '../organize/index_page.dart';
import '../settings/settings_page.dart';
import 'home_books.dart';
import 'home_invites.dart';
import 'home_numbers.dart';
import 'home_rewind.dart';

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

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final hidden = store.hiddenHomeCards;
    final now = widget.now ?? DateTime.now();
    final top = MediaQuery.paddingOf(context).top;
    final empty = s.books.isEmpty;

    final cards = <Widget>[
      if (rewindInviteYear(s, now) case final y? when !hidden.contains('rewind')) RewindInvite(year: y, now: now),
      if (goalPromptYear(s.settings, now) case final y? when !empty) GoalPromptCard(year: y, now: now),
      if (!empty)
        for (final id in store.homeCardOrder)
          if (!hidden.contains(id))
            ?switch (id) {
              'streak' => TodayCard(now: now),
              'yearly' => homeGoal(store, now) == null ? null : YearCard(now: now),
              'quote' => noteOfTheDay(s, now) == null ? null : DayNoteCard(now: now),
              'calendar' => MonthCard(now: now),
              'feed' => FeedCard(now: now),
              'lists' => const ShortLists(),
              'collections' => const CollectionsStrip(),
              'tags' => _Pills(title: 'Explorar por', items: [
                if (classCounts(s, s.books).length case final n when n > 0) ('Classificações', '$n', () => _go(const ExplorePage())),
                for (final k in LibraryIndex.values)
                  if (s.once(('indice', k), () => indexEntries(k, s).length) case final n when n > 0) (k.label, '$n', () => _go(IndexPage(start: k))),
              ]),
              'rewind' => RewindShelf(now: now),
              _ => null,
            },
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
            child: ClipPath(clipper: const HeaderShape(drop: 34), child: const Cloth()),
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
                        style: TextStyle(color: context.pal.soft, fontSize: 14),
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
                  tooltip: 'Escolher e ordenar os cards do Início',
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
            const PendingBanner(),
            const AuthorFixBanner(),
            for (final w in cards)
              // Sem mudar de estado quando outro card aparece, some ou troca de lugar.
              Padding(key: ValueKey(w.runtimeType), padding: const EdgeInsets.only(bottom: 14), child: w),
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
