import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/cloth.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/undo.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/classes.dart';
import '../../domain/snapshot.dart';
import '../../domain/vocabulary.dart' show kDimTheme;
import 'class_editor.dart';

void openPage(BuildContext context, Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

/// As classificações que combinam com o que foi digitado: primeiro as que começam
/// assim.
List<TagRow> classesNamed(Snapshot s, String text) {
  final q = fold(text.trim().replaceFirst(RegExp('^#+'), ''));
  if (q.isEmpty) return const [];
  bool starts(TagRow t) => fold(t.name).split(' ').any((w) => w.startsWith(q));
  final l = [for (final t in s.classes) if (fold(t.name).contains(q)) t];
  return [...l.where(starts), ...l.where((t) => !starts(t))];
}

/// Escolher classificações: busca no alto e uma dimensão por vez, para não pôr
/// mais de cem nomes na mesma tela.
class ClassPicker extends StatefulWidget {
  final Set<int> picked;
  final void Function(int id, bool on) onChanged;

  /// Quantos livros cada uma daria. Com ele, as que não dariam nenhum somem.
  final Map<int, int>? counts;

  /// Dá para criar uma nova daqui.
  final bool canCreate;

  /// Acima das dimensões, enquanto não se busca.
  final Widget? above;
  const ClassPicker({super.key, required this.picked, required this.onChanged, this.counts, this.canCreate = false, this.above});
  @override
  State<ClassPicker> createState() => _ClassPickerState();
}

class _ClassPickerState extends State<ClassPicker> {
  final _q = TextEditingController();
  int? _dim;

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Widget _chip(TagRow t) {
    final n = widget.counts?[t.id];
    return FilterChip(
      label: n == null ? Text(t.name) : CountLabel(t.name, n),
      tooltip: t.hint,
      selected: widget.picked.contains(t.id),
      showCheckmark: false,
      onSelected: (on) => widget.onChanged(t.id, on),
    );
  }

  bool _shown(TagRow t) => widget.counts == null || (widget.counts![t.id] ?? 0) > 0 || widget.picked.contains(t.id);

  Future<void> _create(Snapshot s) async {
    final id = await editClass(context, name: toSentence(_q.text.trim()));
    if (id == null || !mounted) return;
    widget.onChanged(id, true);
    setState(_q.clear);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final p = context.pal;
    final dims = [for (final d in s.dimensions) if (s.classes.any((t) => s.rootOf(t)!.id == d.id && _shown(t))) d];
    // Quem classifica começa pela ordem das dimensões; quem explora, pelos temas.
    final dim = dims.where((d) => d.id == _dim).firstOrNull ??
        (widget.counts == null ? null : dims.where((d) => d.code == kDimTheme).firstOrNull) ??
        dims.firstOrNull;
    final chosen = [for (final t in s.classes) if (widget.picked.contains(t.id)) t];
    final typed = _q.text.trim();
    final found = [for (final t in classesNamed(s, typed)) if (_shown(t)) t];
    Widget label(String t) => Padding(
          padding: const EdgeInsets.only(top: 16, bottom: 6),
          child: Text(t, style: TextStyle(color: p.muted, fontSize: 13)),
        );
    Widget wrap(Iterable<TagRow> l) => Wrap(spacing: 8, runSpacing: 2, children: [for (final t in l) _chip(t)]);

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TextField(
        controller: _q,
        textAlignVertical: TextAlignVertical.center,
        textInputAction: TextInputAction.search,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          hintText: 'Encontrar uma classificação',
          prefixIcon: const Icon(Icons.search),
          suffixIcon: typed.isEmpty ? null : IconButton(tooltip: 'Limpar a busca', icon: const Icon(Icons.clear), onPressed: () => setState(_q.clear)),
        ),
      ),
      // Com o teclado aberto sobra pouca tela: durante a busca, só os resultados.
      if (chosen.isNotEmpty && typed.isEmpty) ...[
        label(plural(chosen.length, 'escolhida', 'escolhidas')),
        Wrap(spacing: 8, runSpacing: 2, children: [
          for (final t in chosen)
            InputChip(
              label: Text(t.name),
              selected: true,
              showCheckmark: false,
              deleteButtonTooltipMessage: 'Tirar ${t.name}',
              onDeleted: () => widget.onChanged(t.id, false),
              onPressed: () => widget.onChanged(t.id, false),
            ),
        ]),
      ],
      if (typed.isNotEmpty) ...[
        for (final d in dims)
          if ([for (final t in found) if (s.rootOf(t)!.id == d.id) t] case final l when l.isNotEmpty) ...[label(d.name), wrap(l)],
        if (found.isEmpty)
          Padding(padding: const EdgeInsets.only(top: 16), child: Text('Nenhuma classificação com “$typed”.', style: TextStyle(color: p.muted))),
        if (widget.canCreate && tagNamed(s, typed)?.categoryId == null)
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.only(top: 12),
              child: ActionChip(avatar: const Icon(Icons.add, size: 18), label: Text('Criar “${toSentence(typed)}”'), onPressed: () => _create(s)),
            ),
          ),
      ] else ...[
        ?widget.above,
        const SizedBox(height: 16),
        Wrap(spacing: 8, runSpacing: 2, children: [
          for (final d in dims)
            ChoiceChip(
              label: Text(switch (chosen.where((t) => s.rootOf(t)!.id == d.id).length) { 0 => shortName(d), final n => '${shortName(d)}, $n' }),
              selected: d.id == dim?.id,
              showCheckmark: false,
              onSelected: (_) => setState(() => _dim = d.id),
            ),
        ]),
        if (dim != null) ...[
          if ([for (final t in s.classes) if (t.categoryId == dim.id && _shown(t)) t] case final l when l.isNotEmpty) ...[
            const SizedBox(height: 10),
            wrap(l),
          ],
          for (final g in s.groupsOf(dim.id))
            if ([for (final t in s.classes) if (t.categoryId == g.id && _shown(t)) t] case final l when l.isNotEmpty) ...[label(g.name), wrap(l)],
        ],
      ],
    ]);
  }
}

/// Classificar um livro. O que se marca vale ao sair, com desfazer: não há botão a
/// esquecer.
class ClassifyPage extends StatefulWidget {
  final int bookId;
  const ClassifyPage({super.key, required this.bookId});
  @override
  State<ClassifyPage> createState() => _ClassifyPageState();
}

class _ClassifyPageState extends State<ClassifyPage> {
  late final LibraryStore _store = context.read<LibraryStore>();
  late final ScaffoldMessengerState _messenger = ScaffoldMessenger.of(context);
  late final Set<int> _was = {for (final t in _store.snap.classesOf(widget.bookId)) t.id};
  late final Set<int> _now = {..._was};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _messenger;
  }

  void _set(Iterable<int> ids, bool on) => setState(() => on ? _now.addAll(ids) : _now.removeAll(ids));

  Future<void> _save() async {
    final add = _now.difference(_was), remove = _was.difference(_now);
    if (add.isEmpty && remove.isEmpty) return;
    undoSnack(_messenger, 'Classificação guardada.', await _store.changeTags({widget.bookId: (add: add, remove: remove)}));
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final p = context.pal;
    final b = s.book(widget.bookId);
    if (b == null) return const Scaffold();
    final ideas = classIdeas(s, b);
    final country = [for (final t in ideas.country) if (!_now.contains(t.id)) t];
    final author = [for (final t in ideas.author) if (!_now.contains(t.id)) t];
    Widget chips(String title, List<TagRow> l, {bool all = false}) => Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: TextStyle(color: p.muted, fontSize: 13)),
            const SizedBox(height: 6),
            Wrap(spacing: 8, runSpacing: 2, children: [
              for (final t in l) ActionChip(avatar: const Icon(Icons.add, size: 16), label: Text(t.name), onPressed: () => _set([t.id], true)),
              if (all && l.length > 2) TextButton(onPressed: () => _set([for (final t in l) t.id], true), child: const Text('Pôr todas')),
            ]),
          ]),
        );
    return PopScope(
      onPopInvokedWithResult: (did, _) {
        if (did) _save();
      },
      child: Scaffold(
        appBar: ClothBar(title: const Text('Classificar')),
        body: ListView(
          padding: EdgeInsets.fromLTRB(16, 16, 16, bottomGap(context, 24)),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          children: [
            Row(children: [
              CoverImage(b, width: 44, radius: 4),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(b.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.display(TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: p.text, height: 1.2))),
                  Text(s.authorsOf(b).join(', '), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.muted)),
                ]),
              ),
            ]),
            const SizedBox(height: 16),
            ClassPicker(
              picked: _now,
              onChanged: (id, on) => _set([id], on),
              canCreate: true,
              above: country.isEmpty && author.isEmpty
                  ? null
                  : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      if (country.isNotEmpty) chips('Pelo país da ficha', country),
                      if (author.isNotEmpty) chips('Em outros livros de ${ideas.who}', author, all: true),
                    ]),
            ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: FilledButton(onPressed: () => Navigator.maybePop(context), child: const Text('Concluir')),
          ),
        ),
      ),
    );
  }
}

/// Escolhe várias de uma vez, para muitos livros ou para um filtro. Nulo se a
/// pessoa desistiu.
Future<Set<int>?> pickClasses(BuildContext context, {required String title, required String Function(int) ok, Set<int> picked = const {}, List<BookRow>? within, bool canCreate = false}) =>
    Navigator.of(context).push(MaterialPageRoute<Set<int>>(builder: (_) => _PickClassesPage(title: title, ok: ok, picked: picked, within: within, canCreate: canCreate)));

class _PickClassesPage extends StatefulWidget {
  final String title;

  /// Texto do botão para tantas escolhidas (ou tantos livros, com [within]).
  final String Function(int) ok;
  final Set<int> picked;

  /// Conta só sobre estes livros; as escolhidas restringem as outras.
  final List<BookRow>? within;
  final bool canCreate;
  const _PickClassesPage({required this.title, required this.ok, required this.picked, required this.within, required this.canCreate});
  @override
  State<_PickClassesPage> createState() => _PickClassesPageState();
}

class _PickClassesPageState extends State<_PickClassesPage> {
  late final _now = {...widget.picked};
  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final left = widget.within == null ? null : withAll(s, widget.within!, _now);
    return Scaffold(
      appBar: ClothBar(title: Text(widget.title)),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 16, 16, bottomGap(context, 24)),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          ClassPicker(
            picked: _now,
            canCreate: widget.canCreate,
            counts: left == null ? null : classCounts(s, left),
            onChanged: (id, on) => setState(() => on ? _now.add(id) : _now.remove(id)),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton(
            onPressed: widget.within == null && _now.isEmpty ? null : () => Navigator.pop(context, _now),
            child: Text(widget.ok(left?.length ?? _now.length)),
          ),
        ),
      ),
    );
  }
}
