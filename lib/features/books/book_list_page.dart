import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/book_repository.dart';
import '../../data/library_store.dart';
import '../../domain/snapshot.dart';
import 'book_detail_page.dart';

class BookFilter {
  final BookStatus? status;
  final String? acquisition; // purchased | rented (inclui borrowed)
  final int? tagId;
  final int? collectionId;
  final String? series;
  final String? languageCode;
  const BookFilter({this.status, this.acquisition, this.tagId, this.collectionId, this.series, this.languageCode});

  List<BookRow> apply(Snapshot s) {
    Iterable<BookRow> l = s.books;
    if (status != null) l = l.where((b) => s.statusOf(b) == status);
    if (acquisition == 'purchased') l = l.where((b) => b.acquisition == 'purchased');
    if (acquisition == 'rented') l = l.where((b) => b.acquisition == 'rented' || b.acquisition == 'borrowed');
    if (tagId != null) {
      final ids = s.booksWithTag(tagId!).map((b) => b.id).toSet();
      l = l.where((b) => ids.contains(b.id));
    }
    if (collectionId != null) {
      final ids = s.booksInCollection(collectionId!).map((b) => b.id).toSet();
      l = l.where((b) => ids.contains(b.id));
    }
    if (series != null) l = l.where((b) => b.seriesName?.trim() == series);
    if (languageCode != null) l = l.where((b) => b.languageCode == languageCode);
    return l.toList();
  }
}

enum _Sort { recent, title, author, rating }

/// Normaliza para busca: minúsculas e sem acentos.
String fold(String s) {
  const from = 'áàâãäéèêëíìîïóòôõöúùûüçñ';
  const to = 'aaaaaeeeeiiiiooooouuuucn';
  final b = StringBuffer();
  for (final r in s.toLowerCase().runes) {
    final c = String.fromCharCode(r);
    final i = from.indexOf(c);
    b.write(i >= 0 ? to[i] : c);
  }
  return b.toString();
}

class BookListPage extends StatefulWidget {
  final BookFilter filter;
  final String title;
  final bool autofocusSearch;
  const BookListPage({super.key, required this.filter, required this.title, this.autofocusSearch = false});
  @override
  State<BookListPage> createState() => _BookListPageState();
}

class _BookListPageState extends State<BookListPage> {
  final _q = TextEditingController();
  _Sort _sort = _Sort.recent;

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    var books = widget.filter.apply(s);
    final q = fold(_q.text.trim());
    if (q.isNotEmpty) {
      books = books.where((b) {
        final hay = fold('${b.title} ${b.subtitle ?? ''} ${BookRepository.decodeList(b.authors).join(' ')} ${b.isbn13 ?? ''} ${b.publisher ?? ''}');
        return hay.contains(q);
      }).toList();
    }
    int cmp(BookRow a, BookRow b) => switch (_sort) {
          _Sort.recent => b.createdAt.compareTo(a.createdAt),
          _Sort.title => fold(a.title).compareTo(fold(b.title)),
          _Sort.author => fold(BookRepository.decodeList(a.authors).join(',')).compareTo(fold(BookRepository.decodeList(b.authors).join(','))),
          _Sort.rating => (b.rating ?? -1).compareTo(a.rating ?? -1),
        };
    books.sort(cmp);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          PopupMenuButton<_Sort>(
            icon: const Icon(Icons.sort),
            tooltip: 'Ordenar',
            onSelected: (v) => setState(() => _sort = v),
            itemBuilder: (_) => const [
              PopupMenuItem(value: _Sort.recent, child: Text('Mais recentes')),
              PopupMenuItem(value: _Sort.title, child: Text('Título')),
              PopupMenuItem(value: _Sort.author, child: Text('Autor')),
              PopupMenuItem(value: _Sort.rating, child: Text('Nota')),
            ],
          ),
        ],
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: TextField(
            controller: _q,
            autofocus: widget.autofocusSearch,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Buscar por título, autor ou ISBN',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _q.text.isEmpty
                  ? null
                  : IconButton(icon: const Icon(Icons.clear), onPressed: () => setState(_q.clear)),
            ),
          ),
        ),
        Expanded(
          child: books.isEmpty
              ? EmptyState(icon: Icons.search_off, text: q.isEmpty ? 'Nenhum livro aqui ainda.' : 'Nada encontrado para “${_q.text}”.')
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                  itemCount: books.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (_, i) => BookTile(
                    book: books[i],
                    onTap: () => Navigator.of(context)
                        .push(MaterialPageRoute<void>(builder: (_) => BookDetailPage(bookId: books[i].id))),
                  ),
                ),
        ),
      ]),
    );
  }
}

/// Seletor de livro (devolve o escolhido).
Future<BookRow?> pickBook(BuildContext context, {String title = 'Escolher livro'}) {
  return showModalBottomSheet<BookRow>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => _BookPicker(title: title),
  );
}

class _BookPicker extends StatefulWidget {
  final String title;
  const _BookPicker({required this.title});
  @override
  State<_BookPicker> createState() => _BookPickerState();
}

class _BookPickerState extends State<_BookPicker> {
  final _q = TextEditingController();
  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final q = fold(_q.text.trim());
    final books = s.books
        .where((b) => q.isEmpty || fold('${b.title} ${BookRepository.decodeList(b.authors).join(' ')} ${b.isbn13 ?? ''}').contains(q))
        .toList();
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            Text(widget.title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
            const SizedBox(height: 8),
            TextField(
              controller: _q,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(hintText: 'Buscar', prefixIcon: Icon(Icons.search)),
            ),
          ]),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: books.length,
            itemBuilder: (_, i) => ListTile(
              leading: CoverImage(books[i], width: 36),
              title: Text(books[i].title, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text(BookRepository.decodeList(books[i].authors).join(', '), maxLines: 1, overflow: TextOverflow.ellipsis),
              onTap: () => Navigator.pop(context, books[i]),
            ),
          ),
        ),
      ]),
    );
  }
}

