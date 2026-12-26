import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/prefs.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/undo.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/shelf_grid.dart';
import '../../domain/shelf_names.dart';
import '../../domain/snapshot.dart';
import '../scanner/scanner_page.dart';
import 'bookcase_builder.dart';

/// "Sala, prateleira B2".
String shelfName(Snapshot s, ShelfRow sh) => '${s.bookcase(sh.bookcaseId)?.name ?? '?'}, prateleira ${sh.label}';

/// Resultado do seletor: [shelfId] nulo = "sem lugar definido".
class ShelfPick {
  final int? shelfId;
  const ShelfPick(this.shelfId);
}

/// Escolhe uma prateleira (ou cria na hora). `null` = desistiu.
Future<ShelfPick?> showShelfPicker(
  BuildContext context, {
  int? current,
  String title = 'Onde este livro fica?',
  bool allowNone = false,
  Set<int> exclude = const {},
}) =>
    showSheet<ShelfPick>(
      context: context,
      builder: (_) => _ShelfPicker(current: current, title: title, allowNone: allowNone, exclude: exclude),
    );

class _ShelfPicker extends StatelessWidget {
  final int? current;
  final String title;
  final bool allowNone;
  final Set<int> exclude;
  const _ShelfPicker({required this.current, required this.title, required this.allowNone, required this.exclude});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final p = context.pal;
    final last = s.shelf(store.lastShelfId ?? -1);
    Widget chip(ShelfRow sh) {
      final n = s.locationsOn(sh.id).length;
      return ChoiceChip(
        selected: sh.id == current,
        label: n == 0 ? Text(sh.label) : CountLabel(sh.label, n),
        tooltip: '${shelfName(s, sh)}: $n ${n == 1 ? 'livro' : 'livros'}',
        onSelected: (_) => Navigator.pop(context, ShelfPick(sh.id)),
      );
    }

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .8),
      child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(20, 18, 20, 20), children: [
        Text(title, style: context.display(TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: p.text))),
        const SizedBox(height: 10),
        if (s.shelves.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Text(
              'Você ainda não montou suas estantes. Crie a primeira prateleira: cada livro ganha um código, '
              'como SA-A1-07 (Sala, prateleira A1, sétimo livro).',
              style: TextStyle(color: p.muted, height: 1.35),
            ),
          ),
        if (store.hasShelfLabels) ...[
          Align(
            alignment: Alignment.centerLeft,
            child: ActionChip(
              avatar: const Icon(Icons.qr_code_scanner, size: 18),
              label: const Text('Ler a etiqueta'),
              onPressed: () async {
                final sh = await readShelfLabel(context);
                if (sh == null || !context.mounted) return;
                if (exclude.contains(sh.id)) return toast(context, 'Essa é a própria ${shelfName(s, sh)}. Escolha outra.');
                Navigator.pop(context, ShelfPick(sh.id));
              },
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (last != null && last.id != current && !exclude.contains(last.id) && s.shelves.length > 4) ...[
          Text('Última usada', style: TextStyle(color: p.muted, fontSize: 13)),
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerLeft,
            child: ActionChip(
              avatar: const Icon(Icons.history, size: 18),
              label: Text(shelfName(s, last)),
              onPressed: () => Navigator.pop(context, ShelfPick(last.id)),
            ),
          ),
          const SizedBox(height: 12),
        ],
        for (final bc in s.bookcases) ...[
          Text(bc.name, style: TextStyle(fontWeight: FontWeight.w700, color: p.text)),
          const SizedBox(height: 4),
          _Shelves(
            grid: gridOf(s, bc.id),
            chip: (sh) => exclude.contains(sh.id) ? null : chip(sh),
            fresh: ActionChip(
              avatar: const Icon(Icons.add, size: 18),
              label: const Text('Nova'),
              tooltip: 'Nova prateleira em ${bc.name}',
              onPressed: () async {
                final id = await showNewShelf(context, bookcaseId: bc.id);
                if (id != null && context.mounted) Navigator.pop(context, ShelfPick(id));
              },
            ),
          ),
          const SizedBox(height: 14),
        ],
        OutlinedButton.icon(
          onPressed: () async {
            // Com mais de uma prateleira, falta dizer em qual: elas já estão aqui.
            final id = await showNewBookcase(context);
            if (id == null || !context.mounted) return;
            final made = store.snap.shelvesOf(id);
            if (made.length == 1) Navigator.pop(context, ShelfPick(made.single.id));
          },
          icon: const Icon(Icons.add),
          label: Text(s.bookcases.isEmpty ? 'Criar minha primeira estante' : 'Nova estante'),
        ),
        if (allowNone)
          TextButton(
            onPressed: () => Navigator.pop(context, const ShelfPick(null)),
            child: Text(current == null ? 'Deixar sem lugar' : 'Tirar da prateleira'),
          ),
      ]),
    );
  }
}

/// As prateleiras de uma estante na forma dela: colunas lado a lado.
class _Shelves extends StatelessWidget {
  final ShelfGrid grid;
  final Widget? Function(ShelfRow) chip;
  final Widget fresh;
  const _Shelves({required this.grid, required this.chip, required this.fresh});
  @override
  Widget build(BuildContext context) {
    // Uma coluna só não tem forma a mostrar.
    if (grid.columns.length < 2) return Wrap(spacing: 8, runSpacing: 4, children: [for (final sh in grid.ordered) ?chip(sh), fresh]);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Table(defaultColumnWidth: const IntrinsicColumnWidth(), children: [
          for (final r in grid.rows)
            TableRow(children: [
              for (final c in grid.columns)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Align(alignment: Alignment.centerLeft, widthFactor: 1, child: switch (grid.shelf(c, r)) { final sh? => chip(sh), null => null } ?? const SizedBox(height: 48)),
                ),
            ]),
        ]),
      ),
      Wrap(spacing: 8, runSpacing: 4, children: [for (final sh in grid.others) ?chip(sh), fresh]),
    ]);
  }
}

/// Cria uma prateleira em [bookcaseId]. Devolve o id dela.
Future<int?> showNewShelf(BuildContext context, {required int bookcaseId}) =>
    showDialog<int>(context: context, builder: (_) => _NewShelfDialog(bookcaseId: bookcaseId));

class _NewShelfDialog extends StatefulWidget {
  final int bookcaseId;
  const _NewShelfDialog({required this.bookcaseId});
  @override
  State<_NewShelfDialog> createState() => _NewShelfDialogState();
}

class _NewShelfDialogState extends State<_NewShelfDialog> {
  late final LibraryStore _store = context.read<LibraryStore>();
  late final _label = TextEditingController(text: _suggest());
  bool _busy = false;
  String? _error;

  String _suggest() {
    final g = gridOf(_store.snap, widget.bookcaseId);
    return g.isEmpty && g.others.isEmpty ? 'A1' : nextShelfLabel([for (final x in g.ordered) x.label]);
  }

  @override
  void dispose() {
    _label.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final s = _store.snap;
    final label = LibraryStore.normalizeCode(_label.text);
    setState(() => _error = label.isEmpty
        ? 'Informe o rótulo'
        : s.shelvesOf(widget.bookcaseId).any((x) => x.label == label)
        ? 'Já existe nesta estante'
        : null);
    if (_error != null || _busy) return;
    _busy = true;
    final id = await _store.addShelf(widget.bookcaseId, label, up: gridOf(s, widget.bookcaseId).up);
    await _store.reload();
    if (mounted) Navigator.pop(context, id);
  }

  @override
  Widget build(BuildContext context) {
    final bc = _store.snap.bookcase(widget.bookcaseId);
    final label = LibraryStore.normalizeCode(_label.text);
    return AlertDialog(
      title: Text('Nova prateleira em ${bc?.name ?? ''}'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TextField(
            controller: _label,
            autofocus: true,
            textCapitalization: TextCapitalization.characters,
            decoration: InputDecoration(labelText: 'Rótulo', errorText: _error),
            onChanged: (_) => setState(() => _error = null),
            onSubmitted: (_) => _save(),
          ),
          const SizedBox(height: 12),
          Text(
            '${label.isEmpty ? 'A letra é a coluna, e o número, a fileira' : spotText(label) == null ? 'Um nome próprio, fora das colunas' : toSentence(spotText(label)!)}. '
            'O primeiro livro será ${formatLocationCode(bc?.code ?? '··', label.isEmpty ? '·' : label, 1)}.',
            style: TextStyle(color: context.pal.muted, fontSize: 13, height: 1.35),
          ),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(onPressed: _save, child: const Text('Criar')),
      ],
    );
  }
}

/// Define, muda ou tira o lugar de um livro, com desfazer.
Future<void> editBookLocation(BuildContext context, int bookId) async {
  final store = context.read<LibraryStore>();
  final messenger = ScaffoldMessenger.of(context);
  final before = store.snap.locationOf(bookId);
  final pick = await showShelfPicker(context, current: before?.shelfId, allowNone: before != null);
  if (pick == null) return;
  if (pick.shelfId == null) {
    await store.removeLocation(bookId);
  } else {
    if (pick.shelfId == before?.shelfId) return;
    await store.assignLocation(bookId, pick.shelfId!);
    await store.setLastShelfId(pick.shelfId!);
  }
  await store.reload();
  final code = store.snap.locationCode(bookId);
  undoSnack(messenger, code == null ? 'Livro sem lugar definido.' : 'Agora fica em $code.', () async {
    if (before == null) {
      await store.removeLocation(bookId);
    } else {
      await store.assignLocation(bookId, before.shelfId, position: before.position);
    }
  });
}
