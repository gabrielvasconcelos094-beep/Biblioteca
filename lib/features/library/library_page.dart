import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/text.dart';
import '../../core/cloth.dart';
import '../../core/widgets.dart';
import '../../data/library_store.dart';
import '../../domain/snapshot.dart';
import '../add_book/add_book_launcher.dart';
import '../classes/explore_page.dart';
import '../organize/index_page.dart';
import '../shelves/locator_page.dart';
import 'library_view.dart';

/// Aba "Biblioteca": todos os livros.
class LibraryPage extends StatelessWidget {
  final DateTime? now;
  const LibraryPage({super.key, this.now});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final done = s.withStatus(BookStatus.done).length;
    final owned = s.library.length;
    return Column(children: [
      // Faixa fixa sob a barra de status: o cabeçalho rola, ela não.
      Cloth(child: SizedBox(height: MediaQuery.paddingOf(context).top, width: double.infinity)),
      Expanded(
        child: MediaQuery.removePadding(
          context: context,
          removeTop: true,
          child: LibraryView(
            goals: true,
            now: now,
            header: CurvedHeader(
              above: MediaQuery.paddingOf(context).top,
              title: 'Biblioteca',
              subtitle: s.books.isEmpty ? 'Nenhum livro ainda' : '${plural(owned, 'livro', 'livros')}, ${plural(done, 'lido', 'lidos')}',
              actions: [
                IconButton(
                  tooltip: 'Classificações',
                  icon: const Icon(Icons.category_outlined),
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ExplorePage())),
                ),
                IconButton(
                  tooltip: 'Índices: autores, séries, tags, idiomas',
                  icon: const Icon(Icons.sort_by_alpha),
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const IndexPage())),
                ),
                IconButton(
                  tooltip: 'Localizador',
                  icon: const Icon(Icons.place_outlined),
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const LocatorPage())),
                ),
              ],
            ),
            empty: EmptyState(
              icon: Icons.menu_book_outlined,
              text: 'Sua biblioteca começa com o primeiro livro.',
              action: FilledButton.icon(
                onPressed: () => showAddBookMenu(context),
                icon: const Icon(Icons.add),
                label: const Text('Adicionar um livro'),
              ),
            ),
          ),
        ),
      ),
    ]);
  }
}
