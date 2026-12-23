import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/languages.dart';
import '../../core/prefs.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/days.dart';
import '../../domain/insights.dart';
import '../../domain/library_query.dart';
import '../../domain/snapshot.dart';
import '../../domain/stats.dart';
import '../books/book_list_page.dart';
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
  final owned = [for (final b in s.books) if (s.statusOf(b) != BookStatus.wishlist) b];
  if (owned.isEmpty) return const [EmptyState(icon: Icons.menu_book_outlined, text: 'Adicione livros para ver os números do seu acervo.')];
  bool read(BookRow b) => s.readsOf(b.id).any((r) => r.status == 'done');
  final done = owned.where(read).length;
  final pages = owned.fold(0, (a, b) => a + (b.pageCount ?? 0));

  final pile = unreadPile(s, fallback: store.pagesPerHour);
  final next = [for (final b in owned) if (s.statusOf(b) == BookStatus.notStarted) b];
  // ritmo dos últimos 90 dias: diz quando a pilha acabaria
  final recent = totals(s, DateRange(addDays(now, -89), addDays(now, 1))).pages / 90;
  final months = recent <= 0 ? null : pile.pages / recent / 30.4;

  final byLang = <String?, (int, int)>{};
  for (final b in owned) {
    final (r, t) = byLang[b.languageCode] ?? (0, 0);
    byLang[b.languageCode] = (r + (read(b) ? 1 : 0), t + 1);
  }
  final langs = byLang.entries.toList()..sort((a, b) => b.value.$2.compareTo(a.value.$2));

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
  final height = stackHeightCm(pages);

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
          '${pages > 0 ? ' São ${number(pages)} páginas, ou ${height >= 100 ? '${decimal(height / 100)} metros' : '${height.round()} cm'} de prateleira.' : ''}',
          style: TextStyle(fontSize: 15, height: 1.4, color: p.text),
        ),
      ]),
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
          if (pile.unsized > 0 && pile.pages > 0) ' ${plural(pile.unsized, 'livro', 'livros')} sem número de páginas ficaram fora da conta.',
        ].join(),
        trailing: SeeButton(() => _open(context, const BookListPage(filter: BookFilter(status: BookStatus.notStarted), title: 'Por começar'))),
        child: CoverStrip(next, width: 64),
      ),
    StatCard(
      title: 'Lidos em cada idioma',
      child: Column(children: [
        for (final e in langs)
          BarRow(
            leading: LanguageDot(e.key),
            label: languageLabel(e.key),
            value: '${e.value.$1} de ${e.value.$2}',
            fraction: e.value.$1 / e.value.$2,
            color: languageColor(e.key, dark: p.dark),
            onTap: e.key == null ? null : () => _open(context, BookListPage(filter: BookFilter(languageCode: e.key), title: languageLabel(e.key))),
          ),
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
          final free = owned.where((b) => s.locationOf(b.id) == null).length;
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
              label: const {'print': 'Impresso', 'ebook': 'Digital', 'audio': 'Audiolivro'}[e.key] ?? e.key,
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
    if (gaps.isNotEmpty)
      StatCard(
        title: 'Para os números ficarem completos',
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final g in gaps)
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => _open(
                  context,
                  BookListPage(filter: const BookFilter(), title: toSentence(g.$3), picked: {
                    g.$1: {g.$2},
                  })),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(children: [
                  Expanded(child: Text('${plural(g.$4, 'livro', 'livros')} ${g.$3}', style: TextStyle(color: p.text))),
                  Icon(Icons.chevron_right, size: 20, color: p.muted),
                ]),
              ),
            ),
        ]),
      ),
  ];
}

String _span(double months) {
  if (months < 18) return plural(months.round(), 'mês', 'meses');
  final years = months / 12;
  return '${decimal(double.parse(years.toStringAsFixed(1)))} anos';
}
