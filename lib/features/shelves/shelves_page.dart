import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/undo.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/library_query.dart';
import '../../domain/snapshot.dart';
import '../books/book_list_page.dart';
import 'labels_page.dart';
import 'locator_page.dart';
import 'shelf_page.dart';
import 'shelf_picker.dart';
import 'spines.dart';

export 'shelf_picker.dart' show editBookLocation;

void _open(BuildContext c, Widget page) => Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => page));

/// As estantes da casa, cada uma desenhada com os livros que tem.
class ShelvesPage extends StatelessWidget {
  const ShelvesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final p = context.pal;
    final loose = const BookFilter(unplaced: true).apply(s);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Estantes'),
        actions: [
          IconButton(
            tooltip: 'Localizador',
            icon: const Icon(Icons.search),
            onPressed: () => _open(context, const LocatorPage(autofocus: true)),
          ),
          if (s.shelves.isNotEmpty)
            PopupMenuButton<int>(
              tooltip: 'Mais opções das estantes',
              onSelected: (v) => v == 0
                  ? _open(context, const LabelsPage())
                  : _reorder(
                      context,
                      title: 'Ordem das estantes',
                      items: [for (final b in s.bookcases) (b.id, b.name, b.code)],
                      onDone: context.read<LibraryStore>().reorderBookcases,
                    ),
              itemBuilder: (_) => [
                const PopupMenuItem(value: 0, child: Text('Imprimir etiquetas')),
                if (s.bookcases.length > 1) const PopupMenuItem(value: 1, child: Text('Mudar a ordem')),
              ],
            ),
        ],
      ),
      floatingActionButton: s.bookcases.isEmpty
          ? null
          : FloatingActionButton.extended(
              onPressed: () => showNewShelf(context),
              icon: const Icon(Icons.add),
              label: const Text('Nova estante'),
            ),
      body: s.bookcases.isEmpty
          ? _FirstBookcase(books: s.books.length)
          : ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 100), children: [
              if (loose.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: SoftCard(
                    padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                    child: Row(children: [
                      Expanded(
                        child: Text('${plural(loose.length, 'livro ainda sem lugar', 'livros ainda sem lugar')}',
                            style: TextStyle(color: p.text)),
                      ),
                      TextButton(
                        onPressed: () => _open(context, const BookListPage(filter: BookFilter(unplaced: true), title: 'Sem lugar')),
                        child: const Text('Ver'),
                      ),
                    ]),
                  ),
                ),
              for (final bc in s.bookcases)
                Padding(padding: const EdgeInsets.only(bottom: 18), child: _CaseCard(bookcase: bc)),
            ]),
    );
  }
}

/// Nenhuma estante ainda: explica o código e começa pela primeira.
class _FirstBookcase extends StatelessWidget {
  final int books;
  const _FirstBookcase({required this.books});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return ListView(padding: const EdgeInsets.all(24), children: [
      const SizedBox(height: 16),
      Text('Cada livro com endereço', style: context.display(TextStyle(fontSize: 26, height: 1.15, fontWeight: FontWeight.w600, color: p.text))),
      const SizedBox(height: 10),
      Text(
        'Crie uma estante e as prateleiras dela. Cada livro ganha um código com a estante, a prateleira e a posição, '
        'e o Localizador mostra exatamente onde ele está.',
        style: TextStyle(color: p.text, height: 1.45),
      ),
      const SizedBox(height: 24),
      SoftCard(
        padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 12),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(children: [
            for (final (i, (code, what)) in const [('LF', 'estante'), ('B2', 'prateleira'), ('07', 'sétimo livro')].indexed) ...[
              if (i > 0)
                Padding(
                  padding: const EdgeInsets.only(left: 8, right: 8, bottom: 22),
                  child: Text('-', style: TextStyle(fontSize: 34, color: p.muted)),
                ),
              Column(children: [
                Text(code, style: context.display(TextStyle(fontSize: 38, fontWeight: FontWeight.w600, color: p.text, height: 1.2))),
                Text(what, style: TextStyle(color: p.muted)),
              ]),
            ],
          ]),
        ),
      ),
      const SizedBox(height: 24),
      FilledButton.icon(
        onPressed: () => showNewShelf(context),
        icon: const Icon(Icons.add),
        label: const Text('Criar minha primeira estante'),
      ),
    ]);
  }
}

class _CaseCard extends StatelessWidget {
  final BookcaseRow bookcase;
  const _CaseCard({required this.bookcase});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final p = context.pal;
    final shelves = s.shelvesOf(bookcase.id);
    final n = shelves.fold<int>(0, (a, x) => a + s.locationsOn(x.id).length);
    return Semantics(
      button: true,
      label: '${bookcase.name}, ${plural(n, 'livro', 'livros')}',
      child: InkWell(
        onTap: () => _open(context, BookcasePage(bookcaseId: bookcase.id)),
        borderRadius: BorderRadius.circular(8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(bookcase.name,
                      style: context.display(TextStyle(fontSize: 21, fontWeight: FontWeight.w600, color: p.text, height: 1.2))),
                  Text('${plural(n, 'livro', 'livros')} em ${plural(shelves.length, 'prateleira', 'prateleiras')}',
                      style: TextStyle(color: p.muted)),
                ]),
              ),
              CodePlate(bookcase.code, size: 14),
            ]),
          ),
          BookcaseFrame(children: [
            for (final sh in shelves.take(5)) IgnorePointer(child: ShelfStrip(shelfId: sh.id, height: 56, plate: false)),
            if (shelves.isEmpty)
              Padding(
                padding: const EdgeInsets.all(18),
                child: Text('Nenhuma prateleira ainda', textAlign: TextAlign.center, style: TextStyle(color: p.muted)),
              ),
            if (shelves.length > 5)
              Padding(
                padding: const EdgeInsets.all(8),
                child: Text('e mais ${plural(shelves.length - 5, 'prateleira', 'prateleiras')}',
                    textAlign: TextAlign.center, style: TextStyle(color: p.muted, fontSize: 13)),
              ),
          ]),
        ]),
      ),
    );
  }
}

/// O móvel: laterais e topo de madeira, fundo na sombra.
class BookcaseFrame extends StatelessWidget {
  final List<Widget> children;
  const BookcaseFrame({super.key, required this.children});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final wood = woodOf(p);
    return Container(
      padding: const EdgeInsets.fromLTRB(9, 9, 9, 0),
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(6), bottom: Radius.circular(3)),
        gradient: LinearGradient(colors: [
          Color.lerp(wood, Colors.white, .12)!,
          wood,
          wood,
          Color.lerp(wood, Colors.black, .18)!,
        ], stops: const [0, .03, .97, 1]),
        boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 10, offset: Offset(0, 5))],
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Color.lerp(p.card, wood, p.dark ? .16 : .3),
          boxShadow: const [],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      ),
    );
  }
}

/// Plaquinha de latão com um código.
class CodePlate extends StatelessWidget {
  final String code;
  final double size;
  const CodePlate(this.code, {super.key, this.size = 13});
  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.symmetric(horizontal: size * .7, vertical: size * .28),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(3),
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFEFD596), Color(0xFFD3AE5E)]),
          border: Border.all(color: const Color(0xFFB08A3C), width: .8),
        ),
        child: Text(code,
            style: TextStyle(fontSize: size, height: 1.15, letterSpacing: .4, fontWeight: FontWeight.w800, color: const Color(0xFF3B2A17))),
      );
}

/// Uma estante: as prateleiras de cima a baixo, com as lombadas legíveis.
class BookcasePage extends StatelessWidget {
  final int bookcaseId;
  const BookcasePage({super.key, required this.bookcaseId});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final bc = s.bookcase(bookcaseId);
    if (bc == null) return const Scaffold(body: SizedBox());
    final shelves = s.shelvesOf(bookcaseId);
    final n = shelves.fold<int>(0, (a, x) => a + s.locationsOn(x.id).length);
    return Scaffold(
      appBar: AppBar(
        title: Text(bc.name),
        actions: [
          Center(child: CodePlate(bc.code)),
          PopupMenuButton<String>(
            tooltip: 'Mais opções da estante',
            onSelected: (v) => switch (v) {
              'edit' => editBookcase(context, bc),
              'labels' => _open(context, LabelsPage(shelves: {for (final x in shelves) x.id})),
              'order' => _reorder(
                  context,
                  title: 'Ordem das prateleiras',
                  hint: 'De cima para baixo, como na estante.',
                  items: [
                    for (final x in shelves) (x.id, 'Prateleira ${x.label}', plural(s.locationsOn(x.id).length, 'livro', 'livros')),
                  ],
                  onDone: store.reorderShelves,
                ),
              _ => _delete(context, bc, n),
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'edit', child: Text('Nome e sigla')),
              if (shelves.isNotEmpty) const PopupMenuItem(value: 'labels', child: Text('Imprimir etiquetas')),
              if (shelves.length > 1) const PopupMenuItem(value: 'order', child: Text('Ordem das prateleiras')),
              const PopupMenuItem(value: 'delete', child: Text('Excluir estante')),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showNewShelf(context, bookcaseId: bc.id),
        icon: const Icon(Icons.add),
        label: const Text('Prateleira'),
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(12, 14, 12, 100), children: [
        BookcaseFrame(children: [
          if (shelves.isEmpty)
            Padding(
              padding: const EdgeInsets.all(28),
              child: Text('Nenhuma prateleira ainda. Crie a primeira no botão abaixo.',
                  textAlign: TextAlign.center, style: TextStyle(color: context.pal.text)),
            ),
          for (final sh in shelves) ...[
            ShelfStrip(
              shelfId: sh.id,
              height: 122,
              plate: false,
              onTap: (b) => showShelfBook(context, b.id),
              onAdd: () => putBooksOn(context, sh.id),
            ),
            _ShelfEdge(shelf: sh, count: s.locationsOn(sh.id).length),
          ],
        ]),
      ]),
    );
  }

  Future<void> _delete(BuildContext context, BookcaseRow bc, int n) async {
    final store = context.read<LibraryStore>();
    final messenger = ScaffoldMessenger.of(context);
    if (n > 0 &&
        !await confirmDialog(context, 'Excluir ${bc.name}?',
            '${plural(n, 'livro ficará', 'livros ficarão')} sem lugar definido. Os livros continuam na biblioteca.',
            ok: 'Excluir')) {
      return;
    }
    if (!context.mounted) return;
    Navigator.pop(context);
    final undo = await store.deleteBookcase(bc.id);
    undoSnack(messenger, '${bc.name} excluída.', undo);
  }
}

/// A frente da tábua: diz qual é a prateleira e leva a ela.
class _ShelfEdge extends StatelessWidget {
  final ShelfRow shelf;
  final int count;
  const _ShelfEdge({required this.shelf, required this.count});
  @override
  Widget build(BuildContext context) {
    final wood = Color.lerp(woodOf(context.pal), Colors.black, .22)!;
    return Material(
      color: wood,
      child: InkWell(
        onTap: () => _open(context, ShelfPage(shelfId: shelf.id)),
        child: Semantics(
          button: true,
          label: 'Prateleira ${shelf.label}, ${plural(count, 'livro', 'livros')}',
          excludeSemantics: true,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Row(children: [
              CodePlate(shelf.label),
              const SizedBox(width: 12),
              Expanded(child: Text(count == 0 ? 'Vazia' : plural(count, 'livro', 'livros'), style: const TextStyle(color: Colors.white))),
              const Text('Arrumar', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
              const Icon(Icons.chevron_right, color: Colors.white, size: 20),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Nome e sigla de uma estante existente.
Future<void> editBookcase(BuildContext context, BookcaseRow bc) async {
  final store = context.read<LibraryStore>();
  final name = TextEditingController(text: bc.name);
  final code = TextEditingController(text: bc.code);
  String? nameError, codeError;
  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => AlertDialog(
        title: const Text('Nome e sigla'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
              controller: name,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(labelText: 'Nome', errorText: nameError)),
          const SizedBox(height: 10),
          TextField(
            controller: code,
            textCapitalization: TextCapitalization.characters,
            decoration: InputDecoration(
                labelText: 'Sigla', errorText: codeError, helperText: 'O código de todos os livros dela muda junto', helperMaxLines: 2),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () async {
              final n = name.text.trim();
              final c = LibraryStore.normalizeCode(code.text);
              set(() {
                nameError = n.isEmpty ? 'Dê um nome à estante' : null;
                codeError = c.isEmpty
                    ? 'Informe a sigla'
                    : (store.snap.bookcases.any((b) => b.code == c && b.id != bc.id) ? 'Sigla já usada' : null);
              });
              if (nameError != null || codeError != null) return;
              await store.updateBookcase(bc.id, n, c);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Salvar'),
          ),
        ],
      ),
    ),
  );
}

/// Reordena uma lista curta arrastando; grava ao confirmar.
Future<void> _reorder(
  BuildContext context, {
  required String title,
  String? hint,
  required List<(int, String, String)> items,
  required Future<void> Function(List<int>) onDone,
}) async {
  final order = [...items];
  final ok = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 4),
            child: Text(title, style: ctx.display(TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: ctx.pal.text))),
          ),
          if (hint != null)
            Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 4), child: Text(hint, style: TextStyle(color: ctx.pal.muted))),
          Flexible(
            child: ReorderableListView(
              shrinkWrap: true,
              buildDefaultDragHandles: false,
              onReorder: (a, b) => set(() {
                final x = order.removeAt(a);
                order.insert(b > a ? b - 1 : b, x);
              }),
              children: [
                for (final (i, (id, name, sub)) in order.indexed)
                  ListTile(
                    key: ValueKey(id),
                    title: Text(name),
                    subtitle: Text(sub),
                    trailing: ReorderableDragStartListener(
                        index: i, child: const Padding(padding: EdgeInsets.all(12), child: Icon(Icons.drag_handle))),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Salvar esta ordem')),
          ),
        ]),
      ),
    ),
  );
  if (ok == true) await onDone([for (final x in order) x.$1]);
}

/// Situação do livro na prateleira ("emprestado", "lendo"), se importar para
/// quem o procura com os olhos.
String? shelfNote(Snapshot s, BookRow b) {
  final loan = s.openLoan(b.id);
  if (loan != null) return 'com ${loan.person}';
  return s.statusOf(b) == BookStatus.reading ? 'em leitura' : null;
}
