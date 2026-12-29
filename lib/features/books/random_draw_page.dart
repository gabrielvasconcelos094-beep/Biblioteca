import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:provider/provider.dart';

import '../../core/cloth.dart';
import '../../core/languages.dart';
import '../../core/prefs.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/days.dart';
import '../../domain/reading_pace.dart';
import '../../domain/reading_plan.dart' show goalWaiting;
import '../../domain/snapshot.dart';
import '../shelves/shelf_picker.dart' show shelfName;
import '../shelves/spines.dart';
import 'book_detail_page.dart';

/// Livros a escolher em seguida: os da meta deste ano, na ordem da lista. Lidos todos,
/// os da meta do ano que vem. Só sem nenhum numa meta é que vale qualquer um das estantes
/// ainda não lido. [year] é o da meta de onde vieram.
({List<BookRow> books, int? year}) nextBooks(LibraryStore store, DateTime now) {
  final s = store.snap;
  for (final y in [now.year, now.year + 1]) {
    if (store.yearGoal(y, now: now) case final g?) {
      final l = goalWaiting(s, g);
      if (l.isNotEmpty) return (books: l, year: y);
    }
  }
  return (books: [for (final b in s.waiting) if (!s.wasRead(b)) b], year: null);
}

/// Um recorte da fila para o sorteio.
typedef DrawPool = ({String label, List<BookRow> books});

const _goalCut = 'Da meta';

/// Os recortes que fazem sentido para a fila de agora: só os que deixam mais de
/// um livro e menos que todos.
List<DrawPool> drawPools(LibraryStore store, DateTime now) {
  final s = store.snap;
  final all = s.waiting;
  final byAge = [...all]..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  final langs = <String, List<BookRow>>{};
  for (final b in all) {
    if (b.languageCode != null) (langs[b.languageCode!] ??= []).add(b);
  }
  final next = nextBooks(store, now), ids = {for (final b in all) b.id};
  final cuts = <DrawPool>[
    (label: 'Até 200 páginas', books: [for (final b in all) if (b.pageCount != null && b.pageCount! <= 200) b]),
    (label: 'Esperando há mais tempo', books: byAge.take(math.max(2, all.length ~/ 4)).toList()),
    for (final e in langs.entries) (label: languageLabel(e.key), books: e.value),
    (label: 'Mais de 400 páginas', books: [for (final b in all) if ((b.pageCount ?? 0) > 400) b]),
  ];
  return [
    (label: 'Todos', books: all),
    // Tudo o que espera ser da meta já é o "Todos".
    if (next.year != null && next.books.length > 1 && (next.books.length < all.length || next.books.any((b) => !ids.contains(b.id)))) (label: _goalCut, books: next.books),
    for (final c in cuts)
      if (c.books.length > 1 && c.books.length < all.length) c,
  ];
}

/// Sorteio do próximo livro: a luz corre pela prateleira dos que esperam, perde
/// velocidade e puxa um para fora.
class RandomDrawPage extends StatefulWidget {
  final math.Random? random;

  /// Já começa nos da meta, se houver; os outros recortes continuam à mão.
  final bool goalFirst;
  const RandomDrawPage({super.key, this.random, this.goalFirst = false});
  @override
  State<RandomDrawPage> createState() => _RandomDrawPageState();
}

class _RandomDrawPageState extends State<RandomDrawPage> with SingleTickerProviderStateMixin {
  static const _height = 148.0, _side = 24.0, _most = 40;
  late final _rnd = widget.random ?? math.Random();
  late final _run = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600))
    ..addListener(_follow)
    ..addStatusListener((x) {
      if (x == AnimationStatus.completed) setState(() => _picked = _target);
    });
  final _scroll = ScrollController();
  int? _cut;

  /// Os que estão na prateleira do sorteio (no máximo [_most], para caber).
  List<int> _row = [];
  final _seen = <int>{};
  int? _target, _picked;
  int _from = 0, _to = 0;

  @override
  void dispose() {
    _run.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _fill(List<BookRow> pool) {
    final ids = [for (final b in pool) b.id]..shuffle(_rnd);
    _row = ids.take(_most).toList();
  }

  void _draw(List<BookRow> pool) {
    // Ninguém sai duas vezes antes de todos terem saído.
    var left = [for (final b in pool) if (!_seen.contains(b.id)) b.id];
    if (left.isEmpty) {
      _seen.clear();
      left = [for (final b in pool) if (b.id != _picked) b.id];
    }
    final id = left[_rnd.nextInt(left.length)];
    _seen.add(id);
    if (!_row.contains(id)) _row[_rnd.nextInt(_row.length)] = id;
    _from = _picked == null ? 0 : math.max(0, _row.indexOf(_picked!));
    _to = _row.indexOf(id);
    _target = id;
    if (MediaQuery.disableAnimationsOf(context) || _row.length < 2) {
      setState(() => _picked = id);
      WidgetsBinding.instance.addPostFrameCallback((_) => _follow());
      return;
    }
    setState(() => _picked = null);
    _run.forward(from: 0);
  }

  /// Volta e meia pela prateleira até parar no sorteado.
  int get _at {
    if (_picked != null) return _to;
    if (!_run.isAnimating) return -1;
    final n = _row.length, laps = n < 8 ? 3 : (n < 20 ? 2 : 1);
    final steps = laps * n + (_to - _from) % n;
    return (_from + (Curves.easeOutCubic.transform(_run.value) * steps).floor()) % n;
  }

  void _follow() {
    if (!_scroll.hasClients || _at < 0) return;
    final s = context.read<LibraryStore>().snap;
    var x = _side;
    for (var i = 0; i < _at; i++) {
      x += _width(s, _row[i]);
    }
    final view = _scroll.position.viewportDimension;
    final want = (x + _width(s, _row[_at]) / 2 - view / 2).clamp(0.0, _scroll.position.maxScrollExtent).toDouble();
    // Acompanha com folga: na volta da ponta ao começo, sem dar um tranco.
    final now = _scroll.offset;
    _scroll.jumpTo(_picked != null || _run.value > .97 ? want : now + (want - now) * .28);
  }

  double _width(Snapshot s, int id) => switch (s.book(id)) { final b? => BookSpine.widthOf(b, _height) + 1.5, null => 0 };

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final p = context.pal;
    final now = DateTime.now();
    final pools = drawPools(store, now);
    // Sem o recorte da meta, o -1 vira o primeiro.
    var at = _cut ??= widget.goalFirst ? math.max(0, pools.indexWhere((c) => c.label == _goalCut)) : 0;
    if (at >= pools.length) at = _cut = 0;
    final pool = pools[at].books;
    if (pool.isEmpty) {
      return Scaffold(
        appBar: ClothBar(title: const Text('Sortear')),
        body: const EmptyState(icon: Icons.casino_outlined, text: 'Quando houver livros esperando para ser lidos, o sorteio escolhe um deles.'),
      );
    }
    _row.removeWhere((id) => !pool.any((b) => b.id == id));
    if (_row.isEmpty) _fill(pool);
    final b = _picked == null ? null : s.book(_picked!);
    // Poucos livros ficam no meio da prateleira, e não encostados num canto.
    final free = MediaQuery.sizeOf(context).width - _row.fold(0.0, (a, id) => a + _width(s, id));
    return Scaffold(
      appBar: ClothBar(title: const Text('Sortear')),
      body: ListView(padding: EdgeInsets.only(bottom: bottomGap(context, 32)), children: [
        if (pools.length > 1)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 14, 8, 0),
            child: Row(children: [
              for (final (i, c) in pools.indexed)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(c.label),
                    selected: i == at,
                    showCheckmark: false,
                    onSelected: _run.isAnimating
                        ? null
                        : (_) => setState(() {
                              _cut = i;
                              _picked = _target = null;
                              _seen.clear();
                              _fill(c.books);
                              if (_scroll.hasClients) _scroll.jumpTo(0);
                            }),
                  ),
                ),
            ]),
          ),
        const SizedBox(height: 26),
        ExcludeSemantics(
          child: SizedBox(
            height: _height + 16 + 11,
            child: Stack(children: [
              const Positioned(left: 0, right: 0, bottom: 0, child: Plank()),
              Positioned.fill(
                bottom: 11,
                child: AnimatedBuilder(
                  animation: _run,
                  builder: (context, _) => ListView.builder(
                    controller: _scroll,
                    scrollDirection: Axis.horizontal,
                    padding: EdgeInsets.symmetric(horizontal: math.max(_side, free / 2)),
                    itemCount: _row.length,
                    itemBuilder: (_, i) {
                      final x = s.book(_row[i]);
                      if (x == null) return const SizedBox.shrink();
                      final on = i == _at;
                      return Padding(
                        padding: EdgeInsets.only(right: 1.5, bottom: on ? 14 : 0),
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: BookSpine(x, height: _height, raised: on, dim: _at >= 0 && !on),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
          child: b == null
              ? Column(children: [
                  Text(
                    _run.isAnimating ? 'Escolhendo…' : '${plural(pool.length, 'livro espera', 'livros esperam')} a vez',
                    textAlign: TextAlign.center,
                    style: context.display(TextStyle(fontSize: 21, fontWeight: FontWeight.w600, color: p.text)),
                  ),
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    onPressed: _run.isAnimating ? null : () => _draw(pool),
                    icon: const Icon(Icons.casino),
                    label: const Text('Sortear um livro'),
                  ),
                ])
              : _Drawn(
                  key: ValueKey(b.id),
                  book: b,
                  facts: drawFacts(store, b, now),
                  again: pool.length > 1 ? () => _draw(pool) : null,
                ),
        ),
      ]),
    );
  }
}

/// O que ajuda a decidir: tamanho no ritmo da pessoa, espera e lugar.
List<String> drawFacts(LibraryStore store, BookRow b, DateTime now) {
  final s = store.snap;
  final pages = b.pageCount;
  final speed = speedFor(s, b, fallback: store.pagesPerHour);
  final days = daysBetween(b.createdAt, now);
  final l = s.locationOf(b.id), sh = l == null ? null : s.shelf(l.shelfId);
  return [
    if (pages != null)
      '${thousands(pages)} páginas, cerca de ${Fmt.span(speed.secondsFor(pages))}${speed.basis == SpeedBasis.setting ? '' : ' no seu ritmo'}.',
    if (days >= 60) 'Espera desde ${DateFormat("MMMM 'de' yyyy", 'pt_BR').format(b.createdAt)}.',
    if (sh != null) 'Está em ${shelfName(s, sh)}.',
  ];
}

class _Drawn extends StatelessWidget {
  final BookRow book;
  final List<String> facts;
  final VoidCallback? again;
  const _Drawn({super.key, required this.book, required this.facts, required this.again});
  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final p = context.pal;
    final b = book;
    void open() => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => BookDetailPage(bookId: b.id)));
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
      builder: (_, t, child) => Opacity(opacity: t, child: Transform.translate(offset: Offset(0, 14 * (1 - t)), child: child)),
      child: Column(children: [
        SoftCard(
          onTap: open,
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            CoverImage(b, width: 96, radius: 7),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(b.title, style: context.display(TextStyle(fontSize: 21, height: 1.2, fontWeight: FontWeight.w600, color: p.text))),
                if (store.snap.authorsOf(b) case final a when a.isNotEmpty)
                  Padding(padding: const EdgeInsets.only(top: 2), child: Text(a.join(', '), style: TextStyle(color: p.muted))),
                const SizedBox(height: 8),
                for (final f in facts)
                  Padding(padding: const EdgeInsets.only(bottom: 3), child: Text(f, style: TextStyle(color: p.text, fontSize: 14, height: 1.35))),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: () async {
              await store.setStatus(b.id, BookStatus.reading);
              if (!context.mounted) return;
              await Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => BookDetailPage(bookId: b.id)));
            },
            child: const Text('Começar a ler'),
          ),
        ),
        if (again != null)
          SizedBox(width: double.infinity, child: TextButton.icon(onPressed: again, icon: const Icon(Icons.casino_outlined), label: const Text('Sortear outro'))),
      ]),
    );
  }
}
