import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/cloth.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/undo.dart';
import '../../core/widgets.dart';
import '../../data/library_store.dart';
import '../../domain/name_answer.dart';
import '../settings/ai_exchange.dart';
import '../settings/ai_review.dart';

typedef _Checked = ({List<NameFix> use, List<NameFix> refused});

/// Um nome só para cada autor e cada editora, com a ajuda de uma IA.
class AiNamesPage extends StatefulWidget {
  const AiNamesPage({super.key});
  @override
  State<AiNamesPage> createState() => _AiNamesPageState();
}

class _AiNamesPageState extends State<AiNamesPage> {
  final _kinds = {...NameKind.values};
  final _backup = ReviewBackup();

  Future<String?> _read(String text) async {
    final store = context.read<LibraryStore>(), messenger = ScaffoldMessenger.of(context);
    final fixes = readNames(store.snap, text);
    if (fixes == null) return 'Não encontrei os nomes nesta resposta. Peça à IA: “devolva só o JSON, no formato do pedido”.';
    if (fixes.isEmpty) return 'Nada a mudar: segundo a resposta, os nomes já estão certos.';
    final r = await Navigator.of(context).push(MaterialPageRoute<_Checked>(builder: (_) => CheckNamesPage(fixes)));
    if (r == null || !mounted || r.use.isNotEmpty && !await _backup.keep(context)) return null;
    final undo = await store.renameNames(r.use);
    final before = store.setting(kNamesKeptKey);
    final kept = {...keptNames(store.snap), for (final f in r.refused) f.id}..removeAll({for (final f in r.use) f.id});
    await store.putSetting(kNamesKeptKey, jsonEncode(kept.toList()..sort()));
    await store.reload();
    undoSnack(messenger, '${plural(r.use.length, 'nome arrumado', 'nomes arrumados')}.', () async {
      await undo();
      before == null ? await store.removeSetting(kNamesKeptKey) : await store.putSetting(kNamesKeptKey, before);
      await store.reload();
    });
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final counts = {for (final k in NameKind.values) k: nameCounts(s, k).length};
    final n = _kinds.fold(0, (a, k) => a + counts[k]!);
    return Scaffold(
      appBar: ClothBar(title: const Text('Autores e editoras')),
      body: AiSteps(
        top: Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Que nomes conferir', style: TextStyle(color: context.pal.muted)),
            const SizedBox(height: 4),
            Wrap(spacing: 8, children: [
              for (final k in NameKind.values)
                FilterChip(
                  label: CountLabel(k.label, counts[k]!),
                  selected: _kinds.contains(k),
                  onSelected: (on) => setState(() => on ? _kinds.add(k) : _kinds.remove(k)),
                ),
            ]),
            const SizedBox(height: 6),
            Text('A IA procura o mesmo nome escrito de jeitos diferentes ou com erro, e propõe um só para todos os livros.',
                style: TextStyle(color: context.pal.muted, height: 1.35)),
          ]),
        ),
        about: n == 0 ? 'Nenhum nome para conferir.' : 'Um texto com as instruções prontas e ${plural(n, 'nome', 'nomes')} da sua biblioteca. Anexe na conversa com a IA, ou cole.',
        fileName: 'biblio-autores-e-editoras.txt',
        subject: 'Autores e editoras',
        text: n == 0 ? null : () => namesRequest(s, _kinds),
        onAnswer: _read,
      ),
    );
  }
}

/// As trocas propostas, uma a uma, antes de mudar qualquer livro.
class CheckNamesPage extends StatefulWidget {
  final List<NameFix> fixes;
  const CheckNamesPage(this.fixes, {super.key});
  @override
  State<CheckNamesPage> createState() => _CheckNamesPageState();
}

class _CheckNamesPageState extends State<CheckNamesPage> {
  late final _use = {for (final f in widget.fixes) if (f.doubts.isEmpty) f.id};

  /// O nome certo, quando a pessoa o escreve de outro jeito.
  final _typed = <(NameKind, String), String>{};
  String _to(NameKind k, String to) => _typed[(k, to)] ?? to;

  Future<void> _edit(NameKind k, String to) async {
    final v = await askText(context, 'Nome certo', label: 'Nome', initial: _to(k, to), ok: 'Usar', words: true);
    if (v == null || v.trim().isEmpty || !mounted) return;
    setState(() => _typed[(k, to)] = v.trim().replaceAll(RegExp(r'\s+'), ' '));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final groups = <(NameKind, String), List<NameFix>>{};
    for (final f in widget.fixes) {
      (groups[(f.kind, f.to)] ??= []).add(f);
    }
    Widget group(NameKind k, String to, List<NameFix> l) => Container(
          key: ValueKey((k, to)),
          decoration: BoxDecoration(border: Border(top: BorderSide(color: p.muted.withValues(alpha: .28)))),
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Text(_to(k, to), style: context.display(TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: p.text, height: 1.25))),
                ),
              ),
              IconButton(tooltip: 'Corrigir', icon: Icon(Icons.edit_outlined, size: 19, color: p.muted), onPressed: () => _edit(k, to)),
            ]),
            for (final f in l)
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: _use.contains(f.id),
                onChanged: (on) => setState(() => on! ? _use.add(f.id) : _use.remove(f.id)),
                title: Text(f.from, style: TextStyle(color: p.text, fontSize: 15)),
                subtitle: Text([plural(f.books, 'livro', 'livros'), ...f.doubts].join('. '), style: TextStyle(color: f.doubts.isEmpty ? p.muted : p.danger, fontSize: 13)),
              ),
          ]),
        );
    final n = _use.length;
    return Scaffold(
      appBar: ClothBar(title: const Text('Conferir os nomes')),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
        for (final k in NameKind.values)
          if (groups.keys.any((g) => g.$1 == k)) ...[
            CheckHead(k.label, 'O nome em destaque passa a valer nos livros dos nomes marcados abaixo dele.'),
            for (final e in groups.entries)
              if (e.key.$1 == k) group(k, e.key.$2, e.value),
          ],
      ]),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton(
            onPressed: n == 0
                ? null
                : () => Navigator.pop<_Checked>(context, (
                      use: [for (final f in widget.fixes) if (_use.contains(f.id)) NameFix(f.kind, f.from, _to(f.kind, f.to), f.books)],
                      refused: [for (final f in widget.fixes) if (!_use.contains(f.id)) f],
                    )),
            child: Text(n == 0 ? 'Marque o que mudar' : 'Mudar ${plural(n, 'nome', 'nomes')}'),
          ),
        ),
      ),
    );
  }
}
