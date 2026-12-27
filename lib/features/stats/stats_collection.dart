import 'dart:math' as math;

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/prefs.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/undo.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/found_data.dart';
import '../../domain/insights.dart';
import '../../domain/library_query.dart';
import '../../domain/origins.dart' show originalYearText, originsOfBooks;
import '../../domain/possession.dart';
import '../../domain/shelf_order.dart';
import '../../domain/shelf_stats.dart';
import '../../domain/snapshot.dart';
import '../../domain/stats.dart';
import '../books/book_detail_page.dart';
import '../books/book_list_page.dart';
import '../books/book_picker.dart' show pickBooks;
import '../books/calendar_page.dart' show monthName;
import '../classes/explore_page.dart' show ToClassifyPage;
import '../shelves/shelves_page.dart';
import '../shelves/spines.dart' show SpineStrip;
import 'charts.dart';
import 'stats_origins.dart' show CountriesCard, TimelineCard, WorldCard, readOf;
import 'stats_page.dart';
import 'stats_reading.dart' show CoverStrip;

void _open(BuildContext context, Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

/// O que há no acervo, lido ou não: quantos livros, onde estão, de que países e de que
/// temas, e quanto falta ler. Dá para olhar tudo ou só o físico ou o digital; o livro que
/// está nos dois conta em cada um, e uma vez só no todo. [onFill] leva à relação dos
/// livros sem país ou ano.
List<Widget> collectionSection(BuildContext context, DateTime now, Holdings kind, {required VoidCallback onFill}) {
  final store = context.watch<LibraryStore>();
  final s = store.snap;
  final p = context.pal;
  final paper = kind == Holdings.print, whole = kind == Holdings.all, screen = kind == Holdings.digital;
  final owned = [for (final b in s.books) if (kind.has(b)) b];
  // Lidos ou por ler, mas de outra pessoa, ou que já não estão com quem leu.
  final others = [for (final b in s.library) if (!isOwned(b)) b];
  if (owned.isEmpty) {
    return [
      EmptyState(
        icon: screen ? Icons.tablet_android_outlined : Icons.shelves,
        text: s.books.isEmpty
            ? 'Adicione livros para ver os números do seu acervo.'
            : whole
            ? 'Nenhum livro no seu acervo ainda. Diga quais você tem, e aqui aparecem os países, os temas e as estantes deles.'
            : paper
            ? 'Nenhum livro impresso no seu acervo.'
            : 'Nenhum livro digital no seu acervo. Os que você tem no Kindle aparecem aqui, com as mesmas contas do acervo físico.',
        action: s.books.isEmpty ? null : FilledButton(onPressed: () => screen ? _onKindle(context) : _onShelf(context), child: Text(screen ? 'Escolher os livros do Kindle' : 'Escolher os que estão na estante')),
      ),
    ];
  }
  final done = owned.where((b) => s.wasRead(b)).length;
  final thisYear = {for (final f in finishedIn(s, DateRange.year(now.year))) f.book.id: f.book}.values.toList();
  final fromHere = thisYear.where(kind.has).length;
  final pages = owned.fold(0, (a, b) => a + (b.pageCount ?? 0));

  final pile = unreadPile(s, fallback: store.pagesPerHour, books: owned);
  final next = [for (final b in owned) if (s.isWaiting(b)) b];
  // ritmo dos últimos 90 dias: diz quando a pilha acabaria
  final recent = totals(s, DateRange(addDays(now, -89), addDays(now, 1))).pages / 90;
  final months = recent <= 0 ? null : pile.pages / recent / 30.4;

  final decades = <int, int>{};
  for (final b in owned) {
    final y = b.publishedYear;
    if (y != null && y > 1400) decades[y ~/ 10 * 10] = (decades[y ~/ 10 * 10] ?? 0) + 1;
  }
  final ds = decades.keys.toList()..sort();
  // décadas vazias no meio também contam a história
  final span = ds.isEmpty ? const <int>[] : [for (var d = math.max(ds.first, ds.last - 110); d <= ds.last; d += 10) d];

  final formats = <String, int>{};
  for (final b in owned) {
    if (b.format case final f?) formats[f] = (formats[f] ?? 0) + 1;
  }
  final buys = [for (final b in owned) ...kind.buys(b)];
  final spent = buys.fold(0.0, (a, x) => a + x.$1);
  final spentByYear = <int, double>{};
  for (final (price, at) in buys) {
    if (at != null) spentByYear[at.year] = (spentByYear[at.year] ?? 0) + price;
  }
  final sy = spentByYear.keys.toList()..sort();
  String money(double v) => 'R\$ ${number(v.round())}';

  final gaps = [
    (Facet.missing, 'pages', 'sem número de páginas', owned.where((b) => b.pageCount == null).length),
    (Facet.missing, 'language', 'sem idioma', owned.where((b) => b.languageCode == null).length),
    (Facet.missing, 'cover', 'sem capa', owned.where((b) => b.coverFile == null).length),
  ].where((x) => x.$4 > 0).toList();
  final unclassified = owned.where((b) => s.classesOf(b.id).isEmpty).length;
  final height = stackHeightCm(pages);
  final both = owned.where((b) => hasPrint(b) && hasDigital(b)).length;
  final kindle = owned.where((b) => b.digital == 'kindle').length;
  final matches = shelfMatches(s, owned);
  final ends = shelfEnds(s, owned);

  final sizes = shelfSizes(s, owned), sized = sizes.fold(0, (a, x) => a + x.books.length);
  final arrivals = shelfArrivals(s, owned, kind), dated = arrivals.fold(0, (a, x) => a + x.came);
  final lately = arrivals.length > 12 ? arrivals.sublist(arrivals.length - 12) : arrivals;
  final records = shelfRecords(s, owned, kind);

  final origins = originsOfBooks(owned);
  final authors = {for (final b in owned) ...s.authorsOf(b)}.length;
  final languages = {for (final b in owned) ?b.languageCode}.length;
  final noOrigin = owned.where((b) => b.originCountry == null || b.originalYear == null).length;
  final printed = owned.where(hasPrint).length, digital = owned.where(hasDigital).length;
  String among(List<BookRow> l) {
    final n = l.where(s.wasRead).length;
    return l.isEmpty ? 'nenhum livro no acervo' : '${plural(l.length, 'livro', 'livros')} no acervo, ${readOf(n, l.length)}';
  }

  return [
    Padding(
      padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text.rich(TextSpan(children: [
          TextSpan(text: number(owned.length), style: context.display(TextStyle(fontSize: 56, height: 1.05, fontWeight: FontWeight.w600, color: p.text))),
          TextSpan(
              text: '  ${owned.length == 1 ? 'livro' : 'livros'} ${whole ? 'no acervo' : paper ? (owned.length == 1 ? 'impresso' : 'impressos') : (owned.length == 1 ? 'digital' : 'digitais')}',
              style: TextStyle(fontSize: 18, color: p.text)),
        ])),
        const SizedBox(height: 4),
        Text(
          [
            if (whole && digital > 0)
              printed == 0
                  ? 'Todos em formato digital.'
                  : both == owned.length
                  ? 'Todos no papel e em formato digital.'
                  : '${plural(printed, 'impresso', 'impressos')} e ${plural(digital, 'digital', 'digitais')}${both > 0 ? ', ${both == 1 ? 'um deles' : '$both deles'} nos dois formatos' : ''}.',
            'Você já leu ${number(done)} ${owned.length == 1 ? 'dele' : 'deles'} (${(done / owned.length * 100).round()}%).',
            if (paper && pages > 0) 'De pé, eles ocupam ${height >= 100 ? '${decimal(height / 100)} metros' : '${height.round()} cm'} de prateleira.',
            if (!whole && both > 0) '${both == 1 ? 'Um está' : both == owned.length ? 'Todos estão' : '$both estão'} também no acervo ${paper ? 'digital' : 'físico'}.',
            // Só quando nem tudo o que se leu é daqui há o que comparar.
            if (fromHere < thisYear.length)
              'Dos ${plural(thisYear.length, 'livro lido', 'livros lidos')} este ano, ${fromHere == 0 ? 'nenhum saiu' : fromHere == 1 ? 'um saiu' : '$fromHere saíram'} daqui.',
          ].join(' '),
          style: TextStyle(fontSize: 15, height: 1.4, color: p.text),
        ),
        const SizedBox(height: 14),
        Wrap(spacing: 26, runSpacing: 10, children: [
          for (final (n, one, many) in [(authors, 'autor', 'autores'), (origins.countries.length, 'país', 'países'), (languages, 'idioma', 'idiomas'), (pages, 'página', 'páginas')])
            if (n > 0)
              MergeSemantics(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(number(n), style: context.display(TextStyle(fontSize: 23, height: 1.15, fontWeight: FontWeight.w600, color: p.text))),
                  Text(n == 1 ? one : many, style: TextStyle(color: p.muted, fontSize: 13)),
                ]),
              ),
        ]),
      ]),
    ),
    _SpineWall(owned, key: ValueKey('lombadas ${kind.name}')),
    if (!screen) _ShelvesCard(unplaced: const BookFilter(unplaced: true).apply(s).length),
    if (records.length > 1)
      StatCard(
        title: 'Destaques do acervo',
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final (i, (k, b)) in records.indexed) Padding(padding: EdgeInsets.only(left: i == 0 ? 0 : 16), child: _Record(k, b, kind)),
          ]),
        ),
      ),
    if (origins.countries.isNotEmpty) ...[
      WorldCard(origins, key: ValueKey('mapa ${kind.name}'), title: 'O mundo no seu acervo', about: among),
      CountriesCard(origins, title: 'Países do seu acervo', continents: 'Continentes do seu acervo', read: s.wasRead),
    ] else
      StatCard(
        title: 'O mundo no seu acervo',
        says: 'Diga em que país cada obra foi escrita, e ela acende no mapa.',
        child: FilledButton(onPressed: onFill, child: const Text('Preencher os livros')),
      ),
    if (noOrigin > 0 && origins.countries.isNotEmpty)
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: onFill,
          icon: const Icon(Icons.edit_outlined, size: 18),
          label: Text('Completar ${plural(noOrigin, 'livro', 'livros')} sem país ou ano'),
        ),
      ),
    ShelfCard(owned, title: 'Do que é feito o seu acervo'),
    if (origins.dated.isNotEmpty) TimelineCard(origins, key: ValueKey('linha ${kind.name}')),
    if (lately.length > 1)
      StatCard(
        title: 'Como o acervo cresceu',
        says: [
          switch (lately.last) {
            (:final year, :final came, :final read) =>
              '${year == now.year ? 'Este ano' : 'Em $year'} ${came == 1 ? 'chegou um livro' : 'chegaram $came livros'}, ${read == 0 ? 'nenhum lido ainda' : read == came ? (came == 1 ? 'já lido' : 'todos já lidos') : read == 1 ? 'um já lido' : '$read já lidos'}.',
          },
          if (dated < owned.length) ' A conta é dos ${plural(dated, 'livro', 'livros')} com data de chegada.',
        ].join(),
        child: Bars(
          values: [for (final x in lately) x.came.toDouble()],
          labels: [for (final x in lately) lately.length > 7 ? '${x.year % 100}'.padLeft(2, '0') : '${x.year}'],
          names: [for (final x in lately) '${x.year}'],
          height: 80,
        ),
      ),
    if (next.isNotEmpty)
      StatCard(
        title: 'Pilha para ler',
        says: [
          '${plural(pile.books, 'livro', 'livros')} por começar',
          if (pile.pages > 0) ', ${number(pile.pages)} páginas: cerca de ${Fmt.span(pile.seconds)} de leitura',
          '.',
          if (months != null && pile.pages > 0)
            months < 1 ? ' No passo dos últimos meses, acaba em menos de um mês.' : ' No passo dos últimos meses, acaba em ${_span(months)}.',
          if (pile.unsized > 0 && pile.pages > 0) ' ${plural(pile.unsized, 'livro sem número de páginas ficou', 'livros sem número de páginas ficaram')} fora da conta.',
        ].join(),
        trailing: SeeButton(() => _open(context, BookListPage(filter: BookFilter(only: {for (final b in next) b.id}), title: 'Por começar'))),
        child: CoverStrip(next, width: 64),
      ),
    if (matches.isNotEmpty)
      StatCard(
        title: 'Esperando por você',
        says: 'Ainda por ler, e parecidos com livros de que você gostou',
        child: Column(children: [
          for (final (i, m) in matches.indexed) ...[
            if (i > 0) const SizedBox(height: 14),
            _Match(m),
          ],
        ]),
      ),
    if (ends.done.isNotEmpty || ends.closed.isNotEmpty)
      StatCard(
        title: 'De ponta a ponta',
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final (label, l) in [('Você já leu tudo o que tem de', ends.done), ('Você tem, mas ainda não abriu', ends.closed)])
            if (l.isNotEmpty) ...[
              Padding(padding: EdgeInsets.only(top: l == ends.closed && ends.done.isNotEmpty ? 14 : 0, bottom: 4), child: Text(label, style: TextStyle(color: p.muted))),
              Wrap(spacing: 8, runSpacing: 2, children: [
                for (final x in l)
                  ActionChip(
                    label: CountLabel(x.name, x.books.length),
                    onPressed: () => _open(context, BookListPage(filter: BookFilter(only: {for (final b in x.books) b.id}), title: x.name)),
                  ),
              ]),
            ],
        ]),
      ),
    if (sizes.length > 1)
      StatCard(
        title: 'Finos e grossos',
        says: 'Em média, ${plural((pages / sized).round(), 'página', 'páginas')} por livro. A parte cheia da barra já foi lida.',
        child: Column(children: [
          for (final x in sizes)
            BarRow(
              label: x.name,
              value: x.done ? (x.books.length == 1 ? '1, lido' : '${x.books.length}, todos lidos') : '${x.read} de ${x.books.length}',
              fraction: x.read / sizes.map((x) => x.books.length).reduce(math.max),
              whole: x.books.length / sizes.map((x) => x.books.length).reduce(math.max),
              onTap: () => _open(context, BookListPage(filter: BookFilter(only: {for (final b in x.books) b.id}), title: x.name)),
            ),
        ]),
      ),
    // Só há o que comparar quando nem todos estão no mesmo lugar.
    if (screen && kindle > 0 && kindle < owned.length)
      StatCard(
        title: 'Onde estão',
        child: Column(children: [
          for (final e in kDigitalLabels.entries)
            if ([for (final b in owned) if (b.digital == e.key) b] case final l when l.isNotEmpty)
              BarRow(
                label: e.value,
                value: plural(l.length, 'livro', 'livros'),
                fraction: l.length / math.max(kindle, owned.length - kindle),
                color: e.key == 'kindle' ? null : p.muted,
                onTap: () => _open(context, BookListPage(filter: BookFilter(only: {for (final b in l) b.id}), title: e.value)),
              ),
        ]),
      ),
    if (span.length > 1)
      StatCard(
        title: 'De quando são as edições',
        says: 'Livros por década de publicação',
        child: Bars(
          values: [for (final d in span) (decades[d] ?? 0).toDouble()],
          labels: [for (final d in span) span.length > 7 ? "${d % 100}".padLeft(2, '0') : '$d'],
          names: [for (final d in span) 'Anos $d'],
          height: 80,
        ),
      ),
    if (formats.length > 1)
      StatCard(
        title: 'Formatos',
        child: Column(children: [
          for (final e in (formats.entries.toList()..sort((a, b) => b.value.compareTo(a.value))))
            BarRow(
              label: formatLabel(e.key),
              value: plural(e.value, 'livro', 'livros'),
              fraction: e.value / formats.values.reduce(math.max),
            ),
        ]),
      ),
    if (spent > 0)
      StatCard(
        title: 'Compras',
        says: '${money(spent)} em ${plural(buys.length, 'livro', 'livros')}${buys.length > 1 ? ', ${money(spent / buys.length)} cada um, em média' : ''}',
        child: sy.length < 2
            ? null
            : Bars(
                values: [for (final y in sy) spentByYear[y]!],
                labels: [for (final y in sy) '$y'],
                names: [for (final y in sy) '$y'],
                format: money,
                height: 80,
              ),
      ),
    StatCard(
      title: 'Para os números ficarem completos',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final g in gaps)
          _Todo('${plural(g.$4, 'livro', 'livros')} ${g.$3}', () => _open(context, BookListPage(filter: const BookFilter(), title: toSentence(g.$3), picked: {
                g.$1: {g.$2},
              }))),
        if (unclassified > 0) _Todo('${plural(unclassified, 'livro', 'livros')} sem classificação', () => _open(context, const ToClassifyPage())),
        if (others.isNotEmpty)
          _Todo('${plural(others.length, 'livro que não é seu, fora', 'livros que não são seus, fora')} da conta',
              () => _open(context, BookListPage(filter: BookFilter(only: {for (final b in others) b.id}), title: 'Fora do acervo'))),
        if (!screen) _Todo('Marcar livros que não estão com você', () => _notMine(context)),
        if (!paper) _Todo('Marcar livros que estão no Kindle', () => _onKindle(context)),
        if (screen) _Todo('Tirar livros do acervo digital', () => _notDigital(context)),
      ]),
    ),
  ];
}

/// O acervo inteiro numa prateleira, pelas cores das lombadas, e em que pé está cada
/// livro. Tocar numa situação deixa na prateleira só os dela.
class _SpineWall extends StatefulWidget {
  final List<BookRow> owned;
  const _SpineWall(this.owned, {super.key});
  @override
  State<_SpineWall> createState() => _SpineWallState();
}

class _SpineWallState extends State<_SpineWall> {
  ShelfState? _only;

  // Refeita só quando a biblioteca muda.
  Snapshot? _of;
  List<BookRow> _row = const [];

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final p = context.pal;
    if (!identical(s, _of)) {
      _of = s;
      _row = arrangeShelf(s, widget.owned, ShelfOrder.rainbow);
    }
    final by = <ShelfState, List<BookRow>>{};
    for (final b in _row) {
      (by[ShelfState.of(s, b)] ??= []).add(b);
    }
    final only = by.containsKey(_only) ? _only : null;
    final shown = only == null ? _row : by[only]!;
    Color tint(ShelfState x) => switch (x) {
          ShelfState.read => dataColor(p),
          ShelfState.reading => BibliotecaColors.secondary,
          ShelfState.paused => Color.lerp(BibliotecaColors.secondary, p.card, .5)!,
          ShelfState.gaveUp => p.muted,
          // O mesmo tom claro das barras: ainda não lido.
          ShelfState.waiting => Color.alphaBlend(dataColor(p).withValues(alpha: .3), p.card),
        };
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: SoftCard(
        padding: const EdgeInsets.fromLTRB(0, 16, 0, 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SpineStrip(shown, key: ValueKey(only), onTap: (b) => _open(context, BookDetailPage(bookId: b.id))),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              ExcludeSemantics(child: ShareBar(parts: [for (final x in ShelfState.values) if (by[x] case final l?) (tint(x), l.length.toDouble())])),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: -4, children: [
                for (final x in ShelfState.values)
                  if (by[x] case final l?)
                    ChoiceChip(
                      avatar: Container(width: 12, height: 12, decoration: BoxDecoration(color: tint(x), shape: BoxShape.circle)),
                      label: CountLabel(x.label, l.length),
                      showCheckmark: false,
                      selected: x == only,
                      onSelected: (v) => setState(() => _only = v ? x : null),
                    ),
              ]),
              if (only != null)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: () => _open(context, BookListPage(filter: BookFilter(only: {for (final b in shown) b.id}), title: only.label)),
                    child: Text(shown.length == 1 ? 'Ver em lista' : 'Ver os ${shown.length} em lista'),
                  ),
                ),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Um livro que se destaca no acervo, e por quê.
class _Record extends StatelessWidget {
  final ShelfRecordKind kind;
  final BookRow book;
  final Holdings holdings;
  const _Record(this.kind, this.book, this.holdings);

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final p = context.pal;
    final (label, detail) = switch (kind) {
      ShelfRecordKind.longest => ('O mais longo', plural(book.pageCount!, 'página', 'páginas')),
      ShelfRecordKind.shortest => ('O mais curto', plural(book.pageCount!, 'página', 'páginas')),
      ShelfRecordKind.oldest => ('A obra mais antiga', originalYearText(book.originalYear!)),
      ShelfRecordKind.waiting => ('Espera há mais tempo', switch (holdings.since(book)!) { final d => 'desde ${monthName(d).toLowerCase()} de ${d.year}' }),
      ShelfRecordKind.reread => ('O mais relido', '${s.readsOf(book.id).where((r) => r.status == 'done').length} leituras'),
    };
    void go() => _open(context, BookDetailPage(bookId: book.id));
    return Semantics(
      button: true,
      label: '$label: ${book.title}, $detail',
      excludeSemantics: true,
      onTap: go,
      child: InkWell(
        onTap: go,
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          width: 112,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            DecoratedBox(
              decoration: const BoxDecoration(boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 6, offset: Offset(0, 3))]),
              child: CoverImage(book, width: 88, radius: 5),
            ),
            const SizedBox(height: 10),
            Text(label, style: TextStyle(color: p.text, fontWeight: FontWeight.w600, height: 1.25)),
            Text(book.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.text, fontSize: 13.5, height: 1.3)),
            Text(detail, style: TextStyle(color: p.muted, fontSize: 13, height: 1.35)),
          ]),
        ),
      ),
    );
  }
}

/// Lidos de uma biblioteca, vendidos, dados: as leituras ficam, o livro sai da conta.
Future<void> _notMine(BuildContext context) async {
  final store = context.read<LibraryStore>(), messenger = ScaffoldMessenger.of(context);
  final ids = await pickBooks(
    context,
    title: 'O que não está com você?',
    hint: 'De biblioteca, vendidos ou dados. Eles saem do acervo físico e da estante, e as leituras continuam.',
    where: hasPrint,
    first: (b) => store.snap.wasRead(b),
    firstLabel: 'Já lidos',
    otherLabel: 'Os outros',
    ok: (n) => 'Tirar ${plural(n, 'livro', 'livros')} do acervo',
  );
  if (ids == null || ids.isEmpty) return;
  final undo = await store.setPossession(ids, print: false);
  undoSnack(messenger, '${plural(ids.length, 'livro saiu', 'livros saíram')} do acervo físico.', undo);
}

/// Os que estão no Kindle, de uma vez. Ter também o impresso não muda.
Future<void> _onKindle(BuildContext context) async {
  final store = context.read<LibraryStore>(), messenger = ScaffoldMessenger.of(context);
  final ids = await pickBooks(
    context,
    title: 'O que está no seu Kindle?',
    hint: 'Eles entram no acervo digital. Se você também tem o impresso, ele continua no acervo físico.',
    where: (b) => b.digital != 'kindle',
    first: (b) => b.format == 'ebook' || hasDigital(b),
    firstLabel: 'Já marcados como digitais',
    otherLabel: 'Os outros',
    ok: (n) => 'Pôr ${plural(n, 'livro', 'livros')} no Kindle',
  );
  if (ids == null || ids.isEmpty) return;
  final undo = await store.setPossession(ids, digital: const Value('kindle'));
  undoSnack(messenger, '${plural(ids.length, 'livro entrou', 'livros entraram')} no acervo digital.', undo);
}

Future<void> _notDigital(BuildContext context) async {
  final store = context.read<LibraryStore>(), messenger = ScaffoldMessenger.of(context);
  final ids = await pickBooks(
    context,
    title: 'O que você não tem em formato digital?',
    hint: 'Eles saem do acervo digital. As leituras continuam, e o impresso também.',
    where: hasDigital,
    ok: (n) => 'Tirar ${plural(n, 'livro', 'livros')}',
  );
  if (ids == null || ids.isEmpty) return;
  final undo = await store.setPossession(ids, digital: const Value(null));
  undoSnack(messenger, '${plural(ids.length, 'livro saiu', 'livros saíram')} do acervo digital.', undo);
}

Future<void> _onShelf(BuildContext context) async {
  final store = context.read<LibraryStore>(), messenger = ScaffoldMessenger.of(context);
  final ids = await pickBooks(
    context,
    title: 'O que está na sua estante?',
    hint: 'Eles entram no acervo físico. O que você tem em formato digital continua no digital.',
    where: (b) => !hasPrint(b),
    ok: (n) => 'Pôr ${plural(n, 'livro', 'livros')} na estante',
  );
  if (ids == null || ids.isEmpty) return;
  final undo = await store.setPossession(ids, print: true);
  undoSnack(messenger, '${plural(ids.length, 'livro entrou', 'livros entraram')} no acervo físico.', undo);
}

/// O acervo por um lado de cada vez: quanto há de cada coisa, e quanto já foi lido.
class ShelfCard extends StatefulWidget {
  final List<BookRow> owned;
  final String title;
  const ShelfCard(this.owned, {super.key, required this.title});
  @override
  State<ShelfCard> createState() => _ShelfCardState();
}

class _ShelfCardState extends State<ShelfCard> {
  ShelfAxis? _axis;
  bool _all = false;
  static const _few = 7;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final p = context.pal;
    // O país tem o mapa e o ranking só dele.
    final slices = {for (final a in ShelfAxis.all(s)) if (a != ShelfAxis.country) a: shelfSlices(s, widget.owned, a)}..removeWhere((_, l) => l.isEmpty);
    if (slices.isEmpty) return const SizedBox.shrink();
    final axis = slices.containsKey(_axis) ? _axis! : slices.keys.first;
    final list = slices[axis]!, top = list.first;
    final shown = _all || list.length <= _few + 1 ? list : list.take(_few).toList();
    final about = {for (final x in list) for (final b in x.books) b.id}.length;
    return StatCard(
      title: widget.title,
      says: '${top.name} vem primeiro: ${top.books.length == 1 ? 'um livro' : '${top.books.length} livros'}, ${top.done ? (top.books.length == 1 ? 'já lido' : 'todos já lidos') : top.read == 0 ? 'nenhum lido ainda' : top.read == 1 ? 'um já lido' : '${top.read} já lidos'}.',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Wrap(spacing: 8, runSpacing: -6, children: [
          for (final a in slices.keys) ChoiceChip(label: Text(a.name), selected: a == axis, showCheckmark: false, onSelected: (_) => setState(() => (_axis = a, _all = false))),
        ]),
        const SizedBox(height: 6),
        for (final x in shown)
          BarRow(
            leading: axis == ShelfAxis.language ? LanguageDot(x.key) : null,
            label: x.name,
            value: x.done ? (x.books.length == 1 ? '1, lido' : '${x.books.length}, todos lidos') : '${x.read} de ${x.books.length}',
            fraction: x.read / top.books.length,
            whole: x.books.length / top.books.length,
            color: axis == ShelfAxis.language ? languageColor(x.key, dark: p.dark) : null,
            onTap: () => _open(context, BookListPage(filter: BookFilter(only: {for (final b in x.books) b.id}), title: x.name)),
          ),
        if (list.length > shown.length || _all) TextButton(onPressed: () => setState(() => _all = !_all), child: Text(_all ? 'Mostrar menos' : 'Ver mais ${list.length - shown.length}')),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
              'A parte cheia da barra já foi lida.${about < widget.owned.length ? ' ${axis == ShelfAxis.author ? 'Só autores com dois livros ou mais.' : 'Aqui estão $about dos ${widget.owned.length} livros: falta esse dado nos outros.'}' : ''}',
              style: TextStyle(color: p.muted, fontSize: 12.5)),
        ),
      ]),
    );
  }
}

/// As estantes da casa numa linha só: um toque as abre, desenhadas como são, para ver e
/// arrumar. Sem nenhuma ainda, convida a montar a primeira.
class _ShelvesCard extends StatelessWidget {
  final int unplaced;
  const _ShelvesCard({required this.unplaced});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final cases = s.bookcases, free = unplaced;
    if (cases.isEmpty) {
      return StatCard(
        title: 'Suas estantes',
        says: 'Diga quantas colunas e fileiras a sua estante tem, e cada livro ganha um endereço, como B3: segunda coluna, terceira fileira.',
        child: FilledButton(onPressed: () => newBookcase(context), child: const Text('Montar a primeira estante')),
      );
    }
    final p = context.pal;
    final placed = cases.fold(0, (a, c) => a + s.shelvesOf(c.id).fold(0, (a, x) => a + s.locationsOn(x.id).length));
    return Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 4),
      child: SoftCard(
        padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
        onTap: () => _open(context, const ShelvesPage()),
        child: Row(children: [
          Icon(Icons.shelves, color: p.accent, size: 26),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Ver suas estantes', style: context.display(TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: p.text))),
              Text(
                  '${plural(placed, 'livro', 'livros')} em ${plural(cases.length, 'estante', 'estantes')}${free > 0 ? ', ${plural(free, 'sem lugar', 'sem lugar')}' : ''}',
                  style: TextStyle(color: p.muted, height: 1.35)),
            ]),
          ),
          Icon(Icons.chevron_right, color: p.muted),
        ]),
      ),
    );
  }
}

class _Match extends StatelessWidget {
  final ShelfMatch m;
  const _Match(this.m);
  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final p = context.pal;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => _open(context, BookDetailPage(bookId: m.book.id)),
      child: Row(children: [
        ExcludeSemantics(child: CoverImage(m.book, width: 50, radius: 5)),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(m.book.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.text, fontWeight: FontWeight.w600)),
            if (s.authorsOf(m.book).isNotEmpty) Text(s.authorsOf(m.book).join(', '), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.muted, fontSize: 13)),
            const SizedBox(height: 3),
            Text('${joinWords([for (final t in m.shared.take(3)) t.name])}, como ${m.like.title}', style: TextStyle(color: p.text, fontSize: 13.5, height: 1.35)),
          ]),
        ),
        Icon(Icons.chevron_right, size: 20, color: p.muted),
      ]),
    );
  }
}

class _Todo extends StatelessWidget {
  final String text;
  final VoidCallback onTap;
  const _Todo(this.text, this.onTap);
  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(children: [
            Expanded(child: Text(text, style: TextStyle(color: context.pal.text))),
            Icon(Icons.chevron_right, size: 20, color: context.pal.muted),
          ]),
        ),
      );
}

String _span(double months) {
  if (months < 18) return plural(months.round(), 'mês', 'meses');
  final years = months / 12;
  return '${decimal(double.parse(years.toStringAsFixed(1)))} anos';
}
