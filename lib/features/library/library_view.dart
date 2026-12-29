import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:provider/provider.dart';

import '../../core/heart.dart';
import '../../core/languages.dart';
import '../../core/prefs.dart';
import '../../core/theme.dart';
import '../../core/undo.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/classes.dart' show classCounts;
import '../../domain/goal_books.dart';
import '../../domain/goals.dart' show goalKey, goalYearsOrDrafts, parseIdList;
import '../../domain/library_query.dart';
import '../../domain/reading_plan.dart' show YearPlan, buildPlan;
import '../../domain/snapshot.dart';
import '../books/book_detail_page.dart';
import '../classes/class_picker.dart' show classesNamed;
import '../goals/goal_cards.dart';
import '../shelves/spines.dart';
import '../stats/charts.dart' show decimal;
import 'bulk_actions.dart';
import 'filter_sheet.dart';

/// A guia das metas abriu ou fechou: ali não se cadastra nada, e o botão de
/// adicionar cobriria o gráfico.
class GoalsOpen extends Notification {
  final bool open;
  const GoalsOpen(this.open);
}

/// Lista de livros com busca, filtros, três modos (capas, lista e lombadas) e
/// seleção de vários. Usada na aba Biblioteca e nas telas abertas a partir de um
/// autor, série, tag, coleção…
class LibraryView extends StatefulWidget {
  /// Recorte fixo desta tela.
  final BookFilter filter;

  /// Conteúdo que rola junto, acima da busca.
  final Widget? header;
  final bool autofocusSearch;
  final Widget? empty;
  final Map<Facet, Set<String>> picked;

  /// Com a guia das metas ao lado das situações.
  final bool goals;
  final DateTime? now;
  const LibraryView(
      {super.key, this.filter = const BookFilter(), this.header, this.autofocusSearch = false, this.empty, this.picked = const {}, this.goals = false, this.now});
  @override
  State<LibraryView> createState() => _LibraryViewState();
}

class _LibraryViewState extends State<LibraryView> {
  final _q = TextEditingController();
  final _scroll = ScrollController();
  late final Map<Facet, Set<String>> _picked = {for (final e in widget.picked.entries) e.key: {...e.value}};
  final Set<int> _sel = {};

  /// O ano da meta aberta; nulo fora da guia das metas.
  int? _goal;

  /// Na estante: nulo mostra todos; senão, só os lidos ou só os não lidos.
  bool? _shelfRead;
  final _header = GlobalKey(), _books = GlobalKey();

  /// Série abre na ordem dela; mudar a ordem ali não muda a da biblioteca.
  late (LibrarySort, bool)? _local = widget.filter.series == null ? null : (LibrarySort.series, false);

  @override
  void dispose() {
    _q.dispose();
    _scroll.dispose();
    super.dispose();
  }

  (LibrarySort, bool) _sort(LibraryStore store) {
    if (_local case final l?) return l;
    final parts = store.librarySort.split(':');
    final sort = LibrarySort.values.where((x) => x.name == parts.first).firstOrNull ?? LibrarySort.added;
    return (sort, parts.length < 2 ? sort.descFirst : parts[1] == 'desc');
  }

  void _setSort(LibrarySort s, bool desc) {
    if (_local != null) {
      setState(() => _local = (s, desc));
    } else {
      context.read<LibraryStore>().setLibrarySort('${s.name}:${desc ? 'desc' : 'asc'}');
    }
    if (_scroll.hasClients && widget.header == null) _scroll.jumpTo(0);
  }

  /// Escolher uma situação ou um ano de leitura sai das metas.
  void _toggle(Facet f, String key) {
    if (f == Facet.status) _shelfRead = null;
    if (_goal != null && (f == Facet.status || f == Facet.readYear)) return _open(null, () => LibraryQuery.togglePicked(_picked, f, key));
    setState(() => LibraryQuery.togglePicked(_picked, f, key));
  }

  /// Traz para dentro da faixa a guia tocada que estava cortada na beirada.
  static void _whole(BuildContext chip) {
    final box = chip.findRenderObject();
    if (box == null) return;
    final at = Scrollable.of(chip).position;
    for (final policy in [ScrollPositionAlignmentPolicy.keepVisibleAtEnd, ScrollPositionAlignmentPolicy.keepVisibleAtStart]) {
      at.ensureVisible(box, alignmentPolicy: policy, duration: const Duration(milliseconds: 220), curve: Curves.easeOutCubic);
    }
  }

  /// Abre a meta de [year] (nulo: volta aos livros), do começo.
  void _open(int? year, [VoidCallback? also]) {
    setState(() {
      _goal = year;
      _sel.clear();
      if (year != null) {
        _picked.remove(Facet.status);
        _picked.remove(Facet.readYear);
      }
      also?.call();
    });
    GoalsOpen(year != null).dispatch(context);
    final head = _header.currentContext?.size?.height ?? 0;
    if (_scroll.hasClients && _scroll.offset > head) _scroll.jumpTo(head);
  }

  void _toBooks() {
    final at = _books.currentContext;
    if (at != null) Scrollable.ensureVisible(at, duration: const Duration(milliseconds: 420), curve: Curves.easeOutCubic);
  }

  /// Cada livro aparece uma vez só nesta lista.
  Object _flight(BookRow b) => (identityHashCode(this), b.id);

  void _tap(BookRow b) {
    if (_sel.isEmpty) {
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => BookDetailPage(bookId: b.id, flight: _flight(b))));
    } else {
      _select(b);
    }
  }

  void _select(BookRow b) => setState(() => _sel.contains(b.id) ? _sel.remove(b.id) : _sel.add(b.id));

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final now = widget.now ?? DateTime.now();
    final goal = _goal == null ? null : store.yearGoal(_goal!, now: now);
    final plan = goal == null ? null : buildPlan(s, goal, now, pagesPerHour: store.goalSpeed);
    // Uma meta ainda por selar também mostra os livros que já tem.
    final kept = _goal == null || plan != null ? const <BookRow>[] : [for (final id in parseIdList(store.setting(goalKey('list', _goal!)))) ?s.book(id)];
    final ofGoal = plan != null
        ? goalSections(s, plan)
        : [if (kept.isNotEmpty) LibrarySection('Escolhidos para $_goal', kept)];
    // Num ano, cada livro tem a nota daquele ano, e não a que ganhou relido depois.
    final year = _goal ?? (_picked[Facet.readYear]?.length == 1 ? int.tryParse(_picked[Facet.readYear]!.single) : null);
    final base = _goal != null
        ? [for (final x in ofGoal) ...x.books]
        : year == null
        ? widget.filter.apply(s)
        : [for (final b in widget.filter.apply(s)) readInYear(s, b, year) == null ? b : ratedAs(b, ratingIn(s, b.id, year))];
    final (sort, desc) = _sort(store);
    final query = LibraryQuery(
        text: _q.text, picked: _picked, sort: sort, desc: desc, authorLastFirst: store.authorLastFirst, ownedFirst: widget.filter.isWhole && _goal == null);
    // Nas metas a ordem já está dada: a da lista, e a dos dias em que se leu.
    final fits = _goal == null ? const <int>{} : {for (final b in query.run(s, base)) b.id};
    // "Na estante" já é um recorte só: abre em todos, e dali só os lidos ou os não lidos.
    final tab = (_picked[Facet.status] ?? const {}).join();
    final onShelf = _goal == null && tab == kShelfKey ? query.run(s, base) : null;
    final sections = _goal == null
        ? _unbroken(query.sections(s, onShelf == null || _shelfRead == null ? base : [for (final b in base) if (s.wasRead(b) == _shelfRead) b]), sort, tab)
        : [
            for (final x in ofGoal)
              if ([for (final b in x.books) if (fits.contains(b.id)) b] case final l when l.isNotEmpty) LibrarySection(x.title, l),
          ];
    final searching = _q.text.trim().isNotEmpty || query.activeCount > 0;
    final shown = [for (final x in sections) for (final b in x.books) b.id];
    _sel.removeWhere((id) => s.book(id) == null);
    final view = store.libraryView;
    // Os anos em que se leu, logo abaixo da situação. Com eles à mão, a lista em
    // ordem de leitura dispensa os títulos grandes. As outras situações não têm ano.
    final years = _goal == null && (tab.isEmpty || tab == BookStatus.done.name) && (widget.filter.isWhole || widget.filter.status == BookStatus.done) ? query.options(Facet.readYear, s, base) : const <FacetOption>[];
    final byYear = years.length > 1 || (_picked[Facet.readYear]?.isNotEmpty ?? false);

    return PopScope(
      canPop: _sel.isEmpty,
      onPopInvokedWithResult: (did, _) {
        if (!did) setState(_sel.clear);
      },
      child: Scrollbar(
        controller: _scroll,
        interactive: true,
        child: CustomScrollView(
          controller: _scroll,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            if (widget.header != null) SliverToBoxAdapter(child: KeyedSubtree(key: _header, child: widget.header!)),
            PinnedHeaderSliver(
              child: ColoredBox(
                color: context.pal.background,
                child: _sel.isEmpty
                    ? _controls(s, base, query, view, shown.length, byYear ? years : const [], onShelf, now)
                    : BulkBar(
                        ids: [for (final id in shown) if (_sel.contains(id)) id, for (final id in _sel) if (!shown.contains(id)) id],
                        total: shown.length,
                        collectionId: widget.filter.collectionId,
                        onAll: () => setState(() => _sel.addAll(shown)),
                        onClear: () => setState(_sel.clear),
                      ),
              ),
            ),
            if (_goal case final year? when !searching) ...[
              SliverToBoxAdapter(
                child: GoalCards(year: year, plan: plan, now: now, books: shown.length, onBooks: _toBooks),
              ),
              SliverToBoxAdapter(key: _books, child: _aboutGoal(plan)),
            ],
            if (_sel.isEmpty && shown.isNotEmpty && (_picked[Facet.status] ?? const {}).join() == BookStatus.notStarted.name)
              SliverToBoxAdapter(child: _markAll(store, shown)),
            if (shown.isEmpty && (_goal == null || searching))
              SliverFillRemaining(hasScrollBody: false, child: _nothing(base.isEmpty, query))
            else
              for (final (i, x) in sections.indexed)
                SliverMainAxisGroup(slivers: [
                  if (x.title.isEmpty)
                    const SliverToBoxAdapter(child: SizedBox.shrink())
                  else if (_goal == null && sort == LibrarySort.read) ...[
                    if (i > 0 || !byYear || (sections.length > 1 && x.title != 'Em andamento')) SliverToBoxAdapter(child: _Divide(x.title)),
                  ] else
                    SliverToBoxAdapter(child: _SectionHead(x.title, x.books.length)),
                  switch (view) {
                    'list' => _list(x.books, year),
                    'spines' => _spines(x.books),
                    _ => _covers(x.books, year),
                  },
                ]),
            SliverToBoxAdapter(child: SizedBox(height: MediaQuery.paddingOf(context).bottom + 88)),
          ],
        ),
      ),
    );
  }

  /// Fora de "Lido", a ordem de leitura não parte a lista em anos: é uma fila só.
  static List<LibrarySection> _unbroken(List<LibrarySection> l, LibrarySort sort, String tab) =>
      sort != LibrarySort.read || tab.isEmpty || tab == BookStatus.done.name || l.isEmpty ? l : [LibrarySection('', [for (final x in l) ...x.books])];

  Widget _controls(Snapshot s, List<BookRow> base, LibraryQuery query, String view, int count, List<FacetOption> years, List<BookRow>? onShelf, DateTime now) {
    final p = context.pal;
    // Nas metas, as situações são as da biblioteca toda: tocar numa volta a ela.
    final chips = widget.filter.status != null
        ? const <FacetOption>[]
        : _goal == null
        ? query.options(Facet.status, s, base)
        : const LibraryQuery(ownedFirst: true).options(Facet.status, s, s.books);
    final hasGoals = widget.goals && s.books.isNotEmpty;
    final goals = hasGoals ? goalYearsOrDrafts(s.settings, now: now) : const <int>[];
    final active = [
      for (final e in _picked.entries)
        if (e.key != Facet.status && (e.key != Facet.readYear || years.isEmpty))
          for (final o in query.options(e.key, s, base))
            if (e.value.contains(o.key)) (e.key, o),
    ];
    // O que foi digitado é o nome de uma classificação? Oferece os livros dela.
    final has = _q.text.trim().length < 2 ? const <int, int>{} : classCounts(s, base);
    final named = has.isEmpty
        ? const <TagRow>[]
        : [for (final t in classesNamed(s, _q.text)) if (has.containsKey(t.id) && !(_picked[Facet.classes]?.contains('${t.id}') ?? false)) t].take(4).toList();
    // O que já se vê marcado nas duas faixas não conta de novo no botão.
    final extra = query.activeCount - (_picked[Facet.status]?.length ?? 0) - (years.isEmpty ? 0 : _picked[Facet.readYear]?.length ?? 0);
    final store = context.read<LibraryStore>();
    final byKey = {for (final o in chips) o.key: o};
    final tabs = [for (final id in store.libraryTabOrder) if (id == kGoalsTab ? hasGoals : byKey.containsKey(id)) id];
    Widget status(FacetOption o) => Builder(builder: (chip) => FilterChip(
            label: CountLabel(o.label, o.count),
            selected: _picked[Facet.status]?.contains(o.key) ?? false,
            showCheckmark: false,
            onSelected: (_) {
              _whole(chip);
              _toggle(Facet.status, o.key);
            },
          ));
    Widget goalsTab() => Builder(builder: (chip) => FilterChip(
          key: const ValueKey('metas'),
          avatar: Icon(Icons.flag_outlined, size: 17, color: p.accent),
          label: const Text('Metas'),
          selected: _goal != null,
          showCheckmark: false,
          onSelected: (_) {
            _whole(chip);
            _open(_goal == null ? goalYearToOpen(goals, now.year) : null);
          },
        ));
    Widget tab(int i) => Padding(
          key: ValueKey('guia ${tabs[i]}'),
          padding: const EdgeInsets.only(right: 8),
          child: Center(child: tabs[i] == kGoalsTab ? goalsTab() : status(byKey[tabs[i]]!)),
        );
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 6, 4),
        child: Row(children: [
          Expanded(
            child: SizedBox(
              height: 48,
              child: TextField(
                textAlignVertical: TextAlignVertical.center,
                controller: _q,
                autofocus: widget.autofocusSearch,
                textInputAction: TextInputAction.search,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                  hintText: 'Título, autor, ISBN, tag…',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _q.text.isEmpty
                      ? null
                      : IconButton(tooltip: 'Limpar a busca', icon: const Icon(Icons.clear), onPressed: () => setState(_q.clear)),
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Filtrar',
            onPressed: () => showFilterSheet(context, books: () => _goal == null ? widget.filter.apply(s) : base, query: query, onToggle: _toggle, onClear: () => setState(_picked.clear), picked: _picked, text: () => _q.text),
            icon: Badge(isLabelVisible: extra > 0, label: Text('$extra'), backgroundColor: p.primary, child: const Icon(Icons.tune)),
          ),
          IconButton(
            tooltip: 'Ordem e aparência',
            onPressed: () => showArrangeSheet(context,
                sort: () => _sort(context.read<LibraryStore>()), onSort: _setSort, inSeries: widget.filter.series != null, canSort: _goal == null, tabs: widget.goals),
            icon: Icon(switch (view) { 'list' => Icons.view_agenda_outlined, 'spines' => Icons.shelves, _ => Icons.grid_view }),
          ),
        ]),
      ),
      // Com os anos embaixo, a faixa fica mesmo com uma situação só: sumindo, ela
      // faria os anos subirem debaixo do dedo.
      if (hasGoals || chips.length > 1 || (chips.isNotEmpty && years.isNotEmpty) || active.isNotEmpty || named.isNotEmpty)
        SizedBox(
          height: 46,
          child: CustomScrollView(scrollDirection: Axis.horizontal, cacheExtent: 4000, slivers: [
            SliverPadding(padding: const EdgeInsets.only(left: 16), sliver: SliverToBoxAdapter(child: Row(children: [
            for (final (f, o) in active)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: InputChip(
                  label: Text('${f == Facet.missing ? 'Falta: ' : ''}${o.label}'),
                  selected: true,
                  showCheckmark: false,
                  onDeleted: () => _toggle(f, o.key),
                  onPressed: () => _toggle(f, o.key),
                ),
              ),
            for (final t in named)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ActionChip(
                  avatar: const Icon(Icons.category_outlined, size: 16),
                  label: CountLabel(t.name, has[t.id]!),
                  onPressed: () {
                    _q.clear();
                    _toggle(Facet.classes, '${t.id}');
                  },
                ),
              ),
            ]))),
            // Segurar uma guia e arrastar muda a ordem delas, que fica guardada.
            SliverPadding(
              padding: const EdgeInsets.only(right: 8),
              sliver: SliverReorderableList(
                itemCount: tabs.length,
                itemBuilder: (_, i) => widget.goals ? ReorderableDelayedDragStartListener(key: ValueKey('guia ${tabs[i]}'), index: i, child: tab(i)) : tab(i),
                proxyDecorator: (child, _, grow) => ScaleTransition(
                  scale: Tween(begin: 1.0, end: 1.06).animate(grow),
                  child: Material(type: MaterialType.transparency, child: child),
                ),
                onReorderStart: (_) => HapticFeedback.selectionClick(),
                onReorder: (from, gap) {
                  // O vão é contado ainda com ela no lugar antigo.
                  final to = gap > from ? gap - 1 : gap;
                  if (from != to) store.setLibraryTabOrder(moveTab(store.libraryTabOrder, tabs, from, to));
                },
              ),
            ),
          ]),
        ),
      if (_goal case final year?)
        _YearStrip(
          [
            for (final y in {...goals, now.year, now.year + 1, year}.toList()..sort((a, b) => b.compareTo(a)))
              FacetOption('$y', '$y', context.read<LibraryStore>().yearGoal(y, now: now)?.books ?? 0),
          ],
          title: 'Meta de',
          name: 'meta',
          picked: {'$year'},
          onToggle: (k) => _open(int.parse(k)),
        ),
      if (years.isNotEmpty)
        _YearStrip(years, title: 'Lido em', name: 'ano', picked: _picked[Facet.readYear] ?? const {}, onToggle: (k) => _toggle(Facet.readYear, k)),
      if (onShelf != null)
        _YearStrip(
          [
            FacetOption('all', 'Todos', onShelf.length),
            FacetOption('read', 'Lidos', onShelf.where(s.wasRead).length),
            FacetOption('unread', 'Não lidos', onShelf.where((b) => !s.wasRead(b)).length),
          ],
          name: 'estante',
          picked: {_shelfRead == null ? 'all' : (_shelfRead! ? 'read' : 'unread')},
          onToggle: (k) => setState(() => _shelfRead = switch (k) { 'read' => true, 'unread' => false, _ => null }),
        ),
      if (_q.text.trim().isNotEmpty || query.activeCount > 0)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
          child: Text(plural(count, 'livro', 'livros'), style: TextStyle(color: p.muted, fontSize: 13)),
        )
      else
        const SizedBox(height: 4),
    ]);
  }

  /// Entre os números da meta e os livros: o que a lista não diz sozinha.
  Widget _aboutGoal(YearPlan? plan) {
    if (plan == null) return const SizedBox.shrink();
    // A lista se edita no plano completo.
    final none = plan.entries.isEmpty, slots = plan.over ? 0 : plan.emptySlots;
    final text = none
        ? (plan.over
              ? 'Esta meta não tinha livros escolhidos: valia qualquer um. Por isso não há como dizer quais ficaram sem ler.'
              : 'Sem livros escolhidos, a meta conta qualquer um que você terminar.')
        : [
            if (!plan.over && plan.taken.length == 1) '${plan.taken.single.book.title}, em leitura, ocupa uma vaga da meta.',
            if (!plan.over && plan.taken.length > 1) '${plan.taken.length} livros em leitura fora da lista ocupam vagas da meta.',
            if (slots > 0) '${plural(slots, 'vaga livre', 'vagas livres')} na meta, para qualquer livro.',
          ].join(' ');
    if (text.isEmpty) return const SizedBox(height: 8);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      child: Text(text, style: TextStyle(color: context.pal.muted, height: 1.4)),
    );
  }

  /// Com "Por começar" aberta: passar de uma vez para "Quero ler" o que está ali.
  Widget _markAll(LibraryStore store, List<int> ids) {
    final one = ids.length == 1;
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: TextButton.icon(
          icon: const Icon(Icons.bookmark_add_outlined, size: 18),
          label: Text(one ? 'Passar este para “Quero ler”' : 'Passar estes ${ids.length} para “Quero ler”'),
          onPressed: () async {
            final messenger = ScaffoldMessenger.of(context);
            final undo = await store.setStatusAll(ids, BookStatus.wishlist);
            undoSnack(messenger, '${plural(ids.length, 'livro', 'livros')} em “Quero ler”.', undo);
          },
        ),
      ),
    );
  }

  Widget _nothing(bool nothingAtAll, LibraryQuery query) {
    if (nothingAtAll) return widget.empty ?? const EmptyState(icon: Icons.menu_book_outlined, text: 'Nenhum livro aqui ainda.');
    return EmptyState(
      icon: Icons.search_off,
      text: _q.text.trim().isEmpty ? 'Nenhum livro com esses filtros.' : 'Nada encontrado para “${_q.text.trim()}”.',
      action: query.activeCount == 0
          ? null
          : OutlinedButton(onPressed: () => setState(_picked.clear), child: const Text('Tirar os filtros')),
    );
  }

  Widget _covers(List<BookRow> books, int? year) {
    final w = MediaQuery.sizeOf(context).width - 32;
    const gap = 14.0;
    final cols = (w + gap) ~/ (104 + gap) < 3 ? 3 : (w + gap) ~/ (104 + gap);
    final cell = (w - gap * (cols - 1)) / cols;
    final text = MediaQuery.textScalerOf(context).scale(13);
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
      sliver: SliverGrid.builder(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cols, crossAxisSpacing: gap, mainAxisSpacing: 16, mainAxisExtent: cell * 1.46 + 10 + text * 3.7),
        itemCount: books.length,
        itemBuilder: (_, i) => BookCell(
          books[i],
          year: year,
          sealed: _goal != null,
          width: cell,
          flight: _flight(books[i]),
          selected: _sel.contains(books[i].id),
          onTap: () => _tap(books[i]),
          onLongPress: () => _select(books[i]),
        ),
      ),
    );
  }

  Widget _list(List<BookRow> books, int? year) => SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
        sliver: SliverList.builder(
          itemCount: books.length,
          itemBuilder: (_, i) => BookLine(
            books[i],
            year: year,
            sealed: _goal != null,
            first: i == 0,
            last: i == books.length - 1,
            flight: _flight(books[i]),
            selected: _sel.contains(books[i].id),
            onTap: () => _tap(books[i]),
            onLongPress: () => _select(books[i]),
          ),
        ),
      );

  Widget _spines(List<BookRow> books) {
    final room = MediaQuery.sizeOf(context).width - 32 - 24;
    final rows = <List<BookRow>>[];
    var used = double.infinity;
    for (final b in books) {
      final w = BookSpine.widthOf(b, 128) + 1.5;
      if (used + w > room) {
        rows.add([]);
        used = 0;
      }
      rows.last.add(b);
      used += w;
    }
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
      sliver: SliverList.builder(
        itemCount: rows.length,
        itemBuilder: (_, i) => Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: SpineRow(books: rows[i], selected: _sel, onTap: _tap, onLongPress: _select),
        ),
      ),
    );
  }
}

/// Os anos (em que se leu, ou das metas), na cor do tema: o escolhido fica cheio, e
/// não só tingido como as situações, porque é outra pergunta.
class _YearStrip extends StatelessWidget {
  final List<FacetOption> years;

  /// Antes dos anos ("Lido em"), e o começo da chave de cada um.
  final String? title;
  final String name;
  final Set<String> picked;
  final ValueChanged<String> onToggle;
  const _YearStrip(this.years, {this.title, required this.name, required this.picked, required this.onToggle});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final tint = Color.alphaBlend(p.primary.withValues(alpha: p.dark ? .26 : .10), p.background);
    final ink = p.onPrimary;
    return SizedBox(
      height: 44,
      child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 16), children: [
        if (title case final title?) Center(
          child: Padding(
            padding: const EdgeInsets.only(right: 10, left: 2),
            child: Text(title, style: TextStyle(color: p.muted, fontSize: 13)),
          ),
        ),
        for (final o in years)
          if (picked.contains(o.key) case final on)
            Padding(
              padding: const EdgeInsets.only(right: 7),
              child: FilterChip(
                key: ValueKey('$name ${o.key}'),
                visualDensity: VisualDensity.compact,
                label: Text.rich(TextSpan(children: [
                  TextSpan(text: o.label),
                  if (o.count > 0) TextSpan(text: '  ${o.count}', style: TextStyle(color: on ? p.soft : legible(p.muted, tint), fontWeight: FontWeight.w500)),
                ])),
                labelStyle: TextStyle(color: on ? ink : legible(p.text, tint), fontSize: 13.5, fontWeight: FontWeight.w600),
                selected: on,
                showCheckmark: false,
                backgroundColor: tint,
                selectedColor: p.primary,
                side: BorderSide(color: on ? p.primary : p.mark.withValues(alpha: .4)),
                onSelected: (_) => onToggle(o.key),
              ),
            ),
      ]),
    );
  }
}

/// Onde a lista em ordem de leitura muda de ano: um fio e o ano, sem tomar o lugar
/// de um título.
class _Divide extends StatelessWidget {
  final String title;
  const _Divide(this.title);
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 8),
      child: Row(children: [
        Semantics(header: true, child: Text(title, style: TextStyle(color: p.muted, fontSize: 13.5, fontWeight: FontWeight.w600))),
        const SizedBox(width: 12),
        Expanded(child: Divider(height: 1, color: p.hairline)),
      ]),
    );
  }
}

class _SectionHead extends StatelessWidget {
  final String title;
  final int count;
  const _SectionHead(this.title, this.count);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
          Flexible(
            child: Text(title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.display(TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: context.pal.text))),
          ),
          const SizedBox(width: 8),
          Text('$count', semanticsLabel: plural(count, 'livro', 'livros'), style: TextStyle(color: context.pal.muted)),
        ]),
      );
}

/// Marca de seleção sobre a capa.
class _Tick extends StatelessWidget {
  const _Tick();
  @override
  Widget build(BuildContext context) => Container(
        width: 26,
        height: 26,
        decoration: BoxDecoration(
            color: context.pal.primary, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
        child: const Icon(Icons.check, size: 16, color: Colors.white),
      );
}

const _monthNames = ['janeiro', 'fevereiro', 'março', 'abril', 'maio', 'junho', 'julho', 'agosto', 'setembro', 'outubro', 'novembro', 'dezembro'];

/// O selo do livro já lido, entre os da meta, no canto da capa.
class _Read extends StatelessWidget {
  const _Read();
  @override
  Widget build(BuildContext context) => Container(
        width: 24,
        height: 24,
        decoration: BoxDecoration(
          color: context.pal.primary,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 1.5),
          boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 4, offset: Offset(0, 1))],
        ),
        child: Icon(Icons.check_rounded, size: 15, color: context.pal.onPrimary, semanticLabel: 'Já lido'),
      );
}

/// O mês em que o livro foi lido em [year], se a pessoa disse o dia.
String? monthRead(Snapshot s, BookRow b, int? year) => switch (year == null ? null : readInYear(s, b, year)) {
      ReadRow(yearOnly: false, :final finishedAt?) => _monthNames[finishedAt.month - 1],
      _ => null,
    };

/// O que dizer do livro em poucas palavras, conforme a situação. [year]: entre os
/// lidos daquele ano, que já está escrito em cima; aqui interessa o mês.
String bookBrief(Snapshot s, BookRow b, {int? year}) {
  if (year != null && readInYear(s, b, year) != null) return 'Lido em ${monthRead(s, b, year) ?? year}';
  final st = s.statusOf(b);
  switch (st) {
    case BookStatus.reading:
    case BookStatus.paused:
      final pct = !s.knowsProgress(b) ? 'página ${s.currentPage(b)}' : '${(s.progress(b) * 100).round()}%';
      return st == BookStatus.paused ? 'Pausado, $pct' : 'Lendo, $pct';
    case BookStatus.done:
      final d = lastReadDate(s, b);
      return d == null ? 'Lido' : 'Lido em ${d.year}';
    case BookStatus.wishlist when b.wishlist:
      return 'Quero ler';
    case BookStatus.notStarted || BookStatus.wishlist:
      return b.pageCount == null ? 'Para ler' : plural(b.pageCount!, 'página', 'páginas');
    case BookStatus.gaveUp:
      return 'Abandonado';
  }
}

/// Livro na grade de capas.
class BookCell extends StatelessWidget {
  final BookRow book;
  final double width;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final Object? flight;

  /// O ano de que se veem os livros, e se os já lidos nele levam o selo.
  final int? year;
  final bool sealed;
  const BookCell(this.book, {super.key, this.flight, this.year, this.sealed = false, required this.width, required this.onTap, this.onLongPress, this.selected = false});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final p = context.pal;
    final b = book;
    final st = s.statusOf(b);
    final read = year == null ? null : readInYear(s, b, year!);
    final open = read == null && (st == BookStatus.reading || st == BookStatus.paused);
    final reading = open && b.pageCount != null;
    final month = monthRead(s, b, year);
    final loan = s.openLoan(b.id);
    return Semantics(
      button: true,
      selected: selected,
      label: '${[b.title, ...s.authorsOf(b)].join(', ')}. ${bookBrief(s, b, year: year)}${b.rating == null ? '' : ', nota ${decimal(b.rating!)}'}${s.isFavorite(b.id) ? ', favorito' : ''}',
      excludeSemantics: true,
      onTap: onTap,
      onLongPress: onLongPress,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: BorderRadius.circular(8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Stack(children: [
            DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(6),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: p.dark ? .5 : .28), blurRadius: 7, offset: const Offset(0, 3))],
              ),
              child: CoverFlight(tag: flight, child: CoverImage(b, width: width, radius: 6)),
            ),
            if (selected)
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(6),
                      color: p.primary.withValues(alpha: .35),
                      border: Border.all(color: p.primary, width: 3)),
                ),
              ),
            if (selected) const Positioned(right: 6, top: 6, child: _Tick()),
            if (!selected && sealed && read != null) ...[
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(6), border: Border.all(color: p.primary, width: 2)),
                ),
              ),
              const Positioned(right: 6, bottom: 6, child: _Read()),
            ],
            if (!selected && loan != null)
              const Positioned(right: 5, top: 5, child: _Mark(Icons.north_east, 'Emprestado'))
            else if (!selected && b.metadataStatus == 'pending')
              const Positioned(right: 5, top: 5, child: _Mark(Icons.cloud_off, 'Sem dados ainda')),
            if (reading)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(bottom: Radius.circular(6)),
                  child: LinearProgressIndicator(
                      value: s.progress(b), minHeight: 5, color: BibliotecaColors.secondary, backgroundColor: Colors.black54),
                ),
              ),
          ]),
          const SizedBox(height: 6),
          Text(b.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13, height: 1.2, fontWeight: FontWeight.w600, color: p.text)),
          Row(children: [
            Flexible(
              // A última nota dada não some porque o livro voltou a ser lido ou foi
              // largado na releitura; o andamento já se vê na capa.
              child: b.rating != null && (reading || !open)
                  ? Row(mainAxisSize: MainAxisSize.min, children: [
                      MiniStars(b.rating!, size: month == null ? 13 : 12),
                      if (month != null)
                        Flexible(
                          child: Padding(
                            padding: const EdgeInsets.only(left: 5),
                            child: Text(month.substring(0, 3), maxLines: 1, overflow: TextOverflow.clip, softWrap: false, style: TextStyle(fontSize: 12, height: 1.3, color: p.muted)),
                          ),
                        ),
                    ])
                  : Text(bookBrief(s, b, year: year), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, height: 1.3, color: p.muted)),
            ),
            if (s.isFavorite(b.id)) const Padding(padding: EdgeInsets.only(left: 5), child: MiniHeart(size: 13)),
          ]),
        ]),
      ),
    );
  }
}

class _Mark extends StatelessWidget {
  final IconData icon;
  final String label;
  const _Mark(this.icon, this.label);
  @override
  Widget build(BuildContext context) => Container(
        width: 22,
        height: 22,
        decoration: BoxDecoration(color: Colors.black.withValues(alpha: .6), shape: BoxShape.circle),
        child: Icon(icon, size: 13, color: Colors.white, semanticLabel: label),
      );
}

/// Livro em uma linha; linhas vizinhas formam um cartão só.
class BookLine extends StatelessWidget {
  final BookRow book;
  final bool first, last, selected;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final Widget? trailing;
  final Object? flight;

  /// Como em [BookCell].
  final int? year;
  final bool sealed;
  const BookLine(this.book,
      {super.key, this.flight, this.year, this.sealed = false, required this.onTap, this.onLongPress, this.first = true, this.last = true, this.selected = false, this.trailing});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final p = context.pal;
    final b = book;
    final authors = [for (final a in s.authorsOf(b)) Fmt.author(a, store.authorLastFirst)];
    final code = s.locationCode(b.id);
    final loan = s.openLoan(b.id);
    final st = s.statusOf(b);
    final read = sealed && year != null && readInYear(s, b, year!) != null;
    final brief = [
      bookBrief(s, b, year: year),
      if (b.languageCode != null) languageLabel(b.languageCode).toLowerCase(),
      if (loan != null) 'com ${loan.person}' else ?code,
      if (b.metadataStatus == 'pending') 'sem dados ainda',
    ].join(', ');
    return Material(
      color: selected ? Color.alphaBlend(p.primary.withValues(alpha: .22), p.card) : p.card,
      borderRadius: BorderRadius.vertical(top: Radius.circular(first ? 18 : 0), bottom: Radius.circular(last ? 18 : 0)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: DecoratedBox(
          decoration: BoxDecoration(border: last ? null : Border(bottom: BorderSide(color: p.hairline))),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: Row(children: [
              Stack(children: [
                CoverFlight(tag: flight, child: CoverImage(b, width: 46, radius: 5)),
                if (selected) const Positioned(right: 2, top: 2, child: _Tick()) else if (read) const Positioned(right: 2, bottom: 2, child: _Read()),
              ]),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(b.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.display(TextStyle(fontSize: 16, height: 1.2, fontWeight: FontWeight.w600, color: p.text))),
                  if (authors.isNotEmpty)
                    Text(authors.join(', '), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.text.withValues(alpha: .8))),
                  const SizedBox(height: 2),
                  Text(brief, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: p.muted)),
                  if ((st == BookStatus.reading || st == BookStatus.paused) && s.knowsProgress(b))
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: LinearProgressIndicator(
                            value: s.progress(b), minHeight: 4, color: p.mark, backgroundColor: p.muted.withValues(alpha: .2)),
                      ),
                    ),
                ]),
              ),
              if (trailing == null && s.isFavorite(b.id)) const Padding(padding: EdgeInsets.only(left: 8), child: MiniHeart(size: 16)),
              if (trailing != null)
                trailing!
              else if (b.rating != null)
                Padding(padding: const EdgeInsets.only(left: 8), child: _Grade(b.rating!)),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Grade extends StatelessWidget {
  final double v;
  const _Grade(this.v);
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      const StarGlyph(size: 16),
      const SizedBox(width: 3),
      Text(v % 1 == 0 ? '${v.toInt()}' : v.toStringAsFixed(1).replaceAll('.', ','),
          style: TextStyle(color: p.text, fontWeight: FontWeight.w600)),
    ]);
  }
}
