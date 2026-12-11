import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/library_store.dart';
import '../books/book_list_page.dart';

Future<String?> _askName(BuildContext context, String title, {String initial = ''}) {
  final c = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(controller: c, autofocus: true, textCapitalization: TextCapitalization.sentences),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, c.text.trim().isEmpty ? null : c.text.trim()),
          child: const Text('Salvar'),
        ),
      ],
    ),
  );
}

/// Edita tags e coleções de um livro.
Future<void> showOrganizeBookDialog(BuildContext context, int bookId) async {
  final store = context.read<LibraryStore>();
  final s = store.snap;
  final tags = s.tagNamesOf(bookId).toSet();
  final cols = s.collectionBooks.where((c) => c.bookId == bookId).map((c) => c.collectionId).toSet();
  final newTag = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) {
        final allTags = {...s.tags.map((t) => t.name), ...tags}.toList()..sort();
        return AlertDialog(
          title: const Text('Tags e coleções'),
          content: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Tags', style: TextStyle(fontWeight: FontWeight.w700)),
              Wrap(spacing: 6, children: [
                for (final t in allTags)
                  FilterChip(
                    label: Text(t),
                    selected: tags.contains(t),
                    onSelected: (v) => set(() => v ? tags.add(t) : tags.remove(t)),
                  ),
              ]),
              TextField(
                controller: newTag,
                decoration: InputDecoration(
                  hintText: 'Nova tag',
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.add),
                    onPressed: () {
                      final t = newTag.text.trim();
                      if (t.isNotEmpty) set(() {
                        tags.add(t);
                        newTag.clear();
                      });
                    },
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text('Coleções', style: TextStyle(fontWeight: FontWeight.w700)),
              if (s.collections.isEmpty) const Text('Nenhuma coleção criada (Início › Coleções).'),
              for (final c in s.collections)
                CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(c.name),
                  value: cols.contains(c.id),
                  onChanged: (v) => set(() => v == true ? cols.add(c.id) : cols.remove(c.id)),
                ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Salvar')),
          ],
        );
      },
    ),
  );
  if (ok == true) {
    final pending = newTag.text.trim();
    if (pending.isNotEmpty) tags.add(pending);
    await store.setBookTags(bookId, tags);
    await store.setBookCollections(bookId, cols);
  }
}

class CollectionsPage extends StatelessWidget {
  const CollectionsPage({super.key});
  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    return Scaffold(
      appBar: AppBar(title: const Text('Coleções')),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('Nova coleção'),
        onPressed: () async {
          final n = await _askName(context, 'Nova coleção');
          if (n != null) await store.createCollection(n);
        },
      ),
      body: s.collections.isEmpty
          ? const EmptyState(icon: Icons.collections_bookmark_outlined, text: 'Agrupe livros do jeito que quiser: “Favoritos”, “Para presentear”…')
          : ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 96), children: [
              for (final c in s.collections)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    child: ListTile(
                      leading: Icon(Icons.collections_bookmark, color: context.pal.primary),
                      title: Text(c.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text('${s.booksInCollection(c.id).length} livro(s)'),
                      onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                          builder: (_) => BookListPage(filter: BookFilter(collectionId: c.id), title: c.name))),
                      trailing: PopupMenuButton<String>(
                        onSelected: (v) async {
                          if (v == 'rename') {
                            final n = await _askName(context, 'Renomear coleção', initial: c.name);
                            if (n != null) await store.renameCollection(c.id, n);
                          } else if (v == 'add') {
                            final b = await pickBook(context, title: 'Adicionar a “${c.name}”');
                            if (b != null) {
                              final ids = s.collectionBooks.where((x) => x.bookId == b.id).map((x) => x.collectionId).toSet()..add(c.id);
                              await store.setBookCollections(b.id, ids);
                            }
                          } else if (v == 'delete') {
                            if (await confirmDialog(context, 'Excluir coleção?', 'Os livros não serão apagados.', ok: 'Excluir')) {
                              await store.deleteCollection(c.id);
                            }
                          }
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'add', child: Text('Adicionar livro')),
                          PopupMenuItem(value: 'rename', child: Text('Renomear')),
                          PopupMenuItem(value: 'delete', child: Text('Excluir')),
                        ],
                      ),
                    ),
                  ),
                ),
            ]),
    );
  }
}

class SeriesPage extends StatelessWidget {
  const SeriesPage({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final series = s.series;
    final names = series.keys.toList()..sort();
    return Scaffold(
      appBar: AppBar(title: const Text('Séries')),
      body: names.isEmpty
          ? const EmptyState(icon: Icons.format_list_numbered, text: 'Informe a série e o número ao editar um livro para vê-la aqui.')
          : ListView(padding: const EdgeInsets.all(16), children: [
              for (final n in names)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    child: ListTile(
                      leading: SizedBox(width: 40, child: CoverImage(series[n]!.first, width: 40)),
                      title: Text(n, style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text(
                          '${series[n]!.length} livro(s) • ${series[n]!.where((b) => s.statusOf(b).name == 'done').length} lido(s)'),
                      onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                          builder: (_) => BookListPage(filter: BookFilter(series: n), title: n))),
                    ),
                  ),
                ),
            ]),
    );
  }
}

class TagsPage extends StatelessWidget {
  const TagsPage({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    return Scaffold(
      appBar: AppBar(title: const Text('Tags')),
      body: s.tags.isEmpty
          ? const EmptyState(icon: Icons.sell_outlined, text: 'Abra um livro e use “Tags e coleções” para criar suas tags.')
          : ListView(padding: const EdgeInsets.all(16), children: [
              for (final t in s.tags)
                Card(
                  child: ListTile(
                    leading: Icon(Icons.sell, color: context.pal.primary),
                    title: Text(t.name),
                    trailing: Text('${s.booksWithTag(t.id).length}'),
                    onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                        builder: (_) => BookListPage(filter: BookFilter(tagId: t.id), title: '#${t.name}'))),
                  ),
                ),
            ]),
    );
  }
}
