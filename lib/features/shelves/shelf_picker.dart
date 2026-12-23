import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/prefs.dart';
import '../../core/theme.dart';
import '../../core/undo.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/shelf_names.dart';
import '../../domain/snapshot.dart';
import '../scanner/scanner_page.dart';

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
    showModalBottomSheet<ShelfPick>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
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
              'como SA-1-07 (Sala, prateleira 1, sétimo livro).',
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
          Wrap(spacing: 8, runSpacing: 4, children: [
            for (final sh in s.shelvesOf(bc.id))
              if (!exclude.contains(sh.id)) chip(sh),
            ActionChip(
              avatar: const Icon(Icons.add, size: 18),
              label: const Text('Nova'),
              tooltip: 'Nova prateleira em ${bc.name}',
              onPressed: () async {
                final id = await showNewShelf(context, bookcaseId: bc.id);
                if (id != null && context.mounted) Navigator.pop(context, ShelfPick(id));
              },
            ),
          ]),
          const SizedBox(height: 14),
        ],
        OutlinedButton.icon(
          onPressed: () async {
            final id = await showNewShelf(context);
            if (id != null && context.mounted) Navigator.pop(context, ShelfPick(id));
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

/// Cria uma prateleira em [bookcaseId] (ou uma estante nova com a primeira
/// prateleira). Devolve o id da prateleira.
Future<int?> showNewShelf(BuildContext context, {int? bookcaseId}) =>
    showDialog<int>(context: context, builder: (_) => _NewShelfDialog(bookcaseId: bookcaseId));

class _NewShelfDialog extends StatefulWidget {
  final int? bookcaseId;
  const _NewShelfDialog({required this.bookcaseId});
  @override
  State<_NewShelfDialog> createState() => _NewShelfDialogState();
}

class _NewShelfDialogState extends State<_NewShelfDialog> {
  final _name = TextEditingController();
  final _code = TextEditingController();
  late final TextEditingController _label;
  bool _codeTouched = false;
  bool _busy = false;
  String? _nameError, _codeError, _labelError;

  LibraryStore get _store => context.read<LibraryStore>();
  bool get _newCase => widget.bookcaseId == null;

  @override
  void initState() {
    super.initState();
    final s = _store.snap;
    _label = TextEditingController(
        text: _newCase ? '1' : nextShelfLabel([for (final x in s.shelvesOf(widget.bookcaseId!)) x.label]));
  }

  @override
  void dispose() {
    _name.dispose();
    _code.dispose();
    _label.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final s = _store.snap;
    final name = _name.text.trim();
    final code = LibraryStore.normalizeCode(_code.text);
    final label = LibraryStore.normalizeCode(_label.text);
    setState(() {
      _nameError = _newCase && name.isEmpty ? 'Dê um nome à estante' : null;
      _codeError = !_newCase
          ? null
          : code.isEmpty
              ? 'Informe a sigla'
              : (s.bookcases.any((b) => b.code == code) ? 'Sigla já usada' : null);
      _labelError = label.isEmpty
          ? 'Informe o rótulo'
          : (!_newCase && s.shelvesOf(widget.bookcaseId!).any((x) => x.label == label) ? 'Já existe nesta estante' : null);
    });
    if (_nameError != null || _codeError != null || _labelError != null || _busy) return;
    _busy = true;
    final bc = widget.bookcaseId ?? await _store.createBookcase(name, code);
    final id = await _store.addShelf(bc, label);
    await _store.reload();
    if (mounted) Navigator.pop(context, id);
  }

  @override
  Widget build(BuildContext context) {
    final s = _store.snap;
    return AlertDialog(
      title: Text(_newCase ? 'Nova estante' : 'Nova prateleira em ${s.bookcase(widget.bookcaseId!)?.name ?? ''}'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (_newCase) ...[
            TextField(
              controller: _name,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(labelText: 'Nome da estante', hintText: 'Sala, Quarto, Escritório…', errorText: _nameError),
              onChanged: (v) {
                if (!_codeTouched) _code.text = suggestCode(v, s.bookcases.map((b) => b.code));
                setState(() => _nameError = null);
              },
            ),
            const SizedBox(height: 10),
          ],
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (_newCase) ...[
              Expanded(
                child: TextField(
                  controller: _code,
                  textCapitalization: TextCapitalization.characters,
                  decoration: InputDecoration(labelText: 'Sigla', errorText: _codeError),
                  onChanged: (_) => setState(() {
                    _codeTouched = true;
                    _codeError = null;
                  }),
                ),
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: TextField(
                controller: _label,
                autofocus: !_newCase,
                textCapitalization: TextCapitalization.characters,
                decoration: InputDecoration(labelText: _newCase ? '1ª prateleira' : 'Rótulo', errorText: _labelError),
                onChanged: (_) => setState(() => _labelError = null),
                onSubmitted: (_) => _save(),
              ),
            ),
          ]),
          const SizedBox(height: 12),
          Builder(builder: (context) {
            final code = _newCase ? LibraryStore.normalizeCode(_code.text) : s.bookcase(widget.bookcaseId!)?.code ?? '';
            final label = LibraryStore.normalizeCode(_label.text);
            return Text(
              'O primeiro livro será ${formatLocationCode(code.isEmpty ? '··' : code, label.isEmpty ? '·' : label, 1)}',
              style: TextStyle(color: context.pal.muted, fontSize: 13),
            );
          }),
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
