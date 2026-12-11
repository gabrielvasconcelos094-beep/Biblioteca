import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../books/book_detail_page.dart';
import '../books/book_list_page.dart';
import 'location_fields.dart';
import 'locator_page.dart';

/// Diálogo para definir/alterar/remover a localização de um livro.
Future<void> editBookLocation(BuildContext context, int bookId) async {
  final store = context.read<LibraryStore>();
  final s = store.snap;
  if (s.shelves.isEmpty) {
    final go = await confirmDialog(context, 'Crie uma estante primeiro',
        'Você ainda não tem prateleiras. Quer cadastrar suas estantes agora?', ok: 'Ir para estantes');
    if (go && context.mounted) {
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ShelvesPage()));
    }
    return;
  }
  final cur = s.locationOf(bookId);
  var choice = LocationChoice(cur?.shelfId, cur?.position);
  final r = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Localização do livro'),
      content: SingleChildScrollView(
        child: LocationFields(
          initialShelf: cur?.shelfId,
          initialPosition: cur?.position,
          onChanged: (c) => choice = c,
        ),
      ),
      actions: [
        if (cur != null) TextButton(onPressed: () => Navigator.pop(ctx, 'remove'), child: const Text('Remover')),
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.pop(ctx, 'save'), child: const Text('Salvar')),
      ],
    ),
  );
  if (r == 'remove') {
    await store.removeLocation(bookId);
  } else if (r == 'save' && choice.shelfId != null) {
    await store.assignLocation(bookId, choice.shelfId!, position: choice.position);
  }
}

class ShelvesPage extends StatelessWidget {
  const ShelvesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Estantes'),
        actions: [
          IconButton(
            tooltip: 'Localizador',
            icon: const Icon(Icons.search),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const LocatorPage())),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _editBookcase(context),
        icon: const Icon(Icons.add),
        label: const Text('Nova estante'),
      ),
      body: s.bookcases.isEmpty
          ? const EmptyState(
              icon: Icons.shelves,
              text: 'Cadastre suas estantes (ex.: “Sala”, código LF) e as prateleiras de cada uma (A1, B2…).\nCada livro ganha um código como LF-B2-07.')
          : ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 96), children: [
              for (final bc in s.bookcases)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: context.pal.primary,
                        child: Text(bc.code, style: TextStyle(fontSize: 11, color: context.pal.dark ? Colors.black : Colors.white, fontWeight: FontWeight.w800)),
                      ),
                      title: Text(bc.name, style: const TextStyle(fontWeight: FontWeight.w800)),
                      subtitle: Text(
                          '${s.shelves.where((x) => x.bookcaseId == bc.id).length} prateleira(s) • '
                          '${s.locations.where((l) => s.shelf(l.shelfId)?.bookcaseId == bc.id).length} livro(s)'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.of(context)
                          .push(MaterialPageRoute<void>(builder: (_) => BookcasePage(bookcaseId: bc.id))),
                    ),
                  ),
                ),
            ]),
    );
  }
}

Future<void> _editBookcase(BuildContext context, {BookcaseRow? existing}) async {
  final store = context.read<LibraryStore>();
  final name = TextEditingController(text: existing?.name ?? '');
  final code = TextEditingController(text: existing?.code ?? '');
  String? error;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => AlertDialog(
        title: Text(existing == null ? 'Nova estante' : 'Editar estante'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, autofocus: true, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: 'Nome (ex.: Sala)')),
          const SizedBox(height: 10),
          TextField(
            controller: code,
            textCapitalization: TextCapitalization.characters,
            maxLength: 4,
            decoration: InputDecoration(labelText: 'Código curto (ex.: LF)', errorText: error, helperText: 'Aparece no identificador: LF-B2-07'),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () async {
              final n = name.text.trim();
              final c = LibraryStore.normalizeCode(code.text);
              if (n.isEmpty || c.isEmpty) {
                set(() => error = 'Informe nome e código');
                return;
              }
              final clash = store.snap.bookcases.any((b) => b.code == c && b.id != existing?.id);
              if (clash) {
                set(() => error = 'Código já usado por outra estante');
                return;
              }
              if (existing == null) {
                await store.createBookcase(n, c);
              } else {
                await store.updateBookcase(existing.id, n, c);
              }
              if (ctx.mounted) Navigator.pop(ctx, true);
            },
            child: const Text('Salvar'),
          ),
        ],
      ),
    ),
  );
  if (ok == true && context.mounted) toast(context, 'Estante salva.');
}

class BookcasePage extends StatelessWidget {
  final int bookcaseId;
  const BookcasePage({super.key, required this.bookcaseId});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final bc = s.bookcase(bookcaseId);
    if (bc == null) return const Scaffold(body: SizedBox());
    final shelves = s.shelves.where((x) => x.bookcaseId == bookcaseId).toList();
    return Scaffold(
      appBar: AppBar(
        title: Text('${bc.name} (${bc.code})'),
        actions: [
          PopupMenuButton<String>(
            onSelected: (v) async {
              if (v == 'edit') await _editBookcase(context, existing: bc);
              if (v == 'delete') {
                final n = s.locations.where((l) => s.shelf(l.shelfId)?.bookcaseId == bc.id).length;
                final ok = await confirmDialog(context, 'Excluir estante?',
                    'As prateleiras serão removidas e $n livro(s) ficarão sem localização (os livros não são apagados).', ok: 'Excluir');
                if (ok && context.mounted) {
                  await store.deleteBookcase(bc.id);
                  if (context.mounted) Navigator.pop(context);
                }
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'edit', child: Text('Editar estante')),
              PopupMenuItem(value: 'delete', child: Text('Excluir estante')),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addShelf(context, bc),
        icon: const Icon(Icons.add),
        label: const Text('Prateleira'),
      ),
      body: shelves.isEmpty
          ? const EmptyState(icon: Icons.table_rows_outlined, text: 'Nenhuma prateleira ainda.\nToque em “Prateleira” para criar A1, B2…')
          : ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 96), children: [
              for (final sh in shelves) _ShelfCard(shelf: sh, bookcase: bc),
            ]),
    );
  }

  Future<void> _addShelf(BuildContext context, BookcaseRow bc) async {
    final store = context.read<LibraryStore>();
    final c = TextEditingController();
    String? error;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Nova prateleira'),
          content: TextField(
            controller: c,
            autofocus: true,
            textCapitalization: TextCapitalization.characters,
            maxLength: 6,
            decoration: InputDecoration(labelText: 'Rótulo (ex.: A1, B2)', errorText: error),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            FilledButton(
              onPressed: () async {
                final l = LibraryStore.normalizeCode(c.text);
                if (l.isEmpty) {
                  set(() => error = 'Informe o rótulo');
                  return;
                }
                if (store.snap.shelves.any((x) => x.bookcaseId == bc.id && x.label == l)) {
                  set(() => error = 'Já existe nesta estante');
                  return;
                }
                await store.addShelf(bc.id, l);
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Criar'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ShelfCard extends StatelessWidget {
  final ShelfRow shelf;
  final BookcaseRow bookcase;
  const _ShelfCard({required this.shelf, required this.bookcase});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final locs = s.locations.where((l) => l.shelfId == shelf.id).toList()..sort((a, b) => a.position.compareTo(b.position));
    final p = context.pal;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            initiallyExpanded: locs.isNotEmpty,
            title: Text('Prateleira ${shelf.label}', style: const TextStyle(fontWeight: FontWeight.w800)),
            subtitle: Text('${locs.length} livro(s)'),
            trailing: PopupMenuButton<String>(
              onSelected: (v) => _action(context, v, locs),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'add', child: Text('Adicionar livro aqui')),
                PopupMenuItem(value: 'rename', child: Text('Renomear')),
                PopupMenuItem(value: 'transfer', child: Text('Transferir livros para outra prateleira')),
                PopupMenuItem(value: 'delete', child: Text('Excluir prateleira')),
              ],
            ),
            children: [
              if (locs.isEmpty)
                Padding(padding: const EdgeInsets.all(14), child: Text('Vazia.', style: TextStyle(color: p.muted)))
              else
                ReorderableListView(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  onReorder: (from, to) {
                    if (to > from) to--;
                    store.moveWithinShelf(locs[from].bookId, to + 1);
                  },
                  children: [
                    for (final l in locs)
                      ListTile(
                        key: ValueKey('loc-${l.bookId}'),
                        leading: CoverImage(s.book(l.bookId)!, width: 34),
                        title: Text(s.book(l.bookId)!.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Text(s.locationCode(l.bookId) ?? '', style: TextStyle(color: p.primary, fontWeight: FontWeight.w800)),
                        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => BookDetailPage(bookId: l.bookId))),
                        trailing: IconButton(
                          tooltip: 'Tirar da prateleira',
                          icon: const Icon(Icons.remove_circle_outline),
                          onPressed: () => store.removeLocation(l.bookId),
                        ),
                      ),
                  ],
                ),
              if (locs.length > 1)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text('Arraste para reordenar (as posições são renumeradas).', style: TextStyle(fontSize: 11, color: p.muted)),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _action(BuildContext context, String v, List<LocationRow> locs) async {
    final store = context.read<LibraryStore>();
    switch (v) {
      case 'add':
        final b = await pickBook(context, title: 'Adicionar à prateleira ${shelf.label}');
        if (b != null) await store.assignLocation(b.id, shelf.id);
      case 'rename':
        final c = TextEditingController(text: shelf.label);
        final r = await showDialog<String>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Renomear prateleira'),
            content: TextField(controller: c, autofocus: true, textCapitalization: TextCapitalization.characters, maxLength: 6),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
              FilledButton(onPressed: () => Navigator.pop(ctx, LibraryStore.normalizeCode(c.text)), child: const Text('Salvar')),
            ],
          ),
        );
        if (r != null && r.isNotEmpty && r != shelf.label) {
          final clash = store.snap.shelves.any((x) => x.bookcaseId == shelf.bookcaseId && x.label == r);
          if (clash) {
            if (context.mounted) toast(context, 'Já existe uma prateleira “$r” nesta estante.');
          } else {
            await store.renameShelf(shelf.id, r);
          }
        }
      case 'transfer':
        final others = store.snap.shelves.where((x) => x.id != shelf.id).toList();
        if (others.isEmpty || locs.isEmpty) {
          toast(context, locs.isEmpty ? 'Esta prateleira está vazia.' : 'Crie outra prateleira para transferir.');
          return;
        }
        final to = await showDialog<int>(
          context: context,
          builder: (ctx) => SimpleDialog(
            title: Text('Transferir ${locs.length} livro(s) para…'),
            children: [
              for (final o in others)
                SimpleDialogOption(onPressed: () => Navigator.pop(ctx, o.id), child: Text(shelfLabel(store.snap, o))),
            ],
          ),
        );
        if (to != null) {
          await store.transferShelf(shelf.id, to);
          if (context.mounted) toast(context, 'Livros transferidos.');
        }
      case 'delete':
        final ok = await confirmDialog(context, 'Excluir prateleira?',
            '${locs.length} livro(s) ficarão sem localização (não serão apagados).', ok: 'Excluir');
        if (ok) await store.deleteShelf(shelf.id);
    }
  }
}

