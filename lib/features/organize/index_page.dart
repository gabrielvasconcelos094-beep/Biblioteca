import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/cloth.dart';
import '../../core/countries.dart';
import '../../core/languages.dart';
import '../../core/prefs.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/snapshot.dart';
import '../books/book_list_page.dart';
import 'names_page.dart';
import 'roles_page.dart';

/// Os índices da biblioteca, como as gavetas de fichas.
enum LibraryIndex {
  authors('Autores', 'autor', 'autores'),
  series('Séries', 'série', 'séries'),
  tags('Tags', 'tag', 'tags'),
  languages('Idiomas', 'idioma', 'idiomas'),
  countries('Países', 'país', 'países'),
  publishers('Editoras', 'editora', 'editoras');

  final String label, one, many;
  const LibraryIndex(this.label, this.one, this.many);
}

class IndexEntry {
  final String name;
  final BookFilter filter;
  final List<BookRow> books;
  const IndexEntry(this.name, this.filter, this.books);
}

/// Entradas de um índice, das mais numerosas às menores.
List<IndexEntry> indexEntries(LibraryIndex kind, Snapshot s, {bool lastFirst = false}) {
  final m = <String, List<BookRow>>{};
  void add(String? k, BookRow b) {
    if (k != null && k.trim().isNotEmpty) (m[k] ??= []).add(b);
  }

  switch (kind) {
    case LibraryIndex.authors:
      for (final b in s.books) {
        for (final a in s.authorsOf(b).toSet()) {
          add(a, b);
        }
      }
    case LibraryIndex.series:
      m.addAll(s.series);
    case LibraryIndex.tags:
      for (final t in s.freeTags) {
        final l = s.booksWithTag(t.id);
        if (l.isNotEmpty) m['${t.id}'] = l;
      }
    case LibraryIndex.languages:
      for (final b in s.books) {
        add(b.languageCode, b);
      }
    case LibraryIndex.countries:
      for (final b in s.books) {
        add(b.originCountry, b);
      }
    case LibraryIndex.publishers:
      for (final b in s.books) {
        add(b.publisher?.trim(), b);
      }
  }
  final tagNames = {for (final t in s.tags) '${t.id}': t.name};
  final out = [
    for (final e in m.entries)
      switch (kind) {
        LibraryIndex.authors => IndexEntry(Fmt.author(e.key, lastFirst), BookFilter(author: e.key), e.value),
        LibraryIndex.series => IndexEntry(e.key, BookFilter(series: e.key), e.value),
        LibraryIndex.tags => IndexEntry('#${tagNames[e.key]}', BookFilter(tagId: int.parse(e.key)), e.value),
        LibraryIndex.languages => IndexEntry(languageLabel(e.key), BookFilter(languageCode: e.key), e.value),
        LibraryIndex.countries => IndexEntry(countryName(e.key), BookFilter(country: e.key), e.value),
        LibraryIndex.publishers => IndexEntry(e.key, BookFilter(publisher: e.key), e.value),
      },
  ];
  return out
    ..sort((a, b) => b.books.length != a.books.length
        ? b.books.length.compareTo(a.books.length)
        : fold(a.name).compareTo(fold(b.name)));
}

class IndexPage extends StatefulWidget {
  final LibraryIndex start;
  const IndexPage({super.key, this.start = LibraryIndex.authors});
  @override
  State<IndexPage> createState() => _IndexPageState();
}

class _IndexPageState extends State<IndexPage> {
  late LibraryIndex _kind = widget.start;
  bool _alpha = false;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final p = context.pal;
    final list = indexEntries(_kind, s, lastFirst: store.authorLastFirst);
    if (_alpha) list.sort((a, b) => fold(a.name).compareTo(fold(b.name)));
    final mixed = _kind == LibraryIndex.authors ? uncheckedAuthors(store).length : 0;
    return Scaffold(
      appBar: ClothBar(
        title: Text(_kind.label),
        actions: [
          if (_kind == LibraryIndex.authors || _kind == LibraryIndex.tags)
            IconButton(
              tooltip: 'Mudar nomes',
              icon: const Icon(Icons.drive_file_rename_outline),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => NamesPage(tags: _kind == LibraryIndex.tags))),
            ),
          IconButton(
            tooltip: _alpha ? 'Ordenar pela quantidade de livros' : 'Ordenar de A a Z',
            onPressed: () => setState(() => _alpha = !_alpha),
            icon: Icon(_alpha ? Icons.format_list_numbered : Icons.sort_by_alpha),
          ),
        ],
      ),
      body: Column(children: [
        SizedBox(
          height: 58,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.fromLTRB(16, 10, 16, 4), children: [
            for (final k in LibraryIndex.values)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(k.label),
                  selected: k == _kind,
                  showCheckmark: false,
                  onSelected: (_) => setState(() => _kind = k),
                ),
              ),
          ]),
        ),
        if (mixed > 0) Padding(padding: const EdgeInsets.fromLTRB(16, 6, 16, 8), child: RolesInvite(mixed)),
        Expanded(
          child: list.isEmpty
              ? EmptyState(
                  icon: Icons.sort_by_alpha,
                  text: switch (_kind) {
                    LibraryIndex.series => 'Informe a série e o número ao editar um livro para vê-la aqui.',
                    LibraryIndex.tags => 'Abra um livro e use “Tags e coleções” para criar suas tags.',
                    _ => 'Nada aqui ainda.',
                  })
              : ListView.builder(
                  padding: EdgeInsets.fromLTRB(16, 6, 16, bottomGap(context, 32)),
                  itemCount: list.length,
                  itemBuilder: (_, i) {
                    final e = list[i];
                    final read = e.books.where(s.wasRead).length;
                    final rated = [for (final b in e.books) ?b.rating];
                    final avg = rated.isEmpty ? null : rated.reduce((a, b) => a + b) / rated.length;
                    return Material(
                      color: p.card,
                      borderRadius: BorderRadius.vertical(
                          top: Radius.circular(i == 0 ? 18 : 0), bottom: Radius.circular(i == list.length - 1 ? 18 : 0)),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => Navigator.of(context)
                            .push(MaterialPageRoute<void>(builder: (_) => BookListPage(filter: e.filter, title: e.name))),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 14, 12),
                          child: Row(children: [
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(e.name,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: context.display(TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600, color: p.text, height: 1.2))),
                                Text(
                                  [
                                    plural(e.books.length, 'livro', 'livros'),
                                    if (read > 0) plural(read, 'lido', 'lidos'),
                                    if (avg != null) 'nota média ${avg.toStringAsFixed(1).replaceAll('.', ',')}',
                                  ].join(', '),
                                  style: TextStyle(color: p.muted, fontSize: 13),
                                ),
                              ]),
                            ),
                            const SizedBox(width: 10),
                            FannedCovers(e.books.take(3).toList()),
                          ]),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ]),
    );
  }
}

/// Até três capas pequenas, uma atrás da outra.
class FannedCovers extends StatelessWidget {
  final List<BookRow> books;
  final double width;
  const FannedCovers(this.books, {super.key, this.width = 30});
  @override
  Widget build(BuildContext context) {
    final step = width * .55;
    return SizedBox(
      width: width + step * (books.length - 1),
      height: width * 1.46,
      child: Stack(children: [
        for (var i = books.length - 1; i >= 0; i--)
          Positioned(
            left: i * step,
            child: DecoratedBox(
              decoration: const BoxDecoration(boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 3, offset: Offset(1, 1))]),
              child: CoverImage(books[i], width: width, radius: 3),
            ),
          ),
      ]),
    );
  }
}
