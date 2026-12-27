import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/cloth.dart';
import '../../core/prefs.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/undo.dart';
import '../../core/widgets.dart';
import '../../data/library_store.dart';
import '../../services/auto_backup.dart';
import '../../domain/snapshot.dart';
import '../../data/app_database.dart';

/// Muda o nome de um autor ou de uma tag em todos os livros de uma vez. O nome que já
/// é de outro junta os dois.
class NamesPage extends StatefulWidget {
  final bool tags;
  const NamesPage({super.key, this.tags = false});
  @override
  State<NamesPage> createState() => _NamesPageState();
}

/// Quem assina os livros, como autor ou na tradução, e quantos são de cada um.
Map<String, int> authorCounts(Snapshot s) {
  final n = <String, int>{};
  for (final b in s.books) {
    for (final a in {...s.authorsOf(b), ...s.translatorsOf(b)}) {
      n[a] = (n[a] ?? 0) + 1;
    }
  }
  return n;
}

/// O nome sem acento, ponto, espaço nem ordem: "J.R.R. Tolkien", "J. R. R. Tolkien" e
/// "Tolkien, J. R. R." são o mesmo.
String nameKey(String name) =>
    (fold(name).replaceAll(RegExp(r'[.,]'), ' ').split(RegExp(r'\s+'))..sort()).join();

class _NamesPageState extends State<NamesPage> {
  late bool _tags = widget.tags;
  final _q = TextEditingController();
  bool _kept = false;

  /// Juntar dois nomes, ou mexer em cinco livros ou mais, não tem volta depois que o
  /// desfazer some: antes fica uma cópia, uma por visita. Falso = não deu, e nada muda.
  Future<bool> _keep({required bool joins, required int count}) async {
    if (_kept || (!joins && count < 5)) return true;
    try {
      await context.read<AutoBackup?>()?.protect(BackupReason.names);
      return _kept = true;
    } on Object {
      if (mounted) toast(context, 'Não deu para guardar a cópia de segurança. Nada foi alterado.');
      return false;
    }
  }

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _author(String name, Map<String, int> all) async {
    final store = context.read<LibraryStore>();
    final messenger = ScaffoldMessenger.of(context);
    final key = nameKey(name);
    final to = await _askName(context, name,
        count: all[name]!, others: all.keys.where((a) => a != name).toSet(), alike: [for (final a in all.keys) if (a != name && nameKey(a) == key) a]);
    if (to == null || !await _keep(joins: all.containsKey(to), count: all[name]!)) return;
    final undo = await store.renameAuthor(name, to);
    undoSnack(messenger, all.containsKey(to) ? 'Os livros dos dois agora são de $to.' : 'Nome mudado em ${plural(all[name]!, 'livro', 'livros')}.', undo);
  }

  Future<void> _tag(TagRow t, int count) async {
    final store = context.read<LibraryStore>();
    final messenger = ScaffoldMessenger.of(context);
    final to = await _askName(context, t.name, count: count, others: {for (final x in store.snap.tags) if (x.id != t.id) x.name}, alike: const []);
    if (to == null) return;
    final joins = store.snap.tags.any((x) => x.id != t.id && (x.name == to || (x.categoryId != null && fold(x.name) == fold(to))));
    if (!await _keep(joins: joins, count: count)) return;
    final undo = await store.renameTag(t.id, to);
    undoSnack(messenger, joins ? 'As duas agora são $to.' : 'Nome mudado em ${plural(count, 'livro', 'livros')}.', undo);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final p = context.pal;
    final q = fold(_q.text.trim());
    final authors = _tags ? const <String, int>{} : authorCounts(s);
    final rows = <(String, int, VoidCallback)>[
      if (_tags) ...[
        for (final t in s.freeTags)
          if (fold(t.name).contains(q)) ('#${t.name}', s.booksWithTag(t.id).length, () => _tag(t, s.booksWithTag(t.id).length)),
      ] else
        for (final e in authors.entries)
          if (fold(e.key).contains(q)) (Fmt.author(e.key, store.authorLastFirst), e.value, () => _author(e.key, authors)),
    ]..sort((a, b) => fold(a.$1).compareTo(fold(b.$1)));
    return Scaffold(
      appBar: ClothBar(title: const Text('Autores e tags')),
      body: CustomScrollView(slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
          sliver: SliverList.list(children: [
            SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: false, icon: Icon(Icons.person_outline, size: 18), label: Text('Autores')),
                ButtonSegment(value: true, icon: Icon(Icons.tag, size: 18), label: Text('Tags')),
              ],
              selected: {_tags},
              onSelectionChanged: (v) => setState(() => _tags = v.single),
            ),
            const SizedBox(height: 12),
            Text('Toque num nome para mudá-lo em todos os livros de uma vez.', style: TextStyle(color: p.muted, height: 1.35)),
            const SizedBox(height: 10),
            TextField(
              controller: _q,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                isDense: true,
                hintText: _tags ? 'Procurar uma tag' : 'Procurar um autor',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _q.text.isEmpty ? null : IconButton(tooltip: 'Limpar a busca', icon: const Icon(Icons.clear), onPressed: () => setState(_q.clear)),
              ),
            ),
          ]),
        ),
        if (rows.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: EmptyState(
              icon: _tags ? Icons.tag : Icons.person_search,
              text: q.isNotEmpty ? 'Nenhum nome com “${_q.text.trim()}”.' : (_tags ? 'Você ainda não criou nenhuma tag.' : 'Nenhum autor ainda.'),
            ),
          )
        else
          SliverPadding(
            padding: EdgeInsets.fromLTRB(16, 6, 16, bottomGap(context, 32)),
            sliver: SliverList.builder(
              itemCount: rows.length,
              itemBuilder: (_, i) {
                final (name, n, edit) = rows[i];
                return Material(
                  color: p.card,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(i == 0 ? 18 : 0), bottom: Radius.circular(i == rows.length - 1 ? 18 : 0)),
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    title: Text(name, style: context.display(TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600, color: p.text, height: 1.25))),
                    subtitle: Text(plural(n, 'livro', 'livros')),
                    trailing: Icon(Icons.edit_outlined, size: 20, color: p.muted, semanticLabel: 'Mudar o nome'),
                    onTap: edit,
                  ),
                );
              },
            ),
          ),
      ]),
    );
  }
}

/// O nome novo, ou nulo se nada muda. Avisa antes quando ele já é de outro.
Future<String?> _askName(BuildContext context, String name, {required int count, required Set<String> others, required List<String> alike}) {
  final c = TextEditingController(text: name);
  return showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(builder: (ctx, set) {
      final to = c.text.trim().replaceAll(RegExp(r'\s+'), ' '), ok = to.isNotEmpty && to != name;
      void done() => ok ? Navigator.pop(ctx, to) : null;
      return AlertDialog(
        title: const Text('Mudar o nome'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            TextField(
              controller: c,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              onChanged: (_) => set(() {}),
              onSubmitted: (_) => done(),
              decoration: const InputDecoration(labelText: 'Nome'),
            ),
            if (alike.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text('Também está escrito assim:', style: TextStyle(color: ctx.pal.muted, fontSize: 13)),
              Wrap(spacing: 8, children: [
                for (final a in alike) ActionChip(label: Text(a), onPressed: () => set(() => c.text = a)),
              ]),
            ],
            const SizedBox(height: 12),
            Text(
              ok && others.contains(to)
                  ? 'Já existe $to: os livros dos dois ficam juntos.'
                  : count == 1
                  ? 'Muda no livro em que aparece.'
                  : 'Muda nos $count livros em que aparece.',
              style: TextStyle(color: ctx.pal.muted, height: 1.35),
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(onPressed: ok ? done : null, child: const Text('Mudar')),
        ],
      );
    }),
  );
}
