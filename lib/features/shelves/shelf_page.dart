import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/prefs.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/undo.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/shelf_order.dart';
import '../../domain/snapshot.dart';
import '../books/book_detail_page.dart';
import '../books/book_picker.dart';
import '../books/loan_sheet.dart';
import '../scanner/shelf_scan.dart';
import '../scanner/shelf_scan_page.dart';
import 'labels_page.dart';
import 'shelf_picker.dart';
import 'shelves_page.dart' show CodePlate, shelfNote;
import 'spines.dart';

/// Uma prateleira: vê-la, arrumá-la, encher e esvaziar.
class ShelfPage extends StatelessWidget {
  final int shelfId;
  const ShelfPage({super.key, required this.shelfId});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final sh = s.shelf(shelfId);
    if (sh == null) return const Scaffold(body: SizedBox());
    final books = s.booksOnShelf(shelfId);
    final p = context.pal;
    return Scaffold(
      appBar: AppBar(
        title: Text(shelfName(s, sh)),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Mais opções da prateleira',
            onSelected: (v) => _menu(context, v, sh, books),
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'rename', child: Text('Mudar o rótulo')),
              const PopupMenuItem(value: 'label', child: Text('Imprimir a etiqueta')),
              if (books.isNotEmpty) const PopupMenuItem(value: 'transfer', child: Text('Passar todos para outra')),
              if (books.isNotEmpty) const PopupMenuItem(value: 'empty', child: Text('Esvaziar')),
              const PopupMenuItem(value: 'delete', child: Text('Excluir prateleira')),
            ],
          ),
        ],
      ),
      body: CustomScrollView(slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 18, 12, 0),
            child: ShelfStrip(
              shelfId: shelfId,
              height: 150,
              onTap: (b) => showShelfBook(context, b.id),
              onAdd: () => putBooksOn(context, shelfId),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
            child: Wrap(spacing: 8, runSpacing: 4, children: [
              ActionChip(
                  avatar: const Icon(Icons.qr_code_scanner, size: 18),
                  label: Text(switch (ShelfScan.pendingIn(store, shelfId)) {
                    0 => 'Ler com a câmera',
                    final n => 'Continuar a leitura ($n)',
                  }),
                  onPressed: () => scanShelf(context, shelfId: shelfId)),
              ActionChip(
                  avatar: const Icon(Icons.add, size: 18), label: const Text('Pôr livros'), onPressed: () => putBooksOn(context, shelfId)),
              if (books.length > 1)
                ActionChip(
                    avatar: const Icon(Icons.auto_fix_high, size: 18),
                    label: const Text('Arrumar por…'),
                    onPressed: () => _arrange(context, books)),
            ]),
          ),
        ),
        if (books.length > 1)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 2, 20, 6),
              child: Text('Arraste pela alça para deixar na ordem da estante.', style: TextStyle(color: p.muted, fontSize: 13)),
            ),
          ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
          sliver: SliverReorderableList(
            itemCount: books.length,
            onReorder: (from, to) => store.moveWithinShelf(books[from].id, (to > from ? to - 1 : to) + 1),
            itemBuilder: (_, i) {
              final b = books[i];
              final note = shelfNote(s, b);
              return Material(
                key: ValueKey(b.id),
                color: p.card,
                borderRadius: BorderRadius.vertical(top: Radius.circular(i == 0 ? 18 : 0), bottom: Radius.circular(i == books.length - 1 ? 18 : 0)),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => showShelfBook(context, b.id),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 7, 2, 7),
                    child: Row(children: [
                      SizedBox(
                        width: 26,
                        child: Text('${i + 1}', style: context.display(TextStyle(fontSize: 17, color: p.muted, fontWeight: FontWeight.w600))),
                      ),
                      CoverImage(b, width: 34, radius: 4),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(b.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.text, fontWeight: FontWeight.w600)),
                          Text([s.authorsOf(b).take(2).join(', '), ?note].where((x) => x.isNotEmpty).join(', '),
                              maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.muted, fontSize: 13)),
                        ]),
                      ),
                      ReorderableDragStartListener(
                        index: i,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          child: Icon(Icons.drag_handle, color: p.muted, semanticLabel: 'Arrastar ${b.title}'),
                        ),
                      ),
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

  Future<void> _arrange(BuildContext context, List<BookRow> books) async {
    final store = context.read<LibraryStore>();
    final messenger = ScaffoldMessenger.of(context);
    final by = await showModalBottomSheet<ShelfOrder>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 2),
            child: Text('Arrumar por', style: ctx.display(TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: ctx.pal.text))),
          ),
          for (final o in ShelfOrder.values) ListTile(title: Text(o.label), subtitle: Text(o.detail), onTap: () => Navigator.pop(ctx, o)),
          const SizedBox(height: 8),
        ]),
      ),
    );
    if (by == null) return;
    final before = [for (final b in books) b.id];
    final after = [for (final b in arrangeShelf(store.snap, books, by)) b.id];
    await store.applyShelfOrder(shelfId, after);
    undoSnack(messenger, 'Prateleira arrumada: ${by.label.toLowerCase()}.', () => store.applyShelfOrder(shelfId, before));
  }

  Future<void> _menu(BuildContext context, String v, ShelfRow sh, List<BookRow> books) async {
    final store = context.read<LibraryStore>();
    final messenger = ScaffoldMessenger.of(context);
    final ids = [for (final b in books) b.id];
    final n = plural(ids.length, 'livro', 'livros');
    switch (v) {
      case 'rename':
        final r = await askText(context, 'Rótulo da prateleira', initial: sh.label, label: 'Rótulo', ok: 'Salvar');
        final label = r == null ? '' : LibraryStore.normalizeCode(r);
        if (label.isEmpty || label == sh.label) return;
        if (store.snap.shelvesOf(sh.bookcaseId).any((x) => x.label == label)) {
          if (context.mounted) toast(context, 'Esta estante já tem uma prateleira $label.');
          return;
        }
        await store.renameShelf(sh.id, label);
      case 'label':
        await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => LabelsPage(shelves: {sh.id})));
      case 'transfer':
        final to = await showShelfPicker(context, title: 'Passar $n para onde?', exclude: {sh.id});
        if (to?.shelfId == null) return;
        final undo = await store.undoableAll(ids, () => store.transferShelf(sh.id, to!.shelfId!));
        undoSnack(messenger, '$n em ${shelfName(store.snap, store.snap.shelf(to!.shelfId!)!)}.', () async {
          await undo();
          await store.applyShelfOrder(sh.id, ids);
        });
      case 'empty':
        final undo = await store.undoableAll(ids, () => store.applyShelfOrder(sh.id, const [], remove: ids.toSet()));
        undoSnack(messenger, '$n sem lugar definido.', () async {
          await undo();
          await store.applyShelfOrder(sh.id, ids);
        });
      case 'delete':
        if (ids.isNotEmpty &&
            !await confirmDialog(context, 'Excluir a prateleira ${sh.label}?',
                '${plural(ids.length, 'livro ficará', 'livros ficarão')} sem lugar definido. Os livros continuam na biblioteca.',
                ok: 'Excluir')) {
          return;
        }
        if (!context.mounted) return;
        Navigator.pop(context);
        final undo = await store.deleteShelf(sh.id);
        undoSnack(messenger, 'Prateleira ${sh.label} excluída.', undo);
    }
  }
}

/// Escolhe vários livros e os põe no fim da prateleira, na ordem escolhida.
Future<void> putBooksOn(BuildContext context, int shelfId) async {
  final store = context.read<LibraryStore>();
  final messenger = ScaffoldMessenger.of(context);
  final s = store.snap;
  final sh = s.shelf(shelfId);
  if (sh == null) return;
  final here = {for (final b in s.booksOnShelf(shelfId)) b.id};
  final ids = await pickBooks(
    context,
    title: 'Pôr em ${shelfName(s, sh)}',
    hint: 'Toque na ordem em que estão na prateleira, da esquerda para a direita.',
    ok: (n) => 'Pôr ${plural(n, 'livro', 'livros')}',
    where: (b) => !here.contains(b.id) && s.statusOf(b) != BookStatus.wishlist,
    first: (b) => s.locationOf(b.id) == null,
    firstLabel: 'Sem lugar',
    otherLabel: 'Já em outra prateleira',
  );
  if (ids == null || ids.isEmpty) return;
  final undo = await store.undoableAll(ids, () async {
    for (final id in ids) {
      await store.assignLocation(id, shelfId);
    }
  });
  await store.setLastShelfId(shelfId);
  undoSnack(messenger, '${plural(ids.length, 'livro', 'livros')} em ${shelfName(s, sh)}.', undo);
}

/// Espiada num livro da prateleira, com o que se faz com ele em pé diante dela.
Future<void> showShelfBook(BuildContext context, int bookId) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) {
        final store = ctx.watch<LibraryStore>();
        final s = store.snap;
        final b = s.book(bookId);
        if (b == null) return const SizedBox(height: 40);
        final p = ctx.pal;
        final code = s.locationCode(bookId);
        final near = shelfNeighbors(s, bookId);
        final note = shelfNote(s, b);
        final loan = s.openLoan(bookId);
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                CoverImage(b, width: 84, radius: 6),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(b.title,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: ctx.display(TextStyle(fontSize: 19, height: 1.2, fontWeight: FontWeight.w600, color: p.text))),
                    if (s.authorsOf(b).isNotEmpty) Text(s.authorsOf(b).join(', '), style: TextStyle(color: p.muted)),
                    const SizedBox(height: 10),
                    if (code != null) CodePlate(code, size: 16),
                    if (near != null || note != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(toSentence([?near, ?note].join('; ')), style: TextStyle(color: p.muted, fontSize: 13, height: 1.35)),
                      ),
                  ]),
                ),
              ]),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => BookDetailPage(bookId: bookId)));
                },
                child: const Text('Abrir o livro'),
              ),
              OverflowBar(alignment: MainAxisAlignment.spaceBetween, overflowAlignment: OverflowBarAlignment.center, children: [
                TextButton(
                  onPressed: () {
                    Navigator.pop(ctx);
                    editBookLocation(context, bookId);
                  },
                  child: Text(code == null ? 'Escolher o lugar' : 'Mudar de lugar'),
                ),
                TextButton(
                  onPressed: () {
                    Navigator.pop(ctx);
                    loan == null ? lendBook(context, bookId) : bookReturned(context, loan);
                  },
                  child: Text(loan == null ? 'Emprestar' : 'Voltou'),
                ),
              ]),
            ]),
          ),
        );
      },
    );

/// Primeira letra maiúscula.
