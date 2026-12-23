import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/prefs.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/goals.dart';
import '../../domain/reading_plan.dart';
import '../../domain/snapshot.dart';
import '../add_book/add_outcome.dart';
import '../add_book/book_search_page.dart';
import '../scanner/scanner_page.dart';
import 'goal_widgets.dart';

final _n = NumberFormat.decimalPattern('pt_BR');
String fmtN(num v) => _n.format(v);
String fmtDay(DateTime d) => DateFormat('dd/MM').format(d);

/// Resumo vivo + roteiro (ordem dos livros escolhidos). Fundo escuro (cerimônia).
class PlanListEditor extends StatelessWidget {
  final int year;
  final List<int> ids;
  final int goalBooks;
  final DateTime now;
  final ValueChanged<List<int>> onChanged;
  const PlanListEditor({
    super.key,
    required this.year,
    required this.ids,
    required this.goalBooks,
    required this.now,
    required this.onChanged,
  });

  Future<void> _pick(BuildContext context) async {
    final r = await Navigator.of(context).push<List<int>>(
      MaterialPageRoute(
        builder: (_) => PlanPickerPage(year: year, initial: ids),
      ),
    );
    if (r != null) onChanged(r);
  }

  Future<void> _scan(BuildContext context) async {
    final id = (await Navigator.of(context).push<AddOutcome>(MaterialPageRoute(builder: (_) => const ScannerPage())))?.bookId;
    if (id == null || ids.contains(id)) return;
    if (context.mounted) await context.read<LibraryStore>().reload();
    onChanged([...ids, id]);
  }

  Future<void> _search(BuildContext context) async {
    final id = (await searchAndAddBook(context))?.bookId;
    if (id == null || ids.contains(id)) return;
    if (context.mounted) await context.read<LibraryStore>().reload();
    onChanged([...ids, id]);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final live = [
      for (final id in ids)
        if (s.book(id) != null) id,
    ];
    final books = math.max(goalBooks, live.length);
    final sum = summarizeSelection(s, live, books, year, store.pagesPerHour);
    final plan = buildPlan(
      s,
      YearGoal(year: year, books: books, bookIds: live),
      now,
      pagesPerHour: store.pagesPerHour,
    );
    final free = books - live.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: Colors.white.withValues(alpha: .09), borderRadius: BorderRadius.circular(18)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    '${live.length}',
                    style: const TextStyle(color: GoalColors.gold, fontSize: 40, fontWeight: FontWeight.w900, height: 1),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      live.length == 1 ? 'livro escolhido de $books' : 'livros escolhidos de $books',
                      style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '${fmtN(sum.pages)} páginas · ≈ ${sum.perDay} por dia · ≈ ${fmtN(sum.hours)} h no ano',
                style: const TextStyle(color: Colors.white, fontSize: 14),
              ),
              if (free > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    free == 1
                        ? '1 vaga livre para o que aparecer pelo caminho (≈ ${plan.avgPages} págs).'
                        : '$free vagas livres para o que aparecer pelo caminho (≈ ${plan.avgPages} págs cada).',
                    style: const TextStyle(color: Colors.white60, fontSize: 12.5),
                  ),
                ),
              if (sum.estimated > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    sum.estimated == 1
                        ? '1 livro sem nº de páginas: usando a média (${plan.avgPages}).'
                        : '${sum.estimated} livros sem nº de páginas: usando a média (${plan.avgPages}).',
                    style: const TextStyle(color: Colors.white60, fontSize: 12.5),
                  ),
                ),
              if (sum.vsLastYear != null) ...[const SizedBox(height: 10), _Realism(ratio: sum.vsLastYear!, prevYear: year - 1)],
            ],
          ),
        ),
        const SizedBox(height: 14),
        _DarkButton(
          icon: Icons.playlist_add_check,
          label: 'Escolher da biblioteca',
          filled: true,
          onTap: () => _pick(context),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _DarkButton(icon: Icons.travel_explore, label: 'Buscar pelo nome', onTap: () => _search(context)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _DarkButton(icon: Icons.qr_code_scanner, label: 'Ler ISBN', onTap: () => _scan(context)),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (live.isEmpty)
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white24),
            ),
            child: const Text(
              'Nenhum livro escolhido ainda. Você pode montar a lista agora ou depois — '
              'sem lista, o plano conta qualquer livro que você terminar.',
              style: TextStyle(color: Colors.white70, height: 1.4),
            ),
          )
        else ...[
          const Text('Seu roteiro · arraste para mudar a ordem', style: TextStyle(color: Colors.white60, fontSize: 13)),
          const SizedBox(height: 8),
          ReorderableListView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            proxyDecorator: (c, _, _) => Material(color: Colors.transparent, elevation: 6, child: c),
            onReorder: (a, b) {
              final l = [...live];
              final x = l.removeAt(a);
              l.insert(b > a ? b - 1 : b, x);
              onChanged(l);
            },
            children: [
              for (var i = 0; i < plan.entries.length; i++)
                _RouteRow(
                  key: ValueKey(plan.entries[i].book.id),
                  index: i,
                  e: plan.entries[i],
                  onRemove: () => onChanged([
                    for (final id in live)
                      if (id != plan.entries[i].book.id) id,
                  ]),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _Realism extends StatelessWidget {
  final double ratio;
  final int prevYear;
  const _Realism({required this.ratio, required this.prevYear});
  @override
  Widget build(BuildContext context) {
    final (icon, color, text) = ratio <= 1.1
        ? (Icons.check_circle_outline, const Color(0xFF9BE3C3), 'Cabe no seu ritmo: ${_x(ratio)} das páginas de $prevYear.')
        : ratio <= 1.6
        ? (Icons.trending_up, GoalColors.gold, 'Um bom desafio: ${_x(ratio)} as páginas de $prevYear.')
        : (Icons.warning_amber_rounded, const Color(0xFFFFB199), 'Ambicioso: ${_x(ratio)} as páginas de $prevYear.');
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(color: color, fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }

  static String _x(double r) => r < 1 ? '${(r * 100).round()}%' : '${r.toStringAsFixed(1).replaceAll('.', ',')}×';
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
      label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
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
      EntryState.reading => 'pág. ${e.currentPage} de ${e.pages} · até ${fmtDay(e.dueBy)}',
      EntryState.done => 'lido',
      EntryState.gaveUp => 'abandonado',
      EntryState.upcoming => '${e.estimated ? '≈ ' : ''}${e.pages} págs · até ${fmtDay(e.dueBy)}',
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
              style: const TextStyle(color: GoalColors.gold, fontWeight: FontWeight.w800),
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
                Text(sub, style: const TextStyle(color: Colors.white60, fontSize: 12.5)),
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
      _Filter.shelf => st == BookStatus.notStarted,
      _Filter.read => st == BookStatus.done || st == BookStatus.gaveUp,
    };
    if (!ok) return false;
    if (_collection != null && !s.collectionBooks.any((c) => c.collectionId == _collection && c.bookId == b.id)) return false;
    final q = _q.text.trim().toLowerCase();
    if (q.isEmpty) return true;
    return b.title.toLowerCase().contains(q) || b.authors.toLowerCase().contains(q);
  }

  Future<void> _scan() async {
    final id = (await Navigator.of(context).push<AddOutcome>(MaterialPageRoute(builder: (_) => const ScannerPage())))?.bookId;
    if (id == null || !mounted) return;
    await context.read<LibraryStore>().reload();
    setState(() {
      if (!_sel.contains(id)) _sel.add(id);
    });
  }

  Future<void> _search([String initial = '']) async {
    final id = (await searchAndAddBook(context, initial: initial))?.bookId;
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
    final sum = summarizeSelection(s, _sel, _sel.length, widget.year, store.pagesPerHour);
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
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              controller: _q,
              onChanged: (_) => setState(() {}),
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Buscar por título ou autor',
                hintStyle: const TextStyle(color: Colors.white54),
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
                            style: const TextStyle(color: Colors.white70, height: 1.4),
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
                          subtitle: const Text(
                            'Para livros que ainda não estão na biblioteca',
                            style: TextStyle(color: Colors.white60, fontSize: 12.5),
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
                            if ((b.pageCount ?? 0) > 0) '${b.pageCount} págs' else 'sem nº de páginas',
                            statusLabel(st).toLowerCase(),
                            if (st == BookStatus.reading || st == BookStatus.paused) 'pág. ${s.currentPage(b)}',
                          ].join(' · '),
                          style: const TextStyle(color: Colors.white60, fontSize: 12.5),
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
                          _sel.length == 1 ? '1 livro' : '${_sel.length} livros',
                          style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800),
                        ),
                        Text(
                          '${fmtN(sum.pages)} págs · ≈ ${sum.perDay}/dia',
                          style: const TextStyle(color: Colors.white70, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: GoalColors.gold,
                      foregroundColor: GoalColors.ink,
                      minimumSize: const Size(120, 48),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                    ),
                    onPressed: () => Navigator.of(context).pop(_sel),
                    child: const Text('Usar estes livros'),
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

/// Tela "Editar roteiro" (fora da cerimônia): mesma lista, com salvar.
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
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    final g = context.read<LibraryStore>().yearGoal(widget.year, now: widget.now);
    _ids = [...?g?.bookIds];
    _books = g?.books ?? 12;
  }

  Future<void> _save() async {
    final store = context.read<LibraryStore>();
    await store.setYearGoalList(widget.year, _ids);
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
            content: const Text('A nova ordem e os livros escolhidos não foram salvos.'),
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
          title: Text('Roteiro de ${widget.year}'),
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
                    onChanged: (l) => setState(() {
                      _ids = l;
                      _dirty = true;
                    }),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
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
                  child: const Text('Salvar roteiro'),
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
  if (g == null) return;
  if (g.bookIds.contains(bookId)) {
    await store.removeFromYearGoalList(year, bookId);
    if (context.mounted) toast(context, 'Tirado da meta de $year.');
  } else {
    await store.addToYearGoalList(year, bookId);
    if (context.mounted) toast(context, 'Adicionado à meta de $year.');
  }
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
