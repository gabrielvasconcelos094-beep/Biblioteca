import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/cloth.dart';
import '../../core/country_field.dart' show Flag;
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/classes.dart';
import '../../domain/origins.dart';
import '../../domain/ratings.dart';
import '../../domain/reread.dart';
import '../../domain/snapshot.dart';
import '../books/book_list_page.dart';
import '../stats/charts.dart';
import '../stats/stats_page.dart' show StatCard;
import '../stats/stats_reading.dart' show CoverStrip;
import 'class_editor.dart';
import 'class_picker.dart';
import 'explore_page.dart';

/// Tudo o que a biblioteca diz de uma classificação, ou do encontro de várias.
class ClassPage extends StatelessWidget {
  final Set<int> ids;
  const ClassPage({super.key, required this.ids});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final p = context.pal;
    final tags = [for (final t in s.classes) if (ids.contains(t.id)) t];
    if (tags.isEmpty) {
      return Scaffold(
        appBar: ClothBar(title: const Text('Classificação')),
        body: const EmptyState(icon: Icons.category_outlined, text: 'Esta classificação não está mais em uso.'),
      );
    }
    final one = tags.length == 1 ? tags.single : null;
    final name = [for (final t in tags) t.name].join(' + ');
    final books = withAll(s, s.books, {for (final t in tags) t.id});
    final done = [for (final b in books) if (s.statusOf(b) == BookStatus.done) b];
    final again = [for (final b in books) if (rereadOf(s, b) == Reread.again) b];
    final rated = [for (final b in books) if (b.rating != null) b];
    final mean = meanRating(rated);
    final all = [for (final b in s.books) if (b.rating != null) b];
    final o = originsOfBooks(books);
    final pic = classPicture(s, books);
    final near = [for (final t in companions(pic, tags.first, max: 40)) if (!tags.any((x) => related(s, t.tag, x))) t].take(8).toList();
    final years = crossTable(s, books, CrossAxis.readYear, CrossAxis.readYear, maxRows: 12);
    final authors = <String, List<BookRow>>{};
    for (final b in books) {
      for (final a in s.authorsOf(b)) {
        (authors[a] ??= []).add(b);
      }
    }
    final writers = authors.entries.toList()..sort((a, b) => a.value.length != b.value.length ? b.value.length.compareTo(a.value.length) : a.key.compareTo(b.key));
    void list(List<BookRow> l, String title) => openPage(context, BookListPage(filter: BookFilter(only: {for (final b in l) b.id}), title: title));
    final under = one == null ? const <TagRow>[] : [for (final t in s.classes) if (t.broaderId == one.id) t];
    final up = one?.broaderId == null ? null : s.tag(one!.broaderId!);

    Widget fact(String n, String what, {VoidCallback? onTap}) => InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.only(right: 22, top: 4, bottom: 4),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(n, style: context.display(TextStyle(fontSize: 30, height: 1.1, fontWeight: FontWeight.w600, color: p.text))),
              Text(what, style: TextStyle(color: p.muted, fontSize: 13)),
            ]),
          ),
        );

    return Scaffold(
      appBar: ClothBar(
        title: Text(one == null ? 'Combinação' : s.rootOf(one)!.name),
        actions: [
          if (one != null)
            IconButton(tooltip: 'Editar a classificação', icon: const Icon(Icons.edit_outlined), onPressed: () => editClass(context, tag: one)),
        ],
      ),
      body: ListView(padding: EdgeInsets.fromLTRB(16, 18, 16, bottomGap(context, 24)), children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name, style: context.display(TextStyle(fontSize: 30, height: 1.12, fontWeight: FontWeight.w600, color: p.text))),
            if (one?.hint case final h?) Padding(padding: const EdgeInsets.only(top: 4), child: Text(h, style: TextStyle(color: p.muted, height: 1.35))),
            if (up != null || under.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  if (up != null) ...[
                    Text('Faz parte de', style: TextStyle(color: p.muted)),
                    ActionChip(label: Text(up.name), onPressed: () => openPage(context, ClassPage(ids: {up.id}))),
                  ],
                  if (under.isNotEmpty) ...[
                    Text(up == null ? 'Reúne também' : 'e reúne', style: TextStyle(color: p.muted)),
                    for (final t in under) ActionChip(label: Text(t.name), onPressed: () => openPage(context, ClassPage(ids: {t.id}))),
                  ],
                ]),
              ),
          ]),
        ),
        const SizedBox(height: 14),
        SoftCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Wrap(children: [
              fact('${books.length}', books.length == 1 ? 'livro' : 'livros'),
              fact('${done.length}', done.length == 1 ? 'lido' : 'lidos', onTap: done.isEmpty ? null : () => list(done, '$name, lidos')),
              if (mean != null) fact(decimal(mean), rated.length == 1 ? 'nota, 1 avaliado' : 'nota média, ${rated.length} avaliados'),
              if (again.isNotEmpty) fact('${again.length}', 'para reler', onTap: () => list(again, '$name, para reler')),
            ]),
            if (mean != null && rated.length >= RatingGroup.enough && all.length > rated.length)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('A média de tudo o que você avaliou é ${decimal(meanRating(all)!)}, em ${all.length} livros.', style: TextStyle(color: p.muted, height: 1.35)),
              ),
            if (books.isEmpty) Text('Nenhum livro por enquanto. Abra um livro e toque em “Classificar”.', style: TextStyle(color: p.muted, height: 1.35)),
            if (books.isNotEmpty) ...[
              const SizedBox(height: 14),
              CoverStrip(books.take(30).toList(), width: 62),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(child: FilledButton(onPressed: () => openPage(context, BookListPage(filter: BookFilter(classes: ids), title: name)), child: const Text('Ver os livros'))),
                const SizedBox(width: 10),
                Expanded(child: OutlinedButton(onPressed: () => openPage(context, ExplorePage(start: ids)), child: const Text('Combinar'))),
              ]),
            ],
          ]),
        ),
        if (near.isNotEmpty && books.length > 1)
          StatCard(
            title: 'Anda junto com',
            says: 'Em quantos dos ${books.length} livros cada uma também aparece',
            child: Column(children: [
              for (final t in near)
                BarRow(
                  label: t.tag.name,
                  value: '${t.books.length}',
                  fraction: t.books.length / books.length,
                  detail: s.rootOf(t.tag)!.name,
                  onTap: () => openPage(context, ClassPage(ids: {...ids, t.tag.id})),
                ),
            ]),
          ),
        if (years.rows.length > 1)
          StatCard(
            title: 'Quando você leu',
            child: Bars(
              values: [for (final (_, _, n) in years.rows) n.toDouble()],
              labels: [for (final (_, y, _) in years.rows) y],
              format: (v) => '${v.round()}',
            ),
          ),
        if (o.countries.isNotEmpty)
          StatCard(
            title: 'De onde vêm',
            says: [
              if (o.withCountry < books.length) '${o.withCountry} de ${books.length} têm o país na ficha.',
              // Um de cada: barras iguais não diriam nada.
              if (o.countries.first.books.length == 1) '${joinWords([for (final c in o.countries) c.name])}${o.countries.length > 1 ? ', um livro de cada' : ''}.',
            ].join(' '),
            child: o.countries.first.books.length == 1 ? null : Column(children: [
              for (final c in o.countries.take(6))
                BarRow(
                  leading: Flag(c.code, size: 30),
                  label: c.name,
                  value: '${c.books.length}',
                  fraction: c.books.length / o.countries.first.books.length,
                  onTap: () => list(c.books, '$name, ${c.name}'),
                ),
            ]),
          ),
        if (o.dated.length > 1)
          StatCard(
            title: 'De quando são',
            says: 'A obra mais antiga é ${o.dated.first.title}, de ${originalYearText(o.dated.first.originalYear!)}.',
            child: Column(children: [
              for (final (i, (_, c, n)) in crossTable(s, books, CrossAxis.century, CrossAxis.century, maxRows: 30).rows.indexed)
                BarRow(
                  key: ValueKey(i),
                  label: 'Século $c',
                  value: '$n',
                  fraction: n / books.length,
                  onTap: () => list([for (final b in o.dated) if (centuryLabel(centuryOf(b.originalYear!)) == 'Século $c') b], '$name, século $c'),
                ),
            ]),
          ),
        if (writers.length > 1)
          StatCard(
            title: 'Quem escreveu',
            says: plural(writers.length, 'autor', 'autores'),
            child: Wrap(spacing: 8, runSpacing: 2, children: [
              for (final a in writers.take(12))
                ActionChip(label: CountLabel(a.key, a.value.length), onPressed: () => list(a.value, '${a.key}, $name')),
            ]),
          ),
      ]),
    );
  }
}
