import 'dart:async';

import 'package:book_lookup/book_lookup.dart';
import 'package:flutter/material.dart';
import 'package:isbn_core/isbn_core.dart';
import 'package:provider/provider.dart';

import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/undo.dart';
import '../../data/app_database.dart';
import '../../data/book_repository.dart';
import '../../data/cover_store.dart';
import '../../data/library_store.dart';
import '../../domain/found_data.dart';
import '../add_book/add_book_flow.dart';
import '../add_book/book_search_page.dart';
import 'book_edit_page.dart';

/// "Falta a capa." / "Faltam a capa, o idioma e as páginas."
String missingText(List<String> missing) =>
    '${missing.length == 1 && !missing.first.startsWith('as ') ? 'Falta' : 'Faltam'} ${joinWords(missing)}.';

Isbn13? _isbnOf(BookRow b) => switch (b.isbn13 == null ? null : parseManual(b.isbn13!)) {
      IsbnAccepted(:final isbn) => isbn,
      _ => null,
    };

Future<BookSearchResult?> _pickEdition(BuildContext context, BookRow b) => Navigator.of(context).push<BookSearchResult>(
      MaterialPageRoute(
        builder: (_) => BookSearchPage(
          initial: onlyIsbn(b) ? '' : [b.title, ?BookRepository.decodeList(b.authors).firstOrNull].join(' '),
          forIsbn: _isbnOf(b),
          forBook: true,
        ),
      ),
    );

/// Procura nas fontes o que falta na ficha de um livro que já está na biblioteca.
/// Com ISBN, pergunta por ele; sem, a pessoa escolhe a edição pelo título. Nada
/// muda sem ser visto: o que preenche um espaço vazio vem marcado; o que é
/// diferente do que está na ficha, não.
Future<void> completeBook(BuildContext context, BookRow b) async {
  BookSearchResult? picked;
  if (_isbnOf(b) == null) {
    picked = await _pickEdition(context, b);
    if (picked == null || !context.mounted) return;
  }
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _CompleteSheet(book: b, picked: picked, messenger: ScaffoldMessenger.of(context)),
  );
}

class _CompleteSheet extends StatefulWidget {
  final BookRow book;
  final BookSearchResult? picked;
  final ScaffoldMessengerState messenger;
  const _CompleteSheet({required this.book, required this.picked, required this.messenger});
  @override
  State<_CompleteSheet> createState() => _CompleteSheetState();
}

class _CompleteSheetState extends State<_CompleteSheet> {
  static const _coverKey = 'cover';
  late BookSearchResult? _picked = widget.picked;
  late final _isbn = _isbnOf(widget.book);

  bool _busy = true, _coverBusy = false, _saving = false;
  LookupFailure? _failure;
  BookDraft? _draft;
  List<FoundField> _fields = const [];
  CoverImageData? _cover;
  final _on = <String>{};
  int _round = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_ask());
  }

  Future<void> _ask() async {
    final round = ++_round;
    setState(() {
      _busy = true;
      _failure = null;
      _draft = null;
      _fields = const [];
      _cover = null;
      _on.clear();
    });
    final flow = context.read<AddBookFlow>();
    final covers = context.read<CoverStore>();
    final store = context.read<LibraryStore>();
    final b = widget.book, picked = _picked;
    // A edição escolhida pelo título vence; o ISBN dela completa o que faltar.
    var m = picked?.toMetadata(forIsbn: _isbn ?? picked.isbn);
    LookupFailure? failure;
    final ask = picked == null ? _isbn : picked.isbn;
    if (ask != null) {
      final r = await flow.find(ask);
      m = m == null ? r.metadata : m.filledFrom(r.metadata);
      failure = m == null ? r.failure : null;
    }
    if (!mounted || round != _round) return;
    final draft = m != null ? BookDraft.fromMetadata(m) : (picked == null ? null : BookDraft.fromResult(picked));
    final taken = draft?.isbn13 != null && store.snap.books.any((x) => x.id != b.id && x.isbn13 == draft!.isbn13);
    final urls = b.coverFile != null || draft == null
        ? const <String>[]
        : m != null
            ? coverCandidates(m.isbn13, m)
            : picked!.coverUrls;
    setState(() {
      _busy = false;
      _failure = failure;
      _draft = draft;
      _fields = draft == null ? const [] : foundFields(b, draft, isbnTaken: taken);
      _on.addAll([for (final f in _fields) if (f.fills) f.key]);
      _coverBusy = urls.isNotEmpty;
    });
    if (urls.isEmpty) return;
    final c = await covers.fetchFirst(urls);
    if (!mounted || round != _round) return;
    setState(() {
      _coverBusy = false;
      _cover = c;
      if (c != null) _on.add(_coverKey);
    });
  }

  Future<void> _other() async {
    final r = await _pickEdition(context, widget.book);
    if (r == null || !mounted) return;
    _picked = r;
    await _ask();
  }

  void _byHand() {
    final nav = Navigator.of(context);
    nav.pop();
    nav.push(MaterialPageRoute<void>(builder: (_) => BookEditPage(bookId: widget.book.id)));
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final store = context.read<LibraryStore>();
    final repo = context.read<BookRepository>();
    final covers = context.read<CoverStore>();
    final nav = Navigator.of(context);
    final b = widget.book, n = _on.length;
    final cover = _on.contains(_coverKey) ? _cover : null;
    final undo = await store.undoable(b.id, () async {
      await repo.applyChosen(b, _draft!, _on, hasCover: cover != null);
      if (cover != null) await repo.setCover(b.id, await covers.save(b.id, cover));
      // Ficha completa não precisa mais esperar por uma fonte.
      if (b.isbn13 != null && (!onlyIsbn(b) || _on.contains('title'))) await repo.removePending(b.isbn13!);
    });
    nav.pop();
    undoSnack(widget.messenger, '${plural(n, 'dado entrou', 'dados entraram')} na ficha.', undo);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final b = widget.book;
    final fills = [for (final f in _fields) if (f.fills) f], differs = [for (final f in _fields) if (!f.fills) f];
    final nothing = !_busy && !_coverBusy && _fields.isEmpty && _cover == null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Completar a ficha', style: context.display(TextStyle(fontSize: 21, fontWeight: FontWeight.w600, color: p.text))),
        Text(b.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.muted)),
        const SizedBox(height: 14),
        if (_busy) ...[
          const LinearProgressIndicator(minHeight: 3),
          const SizedBox(height: 14),
          Text('Perguntando às fontes…', style: TextStyle(color: p.muted)),
          const SizedBox(height: 24),
        ] else if (_draft == null || nothing)
          _Nothing(
            failure: _draft == null ? _failure : null,
            left: missingData(b),
            onRetry: _failure == null || _failure == LookupFailure.notFound ? null : _ask,
            onTitle: _other,
            onHand: _byHand,
          )
        else ...[
          Flexible(
            child: SingleChildScrollView(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (_coverBusy)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(children: [
                      const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                      const SizedBox(width: 12),
                      Expanded(child: Text('Procurando a capa…', style: TextStyle(color: p.muted))),
                    ]),
                  ),
                if (_cover != null)
                  _Row(
                    on: _on.contains(_coverKey),
                    onTap: () => _flip(_coverKey),
                    label: 'Capa',
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: Image.memory(_cover!.bytes, width: 58, height: 86, fit: BoxFit.cover),
                      ),
                    ),
                  ),
                for (final f in fills)
                  _Row(
                    on: _on.contains(f.key),
                    onTap: () => _flip(f.key),
                    label: f.label,
                    child: Text(f.found, maxLines: 3, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.text, height: 1.3)),
                  ),
                if (differs.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 14, bottom: 2),
                    child: Text('Diferente do que está na ficha', style: TextStyle(color: p.text, fontWeight: FontWeight.w700, fontSize: 15)),
                  ),
                  Text('Marque só o que quiser trocar.', style: TextStyle(color: p.muted, fontSize: 13)),
                  for (final f in differs)
                    _Row(
                      on: _on.contains(f.key),
                      onTap: () => _flip(f.key),
                      label: f.label,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(f.found, maxLines: 3, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.text, height: 1.3)),
                        Text('Na ficha: ${f.now}',
                            maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.muted, fontSize: 13, height: 1.3)),
                      ]),
                    ),
                ],
              ]),
            ),
          ),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: _on.isEmpty || _saving ? null : _save,
            child: Text(_on.isEmpty ? 'Nada marcado' : 'Pôr ${plural(_on.length, 'dado', 'dados')} na ficha'),
          ),
          TextButton(onPressed: _saving ? null : _other, child: const Text('Escolher outra edição')),
        ],
      ]),
    );
  }

  void _flip(String key) => setState(() => _on.contains(key) ? _on.remove(key) : _on.add(key));
}

class _Row extends StatelessWidget {
  final bool on;
  final VoidCallback onTap;
  final String label;
  final Widget child;
  const _Row({required this.on, required this.onTap, required this.label, required this.child});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return MergeSemantics(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Checkbox(value: on, onChanged: (_) => onTap(), materialTapTargetSize: MaterialTapTargetSize.shrinkWrap),
            const SizedBox(width: 8),
            SizedBox(width: 86, child: Padding(padding: const EdgeInsets.only(top: 10), child: Text(label, style: TextStyle(color: p.muted)))),
            Expanded(child: Padding(padding: const EdgeInsets.only(top: 10), child: child)),
          ]),
        ),
      ),
    );
  }
}

/// Nada a pôr na ficha: por quê, e o que ainda dá para fazer.
class _Nothing extends StatelessWidget {
  final LookupFailure? failure;
  final List<String> left;
  final VoidCallback? onRetry;
  final VoidCallback onTitle, onHand;
  const _Nothing({required this.failure, required this.left, required this.onRetry, required this.onTitle, required this.onHand});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final (title, text) = switch (failure) {
      LookupFailure.notFound => (
          'As fontes não têm este ISBN',
          'Procure pelo título: o ISBN do seu exemplar continua na ficha.',
        ),
      LookupFailure.rateLimited => ('As fontes pediram para esperar', 'Tente de novo daqui a alguns minutos.'),
      LookupFailure.network || LookupFailure.inconclusive => ('Nenhuma fonte respondeu', 'Confira a internet e tente de novo.'),
      null => (
          'Nada de novo nas fontes',
          left.isEmpty ? 'A ficha já tem tudo o que elas sabem.' : '${missingText(left)} Outra edição pode ter.',
        ),
    };
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(title, style: TextStyle(color: p.text, fontWeight: FontWeight.w600, fontSize: 16)),
      const SizedBox(height: 4),
      Text(text, style: TextStyle(color: p.muted, height: 1.35)),
      const SizedBox(height: 18),
      if (onRetry != null) ...[
        FilledButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh), label: const Text('Tentar de novo')),
        const SizedBox(height: 8),
        OutlinedButton.icon(onPressed: onTitle, icon: const Icon(Icons.search), label: const Text('Procurar pelo título')),
      ] else
        FilledButton.icon(onPressed: onTitle, icon: const Icon(Icons.search), label: const Text('Procurar pelo título')),
      TextButton(onPressed: onHand, child: const Text('Preencher à mão')),
    ]);
  }
}
