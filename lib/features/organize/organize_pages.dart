import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/cloth.dart';
import '../../core/heart.dart';
import '../../core/text.dart' show plural;
import '../../core/theme.dart';
import '../../core/undo.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/collections.dart';
import '../books/book_detail_page.dart';
import '../books/book_list_page.dart';
import '../classes/class_editor.dart';
import '../books/book_picker.dart';
import '../shelves/spines.dart';
import 'collection_page.dart';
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
    if (context.mounted) await fillCollection(context, id);
  }

  Future<void> _favorites(BuildContext context) async {
    final ids = await pickBooks(context,
        title: kFavoritesName, hint: 'Toque nos livros que você mais ama', ok: (n) => 'Favoritar ${plural(n, 'livro', 'livros')}');
    if (ids != null && ids.isNotEmpty && context.mounted) await context.read<LibraryStore>().setFavorite(ids, true);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final p = context.pal;
    return Scaffold(
      appBar: ClothBar(title: const Text('Coleções')),
      floatingActionButton:
          FloatingActionButton.extended(icon: const Icon(Icons.add), label: const Text('Nova coleção'), onPressed: () => _new(context)),
      body: ListView(padding: EdgeInsets.fromLTRB(16, 14, 16, bottomGap(context, 100)), children: [
              // Os favoritos têm lugar aqui antes mesmo do primeiro coração.
              if (s.favorites == null && !s.collections.any((c) => isFavoritesName(c.name)))
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: SoftCard(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      _Name(kFavoritesName, icon: Icons.favorite, color: heartColor(context)),
                      const SizedBox(height: 4),
                      Text('Toque no coração na página de um livro, ou escolha vários de uma vez.', style: TextStyle(color: p.muted, height: 1.35)),
                      const SizedBox(height: 10),
                      FilledButton.tonal(onPressed: () => _favorites(context), child: const Text('Escolher favoritos')),
                    ]),
                  ),
                ),
              if (s.collections.isEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
                  child: Text(
                    'Crie outras do jeito que quiser: os do clube de leitura, os para dar de presente. Um livro pode estar em várias, e qualquer uma pode virar um ranking.',
                    style: TextStyle(color: p.muted, height: 1.4),
                  ),
                ),
              for (final c in s.collections)
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: SoftCard(
                    padding: EdgeInsets.zero,
                    onTap: () => _open(context, CollectionPage(c.id)),
                    child: Builder(builder: (context) {
                      final books = s.booksInCollection(c.id);
                      final read = books.where(s.wasRead).length;
                      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 4, 6),
                          child: Row(children: [
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                _Name(c.name,
                                    icon: c.kind == kFavoritesKind || c.ranked ? collectionIcon(c) : null,
                                    color: c.kind == kFavoritesKind ? heartColor(context) : p.muted),
                                Text(
                                  [plural(books.length, 'livro', 'livros'), if (read > 0) plural(read, 'lido', 'lidos'), if (c.ranked && books.length > 1) 'em ranking'].join(', '),
                                  style: TextStyle(color: p.muted, fontSize: 14),
                                ),
                              ]),
                            ),
                            PopupMenuButton<String>(
                              iconColor: p.muted,
                              tooltip: 'Opções de ${c.name}',
                              onSelected: (v) => collectionAction(context, v, c),
                              itemBuilder: (_) => collectionMenu(share: books.isNotEmpty),
                            ),
                          ]),
                        ),
                        if (books.isEmpty)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: FilledButton.tonal(onPressed: () => fillCollection(context, c.id), child: const Text('Pôr livros')),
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

class _Name extends StatelessWidget {
  final String name;
  final IconData? icon;
  final Color color;
  const _Name(this.name, {required this.icon, required this.color});
  @override
  Widget build(BuildContext context) => Row(children: [
        if (icon != null) Padding(padding: const EdgeInsets.only(right: 7), child: Icon(icon, size: 19, color: color)),
        Flexible(
          child: Text(name, style: context.display(TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: context.pal.text, height: 1.2))),
        ),
      ]);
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
