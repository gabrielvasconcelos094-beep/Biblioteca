import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/cloth.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/classes.dart';
import '../../domain/vocabulary.dart';
import '../organize/organize_pages.dart' show TagsPage;
import 'class_editor.dart';
import 'class_picker.dart';

/// O vocabulário: dimensões, grupos e classificações, inclusive as desativadas.
class ManageClassesPage extends StatefulWidget {
  const ManageClassesPage({super.key});
  @override
  State<ManageClassesPage> createState() => _ManageClassesPageState();
}

class _ManageClassesPageState extends State<ManageClassesPage> {
  int? _dim;

  Future<void> _newCategory({TagCategoryRow? within}) async {
    final store = context.read<LibraryStore>();
    final name = await askText(context, within == null ? 'Nova dimensão' : 'Novo grupo em ${within.name}', label: 'Nome', ok: 'Criar');
    if (name == null || !mounted) return;
    final same = store.snap.allCategories.where((c) => c.parentId == within?.id && fold(c.name) == fold(name.trim())).firstOrNull;
    if (same != null) return toast(context, 'Já existe ${same.name}.');
    final id = await store.saveCategory(name: name, parentId: within?.id);
    if (within == null && mounted) setState(() => _dim = id);
  }

  Future<void> _act(String v, TagCategoryRow c) async {
    final store = context.read<LibraryStore>();
    switch (v) {
      case 'rename':
        final name = await askText(context, 'Mudar o nome', initial: c.name);
        if (name != null) await store.saveCategory(id: c.id, name: name, hidden: c.hidden);
      case 'hide':
        await store.saveCategory(id: c.id, name: c.name, hidden: !c.hidden);
      case 'group':
        await _newCategory(within: c);
      case 'delete':
        await store.deleteCategory(c.id);
    }
  }

  Future<void> _restore() async {
    final store = context.read<LibraryStore>();
    final before = store.snap.allTags.length;
    await store.restoreVocabulary();
    await store.reload();
    if (!mounted) return;
    final n = store.snap.allTags.length - before;
    toast(context, n <= 0 ? 'Nada faltava: as classificações originais estão todas aqui.' : '${plural(n, 'classificação voltou', 'classificações voltaram')}.');
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final p = context.pal;
    int order(TagCategoryRow a, TagCategoryRow b) => a.sortOrder != b.sortOrder ? a.sortOrder.compareTo(b.sortOrder) : a.id.compareTo(b.id);
    final dims = [for (final c in s.allCategories) if (c.parentId == null) c]..sort(order);
    final dim = dims.where((d) => d.id == _dim).firstOrNull ?? dims.firstOrNull;
    final groups = dim == null ? const <TagCategoryRow>[] : ([for (final c in s.allCategories) if (c.parentId == dim.id) c]..sort(order));
    List<TagRow> of(TagCategoryRow c) =>
        [for (final t in s.allTags) if (t.categoryId == c.id) t]..sort((a, b) => a.sortOrder != b.sortOrder ? a.sortOrder.compareTo(b.sortOrder) : a.id.compareTo(b.id));

    Widget menu(TagCategoryRow c, {bool root = false}) => PopupMenuButton<String>(
          iconColor: p.muted,
          tooltip: 'Opções de ${c.name}',
          onSelected: (v) => _act(v, c),
          itemBuilder: (_) => [
            const PopupMenuItem(value: 'rename', child: Text('Mudar o nome')),
            if (root) const PopupMenuItem(value: 'group', child: Text('Novo grupo aqui')),
            PopupMenuItem(value: 'hide', child: Text(c.hidden ? 'Voltar a usar' : 'Desativar')),
            if (of(c).isEmpty && !s.allCategories.any((x) => x.parentId == c.id)) const PopupMenuItem(value: 'delete', child: Text('Excluir')),
          ],
        );

    Widget chips(TagCategoryRow c) => Wrap(spacing: 8, runSpacing: 2, children: [
          for (final t in of(c))
            ActionChip(
              avatar: s.tagHidden(t) ? const Icon(Icons.visibility_off_outlined, size: 16) : null,
              tooltip: s.tagHidden(t) ? '${t.name}, desativada' : t.hint,
              label: s.bookTagCount(t.id) == 0
                  ? Text(t.name, style: TextStyle(color: s.tagHidden(t) ? p.muted : null))
                  : CountLabel(t.name, s.bookTagCount(t.id)),
              onPressed: () => editClass(context, tag: t),
            ),
          ActionChip(
            avatar: const Icon(Icons.add, size: 16),
            label: const Text('Nova'),
            tooltip: 'Nova classificação em ${c.name}',
            onPressed: () => editClass(context, categoryId: c.id),
          ),
        ]);

    return Scaffold(
      appBar: ClothBar(title: const Text('Administrar'), actions: [
        PopupMenuButton<String>(
          tooltip: 'Mais opções',
          onSelected: (v) => switch (v) { 'dim' => _newCategory(), 'tags' => openPage(context, const TagsPage()), _ => _restore() },
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'dim', child: Text('Nova dimensão')),
            PopupMenuItem(value: 'tags', child: Text('Ver as tags livres')),
            PopupMenuItem(value: 'restore', child: Text('Repor as originais que faltam')),
          ],
        ),
      ]),
      body: ListView(padding: EdgeInsets.fromLTRB(16, 14, 16, bottomGap(context)), children: [
        Text('Toque numa classificação para mudar o nome, o lugar ou o sentido, para desativar ou excluir.', style: TextStyle(color: p.muted, height: 1.4)),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 2, children: [
          for (final d in dims)
            ChoiceChip(
              avatar: d.hidden ? const Icon(Icons.visibility_off_outlined, size: 16) : null,
              label: Text(shortName(d)),
              selected: d.id == dim?.id,
              showCheckmark: false,
              onSelected: (_) => setState(() => _dim = d.id),
            ),
        ]),
        if (dim != null) ...[
          const SizedBox(height: 14),
          SoftCard(
            padding: const EdgeInsets.fromLTRB(18, 8, 8, 18),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(dim.name, style: context.display(TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: p.text))),
                    if ([if (dim.hidden) 'Desativada', ?seedDimension(dim.code)?.about].join('. ') case final about when about.isNotEmpty)
                      Text(about, style: TextStyle(color: p.muted, fontSize: 13, height: 1.3)),
                  ]),
                ),
                menu(dim, root: true),
              ]),
              if (groups.isEmpty || of(dim).isNotEmpty) ...[const SizedBox(height: 8), chips(dim)],
              for (final g in groups) ...[
                Row(children: [
                  Expanded(
                    child: Text(g.hidden ? '${g.name}, desativado' : g.name, style: TextStyle(color: p.text, fontWeight: FontWeight.w600)),
                  ),
                  menu(g),
                ]),
                chips(g),
              ],
            ]),
          ),
        ],
      ]),
    );
  }
}
