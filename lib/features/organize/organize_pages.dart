import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/cloth.dart';
import '../../core/text.dart' show plural;
import '../../core/theme.dart';
import '../../core/undo.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/snapshot.dart';
import '../books/book_detail_page.dart';
import '../books/book_list_page.dart';
import '../classes/class_editor.dart';
import '../books/book_picker.dart';
import '../shelves/spines.dart';
import 'index_page.dart' show FannedCovers;

void _open(BuildContext context, Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

/// Coleções: cada uma como uma prateleira própria, com as suas lombadas.
class CollectionsPage extends StatelessWidget {
  const CollectionsPage({super.key});

  Future<void> _new(BuildContext context) async {
    final store = context.read<LibraryStore>();
    final name = await askText(context, 'Nova coleção', label: 'Nome', ok: 'Criar');
    if (name == null) return;
    final id = await store.createCollection(name);
    if (context.mounted) await _fill(context, id, name);
  }

  Future<void> _fill(BuildContext context, int id, String name) async {
    final store = context.read<LibraryStore>();
    await store.reload();
    if (!context.mounted) return;
    final ids = await pickBooks(
      context,
      title: name,
      hint: 'Toque nos livros que entram na coleção',
      ok: (n) => 'Pôr ${plural(n, 'livro', 'livros')}',
      where: (b) => !store.snap.collectionIdsOf(b.id).contains(id),
    );
    if (ids != null) await store.addBooksToCollection(id, ids);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final p = context.pal;
    return Scaffold(
      appBar: ClothBar(title: const Text('Coleções')),
      floatingActionButton: s.collections.isEmpty
          ? null
          : FloatingActionButton.extended(icon: const Icon(Icons.add), label: const Text('Nova coleção'), onPressed: () => _new(context)),
      body: s.collections.isEmpty
          ? EmptyState(
              icon: Icons.collections_bookmark_outlined,
              text: 'Junte livros do jeito que quiser: os favoritos, os do clube de leitura, os para dar de presente.',
              action: FilledButton(onPressed: () => _new(context), child: const Text('Criar uma coleção')),
            )
          : ListView(padding: EdgeInsets.fromLTRB(16, 14, 16, bottomGap(context, 100)), children: [
              for (final c in s.collections)
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: SoftCard(
                    padding: EdgeInsets.zero,
                    onTap: () => _open(context, BookListPage(filter: BookFilter(collectionId: c.id), title: c.name)),
                    child: Builder(builder: (context) {
                      final books = s.booksInCollection(c.id);
                      final read = books.where((b) => s.statusOf(b) == BookStatus.done).length;
                      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 4, 6),
                          child: Row(children: [
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(c.name,
                                    style: context.display(TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: p.text, height: 1.2))),
                                Text(
                                  [plural(books.length, 'livro', 'livros'), if (read > 0) plural(read, 'lido', 'lidos')].join(', '),
                                  style: TextStyle(color: p.muted, fontSize: 14),
                                ),
                              ]),
                            ),
                            PopupMenuButton<String>(
                              iconColor: p.muted,
                              tooltip: 'Opções de ${c.name}',
                              onSelected: (v) async {
                                final messenger = ScaffoldMessenger.of(context);
                                switch (v) {
                                  case 'add':
                                    await _fill(context, c.id, c.name);
                                  case 'rename':
                                    final n = await askText(context, 'Mudar o nome', initial: c.name);
                                    if (n != null) await store.renameCollection(c.id, n);
                                  case 'delete':
                                    undoSnack(messenger, 'Coleção excluída. Os livros continuam na biblioteca.', await store.deleteCollection(c.id));
                                }
                              },
                              itemBuilder: (_) => const [
                                PopupMenuItem(value: 'add', child: Text('Pôr livros')),
                                PopupMenuItem(value: 'rename', child: Text('Mudar o nome')),
                                PopupMenuItem(value: 'delete', child: Text('Excluir coleção')),
                              ],
                            ),
                          ]),
                        ),
                        if (books.isEmpty)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: FilledButton.tonal(onPressed: () => _fill(context, c.id, c.name), child: const Text('Pôr livros')),
                            ),
                          )
                        else
                          Padding(
                            padding: const EdgeInsets.only(bottom: 14),
                            child: SpineStrip(books.take(40).toList(),
                                height: 112,
                                more: books.length > 40 ? books.length - 40 : 0,
                                onTap: (b) => _open(context, BookDetailPage(bookId: b.id))),
                          ),
                      ]);
                    }),
                  ),
                ),
            ]),
    );
  }
}

/// Tags, das mais usadas às menos; mudar o nome para o de outra junta as duas.
class TagsPage extends StatelessWidget {
  const TagsPage({super.key});

  Future<void> _new(BuildContext context) async {
    final store = context.read<LibraryStore>();
    final name = await askText(context, 'Nova tag', label: 'Nome', ok: 'Escolher livros');
    if (name == null || !context.mounted) return;
    final ids = await pickBooks(context,
        title: '#$name', hint: 'Toque nos livros que recebem a tag', ok: (n) => 'Marcar ${plural(n, 'livro', 'livros')}');
    if (ids != null && ids.isNotEmpty) await store.addTags(ids, [name]);
  }

  Future<void> _act(BuildContext context, String v, TagRow t) async {
    final store = context.read<LibraryStore>();
    final messenger = ScaffoldMessenger.of(context);
    if (v == 'class') {
      await editClass(context, tag: t);
      return;
    }
    if (v == 'delete') return undoSnack(messenger, 'Tag excluída.', await store.deleteTag(t.id));
    final n = await askText(context, 'Mudar o nome', initial: t.name);
    if (n == null || n.trim() == t.name) return;
    final joins = store.snap.tags.any((x) => x.id != t.id && (x.name == n.trim() || (x.categoryId != null && fold(x.name) == fold(n))));
    undoSnack(messenger, joins ? 'As duas agora são ${n.trim()}.' : 'Tag renomeada.', await store.renameTag(t.id, n));
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final p = context.pal;
    final tags = [for (final t in s.freeTags) (t, s.booksWithTag(t.id))]
      ..sort((a, b) => a.$2.length != b.$2.length ? b.$2.length.compareTo(a.$2.length) : fold(a.$1.name).compareTo(fold(b.$1.name)));
    return Scaffold(
      appBar: ClothBar(title: const Text('Tags')),
      floatingActionButton: tags.isEmpty
          ? null
          : FloatingActionButton.extended(icon: const Icon(Icons.add), label: const Text('Nova tag'), onPressed: () => _new(context)),
      body: tags.isEmpty
          ? EmptyState(
              icon: Icons.sell_outlined,
              text: 'Uma tag reúne livros por assunto, por quem indicou ou pelo que você quiser.',
              action: FilledButton(onPressed: () => _new(context), child: const Text('Criar uma tag')),
            )
          : ListView(padding: EdgeInsets.fromLTRB(16, 14, 16, bottomGap(context, 100)), children: [
              SoftCard(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(children: [
                  for (final (t, books) in tags)
                    InkWell(
                      onTap: () => _open(context, BookListPage(filter: BookFilter(tagId: t.id), title: '#${t.name}')),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(18, 6, 4, 6),
                        child: Row(children: [
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text('#${t.name}',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: p.text)),
                              Text(plural(books.length, 'livro', 'livros'), style: TextStyle(color: p.muted, fontSize: 13.5)),
                            ]),
                          ),
                          const SizedBox(width: 10),
                          if (books.isNotEmpty) FannedCovers(books.take(4).toList()),
                          PopupMenuButton<String>(
                            iconColor: p.muted,
                            tooltip: 'Opções de ${t.name}',
                            onSelected: (v) => _act(context, v, t),
                            itemBuilder: (_) => const [
                              PopupMenuItem(value: 'rename', child: Text('Mudar o nome')),
                              PopupMenuItem(value: 'class', child: Text('Transformar em classificação')),
                              PopupMenuItem(value: 'delete', child: Text('Excluir tag')),
                            ],
                          ),
                        ]),
                      ),
                    ),
                ]),
              ),
            ]),
    );
  }
}
