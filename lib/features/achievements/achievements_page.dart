import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/book_repository.dart';
import '../../data/library_store.dart';
import '../../domain/snapshot.dart';
import '../books/book_detail_page.dart';
import '../books/book_list_page.dart' show fold;

enum _Sort { finished, title, author, rating }

/// Aba "Conquista": grade de capas com a nota em estrelas ao lado, filtrada por
/// status (padrão "Lido") — como no original.
class AchievementsPage extends StatefulWidget {
  const AchievementsPage({super.key});
  @override
  State<AchievementsPage> createState() => _AchievementsPageState();
}

class _AchievementsPageState extends State<AchievementsPage> {
  BookStatus? _status = BookStatus.done; // null = todos
  _Sort _sort = _Sort.finished;
  bool _desc = true;
  bool _search = false;
  final _q = TextEditingController();

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  String _title(Snapshot s, int total) => switch (_status) {
        BookStatus.done => 'Você leu $total ${total == 1 ? 'livro' : 'livros'}!',
        BookStatus.reading => 'Você está lendo $total ${total == 1 ? 'livro' : 'livros'}.',
        BookStatus.paused => '$total ${total == 1 ? 'livro pausado' : 'livros pausados'}',
        BookStatus.gaveUp => '$total ${total == 1 ? 'livro abandonado' : 'livros abandonados'}',
        BookStatus.wishlist => '$total ${total == 1 ? 'livro' : 'livros'} na lista de desejos',
        BookStatus.notStarted => '$total ${total == 1 ? 'livro' : 'livros'} para ler',
        null => '$total ${total == 1 ? 'livro' : 'livros'} na biblioteca',
      };

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final p = context.pal;
    var books = s.books.where((b) => _status == null || s.statusOf(b) == _status).toList();
    final q = fold(_q.text.trim());
    if (q.isNotEmpty) {
      books = books.where((b) => fold('${b.title} ${BookRepository.decodeList(b.authors).join(' ')}').contains(q)).toList();
    }
    DateTime fin(BookRow b) => s.latestRead(b.id)?.finishedAt ?? s.latestRead(b.id)?.startedAt ?? b.createdAt;
    int cmp(BookRow a, BookRow b) => switch (_sort) {
          _Sort.finished => fin(a).compareTo(fin(b)),
          _Sort.title => fold(a.title).compareTo(fold(b.title)),
          _Sort.author => fold(BookRepository.decodeList(a.authors).join(',')).compareTo(fold(BookRepository.decodeList(b.authors).join(','))),
          _Sort.rating => (a.rating ?? -1).compareTo(b.rating ?? -1),
        };
    books.sort((a, b) => _desc ? cmp(b, a) : cmp(a, b));

    return Column(children: [
      CurvedHeader(
        title: 'Conquista',
        subtitle: _title(s, books.length),
        actions: [
          IconButton(icon: const Icon(Icons.tune), tooltip: 'Ordenação', onPressed: _sheet),
          IconButton(icon: Icon(_search ? Icons.close : Icons.search), tooltip: 'Buscar', onPressed: () => setState(() {
                _search = !_search;
                if (!_search) _q.clear();
              })),
        ],
        bottom: _search
            ? TextField(
                controller: _q,
                autofocus: true,
                onChanged: (_) => setState(() {}),
                style: const TextStyle(color: Colors.black87),
                decoration: const InputDecoration(hintText: 'Buscar título ou autor', prefixIcon: Icon(Icons.search), isDense: true),
              )
            : null,
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
        child: Row(children: [
          InkWell(
            onTap: () => setState(() => _desc = !_desc),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Icon(_desc ? Icons.south : Icons.north, size: 20, color: p.primary),
            ),
          ),
          PopupMenuButton<BookStatus?>(
            onSelected: (v) => setState(() => _status = v),
            itemBuilder: (_) => [
              for (final st in [BookStatus.done, BookStatus.reading, BookStatus.notStarted, BookStatus.paused, BookStatus.gaveUp, BookStatus.wishlist])
                PopupMenuItem(value: st, child: Text(statusLabel(st))),
              const PopupMenuItem(value: null, child: Text('Todos')),
            ],
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(color: p.card, borderRadius: BorderRadius.circular(20)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(_status == null ? 'Todos' : (_status == BookStatus.done ? 'Lido' : statusLabel(_status!)), style: TextStyle(color: p.text)),
                const Icon(Icons.arrow_drop_down),
              ]),
            ),
          ),
        ]),
      ),
      Expanded(
        child: books.isEmpty
            ? const EmptyState(icon: Icons.menu_book_outlined, text: 'Nenhum livro aqui ainda.')
            : GridView.builder(
                padding: const EdgeInsets.fromLTRB(14, 6, 14, 110),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3, mainAxisSpacing: 14, crossAxisSpacing: 12, childAspectRatio: .66),
                itemCount: books.length,
                itemBuilder: (_, i) => _GridBook(book: books[i]),
              ),
      ),
    ]);
  }

  void _sheet() {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Padding(padding: EdgeInsets.all(14), child: Text('Ordenar por', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17))),
            for (final e in {_Sort.finished: 'Data de leitura', _Sort.title: 'Título', _Sort.author: 'Autor', _Sort.rating: 'Nota'}.entries)
              RadioListTile<_Sort>(
                value: e.key,
                groupValue: _sort,
                title: Text(e.value),
                onChanged: (v) {
                  setState(() => _sort = v!);
                  set(() {});
                  Navigator.pop(ctx);
                },
              ),
          ]),
        ),
      ),
    );
  }
}

class _GridBook extends StatelessWidget {
  final BookRow book;
  const _GridBook({required this.book});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final r = book.rating ?? 0;
    return GestureDetector(
      onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => BookDetailPage(bookId: book.id))),
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(
          top: 28,
          child: Container(
            decoration: BoxDecoration(
              color: p.card,
              borderRadius: BorderRadius.circular(18),
              boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 6, offset: Offset(0, 3))],
            ),
            alignment: Alignment.bottomCenter,
            padding: const EdgeInsets.fromLTRB(6, 0, 6, 12),
            child: Text(book.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: p.text)),
          ),
        ),
        Positioned(
          left: 10,
          top: 0,
          child: CoverImage(book, width: 78, height: 112, radius: 6),
        ),
        // estrelas na vertical, ao lado da capa
        Positioned(
          right: 6,
          top: 8,
          child: Column(children: [
            for (var i = 1; i <= 5; i++)
              Icon(r >= i ? Icons.star : (r >= i - .5 ? Icons.star_half : Icons.star_border),
                  size: 19, color: BibliotecaColors.secondary),
          ]),
        ),
      ]),
    );
  }
}
