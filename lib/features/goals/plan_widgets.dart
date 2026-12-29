import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/prefs.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/undo.dart';
import '../../core/when.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/goals.dart';
import '../../domain/plan_ideas.dart';
import '../../domain/reading_plan.dart';
import '../../domain/snapshot.dart';
import '../add_book/add_outcome.dart';
import '../add_book/book_search_page.dart';
import '../scanner/scanner_page.dart';
import 'goal_widgets.dart';
import 'year_shelf.dart';

final _n = NumberFormat.decimalPattern('pt_BR');
String fmtN(num v) => _n.format(v);
String fmtDay(DateTime d) => DateFormat('dd/MM').format(d);

/// A lista da meta: a prateleira que ela forma, os livros em ordem (com as datas
/// de cada um) e sugestões da própria biblioteca. Fundo escuro (cerimônia).
class PlanListEditor extends StatefulWidget {
  final int year;
  final List<int> ids;
  final int goalBooks;
  final DateTime now;
  final ReadingDays days;

  /// Idioma da meta extra, para as sugestões.
  final Set<String> langs;
  final ValueChanged<List<int>> onChanged;

  /// Lista sem ordem, e quem muda isso.
  final bool free;
  final ValueChanged<bool> onFree;
  const PlanListEditor({
    super.key,
    required this.year,
    required this.ids,
    required this.goalBooks,
    required this.now,
    this.days = const ReadingDays(),
    this.langs = const {},
    required this.onChanged,
    required this.free,
    required this.onFree,
  });
  @override
  State<PlanListEditor> createState() => _PlanListEditorState();
}

class _PlanListEditorState extends State<PlanListEditor> {
  bool _more = false;

  Future<void> _pick() async {
    final r = await Navigator.of(context).push<List<int>>(
      MaterialPageRoute(builder: (_) => PlanPickerPage(year: widget.year, initial: widget.ids)),
    );
    if (r != null) widget.onChanged(r);
  }

  Future<void> _scan() async {
    final id = (await Navigator.of(context).push<AddOutcome>(MaterialPageRoute(builder: (_) => const ScannerPage(passing: true))))?.bookId;
    await _add(id);
  }

  Future<void> _search() async => _add((await searchAndAddBook(context, passing: true))?.bookId);

  Future<void> _add(int? id) async {
    if (id == null || widget.ids.contains(id) || !mounted) return;
    await context.read<LibraryStore>().reload();
    widget.onChanged([...widget.ids, id]);
  }

  /// Troca a lista de uma vez, com volta.
  void _replace(List<int> ids, String said) {
    final before = widget.ids;
    widget.onChanged(ids);
    showUndo(context, said, () async => widget.onChanged(before));
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final year = widget.year;
    final live = [
      for (final id in widget.ids)
        if (s.book(id) != null) id,
    ];
    final books = math.max(widget.goalBooks, live.length);
    final sum = summarizeSelection(s, live, books, year, store.goalSpeed, widget.days, widget.now);
    final plan = buildPlan(
      s,
      YearGoal(year: year, books: books, bookIds: live, free: widget.free, days: widget.days),
      widget.now,
      pagesPerHour: store.goalSpeed,
    );
    // Com o ano correndo valem os números do plano: o que já se leu ocupa vaga e
    // não se cobra de novo.
    final running = widget.now.year == year;
    final free = plan.emptySlots;
    // Os que se está lendo também são sugestões: na lista, trocam a vaga pelo lugar.
    final open = free + plan.taken.length;
    final perDay = running ? plan.neededPerDay : sum.perDay, pages = running ? plan.remainingPages : sum.pages;
    final ideas = planIdeas(s, year: year, chosen: live, now: widget.now, langs: widget.langs);
    final behind = [
      for (final b in leftBehind(s, year, now: widget.now))
        if (!live.contains(b.id)) b.id,
    ];
    final shown = ideas.take(_more ? ideas.length : 4).toList();
    final small = TextStyle(color: context.pal.soft, fontSize: 13.5, height: 1.35);
    final head = context.display(const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w600));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _DarkButton(icon: Icons.playlist_add_check, label: 'Escolher da biblioteca', filled: true, onTap: _pick),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(flex: 4, child: _DarkButton(icon: Icons.travel_explore, label: 'Buscar pelo nome', onTap: _search)),
            const SizedBox(width: 10),
            Expanded(flex: 3, child: _DarkButton(icon: Icons.qr_code_scanner, label: 'Ler ISBN', onTap: _scan)),
          ],
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          decoration: BoxDecoration(color: Colors.white.withValues(alpha: .09), borderRadius: BorderRadius.circular(18)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: '${live.length}',
                      style: context.display(const TextStyle(color: GoalColors.gold, fontSize: 40, fontWeight: FontWeight.w600, height: 1)),
                    ),
                    TextSpan(
                      text: live.length == 1 ? ' livro escolhido de $books' : ' livros escolhidos de $books',
                      style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${plural(perDay, 'página', 'páginas')} ${widget.days.everyDay ? 'por dia' : 'em cada dia de leitura'}, ${fmtN(pages)} ${running ? 'até o fim do ano' : 'no ano'}.',
                style: const TextStyle(color: Colors.white, height: 1.35),
              ),
              const SizedBox(height: 14),
              YearShelf(plan, onDark: true, markers: false),
              if (plan.taken.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    '${plan.taken.length == 1 ? '${plan.taken.single.book.title}, que você está lendo, ocupa uma vaga' : '${plan.taken.length} livros que você está lendo ocupam vagas'} com as páginas que ${plan.taken.length == 1 ? 'tem' : 'têm'}.',
                    style: small,
                  ),
                ),
              if (free > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    '${plural(free, 'vaga livre', 'vagas livres')} para o que aparecer pelo caminho, ${free == 1 ? 'contada' : 'contadas'} com ${plan.avgPages} páginas${free == 1 ? '' : ' cada'}, ${plan.avgBasis.text}.',
                    style: small,
                  ),
                ),
              if (sum.estimated > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    '${sum.estimated == 1 ? '1 livro está sem número de páginas e conta' : '${sum.estimated} livros estão sem número de páginas e contam'} com ${plan.avgPages}, ${plan.avgBasis.text}.',
                    style: small,
                  ),
                ),
              if (sum.vsLastYear != null) ...[const SizedBox(height: 10), _Realism(ratio: sum.vsLastYear!, prevYear: year - 1)],
            ],
          ),
        ),
        if (live.isNotEmpty) ...[
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(child: Text('Sua lista', style: head)),
              if (live.length > 2 && !widget.free)
                PopupMenuButton<PlanOrder>(
                  tooltip: 'Ordenar a lista',
                  onSelected: (o) => _replace(orderPlan(s, live, o), '${o.label}.'),
                  itemBuilder: (_) => [for (final o in PlanOrder.values) PopupMenuItem(value: o, child: Text(o.label))],
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 4, vertical: 10),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.swap_vert, color: GoalColors.gold, size: 20),
                        SizedBox(width: 6),
                        Text('Ordenar', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          if (live.length > 1) ...[
            const SizedBox(height: 4),
            Row(children: [
              _Pill(label: 'Em ordem', on: !widget.free, onTap: () => widget.onFree(false)),
              const SizedBox(width: 8),
              _Pill(label: 'Sem ordem', on: widget.free, onTap: () => widget.onFree(true)),
            ]),
            Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 10),
              child: Text(
                widget.free
                    ? 'Leia qualquer um, quando quiser. O plano segue dizendo quantas páginas por dia, sem data para cada livro.'
                    : 'Arraste para mudar a ordem. As datas acompanham.',
                style: small,
              ),
            ),
          ],
          if (widget.free && live.length > 1)
            _CoverPool(
              entries: plan.entries,
              onRemove: (id) => _replace([for (final x in live) if (x != id) x], 'Saiu da lista.'),
            )
          else
          ReorderableListView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            proxyDecorator: (c, _, _) => Material(color: Colors.transparent, elevation: 6, child: c),
            onReorder: (a, b) {
              final l = [...live];
              final x = l.removeAt(a);
              l.insert(b > a ? b - 1 : b, x);
              widget.onChanged(l);
            },
            children: [
              for (var i = 0; i < plan.entries.length; i++)
                _RouteRow(
                  key: ValueKey(plan.entries[i].book.id),
                  index: i,
                  e: plan.entries[i],
                  onRemove: () => widget.onChanged([
                    for (final id in live)
                      if (id != plan.entries[i].book.id) id,
                  ]),
                ),
            ],
          ),
        ],
        if (ideas.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text('Sugestões da sua biblioteca', style: head),
          if (live.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text('Sem lista também funciona: o plano conta qualquer livro que você terminar.', style: small),
            ),
          const SizedBox(height: 8),
          if (behind.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _DarkButton(
                icon: Icons.redo,
                label: behind.length == 1 ? 'Trazer o que ficou de ${year - 1}' : 'Trazer os ${behind.length} que ficaram de ${year - 1}',
                onTap: () => _replace([...live, ...behind], '${plural(behind.length, 'livro entrou', 'livros entraram')} na lista.'),
              ),
            ),
          for (final x in shown) _IdeaRow(idea: x, onAdd: () => widget.onChanged([...live, x.book.id])),
          Wrap(
            spacing: 8,
            children: [
              if (!_more && ideas.length > shown.length)
                TextButton(
                  style: TextButton.styleFrom(foregroundColor: Colors.white),
                  onPressed: () => setState(() => _more = true),
                  child: const Text('Mais sugestões'),
                ),
              if (open > 1 && ideas.length > 1)
                TextButton(
                  style: TextButton.styleFrom(foregroundColor: Colors.white),
                  onPressed: () {
                    final add = [for (final x in ideas.take(open)) x.book.id];
                    _replace([...live, ...add], '${plural(add.length, 'livro entrou', 'livros entraram')} na lista.');
                  },
                  child: Text(ideas.length < open ? 'Pôr todas na lista' : 'Completar as $open vagas'),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// A lista sem ordem: as capas à solta, sem número nem data.
class _CoverPool extends StatelessWidget {
  final List<PlanEntry> entries;
  final ValueChanged<int> onRemove;
  const _CoverPool({required this.entries, required this.onRemove});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final cols = (box.maxWidth / 92).floor().clamp(3, 8);
      final w = (box.maxWidth - 12 * (cols - 1)) / cols;
      return Wrap(
        spacing: 12,
        runSpacing: 14,
        children: [
          for (final e in entries)
            SizedBox(
              width: w,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Semantics(
                    label: '${e.book.title}${e.state == EntryState.done ? ', lido' : ''}',
                    child: Opacity(opacity: e.state == EntryState.done ? .55 : 1, child: CoverImage(e.book, width: w, radius: 6)),
                  ),
                  if (e.state == EntryState.done)
                    const Positioned(left: 6, bottom: 6, child: Icon(Icons.check_circle, color: GoalColors.gold, size: 24)),
                  Positioned(
                    top: -12,
                    right: -12,
                    child: IconButton(
                      tooltip: 'Tirar ${e.book.title} da lista',
                      onPressed: () => onRemove(e.book.id),
                      icon: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle, boxShadow: [BoxShadow(color: Colors.black38, blurRadius: 4)]),
                        child: const Icon(Icons.close, color: GoalColors.ink, size: 15),
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      );
    },
  );
}

/// Uma sugestão: o livro e por que ele cabe na meta.
class _IdeaRow extends StatelessWidget {
  final PlanIdea idea;
  final VoidCallback onAdd;
  const _IdeaRow({required this.idea, required this.onAdd});
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onAdd,
    borderRadius: BorderRadius.circular(12),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          CoverImage(idea.book, width: 36, radius: 4),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  idea.book.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, height: 1.25),
                ),
                Text(idea.why, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: context.pal.soft, fontSize: 13.5, height: 1.3)),
              ],
            ),
          ),
          const SizedBox(width: 6),
          IconButton(
            tooltip: 'Pôr na lista',
            onPressed: onAdd,
            icon: const Icon(Icons.add_circle_outline, color: GoalColors.gold),
          ),
        ],
      ),
    ),
  );
}

class _Realism extends StatelessWidget {
  final double ratio;
  final int prevYear;
  const _Realism({required this.ratio, required this.prevYear});
  @override
  Widget build(BuildContext context) {
    final (icon, color, text) = ratio <= 1.1
        ? (Icons.check_circle_outline, const Color(0xFF9BE3C3), 'Cabe no seu ritmo: ${_x(ratio)} $prevYear.')
        : ratio <= 1.6
        ? (Icons.trending_up, GoalColors.gold, 'Um bom desafio: ${_x(ratio)} $prevYear.')
        : (Icons.warning_amber_rounded, const Color(0xFFFFB199), 'Ambicioso: ${_x(ratio)} $prevYear.');
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(color: color, fontSize: 13.5, height: 1.3, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }

  static String _x(double r) {
    final d = ((r - 1) * 100).round();
    if (d.abs() <= 2) return 'as mesmas páginas de';
    if (d < 0) return '${-d}% menos páginas que em';
    return r < 2 ? '$d% mais páginas que em' : '${r.toStringAsFixed(1).replaceAll('.', ',').replaceAll(',0', '')} vezes as páginas de';
  }
}

class _DarkButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool filled;
  const _DarkButton({required this.icon, required this.label, required this.onTap, this.filled = false});
  @override
  Widget build(BuildContext context) => SizedBox(
    height: 48,
    child: OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        foregroundColor: filled ? GoalColors.ink : Colors.white,
        backgroundColor: filled ? GoalColors.gold : null,
        side: BorderSide(color: filled ? GoalColors.gold : Colors.white38),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        padding: const EdgeInsets.symmetric(horizontal: 12),
      ),
      onPressed: onTap,
      icon: Icon(icon, size: 20),
      // Em tela estreita o texto encolhe um pouco, em vez de perder o fim.
      label: FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1)),
    ),
  );
}

class _RouteRow extends StatelessWidget {
  final int index;
  final PlanEntry e;
  final VoidCallback onRemove;
  const _RouteRow({super.key, required this.index, required this.e, required this.onRemove});
  @override
  Widget build(BuildContext context) {
    final sub = switch (e.state) {
      EntryState.reading => 'Na página ${e.currentPage} de ${e.pages}${e.until == null ? '' : ', até ${dayMonth(e.until!)}'}',
      EntryState.done => 'Lido',
      EntryState.gaveUp => 'Largado na página ${e.currentPage}',
      EntryState.upcoming => '${e.estimated ? 'Sem número de páginas' : plural(e.pages, 'página', 'páginas')}${e.from == null ? '' : ', ${spanOfDays(e.from!, e.until!)}'}',
    };
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(4, 6, 4, 6),
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: .07), borderRadius: BorderRadius.circular(14)),
      child: Row(
        children: [
          ReorderableDragStartListener(
            index: index,
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 6, vertical: 10),
              child: Icon(Icons.drag_indicator, color: Colors.white54),
            ),
          ),
          SizedBox(
            width: 22,
            child: Text(
              '${index + 1}',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
            ),
          ),
          CoverImage(e.book, width: 34, radius: 4),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  e.book.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                ),
                Text(sub, style: TextStyle(color: context.pal.soft, fontSize: 13.5, height: 1.3)),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Tirar da lista',
            onPressed: onRemove,
            icon: const Icon(Icons.close, color: Colors.white54, size: 20),
          ),
        ],
      ),
    );
  }
}

enum _Filter { all, reading, wish, shelf, read }

/// Seleção múltipla de livros para o plano (fundo escuro, tela cheia).
/// Devolve os ids na ordem: os que já estavam, depois os novos na ordem do toque.
class PlanPickerPage extends StatefulWidget {
  final int year;
  final List<int> initial;
  const PlanPickerPage({super.key, required this.year, required this.initial});
  @override
  State<PlanPickerPage> createState() => _PlanPickerPageState();
}

class _PlanPickerPageState extends State<PlanPickerPage> {
  late final List<int> _sel = [...widget.initial];
  final _q = TextEditingController();
  _Filter _f = _Filter.all;
  int? _collection;

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  bool _match(Snapshot s, BookRow b) {
    final st = s.statusOf(b);
    final ok = switch (_f) {
      _Filter.all => st != BookStatus.done && st != BookStatus.gaveUp,
      _Filter.reading => st == BookStatus.reading || st == BookStatus.paused,
      _Filter.wish => st == BookStatus.wishlist,
      _Filter.shelf => s.isWaiting(b),
      _Filter.read => st == BookStatus.done || st == BookStatus.gaveUp,
    };
    if (!ok) return false;
    if (_collection != null && !s.collectionBooks.any((c) => c.collectionId == _collection && c.bookId == b.id)) return false;
    final q = fold(_q.text.trim());
    return q.isEmpty || fold(b.title).contains(q) || s.authorsOf(b).any((a) => fold(a).contains(q));
  }

  Future<void> _scan() async {
    final id = (await Navigator.of(context).push<AddOutcome>(MaterialPageRoute(builder: (_) => const ScannerPage(passing: true))))?.bookId;
    if (id == null || !mounted) return;
    await context.read<LibraryStore>().reload();
    setState(() {
      if (!_sel.contains(id)) _sel.add(id);
    });
  }

  Future<void> _search([String initial = '']) async {
    final id = (await searchAndAddBook(context, initial: initial, passing: true))?.bookId;
    if (id == null || !mounted) return;
    await context.read<LibraryStore>().reload();
    setState(() {
      if (!_sel.contains(id)) _sel.add(id);
      _q.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final list = planCandidates(s, includeRead: _f == _Filter.read).where((b) => _match(s, b)).toList();
    final sum = summarizeSelection(s, _sel, _sel.length, widget.year, store.goalSpeed, store.yearGoal(widget.year)?.days ?? const ReadingDays(), DateTime.now());
    Widget chip(String label, _Filter f) => Padding(
      padding: const EdgeInsets.only(right: 8),
      child: _Pill(label: label, on: _f == f, onTap: () => setState(() => _f = f)),
    );
    return Scaffold(
      backgroundColor: p.primaryDark,
      appBar: AppBar(
        backgroundColor: p.primaryDark,
        foregroundColor: Colors.white,
        shape: const RoundedRectangleBorder(),
        title: Text('Livros de ${widget.year}'),
        actions: [
          IconButton(tooltip: 'Buscar na internet', onPressed: _search, icon: const Icon(Icons.travel_explore)),
          IconButton(tooltip: 'Ler ISBN', onPressed: _scan, icon: const Icon(Icons.qr_code_scanner)),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              textAlignVertical: TextAlignVertical.center,
              controller: _q,
              onChanged: (_) => setState(() {}),
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Buscar por título ou autor',
                hintStyle: TextStyle(color: p.soft),
                prefixIcon: const Icon(Icons.search, color: Colors.white70),
                filled: true,
                fillColor: Colors.white.withValues(alpha: .08),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                chip('Para ler', _Filter.all),
                chip('Lendo', _Filter.reading),
                chip('Quero ler', _Filter.wish),
                chip('Na estante', _Filter.shelf),
                chip('Reler', _Filter.read),
              ],
            ),
          ),
          if (s.collections.isNotEmpty)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              child: Row(
                children: [
                  for (final c in s.collections)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: _Pill(
                        label: c.name,
                        on: _collection == c.id,
                        outlined: true,
                        onTap: () => setState(() => _collection = _collection == c.id ? null : c.id),
                      ),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 6),
          Expanded(
            child: list.isEmpty
                ? Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            s.books.isEmpty
                                ? 'Sua biblioteca ainda está vazia. Busque o livro pelo nome e ele entra '
                                      'na biblioteca e na meta de uma vez.'
                                : _q.text.trim().isEmpty
                                ? 'Nenhum livro aqui.'
                                : 'Nenhum livro com “${_q.text.trim()}” na sua biblioteca.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: context.pal.soft, height: 1.4),
                          ),
                          const SizedBox(height: 16),
                          _DarkButton(
                            icon: Icons.travel_explore,
                            filled: true,
                            label: _q.text.trim().isEmpty ? 'Buscar na internet' : 'Buscar “${_q.text.trim()}” na internet',
                            onTap: () => _search(_q.text.trim()),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
                    itemCount: list.length + (_q.text.trim().isEmpty ? 0 : 1),
                    itemBuilder: (_, i) {
                      if (i == list.length) {
                        return ListTile(
                          onTap: () => _search(_q.text.trim()),
                          leading: const SizedBox(width: 36, child: Icon(Icons.travel_explore, color: GoalColors.gold)),
                          title: Text(
                            'Buscar “${_q.text.trim()}” na internet',
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            'Para livros que ainda não estão na biblioteca',
                            style: TextStyle(color: p.soft, fontSize: 12.5),
                          ),
                        );
                      }
                      final b = list[i];
                      final on = _sel.contains(b.id);
                      final st = s.statusOf(b);
                      return ListTile(
                        onTap: () => setState(() => on ? _sel.remove(b.id) : _sel.add(b.id)),
                        leading: CoverImage(b, width: 36, radius: 4),
                        title: Text(
                          b.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          [
                            if ((b.pageCount ?? 0) > 0) plural(b.pageCount!, 'página', 'páginas') else 'Sem número de páginas',
                            if (st == BookStatus.reading || st == BookStatus.paused) s.percentOf(b) != null ? 'em ${s.percentOf(b)}%' : 'na página ${s.currentPage(b)}' else statusLabel(st).toLowerCase(),
                          ].join(', '),
                          style: TextStyle(color: context.pal.soft, fontSize: 13.5),
                        ),
                        trailing: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: on ? GoalColors.gold : Colors.transparent,
                            border: Border.all(color: on ? GoalColors.gold : Colors.white38, width: 2),
                          ),
                          child: on
                              ? Center(
                                  child: Text(
                                    '${_sel.indexOf(b.id) + 1}',
                                    style: const TextStyle(color: GoalColors.ink, fontWeight: FontWeight.w900, fontSize: 13),
                                  ),
                                )
                              : null,
                        ),
                      );
                    },
                  ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            color: Colors.black.withValues(alpha: .18),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _sel.isEmpty ? 'Nenhum livro' : plural(_sel.length, 'livro', 'livros'),
                          style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800),
                        ),
                        Text(
                          _sel.isEmpty ? 'Toque nos que quer ler' : '${fmtN(sum.pages)} páginas, ${sum.perDay} por dia',
                          style: TextStyle(color: context.pal.soft, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: GoalColors.gold,
                      foregroundColor: GoalColors.ink,
                      disabledBackgroundColor: Colors.white.withValues(alpha: .12),
                      disabledForegroundColor: Colors.white60,
                      minimumSize: const Size(120, 48),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                    ),
                    // Com a lista já vazia não há o que usar; tirar todos vale.
                    onPressed: _sel.isEmpty && widget.initial.isEmpty ? null : () => Navigator.of(context).pop(_sel),
                    child: Text(_sel.isEmpty && widget.initial.isNotEmpty ? 'Esvaziar a lista' : 'Usar estes livros'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A lista da meta fora da cerimônia: o mesmo editor, com salvar.
class PlanEditPage extends StatefulWidget {
  final int year;
  final DateTime? now;
  const PlanEditPage({super.key, required this.year, this.now});
  @override
  State<PlanEditPage> createState() => _PlanEditPageState();
}

class _PlanEditPageState extends State<PlanEditPage> {
  late List<int> _ids;
  late int _books;
  late ReadingDays _days;
  late bool _free;
  Set<String> _langs = const {};
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    final g = context.read<LibraryStore>().yearGoal(widget.year, now: widget.now);
    _ids = [...?g?.bookIds];
    _books = g?.books ?? 12;
    _days = g?.days ?? const ReadingDays();
    _langs = {...?g?.langs.keys};
    _free = g?.free ?? false;
  }

  Future<void> _save() async {
    final store = context.read<LibraryStore>();
    await store.setYearGoalList(widget.year, _ids, free: _free);
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (did, _) async {
        if (did) return;
        final ok = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: const Text('Descartar mudanças?'),
            content: const Text('As mudanças na lista não foram salvas.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Continuar editando')),
              TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Descartar')),
            ],
          ),
        );
        if (ok == true && context.mounted) Navigator.of(context).pop();
      },
      child: Scaffold(
        backgroundColor: p.primaryDark,
        appBar: AppBar(
          backgroundColor: p.primaryDark,
          foregroundColor: Colors.white,
          shape: const RoundedRectangleBorder(),
          title: Text('Lista de ${widget.year}'),
        ),
        body: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                children: [
                  PlanListEditor(
                    year: widget.year,
                    ids: _ids,
                    goalBooks: _books,
                    now: widget.now ?? DateTime.now(),
                    days: _days,
                    langs: _langs,
                    free: _free,
                    onFree: (v) => setState(() {
                      _free = v;
                      _dirty = true;
                    }),
                    onChanged: (l) {
                      if (!mounted) return; // "Desfazer" depois de sair
                      setState(() {
                        _ids = l;
                        _dirty = true;
                      });
                    },
                  ),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(20, 8, 20, bottomGap(context, 16)),
              child: SizedBox(
                width: double.infinity,
                height: 54,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: GoalColors.gold,
                    foregroundColor: GoalColors.ink,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(27)),
                  ),
                  onPressed: _save,
                  child: const Text('Salvar a lista'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Atalho usado por várias telas.
Future<void> openPlanEditor(BuildContext context, int year, {DateTime? now}) => Navigator.of(context).push(
  MaterialPageRoute<bool>(
    builder: (_) => PlanEditPage(year: year, now: now),
  ),
);

/// Usado no detalhe do livro: "Na meta de AAAA".
Future<void> togglePlanBook(BuildContext context, int year, int bookId) async {
  final store = context.read<LibraryStore>();
  final g = store.yearGoal(year);
  if ((g?.bookIds ?? parseIdList(store.setting(goalKey('list', year)))).contains(bookId)) {
    await store.removeFromYearGoalList(year, bookId);
    if (context.mounted) toast(context, 'Tirado da meta de $year.');
  } else {
    await store.addToYearGoalList(year, bookId);
    if (context.mounted) toast(context, 'Adicionado à meta de $year.');
  }
}

/// Em que metas o livro está, deste ano a daqui a quatro: liga e desliga cada uma. Serve
/// também para o ano que ainda não tem meta, que o guarda para quando ela for feita.
Future<void> showGoalYears(BuildContext context, int bookId, {DateTime? now}) {
  final today = now ?? DateTime.now();
  return showSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (_) => Consumer<LibraryStore>(
      builder: (context, store, _) {
        final s = store.snap, b = s.book(bookId);
        if (b == null) return const SizedBox.shrink();
        final inYears = plannedYears(s.settings, bookId);
        final readNow = s.readsOf(bookId).any((r) => r.status == 'done' && r.finishedAt?.year == today.year);
        return SafeArea(
          child: ListView(shrinkWrap: true, padding: const EdgeInsets.only(bottom: 12), children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(s.wasRead(b) ? 'Reler na meta de que ano?' : 'Na meta de que ano?',
                  style: context.display(TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: context.pal.text))),
            ),
            for (var y = today.year; y < today.year + 5; y++)
              // Lido neste ano, já contou nele.
              if (inYears.contains(y) || y > today.year || !readNow)
                SwitchListTile(
                  title: Text('$y', style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(switch (store.yearGoal(y, now: today)) {
                    final g? => 'Meta de ${plural(g.books, 'livro', 'livros')}',
                    _ => 'Ainda sem meta: fica guardado para quando você criar',
                  }),
                  value: inYears.contains(y),
                  onChanged: (_) => togglePlanBook(context, y, bookId),
                ),
          ]),
        );
      },
    ),
  );
}

class _Pill extends StatelessWidget {
  final String label;
  final bool on;
  final bool outlined;
  final VoidCallback onTap;
  const _Pill({required this.label, required this.on, required this.onTap, this.outlined = false});
  @override
  Widget build(BuildContext context) => Semantics(
    selected: on,
    button: true,
    child: Material(
      color: on
          ? (outlined ? Colors.white24 : GoalColors.gold)
          : (outlined ? Colors.transparent : Colors.white.withValues(alpha: .10)),
      shape: StadiumBorder(side: outlined ? const BorderSide(color: Colors.white24) : BorderSide.none),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          child: Text(
            label,
            style: TextStyle(
              color: on && !outlined ? GoalColors.ink : Colors.white,
              fontWeight: FontWeight.w600,
              fontSize: outlined ? 13 : 14,
            ),
          ),
        ),
      ),
    ),
  );
}
