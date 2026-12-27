import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/book_tint.dart';
import '../../core/cloth.dart';
import '../../core/prefs.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/undo.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/shelf_order.dart';
import '../../domain/shelf_pose.dart';
import '../books/book_detail_page.dart';
import '../books/book_picker.dart';
import '../books/loan_sheet.dart';
import '../scanner/shelf_scan.dart';
import '../scanner/shelf_scan_page.dart';
import 'labels_page.dart';
import 'pose_sheet.dart';
import 'shelf_picker.dart';
import 'shelves_page.dart' show CodePlate, shelfNote;
import 'spine_color.dart';
import 'spines.dart';

/// Uma prateleira: vê-la, arrumá-la, encher e esvaziar.
class ShelfPage extends StatefulWidget {
  final int shelfId;
  const ShelfPage({super.key, required this.shelfId});
  @override
  State<ShelfPage> createState() => _ShelfPageState();
}

class _ShelfPageState extends State<ShelfPage> {
  int get shelfId => widget.shelfId;

  /// Modo de mover: os livros saem do lugar logo ao toque.
  bool _moving = false;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final sh = s.shelf(shelfId);
    if (sh == null) return const Scaffold(body: SizedBox());
    final books = s.booksOnShelf(shelfId);
    final p = context.pal;
    final lying = s.hasLying(shelfId);
    return Scaffold(
      appBar: ClothBar(
        title: Text(shelfName(s, sh)),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Mais opções da prateleira',
            onSelected: (v) => _menu(context, v, sh, books),
            itemBuilder: (_) => [
              if (books.isNotEmpty) const PopupMenuItem(value: 'poses', child: Text('Livros deitados (H e HV)')),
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
              drag: _moving ? BookDrag.ready : BookDrag.hold,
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
              if (books.length > 1)
                FilterChip(
                    avatar: _moving ? null : const Icon(Icons.open_with, size: 18),
                    label: const Text('Mover'),
                    selected: _moving,
                    onSelected: (v) => setState(() => _moving = v)),
            ]),
          ),
        ),
        if (books.length > 1)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 2, 20, 6),
              child: Text(_moving ? 'Toque num livro da fileira e leve-o até o lugar.' : 'Segure um livro da fileira para movê-lo, ou arraste pela alça da lista.', style: TextStyle(color: p.muted, fontSize: 13)),
            ),
          ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(16, 4, 16, bottomGap(context, 40)),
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
                        width: lying ? 48 : 26,
                        child: Text(lying ? s.spotName(b.id) ?? '' : '${i + 1}', style: context.display(TextStyle(fontSize: lying ? 15 : 17, color: p.muted, fontWeight: FontWeight.w600))),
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
    final by = await showSheet<ShelfOrder>(
      context: context,
      builder: (ctx) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 2),
            child: Text('Arrumar por', style: ctx.display(TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: ctx.pal.text))),
          ),
          for (final o in ShelfOrder.values)
            if (!ShelfOrder.byColor.contains(o)) ListTile(title: Text(o.label), subtitle: Text(o.detail), onTap: () => Navigator.pop(ctx, o)),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 2),
            child: Text('Cor da lombada', style: Theme.of(ctx).textTheme.bodyLarge),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(spacing: 8, runSpacing: 2, children: [
              for (final o in ShelfOrder.byColor) ActionChip(label: Text(o.label), tooltip: o.detail, onPressed: () => Navigator.pop(ctx, o)),
            ]),
          ),
          const SizedBox(height: 8),
        ]),
      ),
    );
    if (by == null) return;
    final before = [for (final b in books) b.id];
    // Quem está deitado fica onde está; arrumam-se os que estão em pé.
    final s = store.snap;
    bool stands(BookRow b) => Pose.of(s.locationOf(b.id)?.pose) == Pose.v;
    final all = books.every((b) => !stands(b));
    final sorted = arrangeShelf(s, [for (final b in books) if (all || stands(b)) b], by, spine: (b) => spineOf(b).toARGB32()).iterator;
    final after = [for (final b in books) if (all || stands(b)) (sorted..moveNext()).current.id else b.id];
    await store.applyShelfOrder(shelfId, after);
    undoSnack(messenger, 'Prateleira arrumada: ${by.label.toLowerCase()}.', () => store.applyShelfOrder(shelfId, before));
  }

  Future<void> _menu(BuildContext context, String v, ShelfRow sh, List<BookRow> books) async {
    final store = context.read<LibraryStore>();
    final messenger = ScaffoldMessenger.of(context);
    final ids = [for (final b in books) b.id];
    final n = plural(ids.length, 'livro', 'livros');
    switch (v) {
      case 'poses':
        await showPoses(context, sh.id);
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
                'Só a prateleira sai. ${ids.length == 1 ? 'O livro dela continua' : 'Os ${ids.length} livros dela continuam'} na biblioteca, com leituras, notas e tudo o mais, sem lugar até você escolher outro.',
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
    where: (b) => !here.contains(b.id) && !s.onlyWished(b),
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
Future<void> showShelfBook(BuildContext context, int bookId) => showSheet<void>(
      context: context,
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
              const SizedBox(height: 10),
              BookSpineColor(bookId),
              const SizedBox(height: 10),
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
