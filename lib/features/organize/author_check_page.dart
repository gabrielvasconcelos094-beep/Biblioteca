import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/cloth.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/undo.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/book_repository.dart';
import '../../data/library_store.dart';
import '../../domain/suspect_authors.dart';
import '../../services/catch_up.dart';
import '../books/book_edit_page.dart';

/// Livros em que as fontes dão outro autor, à espera do sim da pessoa.
List<(BookRow, AuthorFix)> authorFixes(LibraryStore store) => AuthorChecks.read(store.setting(AuthorChecks.key)).open(store.snap);

/// O que há para corrigir, numa frase; nulo quando não há nada.
String? authorsSummary(LibraryStore store) {
  final all = authorFixes(store);
  final wrong = all.where((x) => x.$2.authors.isNotEmpty).length;
  if (wrong > 0) return '${plural(wrong, 'livro', 'livros')} com o autor errado';
  return all.isEmpty ? null : 'Confira o autor de ${plural(all.length, 'livro', 'livros')}';
}

/// Corrige os livros que entraram com o autor errado. Mostra a ficha e o que as
/// fontes dizem, lado a lado, e só muda o que ficar marcado.
class AuthorCheckPage extends StatefulWidget {
  const AuthorCheckPage({super.key});
  @override
  State<AuthorCheckPage> createState() => _AuthorCheckPageState();
}

class _AuthorCheckPageState extends State<AuthorCheckPage> {
  /// Desmarcados entre os que já chegam marcados, e marcados entre os outros.
  final _skipped = <int>{}, _picked = <int>{};

  /// O que a conferência da biblioteca inteira achou além das propostas.
  final _others = <AuthorFix>[];
  int _done = 0, _total = 0, _silent = 0;
  bool _running = false, _saving = false;

  Future<void> _checkAll(List<BookRow> books) async {
    final check = context.read<CatchUp>().authors;
    setState(() {
      _running = true;
      _others.clear();
      _done = _silent = 0;
      _total = books.length;
    });
    final queue = [...books];
    var misses = 0;
    Future<void> work() async {
      while (mounted && queue.isNotEmpty) {
        final b = queue.removeAt(0);
        final who = await check.whoWrote(b, byTitle: false);
        if (who == null) {
          _silent++;
          if (++misses >= 6) {
            // Sem internet: não adianta insistir em cada livro.
            _silent += queue.length;
            _done += queue.length;
            queue.clear();
          }
        } else {
          misses = 0;
          final was = BookRepository.decodeList(b.authors);
          if (otherPeople(was, [...who.authors, ...who.translators])) {
            _others.add(AuthorFix(bookId: b.id, title: b.title, was: was, authors: who.authors, translators: who.translators));
          }
        }
        if (mounted) setState(() => _done++);
      }
    }

    await Future.wait([for (var i = 0; i < 3; i++) work()]);
    if (mounted) setState(() => _running = false);
  }

  Future<void> _apply(List<(BookRow, AuthorFix)> chosen, List<(BookRow, AuthorFix)> known) async {
    setState(() => _saving = true);
    final store = context.read<LibraryStore>();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final undo = await store.correctAuthors({for (final (b, f) in chosen) b.id: (authors: f.authors, translators: f.translators)});
    // O que ficou desmarcado também está resolvido; os sem resposta continuam aqui.
    await store.settleAuthors([for (final (b, f) in known) if (f.authors.isNotEmpty) b, for (final (b, _) in chosen) b]);
    navigator.pop();
    undoSnack(messenger, 'Autor corrigido em ${plural(chosen.length, 'livro', 'livros')}.', undo);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final store = context.watch<LibraryStore>();
    final known = authorFixes(store);
    final ids = {for (final (b, _) in known) b.id};
    final others = [
      for (final f in _others)
        if (store.snap.book(f.bookId) case final b? when f.holds(b) && !ids.contains(b.id)) (b, f),
    ];
    final fixes = [for (final x in known) if (x.$2.authors.isNotEmpty) x];
    final unknown = [for (final x in known) if (x.$2.authors.isEmpty) x];
    final chosen = [
      for (final x in fixes) if (!_skipped.contains(x.$1.id)) x,
      for (final x in others) if (_picked.contains(x.$1.id)) x,
    ];
    final all = [for (final b in store.snap.books) if (b.isbn13 != null && b.authors != '[]') b];
    final checked = !_running && _total > 0;
    final muted = TextStyle(color: p.muted, height: 1.4);
    final title = context.display(TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: p.text, height: 1.2));

    return Scaffold(
      appBar: ClothBar(title: const Text('Conferir autores')),
      bottomNavigationBar: (fixes.isEmpty && others.isEmpty) || _running
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: FilledButton(
                  onPressed: chosen.isEmpty || _saving ? null : () => _apply(chosen, known),
                  child: Text(chosen.isEmpty ? 'Nenhum livro marcado' : 'Corrigir ${plural(chosen.length, 'livro', 'livros')}'),
                ),
              ),
            ),
      body: ListView(padding: EdgeInsets.fromLTRB(16, 18, 16, bottomGap(context, 24)), children: [
        if (fixes.isNotEmpty) ...[
          Text(fixes.length == 1 ? 'Um livro com o autor errado' : '${fixes.length} livros com o autor errado', style: title),
          const SizedBox(height: 8),
          Text('Um dos catálogos da internet deu a estes livros o nome de outra pessoa. As outras fontes dizem quem escreveu.',
              style: TextStyle(color: p.text, height: 1.45)),
          const SizedBox(height: 4),
          Text('Só o que está marcado muda, e dá para desfazer.', style: muted),
          const SizedBox(height: 14),
          for (final (b, f) in fixes)
            _FixCard(b, f,
                on: !_skipped.contains(b.id),
                onChanged: _saving ? null : (on) => setState(() => on ? _skipped.remove(b.id) : _skipped.add(b.id))),
          if (chosen.isEmpty)
            TextButton(
              onPressed: _saving ? null : () => store.settleAuthors([for (final (b, _) in fixes) b]),
              child: const Text('Deixar como estão'),
            ),
          const SizedBox(height: 18),
        ],
        if (unknown.isNotEmpty) ...[
          Text(unknown.length == 1 ? 'Um livro para você conferir' : '${unknown.length} livros para você conferir', style: title),
          const SizedBox(height: 4),
          Text('O nome pode estar errado, mas nenhuma fonte diz quem escreveu.', style: muted),
          const SizedBox(height: 14),
          for (final (b, f) in unknown) _UnknownCard(b, f, onFine: () => store.settleAuthors([b])),
          const SizedBox(height: 18),
        ],
        if (others.isNotEmpty) ...[
          Text(others.length == 1 ? 'Um livro com outro nome nas fontes' : '${others.length} livros com outro nome nas fontes', style: title),
          const SizedBox(height: 4),
          Text('Pode ser um pseudônimo, um organizador ou um engano. Marque os que quiser mudar.', style: muted),
          const SizedBox(height: 14),
          for (final (b, f) in others)
            _FixCard(b, f,
                on: _picked.contains(b.id),
                onChanged: _saving ? null : (on) => setState(() => on ? _picked.add(b.id) : _picked.remove(b.id))),
          const SizedBox(height: 18),
        ],
        if (_running) ...[
          LinearProgressIndicator(value: _total == 0 ? null : _done / _total),
          const SizedBox(height: 10),
          Text('$_done de ${plural(_total, 'livro conferido', 'livros conferidos')}', style: muted),
        ] else ...[
          if (known.isEmpty && !checked) ...[
            Text('Nenhum autor para corrigir', style: title),
            const SizedBox(height: 8),
          ],
          if (checked && others.isEmpty && _silent < _total)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text('Os autores dos outros livros são os mesmos das fontes.', style: TextStyle(color: p.text, height: 1.45)),
            ),
          if (checked && _silent > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(_silent == 1 ? 'Um livro ficou sem resposta.' : '$_silent livros ficaram sem resposta.', style: muted),
            ),
          if (all.isNotEmpty) ...[
            if (!checked)
              Text('O app pode comparar o autor de cada livro que tem ISBN com o que as fontes dizem hoje. Nada muda sem você marcar.', style: muted),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: _saving ? null : () => _checkAll(all),
              child: Text(checked ? 'Conferir de novo' : 'Conferir ${plural(all.length, 'livro', 'livros')}'),
            ),
          ],
        ],
      ]),
    );
  }
}

class _FixCard extends StatelessWidget {
  final BookRow book;
  final AuthorFix fix;
  final bool on;
  final ValueChanged<bool>? onChanged;
  const _FixCard(this.book, this.fix, {required this.on, required this.onChanged});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final to = joinWords(fix.authors);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: MergeSemantics(
        child: SoftCard(
          padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
          onTap: onChanged == null ? null : () => onChanged!(!on),
          child: Row(children: [
            CoverImage(book, width: 48, radius: 5),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _BookTitle(book.title),
                const SizedBox(height: 4),
                Text('Na ficha: ${joinWords(fix.was)}',
                    style: TextStyle(color: p.muted, height: 1.35, decoration: on ? TextDecoration.lineThrough : null)),
                Text('Nas fontes: $to', style: TextStyle(color: p.text, fontWeight: FontWeight.w600, height: 1.35)),
                if (fix.translators.isNotEmpty) Text('Tradução: ${joinWords(fix.translators)}', style: TextStyle(color: p.muted, fontSize: 13, height: 1.35)),
              ]),
            ),
            Checkbox(value: on, onChanged: onChanged == null ? null : (v) => onChanged!(v ?? false)),
          ]),
        ),
      ),
    );
  }
}

class _UnknownCard extends StatelessWidget {
  final BookRow book;
  final AuthorFix fix;
  final VoidCallback onFine;
  const _UnknownCard(this.book, this.fix, {required this.onFine});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SoftCard(
        padding: const EdgeInsets.fromLTRB(12, 12, 8, 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          CoverImage(book, width: 48, radius: 5),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _BookTitle(book.title),
              const SizedBox(height: 4),
              Text('Na ficha: ${joinWords(fix.was)}', style: TextStyle(color: p.muted, height: 1.35)),
              Wrap(alignment: WrapAlignment.end, children: [
                TextButton(onPressed: onFine, child: const Text('Está certo')),
                TextButton(
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => BookEditPage(bookId: book.id))),
                  child: const Text('Mudar o autor'),
                ),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _BookTitle extends StatelessWidget {
  final String text;
  const _BookTitle(this.text);
  @override
  Widget build(BuildContext context) => Text(text,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: context.display(TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: context.pal.text, height: 1.2)));
}

/// Aviso no Início, só enquanto houver autor para corrigir.
class AuthorFixBanner extends StatelessWidget {
  const AuthorFixBanner({super.key});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final store = context.watch<LibraryStore>();
    final n = authorFixes(store).length;
    if (n == 0) return const SizedBox.shrink();
    final wrong = authorFixes(store).any((x) => x.$2.authors.isNotEmpty);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: SoftCard(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        onTap: () => openAuthorCheck(context),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(authorsSummary(store)!,
                  style: TextStyle(color: p.text, fontWeight: FontWeight.w600, fontSize: 15.5)),
              const SizedBox(height: 3),
              Text(wrong ? 'Veja o que as fontes dizem e corrija de uma vez.' : 'Nenhuma fonte diz quem escreveu.', style: TextStyle(color: p.muted, fontSize: 13.5, height: 1.3)),
            ]),
          ),
          TextButton(onPressed: () => openAuthorCheck(context), child: Text(wrong ? 'Corrigir' : 'Conferir')),
        ]),
      ),
    );
  }
}

void openAuthorCheck(BuildContext context) =>
    unawaited(Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AuthorCheckPage())));
