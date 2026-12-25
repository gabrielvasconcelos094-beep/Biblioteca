import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/text.dart' show fold;
import '../../core/theme.dart';
import '../../core/undo.dart';
import '../../core/widgets.dart';
import '../../data/library_store.dart';
import '../../domain/classes.dart' show tagNamed;
import '../../domain/collections.dart';

/// Tags e coleções de um livro, numa folha só: marca as que existem e cria as
/// que faltam sem sair dali.
Future<void> showOrganizeBook(BuildContext context, int bookId) => showSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (_) => _OrganizeSheet(bookId: bookId, messenger: ScaffoldMessenger.of(context)),
    );

class _OrganizeSheet extends StatefulWidget {
  final int bookId;
  final ScaffoldMessengerState messenger;
  const _OrganizeSheet({required this.bookId, required this.messenger});
  @override
  State<_OrganizeSheet> createState() => _OrganizeSheetState();
}

class _OrganizeSheetState extends State<_OrganizeSheet> {
  late final Set<String> _oldTags, _tags;
  late final Set<int> _oldCols, _cols;

  /// Coleções criadas aqui: só passam a existir ao salvar.
  final List<String> _created = [];
  final _new = TextEditingController();

  /// As tags mais usadas primeiro; a ordem não muda enquanto a folha está aberta.
  late final List<String> _known;
  bool _all = false;
  bool _busy = false;
  static const _shown = 14;

  @override
  void initState() {
    super.initState();
    final s = context.read<LibraryStore>().snap;
    // As classificações do livro vão junto, para não se perderem ao salvar; quem as
    // escolhe é outra tela.
    _oldTags = s.tagNamesOf(widget.bookId).toSet();
    _tags = {..._oldTags};
    _oldCols = s.collectionIdsOf(widget.bookId).toSet();
    _cols = {..._oldCols};
    final uses = {for (final t in s.freeTags) t.name: s.booksWithTag(t.id).length};
    _known = uses.keys.toList()
      ..sort((a, b) {
        final on = (_oldTags.contains(b) ? 1 : 0) - (_oldTags.contains(a) ? 1 : 0);
        if (on != 0) return on;
        return uses[b] != uses[a] ? uses[b]!.compareTo(uses[a]!) : fold(a).compareTo(fold(b));
      });
  }

  @override
  void dispose() {
    _new.dispose();
    super.dispose();
  }

  /// O que foi digitado vira tag; se já há uma igual (sem contar acento e
  /// maiúscula), marca a que existe em vez de criar outra quase igual.
  void _addTyped() {
    final t = _new.text.trim().replaceFirst(RegExp('^#+'), '').trim();
    if (t.isEmpty) return;
    final there = tagNamed(context.read<LibraryStore>().snap, t);
    final same = _known.where((k) => fold(k) == fold(t)).firstOrNull ?? there?.name;
    // Uma classificação com esse nome: marca-se ela, e o chip aparece aqui.
    if (same != null && !_known.contains(same)) _known.insert(0, same);
    setState(() {
      if (same == null) _known.insert(0, t);
      _tags.add(same ?? t);
      _new.clear();
    });
  }

  Future<void> _newCollection() async {
    final name = await askText(context, 'Nova coleção', label: 'Nome', ok: 'Criar');
    if (name == null || !mounted) return;
    final s = context.read<LibraryStore>().snap;
    final same = s.collections.where((c) => fold(c.name) == fold(name)).firstOrNull;
    setState(() {
      if (same != null) {
        _cols.add(same.id);
      } else if (!_created.any((c) => fold(c) == fold(name))) {
        _created.add(name);
      }
    });
  }

  Future<void> _save() async {
    if (_busy) return;
    _addTyped();
    setState(() => _busy = true);
    final store = context.read<LibraryStore>();
    final nav = Navigator.of(context);
    final id = widget.bookId;
    final made = [for (final n in _created) await store.createCollection(n)];
    final undo = await store.undoable(id, () async {
      await store.setBookTags(id, _tags);
      await store.setBookCollections(id, {..._cols, ...made});
    });
    nav.pop();
    final same = made.isEmpty && _tags.length == _oldTags.length && _tags.containsAll(_oldTags) &&
        _cols.length == _oldCols.length && _cols.containsAll(_oldCols);
    if (same) return;
    undoSnack(widget.messenger, 'Tags e coleções salvas', () async {
      await undo();
      for (final c in made) {
        await store.deleteCollection(c);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final p = context.pal;
    final tags = _all || _known.length <= _shown + 2 ? _known : _known.take(_shown).toList();
    Widget title(String t) => Padding(
          padding: const EdgeInsets.only(top: 18, bottom: 8),
          child: Text(t, style: TextStyle(color: p.text, fontWeight: FontWeight.w700, fontSize: 15)),
        );
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Tags e coleções', style: context.display(TextStyle(fontSize: 21, fontWeight: FontWeight.w600, color: p.text))),
        Text(s.book(widget.bookId)?.title ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.muted)),
        Flexible(
          child: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              title('Tags'),
              if (tags.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Wrap(spacing: 8, runSpacing: 2, children: [
                    for (final t in tags)
                      FilterChip(
                        label: Text(t),
                        selected: _tags.contains(t),
                        onSelected: (v) => setState(() => v ? _tags.add(t) : _tags.remove(t)),
                      ),
                    if (tags.length < _known.length)
                      ActionChip(label: Text('Mais ${_known.length - tags.length}'), onPressed: () => setState(() => _all = true)),
                  ]),
                ),
              TextField(
                textAlignVertical: TextAlignVertical.center,
                controller: _new,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _addTyped(),
                decoration: InputDecoration(
                  hintText: 'Nova tag',
                  prefixIcon: const Icon(Icons.sell_outlined),
                  suffixIcon: IconButton(tooltip: 'Pôr esta tag', icon: const Icon(Icons.add), onPressed: _addTyped),
                ),
              ),
              title('Coleções'),
              Wrap(spacing: 8, runSpacing: 2, children: [
                for (final c in s.collections)
                  FilterChip(
                    avatar: c.kind == kFavoritesKind && !_cols.contains(c.id) ? const Icon(Icons.favorite_border, size: 18) : null,
                    label: Text(c.name),
                    selected: _cols.contains(c.id),
                    onSelected: (v) => setState(() => v ? _cols.add(c.id) : _cols.remove(c.id)),
                  ),
                for (final n in _created)
                  FilterChip(label: Text(n), selected: true, onSelected: (_) => setState(() => _created.remove(n))),
                ActionChip(avatar: const Icon(Icons.add, size: 18), label: const Text('Nova coleção'), onPressed: _newCollection),
              ]),
            ]),
          ),
        ),
        const SizedBox(height: 18),
        OverflowBar(alignment: MainAxisAlignment.end, spacing: 8, overflowSpacing: 4, children: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
          FilledButton(onPressed: _busy ? null : _save, child: const Text('Salvar')),
        ]),
      ]),
    );
  }
}
