import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/book_repository.dart';
import '../../data/library_store.dart';
import '../books/book_detail_page.dart';
import '../books/book_list_page.dart';
import 'shelves_page.dart';

/// Localizador: busca por título, autor ou ISBN e mostra capa, título, autor,
/// estante, prateleira e posição (identificador LF-B2-07).
class LocatorPage extends StatefulWidget {
  const LocatorPage({super.key});
  @override
  State<LocatorPage> createState() => _LocatorPageState();
}

class _LocatorPageState extends State<LocatorPage> {
  final _q = TextEditingController();
  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final q = fold(_q.text.trim());
    final digits = _q.text.replaceAll(RegExp(r'[^0-9Xx]'), '');
    final List<BookRow> results = q.isEmpty
        ? []
        : s.books.where((b) {
            final code = (s.locationCode(b.id) ?? '').toLowerCase();
            if (code.isNotEmpty && code.contains(_q.text.trim().toLowerCase())) return true;
            if (digits.length >= 4 && (b.isbn13?.contains(digits) ?? false)) return true;
            return fold('${b.title} ${b.subtitle ?? ''} ${BookRepository.decodeList(b.authors).join(' ')}').contains(q);
          }).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Localizador')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: TextField(
            controller: _q,
            autofocus: true,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Título, autor, ISBN ou código (LF-B2-07)',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _q.text.isEmpty ? null : IconButton(icon: const Icon(Icons.clear), onPressed: () => setState(_q.clear)),
            ),
          ),
        ),
        Expanded(
          child: q.isEmpty
              ? const EmptyState(icon: Icons.travel_explore, text: 'Digite para descobrir em qual estante, prateleira e posição o livro está.')
              : results.isEmpty
                  ? const EmptyState(icon: Icons.search_off, text: 'Nenhum livro encontrado.')
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                      itemCount: results.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (_, i) => _Result(book: results[i]),
                    ),
        ),
      ]),
    );
  }
}

class _Result extends StatelessWidget {
  final BookRow book;
  const _Result({required this.book});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final loc = s.locationOf(book.id);
    final sh = loc == null ? null : s.shelf(loc.shelfId);
    final bc = sh == null ? null : s.bookcase(sh.bookcaseId);
    final authors = BookRepository.decodeList(book.authors);
    final p = context.pal;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => BookDetailPage(bookId: book.id))),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            CoverImage(book, width: 60),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(book.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                if (authors.isNotEmpty) Text(authors.join(', '), style: TextStyle(color: p.muted)),
                const SizedBox(height: 8),
                if (loc == null || sh == null || bc == null)
                  Row(children: [
                    Expanded(child: Text('Sem localização definida', style: TextStyle(color: p.muted, fontStyle: FontStyle.italic))),
                    TextButton(onPressed: () => editBookLocation(context, book.id), child: const Text('Definir')),
                  ])
                else ...[
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(color: p.primary.withValues(alpha: .15), borderRadius: BorderRadius.circular(10)),
                    child: Text(s.locationCode(book.id)!, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: p.primary, letterSpacing: 1)),
                  ),
                  const SizedBox(height: 6),
                  Text('Estante: ${bc.name}'),
                  Text('Prateleira: ${sh.label}'),
                  Text('Posição: ${loc.position}'),
                ],
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
