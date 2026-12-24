import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/undo.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/classes.dart';
import '../../domain/reread.dart' show isRereadName;
import '../../domain/snapshot.dart';

/// Cria ([tag] nula) ou muda uma classificação. Devolve o número dela; nulo se a
/// pessoa desistiu ou a excluiu.
Future<int?> editClass(BuildContext context, {TagRow? tag, String name = '', int? categoryId}) => showSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (_) => _ClassEditor(tag: tag, name: name, categoryId: categoryId, messenger: ScaffoldMessenger.of(context)),
    );

/// "Temas e assuntos, Existência e subjetividade".
String categoryPath(Snapshot s, TagCategoryRow c) => [?s.category(c.parentId)?.name, c.name].join(', ');

class _ClassEditor extends StatefulWidget {
  final TagRow? tag;
  final String name;
  final int? categoryId;
  final ScaffoldMessengerState messenger;
  const _ClassEditor({required this.tag, required this.name, required this.categoryId, required this.messenger});
  @override
  State<_ClassEditor> createState() => _ClassEditorState();
}

class _ClassEditorState extends State<_ClassEditor> {
  late final _name = TextEditingController(text: widget.tag?.name ?? widget.name);
  late final _hint = TextEditingController(text: widget.tag?.hint ?? '');
  late int? _category = widget.tag?.categoryId ?? widget.categoryId;
  late int? _broader = widget.tag?.broaderId;
  late bool _hidden = widget.tag?.hidden ?? false;
  String? _error;

  /// A classificação que já tem o nome digitado: dá para juntar as duas.
  TagRow? _twin;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _hint.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy) return;
    final store = context.read<LibraryStore>(), nav = Navigator.of(context);
    final name = _name.text.trim();
    final same = tagNamed(store.snap, name);
    // Uma tag livre com o mesmo nome vira a classificação, com os livros dela.
    final adopts = widget.tag == null && same != null && same.categoryId == null;
    final error = name.isEmpty
        ? 'Escreva o nome.'
        : isRereadName(name)
            ? 'Esse nome é da vontade de reler, na ficha do livro.'
            : same != null && same.id != widget.tag?.id && !adopts
                ? 'Já existe ${same.name}${store.snap.tagHidden(same) ? ', desativada' : ''}.'
                : _category == null
                    ? 'Escolha onde ela fica.'
                    : null;
    if (error != null) {
      return setState(() {
        _error = error;
        _twin = widget.tag != null && same != null && same.id != widget.tag!.id && same.categoryId != null ? same : null;
      });
    }
    _busy = true;
    final id = await store.saveTag(id: widget.tag?.id ?? same?.id, name: name, categoryId: _category, broaderId: _broader, hint: _hint.text, hidden: _hidden);
    await store.reload();
    nav.pop(id);
  }

  Future<void> _join(TagRow to) async {
    final store = context.read<LibraryStore>(), nav = Navigator.of(context);
    final undo = await store.renameTag(widget.tag!.id, to.name);
    nav.pop();
    undoSnack(widget.messenger, 'Os livros das duas agora estão em ${to.name}.', undo);
  }

  Future<void> _delete() async {
    final store = context.read<LibraryStore>(), nav = Navigator.of(context);
    final undo = await store.deleteTag(widget.tag!.id);
    nav.pop();
    undoSnack(widget.messenger, 'Classificação excluída.', undo);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final p = context.pal;
    final t = widget.tag;
    final now = s.category(_category);
    final away = now != null && (now.hidden || s.category(now.parentId)?.hidden == true) ? now : null;
    final homes = [
      for (final d in s.dimensions) ...[
        // Dimensão com grupos: a classificação vai num deles.
        if (s.groupsOf(d.id).isEmpty || _category == d.id) d,
        ...s.groupsOf(d.id),
      ],
      // Onde está agora, mesmo com a categoria desativada.
      ?away,
    ];
    // Quem faz parte desta não pode contê-la.
    final wider = [for (final x in s.classes) if (x.id != t?.id && (t == null || !s.withBroader(x.id).contains(t.id))) x]..sort((a, b) => fold(a.name).compareTo(fold(b.name)));
    final n = t == null ? 0 : s.bookTagCount(t.id);
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Flexible(
          child: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(t == null ? 'Nova classificação' : t.categoryId == null ? 'Transformar em classificação' : 'Editar a classificação',
                  style: context.display(TextStyle(fontSize: 21, fontWeight: FontWeight.w600, color: p.text))),
              if (t != null) Text(n == 0 ? 'Em nenhum livro' : 'Em ${plural(n, 'livro', 'livros')}', style: TextStyle(color: p.muted)),
              const SizedBox(height: 16),
              TextField(
                controller: _name,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(labelText: 'Nome', errorText: _error, errorMaxLines: 2),
                onChanged: (_) => setState(() => _error = _twin = null),
              ),
              if (_twin case final to?)
                Align(alignment: Alignment.centerLeft, child: TextButton(onPressed: () => _join(to), child: Text('Juntar com ${to.name}'))),
              const SizedBox(height: 14),
              DropdownButtonFormField<int>(
                initialValue: homes.any((c) => c.id == _category) ? _category : null,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Onde fica'),
                items: [for (final c in homes) DropdownMenuItem(value: c.id, child: Text(categoryPath(s, c), overflow: TextOverflow.ellipsis))],
                onChanged: (v) => setState(() {
                  _category = v;
                  _error = null;
                }),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<int?>(
                initialValue: wider.any((x) => x.id == _broader) ? _broader : null,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Faz parte de', helperText: 'Quem tem Soneto entra também nas contas de Poesia', helperMaxLines: 2),
                items: [
                  const DropdownMenuItem(value: null, child: Text('Nenhuma')),
                  for (final x in wider) DropdownMenuItem(value: x.id, child: Text(x.name, overflow: TextOverflow.ellipsis)),
                ],
                onChanged: (v) => setState(() => _broader = v),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _hint,
                minLines: 1,
                maxLines: 3,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'O que quer dizer (opcional)', helperText: 'Também orienta a IA, quando você pede ajuda', helperMaxLines: 2),
              ),
              if (t?.categoryId != null) ...[
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Usar esta classificação'),
                  subtitle: const Text('Desligada, some do app, e os livros guardam a marca para quando voltar'),
                  value: !_hidden,
                  onChanged: (v) => setState(() => _hidden = !v),
                ),
              ],
            ]),
          ),
        ),
        const SizedBox(height: 14),
        OverflowBar(alignment: MainAxisAlignment.end, spacing: 8, overflowSpacing: 4, children: [
          if (t?.categoryId != null) TextButton(onPressed: _delete, child: Text('Excluir', style: TextStyle(color: p.danger))),
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
          FilledButton(onPressed: _save, child: Text(t == null ? 'Criar' : 'Salvar')),
        ]),
      ]),
    );
  }
}
