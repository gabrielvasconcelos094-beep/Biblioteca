import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/country_field.dart';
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
import '../../domain/shelf_stats.dart';
import '../../domain/snapshot.dart';
import '../../domain/stats.dart';
import '../books/book_detail_page.dart';
import '../books/book_list_page.dart';
import '../books/book_picker.dart' show pickBooks;
import '../classes/explore_page.dart' show ToClassifyPage;
import '../shelves/shelves_page.dart';
import 'charts.dart';
import 'stats_page.dart';
import 'stats_reading.dart' show CoverStrip;

void _open(BuildContext context, Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

/// O que há na biblioteca: quanto falta ler, em que idiomas, onde e de que época.
List<Widget> collectionSection(BuildContext context, DateTime now) {
  final store = context.watch<LibraryStore>();
  final s = store.snap;
  final p = context.pal;
  final owned = [for (final b in s.books) if (isOwned(s, b)) b];
  // Lidos ou por ler, mas de outra pessoa, ou que já não estão com quem leu.
  final others = [for (final b in s.books) if (s.statusOf(b) != BookStatus.wishlist && !isOwned(s, b)) b];
  if (owned.isEmpty) {
    return [
      EmptyState(icon: Icons.menu_book_outlined, text: others.isEmpty ? 'Adicione livros para ver os números do seu acervo.' : 'Nenhum dos livros está marcado como seu. Na edição do livro, em “Como chegou”, escolha “Já tenho”.'),
    ];
  }
  final done = owned.where((b) => wasRead(s, b)).length;
  final thisYear = {for (final f in finishedIn(s, DateRange.year(now.year))) f.book.id: f.book}.values.toList();
  final fromHere = thisYear.where((b) => isOwned(s, b)).length;
  final pages = owned.fold(0, (a, b) => a + (b.pageCount ?? 0));

  final pile = unreadPile(s, fallback: store.pagesPerHour, books: owned);
  final next = [for (final b in owned) if (s.statusOf(b) == BookStatus.notStarted) b];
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
  final bought = [for (final b in owned) if (b.price != null && b.price! > 0) b];
  final spent = bought.fold(0.0, (a, b) => a + b.price!);
  final spentByYear = <int, double>{};
  for (final b in bought) {
    if (b.acquiredAt case final d?) spentByYear[d.year] = (spentByYear[d.year] ?? 0) + b.price!;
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
  final matches = shelfMatches(s, owned);
  final ends = shelfEnds(s, owned);

  return [
    Padding(
      padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text.rich(TextSpan(children: [
          TextSpan(text: number(owned.length), style: context.display(TextStyle(fontSize: 56, height: 1.05, fontWeight: FontWeight.w600, color: p.text))),
          TextSpan(text: owned.length == 1 ? '  livro seu' : '  livros seus', style: TextStyle(fontSize: 18, color: p.text)),
        ])),
        const SizedBox(height: 4),
        Text(
          'Você já leu ${number(done)} deles (${(done / owned.length * 100).round()}%).'
          '${pages > 0 ? ' São ${number(pages)} páginas, ou ${height >= 100 ? '${decimal(height / 100)} metros' : '${height.round()} cm'} de prateleira.' : ''}'
          // Só quando nem tudo o que se leu é de casa há o que comparar.
          '${others.isNotEmpty && thisYear.isNotEmpty ? ' Dos ${plural(thisYear.length, 'livro lido', 'livros lidos')} este ano, ${fromHere == 0 ? 'nenhum saiu' : fromHere == 1 ? 'um saiu' : '$fromHere saíram'} daqui.' : ''}',
          style: TextStyle(fontSize: 15, height: 1.4, color: p.text),
        ),
      ]),
    ),
    ShelfCard(owned),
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
    if (s.bookcases.isNotEmpty)
      StatCard(
        title: 'Nas estantes',
        trailing: SeeButton(() => _open(context, const ShelvesPage())),
        child: Builder(builder: (context) {
          final rows = [
            for (final c in s.bookcases) (c.name, s.shelvesOf(c.id).fold(0, (a, x) => a + s.locationsOn(x.id).length), c.id),
          ]..sort((a, b) => b.$2.compareTo(a.$2));
          final free = const BookFilter(unplaced: true).apply(s).length;
          final top = math.max(1, math.max(free, rows.fold(0, (a, x) => math.max(a, x.$2))));
          return Column(children: [
            for (final x in rows)
              BarRow(
                label: x.$1,
                value: plural(x.$2, 'livro', 'livros'),
                fraction: x.$2 / top,
                onTap: () => _open(context, BookcasePage(bookcaseId: x.$3)),
              ),
            if (free > 0)
              BarRow(
                label: 'Sem lugar',
                value: plural(free, 'livro', 'livros'),
                fraction: free / top,
                color: p.muted,
                onTap: () => _open(context, const BookListPage(filter: BookFilter(unplaced: true), title: 'Sem lugar')),
              ),
          ]);
        }),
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
        says: '${money(spent)} em ${plural(bought.length, 'livro', 'livros')}${bought.length > 1 ? ', ${money(spent / bought.length)} cada um, em média' : ''}',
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
        _Todo('Marcar livros que não estão com você', () => _notMine(context)),
      ]),
    ),
  ];
}

/// Lidos de uma biblioteca, vendidos, dados: as leituras ficam, o livro sai da conta.
Future<void> _notMine(BuildContext context) async {
  final store = context.read<LibraryStore>(), messenger = ScaffoldMessenger.of(context);
  final ids = await pickBooks(
    context,
    title: 'O que não está com você?',
    hint: 'De biblioteca, vendidos ou dados. Eles saem do acervo, e as leituras continuam.',
    where: (b) => isOwned(store.snap, b),
    first: (b) => wasRead(store.snap, b),
    firstLabel: 'Já lidos',
    otherLabel: 'Os outros',
    ok: (n) => 'Tirar ${plural(n, 'livro', 'livros')} do acervo',
  );
  if (ids == null || ids.isEmpty) return;
  final undo = await store.setAcquisition(ids, 'none');
  undoSnack(messenger, '${plural(ids.length, 'livro saiu', 'livros saíram')} do acervo.', undo);
}

/// O acervo por um lado de cada vez: quanto há de cada coisa, e quanto já foi lido.
class ShelfCard extends StatefulWidget {
  final List<BookRow> owned;
  const ShelfCard(this.owned, {super.key});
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
    final slices = {for (final a in ShelfAxis.all(s)) a: shelfSlices(s, widget.owned, a)}..removeWhere((_, l) => l.isEmpty);
    if (slices.isEmpty) return const SizedBox.shrink();
    final axis = slices.containsKey(_axis) ? _axis! : slices.keys.first;
    final list = slices[axis]!, top = list.first;
    final shown = _all || list.length <= _few + 1 ? list : list.take(_few).toList();
    final about = {for (final x in list) for (final b in x.books) b.id}.length;
    return StatCard(
      title: 'O que há na sua estante',
      says: '${top.name} vem primeiro: ${top.books.length == 1 ? 'um livro' : '${top.books.length} livros'}, ${top.done ? (top.books.length == 1 ? 'já lido' : 'todos já lidos') : top.read == 0 ? 'nenhum lido ainda' : top.read == 1 ? 'um já lido' : '${top.read} já lidos'}.',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Wrap(spacing: 8, runSpacing: 2, children: [
          for (final a in slices.keys) ChoiceChip(label: Text(a.name), selected: a == axis, showCheckmark: false, onSelected: (_) => setState(() => (_axis = a, _all = false))),
        ]),
        const SizedBox(height: 6),
        for (final x in shown)
          BarRow(
            leading: axis == ShelfAxis.language
                ? LanguageDot(x.key)
                : axis == ShelfAxis.country
                    ? Flag(x.key, size: 26)
                    : null,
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
