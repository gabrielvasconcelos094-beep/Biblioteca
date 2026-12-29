import 'dart:async';

import 'package:book_lookup/book_lookup.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:isbn_core/isbn_core.dart';
import 'package:provider/provider.dart';

import '../../core/cloth.dart';
import '../../core/country_field.dart';
import '../../core/languages.dart';
import '../../core/prefs.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/book_repository.dart';
import '../../data/cover_store.dart';
import '../../data/library_store.dart';
import '../../domain/snapshot.dart' show Snapshot;
import '../settings/data_sources_page.dart';
import '../books/book_edit_page.dart';
import 'add_book_sheet.dart';
import 'add_done.dart';
import 'entry_fields.dart';

/// Busca por título/autor na internet e cadastra o escolhido (ou devolve o que
/// já estava na biblioteca); `null` se desistiu.
Future<AddOutcome?> searchAndAddBook(BuildContext context, {String initial = '', AddAs addAs = AddAs.none, bool passing = false}) async {
  final r = await Navigator.of(context)
      .push<BookSearchResult>(MaterialPageRoute(builder: (_) => BookSearchPage(initial: initial)));
  if (r == null || !context.mounted) return null;
  return addSearchResult(context, r, addAs: addAs, passing: passing);
}

/// Cadastra um resultado: com ISBN, passa pela folha de confirmação normal
/// (que completa os dados pelo ISBN); sem ISBN, uma confirmação própria.
Future<AddOutcome?> addSearchResult(BuildContext context, BookSearchResult r, {AddAs addAs = AddAs.none, bool passing = false}) async {
  final repo = context.read<BookRepository>();
  if (r.isbn != null) {
    // No meio de outra tarefa (a lista da meta, por exemplo), o que já é da biblioteca
    // serve; fora dela, a folha mostra o livro que já está aqui e pergunta.
    final existing = passing ? await repo.findByIsbn(r.isbn!) : null;
    if (existing != null) {
      if (context.mounted) toast(context, 'Já está na sua biblioteca.');
      return AddOutcome(existing.id, added: false);
    }
    if (!context.mounted) return null;
    return showAddBookSheet(context, r.isbn!, seed: r.toMetadata(), addAs: addAs, passing: passing);
  }
  final same = _sameTitle(context.read<LibraryStore>(), r);
  if (same != null) {
    if (passing) {
      toast(context, 'Já está na sua biblioteca.');
      return AddOutcome(same, added: false);
    }
    switch (await _askCopy(context, same)) {
      case true:
        break;
      case false:
        return AddOutcome(same, added: false);
      case null:
        return null;
    }
    if (!context.mounted) return null;
  }
  AddOutcome? saved;
  final out = await showSheet<AddOutcome>(
    context: context,
    builder: (_) => _NoIsbnSheet(result: r, addAs: addAs, passing: passing, onSaved: (o) => saved = o),
  );
  return out ?? saved;
}

/// O livro já está aqui: mostra qual é e pergunta. Verdadeiro = cadastrar outro exemplar,
/// falso = abrir o que já existe.
Future<bool?> _askCopy(BuildContext context, int id) => showSheet<bool>(
      context: context,
      builder: (ctx) {
        final s = ctx.watch<LibraryStore>().snap;
        final b = s.book(id);
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (b != null) AlreadyHere(b),
            const SizedBox(height: 14),
            FilledButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Abrir a ficha')),
            const SizedBox(height: 8),
            OutlinedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Cadastrar outro exemplar')),
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Fechar')),
          ]),
        );
      },
    );

int? _sameTitle(LibraryStore store, BookSearchResult r) {
  String n(String s) => s.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();
  for (final b in store.snap.books) {
    if (n(b.title) != n(r.title)) continue;
    final a = BookRepository.decodeList(b.authors);
    if (r.authors.isEmpty || a.isEmpty || n(a.first) == n(r.authors.first)) return b.id;
  }
  return null;
}

/// Idiomas de quem lê, do mais para o menos presente na biblioteca. O padrão das
/// configurações vem na frente; sem nada disso, português.
List<String> readingLanguages(Snapshot s, String preferred) {
  final n = <String, int>{};
  for (final b in s.books) {
    if (b.languageCode case final l?) n[l] = (n[l] ?? 0) + 1;
  }
  final used = n.keys.toList()..sort((a, b) => n[b]!.compareTo(n[a]!));
  return {if (preferred.isNotEmpty) preferred, ...used, if (used.isEmpty && preferred.isEmpty) 'pt'}.toList();
}

class BookSearchPage extends StatefulWidget {
  final String initial;

  /// Código já lido no exemplar: a escolha só empresta os dados do livro.
  final Isbn13? forIsbn;

  /// O livro já está na biblioteca: a escolha completa a ficha dele.
  final bool forBook;
  const BookSearchPage({super.key, this.initial = '', this.forIsbn, this.forBook = false});
  @override
  State<BookSearchPage> createState() => _BookSearchPageState();
}

class _BookSearchPageState extends State<BookSearchPage> {
  late final _q = TextEditingController(text: widget.initial);
  Timer? _debounce;
  StreamSubscription<SearchSnapshot>? _sub;
  List<BookSearchResult>? _results;
  SearchSnapshot? _last;
  bool _loading = false;
  String _searched = '';
  int _gen = 0;

  /// A pessoa já está mexendo na lista: o que chega depois entra no fim, sem tirar
  /// do lugar o que ela está vendo.
  bool _reading = false;

  /// Só este idioma; nulo = todos, com os de quem lê na frente.
  String? _only;

  /// Idiomas vistos na busca sem filtro, para oferecer.
  List<String> _seen = const [];

  /// A escolha só empresta os dados para um livro que já existe.
  bool get _lending => widget.forBook || widget.forIsbn != null;

  @override
  void initState() {
    super.initState();
    if (widget.initial.trim().length >= 2) _run(widget.initial);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _sub?.cancel();
    _q.dispose();
    super.dispose();
  }

  void _changed(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 450), () => _run(v));
    setState(() {});
  }

  Future<void> _run(String v, {String? only}) async {
    final q = v.trim();
    unawaited(_sub?.cancel());
    if (q.length < 2) {
      _gen++;
      setState(() {
        _results = null;
        _loading = false;
        _only = null;
        _seen = const [];
      });
      return;
    }
    final gen = ++_gen;
    final store = context.read<LibraryStore>();
    setState(() {
      _loading = true;
      _reading = false;
      _only = only;
      if (q != _searched) _seen = const [];
    });
    // Mostra cada fonte assim que responde; a mais lenta não segura as outras.
    _sub = context
        .read<BookSearch>()
        .watch(q, readIn: readingLanguages(store.snap, store.defaultLanguage), only: only, clubs: true)
        .listen((r) {
      if (!mounted || gen != _gen || (r.results.isEmpty && !r.done)) return;
      setState(() {
        _last = r;
        _results = _reading && _searched == q ? r.keeping(_results ?? const []).results : r.results;
        _searched = q;
        _loading = !r.done;
        if (only == null) _seen = {for (final x in r.results) ?x.languageCode}.toList();
      });
    });
  }

  /// Escolhe um idioma (ou volta a todos) e procura de novo, só nele.
  void _pickLanguage(String? code) {
    _debounce?.cancel();
    if (code != _only) _run(_q.text, only: code);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final store = context.watch<LibraryStore>();
    final owned = {for (final b in store.snap.books) ?b.isbn13};
    final results = _results;
    return Scaffold(
      appBar: ClothBar(title: const Text('Buscar livro')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
          child: TextField(
            textAlignVertical: TextAlignVertical.center,
            controller: _q,
            autofocus: widget.initial.isEmpty,
            textInputAction: TextInputAction.search,
            onChanged: _changed,
            onSubmitted: (v) {
              _debounce?.cancel();
              _run(v);
            },
            decoration: InputDecoration(
              hintText: 'Título, autor ou os dois',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _q.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Limpar',
                      icon: const Icon(Icons.close),
                      onPressed: () {
                        _q.clear();
                        _run('');
                      },
                    ),
            ),
          ),
        ),
        if (_lending)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(
                'Escolha a edição igual à sua. ${widget.forIsbn == null ? 'Você confere antes de mudar a ficha.' : 'O ${widget.forBook ? 'ISBN da ficha' : 'código que você leu'} (${widget.forIsbn}) é mantido.'}',
                style: TextStyle(color: p.muted, fontSize: 13)),
          ),
        if (results != null || _only != null)
          _Languages(
            codes: {...readingLanguages(store.snap, store.defaultLanguage), ..._seen, ?_only}.take(10).toList(),
            current: _only,
            onPick: _pickLanguage,
          ),
        SizedBox(height: 3, child: _loading ? const LinearProgressIndicator() : null),
        Expanded(
          child: results == null
              ? _Hint(loading: _loading)
              : results.isEmpty
                  ? _Empty(
                      query: _searched,
                      last: _last,
                      onRetry: () => _run(_searched, only: _only),
                      forIsbn: _lending,
                      language: _only,
                      onAnyLanguage: () => _pickLanguage(null))
                  : Listener(
                      onPointerDown: (_) => _reading = true,
                      child: ListView.separated(
                      padding: EdgeInsets.fromLTRB(16, 8, 16, bottomGap(context, 32)),
                      itemCount: results.length + 1,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (_, i) {
                        if (i == results.length) {
                          return Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              '${_answered(_last)}Não achou a edição certa? '
                              'Escreva também a editora ou o autor${_lending ? '' : ', ou cadastre à mão'}.',
                              style: TextStyle(color: p.muted, fontSize: 12.5),
                            ),
                          );
                        }
                        final r = results[i];
                        return _ResultTile(
                          key: ValueKey(r.key),
                          result: r,
                          showLanguage: _only == null,
                          owned: r.isbn != null && owned.contains(r.isbn!.value),
                          onTap: () => Navigator.pop(context, r),
                        );
                      },
                    )),
        ),
      ]),
    );
  }
}

/// Em que idioma procurar: os de quem lê primeiro, depois os que apareceram.
class _Languages extends StatelessWidget {
  final List<String> codes;
  final String? current;
  final ValueChanged<String?> onPick;
  const _Languages({required this.codes, required this.current, required this.onPick});
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(spacing: 8, children: [
          for (final c in <String?>[null, ...codes])
            ChoiceChip(
              label: Text(c == null ? 'Todos' : languageLabel(c)),
              selected: c == current,
              showCheckmark: false,
              onSelected: (_) => onPick(c),
            ),
        ]),
      );
}

String _answered(SearchSnapshot? s) =>
    s == null || s.answered.isEmpty ? '' : 'Fontes: ${s.answered.map(sourceShortLabel).join(', ')}. ';

class _Hint extends StatelessWidget {
  final bool loading;
  const _Hint({required this.loading});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    if (loading) return const SizedBox.shrink();
    return ListView(padding: EdgeInsets.fromLTRB(24, 28, 24, bottomGap(context, 24)), children: [
      Icon(Icons.travel_explore, size: 44, color: p.muted),
      const SizedBox(height: 12),
      Text('Encontre pelo nome',
          textAlign: TextAlign.center,
          style: context.display(TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: p.text))),
      const SizedBox(height: 6),
      Text(
        'Digite o título, o autor ou os dois juntos, como “dom casmurro machado”. '
        'Se quer uma edição, junte a editora: “fausto 34”, “mrs dalloway penguin”. '
        'Os dados e a capa vêm da internet; você confere antes de salvar.',
        textAlign: TextAlign.center,
        style: TextStyle(color: p.muted, height: 1.35),
      ),
    ]);
  }
}

class _Empty extends StatelessWidget {
  final String query;
  final SearchSnapshot? last;
  final VoidCallback onRetry, onAnyLanguage;
  final bool forIsbn;
  final String? language;
  const _Empty(
      {required this.query,
      required this.last,
      required this.onRetry,
      required this.forIsbn,
      required this.language,
      required this.onAnyLanguage});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final failed = last?.allFailed ?? false;
    final limited = failed && last!.failures.values.contains(SearchFailure.rateLimited);
    return ListView(padding: EdgeInsets.fromLTRB(24, 28, 24, bottomGap(context, 24)), children: [
      Icon(failed ? (limited ? Icons.hourglass_bottom : Icons.wifi_off) : Icons.search_off, size: 40, color: p.muted),
      const SizedBox(height: 10),
      Text(
          failed
              ? (limited ? 'As fontes pediram para esperar' : 'Sem conexão com as fontes de livros')
              : 'Nada encontrado para “$query”${language == null ? '' : ' em ${languageLabel(language).toLowerCase()}'}',
          textAlign: TextAlign.center,
          style: context.display(TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: p.text))),
      const SizedBox(height: 6),
      Text(
          failed
              ? 'A busca não chegou a ser feita: isto não quer dizer que o livro não exista.'
              : (language == null
                  ? 'Tente menos palavras ou só o sobrenome do autor.'
                  : 'Pode haver em outros idiomas.'),
          textAlign: TextAlign.center,
          style: TextStyle(color: p.muted)),
      const SizedBox(height: 18),
      GoogleKeyHint(margin: const EdgeInsets.only(bottom: 14), onSaved: onRetry),
      Wrap(alignment: WrapAlignment.center, spacing: 10, runSpacing: 8, children: [
        if (failed) FilledButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh), label: const Text('Tentar de novo')),
        if (!failed && language != null) FilledButton(onPressed: onAnyLanguage, child: const Text('Ver em todos os idiomas')),
        if (!forIsbn)
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context)
                .pushReplacement(MaterialPageRoute<void>(builder: (_) => const BookEditPage())),
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Cadastrar à mão'),
          ),
      ]),
    ]);
  }
}

class _ResultTile extends StatelessWidget {
  final BookSearchResult result;
  final bool owned, showLanguage;
  final VoidCallback onTap;
  const _ResultTile({super.key, required this.result, required this.owned, required this.showLanguage, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final r = result;
    final details = [
      if (showLanguage && r.languageCode != null) languageLabel(r.languageCode),
      if (r.year != null) '${r.year}',
      ?r.publisher,
      if (r.pageCount case final n?) plural(n, 'página', 'páginas'),
    ].join(', ');
    return SoftCard(
      onTap: onTap,
      padding: const EdgeInsets.all(12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: SizedBox(width: 52, height: 76, child: _NetCover(result: r)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(r.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: context.display(TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: p.text, height: 1.2))),
            if (r.subtitle case final s? when s.trim().isNotEmpty)
              Text(toSentence(s.trim()), maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.text, fontSize: 13, height: 1.25)),
            if (r.authors.isNotEmpty)
              Text(r.authors.join(', '), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.muted)),
            if (details.isNotEmpty) ...[
              const SizedBox(height: 3),
              Text(details, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.muted, fontSize: 12)),
            ],
            const SizedBox(height: 6),
            if (owned)
              _Badge(icon: Icons.check_circle, text: 'Na sua biblioteca', color: p.ok)
            else if (r.isbn == null)
              _Badge(icon: Icons.info_outline, text: 'Sem ISBN nesta fonte', color: p.muted),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 4, top: 2),
          child: Icon(owned ? Icons.chevron_right : Icons.add_circle_outline, color: p.accent),
        ),
      ]),
    );
  }
}

class _Badge extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;
  const _Badge({required this.icon, required this.text, required this.color});
  @override
  Widget build(BuildContext context) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: 14, color: color),
      const SizedBox(width: 4),
      Flexible(
        child: Text(text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12, color: color, fontWeight: FontWeight.w600)),
      ),
    ]);
  }
}

/// Capa da internet com a encadernação gerada enquanto carrega. Sem capa na
/// fonte (ou se ela falhar), tenta a imagem de catálogo do ISBN.
class _NetCover extends StatefulWidget {
  final BookSearchResult result;
  const _NetCover({required this.result});
  @override
  State<_NetCover> createState() => _NetCoverState();
}

class _NetCoverState extends State<_NetCover> {
  /// A primeira URL de cada fonte costuma ser a versão grande; para a lista, a
  /// menor (última do Google) carrega mais rápido.
  late List<String> _urls = _of(widget.result);
  static List<String> _of(BookSearchResult r) => [
        ?r.coverUrls.where((u) => !u.contains('fife=')).firstOrNull ?? r.coverUrls.firstOrNull,
        if (r.isbn case final i?) ?amazonIsbnCover(i),
      ];
  int _at = 0;
  ImageStream? _stream;
  ImageInfo? _image;
  late final _listener = ImageStreamListener((info, _) {
    // Um pixel em branco é como o catálogo diz "não tenho".
    if (info.image.width < 10) {
      info.dispose();
      return _next();
    }
    setState(() {
      _image?.dispose();
      _image = info;
    });
  }, onError: (_, _) => _next());

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_stream == null) _load();
  }

  /// Outra fonte completou o resultado e pode ter trazido a capa que faltava.
  @override
  void didUpdateWidget(_NetCover old) {
    super.didUpdateWidget(old);
    if (_image != null) return;
    final urls = _of(widget.result);
    if (listEquals(urls, _urls)) return;
    _stop();
    _urls = urls;
    _at = 0;
    _load();
  }

  void _load() {
    if (_at >= _urls.length) return;
    final url = _urls[_at];
    if (!url.contains('#')) return _show(NetworkImage(url));
    // A foto de uma caixa do Clube: a capa ainda precisa ser recortada dela.
    unawaited(context.read<CoverStore>().fetch(url).then((c) {
      if (!mounted || _stream != null || _image != null || _at >= _urls.length || _urls[_at] != url) return;
      c == null ? _next() : _show(MemoryImage(c.bytes));
    }));
  }

  void _show(ImageProvider image) => _stream = image.resolve(createLocalImageConfiguration(context))..addListener(_listener);

  void _stop() {
    _stream?.removeListener(_listener);
    _stream = null;
  }

  void _next() {
    _stop();
    _at++;
    if (mounted) _load();
  }

  @override
  void dispose() {
    _stop();
    _image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _image == null
      ? BookCoverArt(
          title: widget.result.title,
          author: widget.result.authors.isEmpty ? null : widget.result.authors.first,
          width: 52,
          height: 76)
      : RawImage(image: _image!.image, fit: BoxFit.cover);
}

/// Confirmação de um resultado sem ISBN: mostra o que será salvo e baixa a capa.
class _NoIsbnSheet extends StatefulWidget {
  final BookSearchResult result;
  final AddAs addAs;
  final bool passing;
  final ValueChanged<AddOutcome> onSaved;
  const _NoIsbnSheet({required this.result, required this.addAs, required this.passing, required this.onSaved});
  @override
  State<_NoIsbnSheet> createState() => _NoIsbnSheetState();
}

class _NoIsbnSheetState extends State<_NoIsbnSheet> {
  CoverImageData? _cover;
  bool _coverDone = false;
  bool _saving = false;
  late final _entry = EntryChoice(widget.addAs);
  late final _origin = OriginChoice(widget.result.club?.country, widget.result.club?.written);
  ({int id, List<String> facts})? _done;

  @override
  void initState() {
    super.initState();
    unawaited(() async {
      final c = await context.read<CoverStore>().fetchFirst(widget.result.coverUrls);
      if (mounted) {
        setState(() {
          _cover = c;
          _coverDone = true;
        });
      }
    }());
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final r = widget.result;
    final repo = context.read<BookRepository>();
    final covers = context.read<CoverStore>();
    final store = context.read<LibraryStore>();
    final id = await repo.insert(BookDraft.fromResult(r, originCountry: _origin.country, originalYear: _origin.year));
    widget.onSaved(AddOutcome(id, next: widget.passing ? AfterAdd.open : AfterAdd.stay));
    if (_cover != null) await repo.setCover(id, await covers.save(id, _cover!));
    await _entry.apply(store, id);
    await store.reload();
    if (mounted) setState(() => _done = (id: id, facts: _entry.facts(store.snap, id, Fmt.of(store))));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final r = widget.result;
    if (_done case final d?) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
        child: SingleChildScrollView(
          child: AddDone(
            bookId: d.id,
            facts: d.facts,
            passing: widget.passing,
            another: 'Adicionar outro livro',
            onOpen: () => Navigator.pop(context, AddOutcome(d.id)),
            onAnother: () => Navigator.pop(context, AddOutcome(d.id, next: AfterAdd.another)),
            onClose: () => Navigator.pop(context, AddOutcome(d.id, next: widget.passing ? AfterAdd.open : AfterAdd.stay)),
          ),
        ),
      );
    }
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 18, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
       Flexible(child: SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              width: 84,
              height: 124,
              child: _cover != null
                  ? Image.memory(_cover!.bytes, fit: BoxFit.cover)
                  : Stack(fit: StackFit.expand, children: [
                      BookCoverArt(
                          title: r.title, author: r.authors.isEmpty ? null : r.authors.first, width: 84, height: 124),
                      if (!_coverDone)
                        const Center(
                            child: SizedBox(
                                width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))),
                    ]),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(r.title,
                  style: context.display(TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: p.text, height: 1.2))),
              if (r.authors.isNotEmpty) Text(r.authors.join(', '), style: TextStyle(color: p.muted)),
              const SizedBox(height: 6),
              if (r.pageCount case final n?) Text(plural(n, 'página', 'páginas'), style: TextStyle(color: p.muted, fontSize: 13)),
              if (r.year != null) Text('Publicado em ${r.year}', style: TextStyle(color: p.muted, fontSize: 13)),
            ]),
          ),
        ]),
        const SizedBox(height: 14),
        Text('Esta fonte não informa o ISBN da edição. Você pode completar depois em “Editar dados”.',
            style: TextStyle(color: p.muted, fontSize: 13)),
        const SizedBox(height: 14),
        EntryFields(choice: _entry, goals: !widget.passing),
        const SizedBox(height: 18),
        Text('Sobre a obra, se quiser contar', style: TextStyle(color: p.muted, fontSize: 13)),
        const SizedBox(height: 6),
        OriginFields(choice: _origin, authors: r.authors),
        const SizedBox(height: 12),
       ]))),
        const SizedBox(height: 10),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Salvando…' : 'Adicionar à biblioteca'),
        ),
        TextButton(onPressed: _saving ? null : () => Navigator.pop(context), child: const Text('Cancelar')),
      ]),
    );
  }
}
