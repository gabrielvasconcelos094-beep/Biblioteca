import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/cloth.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/undo.dart';
import '../../core/widgets.dart';
import '../../data/library_store.dart';
import '../../domain/class_answer.dart';
import '../../domain/classes.dart';
import '../books/book_picker.dart' show pickBooks;
import '../settings/ai_exchange.dart';
import '../settings/ai_review.dart';
import 'class_editor.dart';

enum _Which { without, classified, chosen }

/// Classificar com a ajuda de uma IA qualquer. Fica aberta depois de gravar: numa
/// biblioteca grande são vários pedidos.
class AiClassesPage extends StatefulWidget {
  /// Rever do zero os livros de um ano, classificados ou não: a IA não vê o que está
  /// marcado hoje, e a conferência mostra a diferença.
  final bool review;
  final int? year;
  const AiClassesPage({super.key})
      : review = false,
        year = null;
  const AiClassesPage.review({super.key, this.year}) : review = true;
  @override
  State<AiClassesPage> createState() => _AiClassesPageState();
}

class _AiClassesPageState extends State<AiClassesPage> {
  late _Which _which = withoutClasses(context.read<LibraryStore>().snap).isEmpty ? _Which.classified : _Which.without;
  Set<int> _chosen = {};
  late int? _year = reviewYear(context.read<LibraryStore>().snap, widget.year);
  final _backup = ReviewBackup();

  Future<String?> _read(String text) async {
    final store = context.read<LibraryStore>(), messenger = ScaffoldMessenger.of(context);
    final a = readClassAnswer(store.snap, text, again: widget.review || _which != _Which.without);
    if (a.total == 0) return 'Não encontrei a lista de livros nesta resposta. Peça à IA: “devolva a lista inteira em JSON”.';
    if (a.found.isEmpty && a.ideas.isEmpty) {
      return a.blank > 0
          ? 'Os livros vieram sem classificação. Este deve ser o arquivo do pedido: escolha o que a IA devolveu.'
          : a.unknown.isNotEmpty
              ? 'Nenhum livro desta resposta foi reconhecido na sua biblioteca.'
              : 'Os livros desta resposta já estão classificados assim.';
    }
    final ok = await Navigator.of(context).push(MaterialPageRoute<ClassChanges>(builder: (_) => CheckClassesPage(answers: a, review: widget.review)));
    if (ok == null || ok.isEmpty) return null;
    if (widget.review && (!mounted || !await _backup.keep(context))) return null;
    final undo = await store.changeTags(ok);
    await store.reload();
    undoSnack(messenger, '${plural(ok.length, 'livro classificado', 'livros classificados')}.', undo);
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final p = context.pal;
    if (widget.review) {
      final books = booksToReview(s, _year);
      return Scaffold(
        appBar: ClothBar(title: const Text('Rever as tags')),
        body: AiExchange(
          key: ValueKey(_year),
          books: books,
          perRequest: kClassBooksPerRequest,
          about: 'o seu vocabulário e ${plural(books.length < kClassBooksPerRequest ? books.length : kClassBooksPerRequest, 'livro', 'livros')}',
          fileName: 'biblio-rever-tags${_year == null ? '' : '-$_year'}.txt',
          subject: 'Classificação dos livros',
          request: (l) => classRequest(s, l),
          onAnswer: _read,
          choice: ReviewYears(
            year: _year,
            onPick: (y) => setState(() => _year = y),
            note: 'A IA avalia cada livro do zero, sem ver as tags de hoje. Na conferência você vê o que entra e o que sairia, e decide.',
          ),
        ),
      );
    }
    final without = withoutClasses(s);
    final classified = inShelfOrder(s, [for (final b in s.books) if (s.classesOf(b.id).isNotEmpty) b]);
    final books = switch (_which) {
      _Which.without => without,
      _Which.classified => classified,
      _Which.chosen => inShelfOrder(s, [for (final id in _chosen) ?s.book(id)]),
    };
    return Scaffold(
      appBar: ClothBar(title: const Text('Ajuda de uma IA')),
      body: AiExchange(
        key: ValueKey(_which),
        books: books,
        perRequest: kClassBooksPerRequest,
        about: 'o seu vocabulário e ${plural(books.length < kClassBooksPerRequest ? books.length : kClassBooksPerRequest, 'livro', 'livros')} a classificar',
        fileName: 'biblio-classificacoes.txt',
        subject: 'Classificação dos livros',
        request: (l) => classRequest(s, l, again: _which != _Which.without),
        onAnswer: _read,
        choice: Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: 8, runSpacing: 2, children: [
              ChoiceChip(
                label: CountLabel('Sem classificação', without.length),
                selected: _which == _Which.without,
                showCheckmark: false,
                onSelected: (_) => setState(() => _which = _Which.without),
              ),
              if (classified.isNotEmpty)
                ChoiceChip(
                  label: CountLabel('Avaliar de novo', classified.length),
                  selected: _which == _Which.classified,
                  showCheckmark: false,
                  onSelected: (_) => setState(() => _which = _Which.classified),
                ),
              ChoiceChip(
                label: _chosen.isEmpty ? const Text('Escolher os livros') : CountLabel('Escolhidos', _chosen.length),
                selected: _which == _Which.chosen,
                showCheckmark: false,
                onSelected: (_) async {
                  final ids = await pickBooks(context, title: 'Que livros?', hint: 'Toque nos livros a classificar', ok: (n) => 'Usar ${plural(n, 'livro', 'livros')}');
                  if (ids == null || ids.isEmpty || !mounted) return;
                  setState(() => (_which = _Which.chosen, _chosen = ids.toSet()));
                },
              ),
            ]),
            if (_which != _Which.without)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('O que você já marcou fica. Se a IA discordar de alguma, ela aparece na conferência e só sai se você quiser.',
                    style: TextStyle(color: p.muted, height: 1.35)),
              ),
          ]),
        ),
      ),
    );
  }
}

typedef ClassChanges = Map<int, ({Set<int> add, Set<int> remove})>;

/// A resposta, livro por livro, antes de gravar.
class CheckClassesPage extends StatefulWidget {
  final ClassAnswers answers;

  /// Revisão do zero: mostra também o que continua em cada livro.
  final bool review;
  const CheckClassesPage({super.key, required this.answers, this.review = false});
  @override
  State<CheckClassesPage> createState() => _CheckClassesPageState();
}

class _CheckClassesPageState extends State<CheckClassesPage> {
  late final _odd = [for (final a in widget.answers.found) if (a.doubts.isNotEmpty) a];
  late final _good = [for (final a in widget.answers.found) if (a.doubts.isEmpty) a];

  /// Livros que entram, e o que muda em cada um.
  late final _use = {for (final a in _good) a.book.id};
  late final _add = {for (final a in widget.answers.found) a.book.id: {for (final t in a.add) t.id}};
  final _drop = <int, Set<int>>{};

  /// Sugestões que a pessoa criou aqui.
  final _made = <TagIdea, int>{};

  /// O que a IA deixaria de fora nos livros marcados, e se já saiu tudo.
  Iterable<ClassAnswer> get _dropping => widget.answers.found.where((a) => a.drop.isNotEmpty && _use.contains(a.book.id));
  bool get _allOut => _dropping.every((a) => a.drop.every((t) => _drop[a.book.id]?.contains(t.id) ?? false));

  void _dropAll() {
    final out = !_allOut;
    setState(() {
      for (final a in _dropping) {
        _drop[a.book.id] = {if (out) for (final t in a.drop) t.id};
      }
    });
  }

  ClassChanges get _changes {
    final add = <int, Set<int>>{};
    for (final id in _use) {
      add[id] = {...?_add[id]};
    }
    for (final e in _made.entries) {
      for (final b in e.key.books) {
        (add[b] ??= {}).add(e.value);
      }
    }
    return {
      for (final e in add.entries)
        if (e.value.isNotEmpty || (_drop[e.key]?.isNotEmpty ?? false))
          e.key: (add: e.value, remove: _use.contains(e.key) ? {...?_drop[e.key]} : <int>{}),
    };
  }

  Future<void> _create(TagIdea x) async {
    final s = context.read<LibraryStore>().snap;
    final where = fold(x.dimension ?? '').trim();
    final home = s.dimensions.where((d) => fold(d.name) == where || fold(shortName(d)) == where).firstOrNull;
    final id = await editClass(context, name: x.name, categoryId: home?.id);
    if (id != null && mounted) setState(() => _made[x] = id);
  }

  Widget _row(ClassAnswer a) {
    final p = context.pal;
    final s = context.read<LibraryStore>().snap;
    final id = a.book.id, on = _use.contains(id);
    void toggle(Set<int> set, int t, bool v) => setState(() {
          v ? set.add(t) : set.remove(t);
          if (v) _use.add(id);
        });
    Widget small(String t) => Padding(padding: const EdgeInsets.only(top: 6), child: Text(t, style: TextStyle(color: p.muted, fontSize: 13)));
    return DecoratedBox(
      key: ValueKey(id),
      decoration: BoxDecoration(border: Border(top: BorderSide(color: p.muted.withValues(alpha: .28)))),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: on,
            onChanged: (v) => setState(() => v! ? _use.add(id) : _use.remove(id)),
            title: Text(a.book.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.text, fontWeight: FontWeight.w600)),
            subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.authorsOf(a.book).join(', '), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.muted, fontSize: 13)),
              for (final d in a.doubts) Padding(padding: const EdgeInsets.only(top: 3), child: Text(d, style: TextStyle(color: p.danger, fontSize: 13))),
            ]),
          ),
          if (widget.review)
            if ([for (final t in s.classesOf(id)) if (!a.drop.contains(t)) t.name] case final stay when stay.isNotEmpty) ...[
              small('Continuam: ${stay.join(', ')}'),
              if (a.add.isNotEmpty) small('Entram'),
            ],
          Wrap(spacing: 8, runSpacing: 2, children: [
            for (final t in a.add)
              FilterChip(
                label: Text(t.name),
                selected: on && _add[id]!.contains(t.id),
                onSelected: (v) => toggle(_add[id]!, t.id, on ? v : true),
              ),
          ]),
          if (a.maybe.isNotEmpty) ...[
            small('Talvez'),
            Wrap(spacing: 8, runSpacing: 2, children: [
              for (final t in a.maybe)
                FilterChip(label: Text(t.name), selected: on && _add[id]!.contains(t.id), onSelected: (v) => toggle(_add[id]!, t.id, v)),
            ]),
            for (final t in a.maybe)
              if (a.why[t.id] case final w?) small('${t.name}: $w'),
          ],
          if (a.drop.isNotEmpty) ...[
            small('A IA deixaria de fora. Toque para tirar do livro'),
            Wrap(spacing: 8, runSpacing: 2, children: [
              for (final t in a.drop)
                FilterChip(
                  avatar: const Icon(Icons.remove, size: 16),
                  label: Text(t.name),
                  selected: on && (_drop[id]?.contains(t.id) ?? false),
                  showCheckmark: false,
                  onSelected: (v) => toggle(_drop[id] ??= {}, t.id, v),
                ),
            ]),
          ],
        ]),
      ),
    );
  }

  Widget _idea(TagIdea x) {
    final p = context.pal;
    final made = _made.containsKey(x);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(x.name, style: TextStyle(color: p.text, fontWeight: FontWeight.w600, fontSize: 16)),
            Text(
                toSentence([
                  if (made) 'Criada' else if (x.reason case final r?) r.trim(),
                  if (x.books.isNotEmpty) '${made ? 'entra em' : 'em'} ${plural(x.books.length, 'livro', 'livros')} desta resposta',
                ].join(', ')),
                style: TextStyle(color: p.muted, height: 1.3)),
          ]),
        ),
        const SizedBox(width: 10),
        if (made) Icon(Icons.check, color: p.accent) else OutlinedButton(onPressed: () => _create(x), child: const Text('Criar')),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final a = widget.answers;
    final n = _changes.length;
    final rest = [
      if (a.blank > 0) '${plural(a.blank, 'livro veio', 'livros vieram')} sem resposta e ${a.blank == 1 ? 'fica como estava' : 'ficam como estavam'}.',
      if (a.same > 0) '${plural(a.same, 'livro não muda', 'livros não mudam')}: a resposta é o que você já tem.',
      if (a.unknown.isNotEmpty) unknownTitles(a.unknown),
    ];
    final rows = <Widget Function()>[
      if (_odd.isNotEmpty)
        () => CheckHead('Olhe com atenção', '${plural(_odd.length, 'livro tem', 'livros têm')} algo a estranhar. Marque só o que estiver certo.'),
      for (final x in _odd) () => _row(x),
      if (_good.isNotEmpty) () => CheckHead('Prontos para classificar', '${plural(_good.length, 'livro', 'livros')}. Toque numa classificação para deixá-la de fora.'),
      if (_dropping.isNotEmpty)
        () {
          final n = _dropping.fold(0, (n, a) => n + a.drop.length);
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: OutlinedButton(
              onPressed: _dropAll,
              child: Text(_allOut ? 'Manter o que a IA deixou de fora' : 'Tirar ${n == 1 ? 'a que' : 'as $n que'} a IA deixou de fora', textAlign: TextAlign.center),
            ),
          );
        },
      for (final x in _good) () => _row(x),
      if (a.ideas.isNotEmpty) () => const CheckHead('A IA sentiu falta', 'Não existem no seu vocabulário. Só passam a existir se você criar.'),
      for (final x in a.ideas) () => _idea(x),
      if (rest.isNotEmpty) () => Padding(padding: const EdgeInsets.fromLTRB(4, 18, 4, 0), child: Text(rest.join('\n'), style: TextStyle(color: p.muted, height: 1.4))),
    ];
    return Scaffold(
      appBar: ClothBar(title: const Text('Conferir a resposta')),
      body: ListView.builder(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), itemCount: rows.length, itemBuilder: (_, i) => rows[i]()),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton(
            onPressed: n == 0 ? null : () => Navigator.pop<ClassChanges>(context, _changes),
            child: Text(n == 0 ? 'Marque o que classificar' : 'Classificar ${plural(n, 'livro', 'livros')}'),
          ),
        ),
      ),
    );
  }
}
