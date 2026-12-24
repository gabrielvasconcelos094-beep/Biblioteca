import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/cloth.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/undo.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/mixed_authors.dart';
import '../add_book/add_book_flow.dart';

const _checkedKey = 'authors.checked';

/// Livros com mais de um autor que ninguém conferiu ainda.
List<BookRow> uncheckedAuthors(LibraryStore store) => mixedAuthors(store.snap, checked: _checked(store));

Set<int> _checked(LibraryStore store) {
  try {
    return (jsonDecode(store.setting(_checkedKey) ?? '[]') as List).whereType<int>().toSet();
  } on Object {
    return {};
  }
}

/// Um livro em que alguém da lista de autores parece ter traduzido.
class _Proposal {
  final BookRow book;
  final List<String> writers, helpers;

  /// Quem a pessoa disse que é autor mesmo.
  final kept = <String>{};
  _Proposal(this.book, this.writers, this.helpers);
  List<String> get moving => [for (final h in helpers) if (!kept.contains(h)) h];
}

/// Confere a biblioteca inteira: quem traduziu costuma vir na mesma lista de
/// quem escreveu. Mostra o que mudaria, nome por nome, e só muda com o sim.
class RolesPage extends StatefulWidget {
  const RolesPage({super.key});
  @override
  State<RolesPage> createState() => _RolesPageState();
}

class _RolesPageState extends State<RolesPage> {
  final _found = <_Proposal>[];
  final _silent = <BookRow>[];

  /// Conferidos sem nada para mudar.
  final _fine = <int>{};
  int _done = 0, _total = 0;
  bool _running = false, _saving = false;

  Future<void> _run(List<BookRow> books) async {
    final roles = context.read<AddBookFlow>().orchestrator.roles;
    final store = context.read<LibraryStore>();
    if (roles == null || books.isEmpty) return;
    setState(() {
      _running = true;
      _silent.clear();
      _done = 0;
      _total = books.length;
    });
    final queue = [...books];
    var misses = 0;
    Future<void> work() async {
      while (mounted && queue.isNotEmpty) {
        final b = queue.removeAt(0);
        final names = store.snap.authorsOf(b);
        try {
          final helpers = await roles.helpersIn(names, editionLanguage(b)!);
          misses = 0;
          if (helpers.isEmpty) {
            _fine.add(b.id);
          } else {
            _found.add(_Proposal(b, [for (final n in names) if (!helpers.contains(n)) n], helpers));
          }
        } on Object {
          _silent.add(b);
          if (++misses >= 6) {
            // Sem internet: não adianta insistir em cada livro.
            _done += queue.length;
            _silent.addAll(queue);
            queue.clear();
          }
        }
        if (mounted) setState(() => _done++);
      }
    }

    await Future.wait([for (var i = 0; i < 3; i++) work()]);
    await _remember(store, _fine);
    if (mounted) setState(() => _running = false);
  }

  /// O que já foi conferido não volta a ser oferecido.
  Future<void> _remember(LibraryStore store, Iterable<int> ids) =>
      store.putSetting(_checkedKey, jsonEncode({..._checked(store), ...ids}.toList()..sort()));

  Future<void> _apply() async {
    setState(() => _saving = true);
    final store = context.read<LibraryStore>();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final changes = {for (final f in _found) if (f.moving.isNotEmpty) f.book.id: f.moving};
    await _remember(store, [..._fine, for (final f in _found) f.book.id]);
    final undo = await store.moveToTranslators(changes);
    navigator.pop();
    undoSnack(messenger, 'Quem traduziu saiu dos autores em ${plural(changes.length, 'livro', 'livros')}.', undo);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final store = context.watch<LibraryStore>();
    final started = _running || _total > 0;
    final waiting = started ? const <BookRow>[] : uncheckedAuthors(store);
    final n = _found.where((f) => f.moving.isNotEmpty).length;
    final muted = TextStyle(color: p.muted, height: 1.4);
    final rest = _fine.length;

    return Scaffold(
      appBar: ClothBar(title: const Text('Quem traduziu')),
      bottomNavigationBar: _found.isEmpty || _running
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: FilledButton(
                  onPressed: n == 0 || _saving ? null : _apply,
                  child: Text(n == 0 ? 'Nenhum livro para mudar' : 'Mudar ${plural(n, 'livro', 'livros')}'),
                ),
              ),
            ),
      body: ListView(padding: EdgeInsets.fromLTRB(16, 18, 16, bottomGap(context, 24)), children: [
        if (!started) ...[
          Text(
            waiting.isEmpty ? 'Nada novo para conferir' : '${plural(waiting.length, 'livro tem', 'livros têm')} mais de um nome como autor',
            style: context.display(TextStyle(fontSize: 24, fontWeight: FontWeight.w600, color: p.text, height: 1.2)),
          ),
          const SizedBox(height: 10),
          Text(
              'Os catálogos põem na mesma lista quem escreveu e quem traduziu. O app compara com as edições de outros países: '
              'quem só assina a edição daqui deve ser da tradução ou da organização.',
              style: TextStyle(color: p.text, height: 1.45)),
          const SizedBox(height: 8),
          Text('Você vê cada nome antes, e nada muda sem confirmar.', style: muted),
          const SizedBox(height: 20),
          if (waiting.isNotEmpty)
            FilledButton(onPressed: () => _run(waiting), child: Text('Conferir ${plural(waiting.length, 'livro', 'livros')}'))
          else if (mixedAuthors(store.snap) case final again when again.isNotEmpty)
            OutlinedButton(onPressed: () => _run(again), child: Text('Conferir de novo ${plural(again.length, 'livro', 'livros')}')),
        ],
        if (_running) ...[
          LinearProgressIndicator(value: _total == 0 ? null : _done / _total),
          const SizedBox(height: 10),
          Text('$_done de ${plural(_total, 'livro conferido', 'livros conferidos')}', style: muted),
          const SizedBox(height: 18),
        ],
        if (_found.isNotEmpty) ...[
          Text(
            _found.length == 1 ? 'Um livro com quem traduziu entre os autores' : '${_found.length} livros com quem traduziu entre os autores',
            style: context.display(TextStyle(fontSize: 21, fontWeight: FontWeight.w600, color: p.text, height: 1.25)),
          ),
          const SizedBox(height: 4),
          Text('Os nomes marcados passam para a tradução. Toque num nome para deixá-lo como autor.', style: muted),
          const SizedBox(height: 12),
          for (final f in _found)
            Padding(padding: const EdgeInsets.only(bottom: 10), child: _ProposalCard(f, onChanged: _running ? null : () => setState(() {}))),
        ],
        if (started && !_running) ...[
          if (_found.isEmpty && _silent.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 60),
              child: EmptyState(icon: Icons.done_all, text: 'Nenhum nome para separar. Os autores são quem escreveu, ou não deu para saber.'),
            ),
          if (_found.isNotEmpty && rest > 0)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                  '${rest == 1 ? 'Outro livro ficou como estava' : 'Outros $rest livros ficaram como estavam'}: os nomes são de quem escreveu, ou não deu para saber.',
                  style: muted),
            ),
          if (_silent.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Row(children: [
                Expanded(child: Text(_silent.length == 1 ? 'Um livro ficou sem resposta.' : '${_silent.length} livros ficaram sem resposta.', style: TextStyle(color: p.text))),
                TextButton(onPressed: () => _run([..._silent]), child: const Text('Tentar de novo')),
              ]),
            ),
        ],
      ]),
    );
  }
}

class _ProposalCard extends StatelessWidget {
  final _Proposal f;
  final VoidCallback? onChanged;
  const _ProposalCard(this.f, {required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return SoftCard(
      padding: const EdgeInsets.all(12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        CoverImage(f.book, width: 48, radius: 5),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(f.book.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: context.display(TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: p.text, height: 1.2))),
            const SizedBox(height: 2),
            Text('De ${joinWords([...f.writers, ...f.kept])}', style: TextStyle(color: p.muted, height: 1.35)),
            const SizedBox(height: 6),
            Wrap(spacing: 8, runSpacing: 2, children: [
              for (final h in f.helpers)
                FilterChip(
                  label: Text(h),
                  selected: !f.kept.contains(h),
                  onSelected: onChanged == null
                      ? null
                      : (on) {
                          on ? f.kept.remove(h) : f.kept.add(h);
                          onChanged!();
                        },
                ),
            ]),
          ]),
        ),
      ]),
    );
  }
}

/// Convite no índice de autores, enquanto houver o que conferir.
class RolesInvite extends StatelessWidget {
  final int count;
  const RolesInvite(this.count, {super.key});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      onTap: () => openRoles(context),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${plural(count, 'livro tem', 'livros têm')} mais de um nome como autor',
                style: TextStyle(color: p.text, fontWeight: FontWeight.w600)),
            const SizedBox(height: 2),
            Text('Quem traduziu pode estar entre eles.', style: TextStyle(color: p.muted, fontSize: 13)),
          ]),
        ),
        TextButton(onPressed: () => openRoles(context), child: const Text('Conferir')),
      ]),
    );
  }
}

void openRoles(BuildContext context) =>
    unawaited(Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const RolesPage())));
