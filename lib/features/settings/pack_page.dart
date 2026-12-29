import 'dart:async';

import 'package:book_lookup/book_lookup.dart' show BookSearch, clubCovers, sameAuthor, titleKey;
import 'package:flutter/material.dart';
import 'package:isbn_core/isbn_core.dart';
import 'package:provider/provider.dart';

import '../../core/cloth.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart' show BookRow;
import '../../data/book_repository.dart';
import '../../data/cover_store.dart';
import '../../data/library_store.dart';
import '../../services/import/book_pack.dart';
import '../../services/import/incoming.dart';
import '../../services/import/pack_covers.dart';
import '../add_book/add_book_flow.dart';
import 'import_page.dart';

/// Os livros de um pacote, para marcar os que se tem. Vêm marcados só os que já
/// estão na biblioteca com alguma coisa em branco que o pacote sabe.
class PackPage extends StatefulWidget {
  final BookPack pack;
  const PackPage(this.pack, {super.key});
  @override
  State<PackPage> createState() => _PackPageState();
}

class _PackPageState extends State<PackPage> {
  final _q = TextEditingController();
  String? _group;

  /// Livro do pacote → o que já está aqui.
  late final Map<PackBook, BookRow> _here = _find();
  late final Set<PackBook> _gaps = {
    for (final e in _here.entries)
      if (_same(e.key, e.value) && _lacks(e.key, e.value)) e.key,
  };
  late final Set<PackBook> _picked = {for (final b in _gaps) if (!b.unsure) b};
  late final int _marked = _picked.length;

  /// Conferindo os códigos: quantos já foram vistos.
  (int, int)? _checked;

  late final _covers = PackCovers(context.read<AddBookFlow>(), context.read<CoverStore>(), search: context.read<BookSearch?>(), checkIsbn: widget.pack.fromAi);

  /// Os incompletos primeiro; depois, na ordem do pacote.
  late final List<PackBook> _all = [..._gaps, for (final b in widget.pack.books) if (!_gaps.contains(b)) b];

  Map<PackBook, BookRow> _find() {
    final byIsbn = <String, BookRow>{}, byTitle = <String, List<BookRow>>{};
    for (final b in context.read<LibraryStore>().snap.books) {
      if (b.isbn13 case final i?) byIsbn[i] = b;
      (byTitle[titleKey(b.title)] ??= []).add(b);
    }
    final out = <PackBook, BookRow>{};
    final taken = <int>{};
    for (final b in widget.pack.books) {
      final same = [
        ?byIsbn[b.isbn13],
        for (final i in b.otherIsbns) ?byIsbn[i],
        for (final r in byTitle[titleKey(b.title)] ?? const <BookRow>[])
          if (sameAuthor(BookRepository.decodeList(r.authors), b.authors.firstOrNull)) r,
      ].where((r) => !taken.contains(r.id));
      // Com duas edições aqui, a que ainda não tem capa.
      final r = same.where((r) => r.isbn13 != null && r.isbn13 == b.isbn13).firstOrNull ?? same.where((r) => r.coverFile == null).firstOrNull ?? same.firstOrNull;
      if (r != null && taken.add(r.id)) out[b] = r;
    }
    return out;
  }

  /// O exemplar daqui é esta edição, e não outra da mesma obra?
  bool _same(PackBook b, BookRow r) {
    // A mesma editora faz mais de uma edição, e só os pacotes dos clubes têm uma de cada.
    if (widget.pack.fromAi && r.isbn13 != null && b.isbn13 != null) return r.isbn13 == b.isbn13;
    if (r.publisher != null && r.publisher == b.publisher) return true;
    if (r.isbn13 case final i? when i == b.isbn13 || b.otherIsbns.contains(i)) return true;
    if (r.isbn13 == null && r.publisher == null) return true;
    final isbn = switch (parseManual(r.isbn13 ?? '')) { IsbnAccepted(:final isbn) => isbn, _ => null };
    final c = clubCovers(isbn: isbn, title: r.title, authors: BookRepository.decodeList(r.authors), publisher: r.publisher, year: r.publishedYear);
    // Dois códigos diferentes: só a editora do clube na ficha desfaz a dúvida.
    return c.sure.isNotEmpty || (r.isbn13 == null || b.isbn13 == null) && c.likely.isNotEmpty;
  }

  /// Falta neste livro alguma coisa que o pacote tem? O que a pessoa deixou em branco de
  /// propósito não falta.
  bool _lacks(PackBook b, BookRow r) {
    final edited = BookRepository.decodeList(r.userEditedFields).toSet();
    bool gap(String field, Object? here, Object? there) => here == null && there != null && !edited.contains(field);
    String? one(List<String> l) => l.firstOrNull;
    return (r.coverFile == null && !BookRepository.coverEditedByUser(r) && (b.cover != null || b.coverUrl != null)) ||
        gap('authors', one(BookRepository.decodeList(r.authors)), one(b.authors)) ||
        gap('translators', one(BookRepository.decodeList(r.translators)), one(b.translators)) ||
        gap('publisher', r.publisher, b.publisher) ||
        gap('edition', r.edition, b.edition) ||
        gap('publishedYear', r.publishedYear, b.year) ||
        gap('pageCount', r.pageCount, b.pages) ||
        gap('languageCode', r.languageCode, b.language) ||
        gap('originalLanguage', r.originalLanguage, b.originalLanguage) ||
        gap('originCountry', r.originCountry, b.country) ||
        gap('originalYear', r.originalYear, b.written) ||
        gap('description', r.description, b.synopsis) ||
        gap('isbn13', r.isbn13, _isbns.contains(b.isbn13) ? null : b.isbn13);
  }

  late final Set<String?> _isbns = {for (final b in context.read<LibraryStore>().snap.books) b.isbn13};

  @override
  void dispose() {
    _covers.close();
    _q.dispose();
    super.dispose();
  }

  void _toggle(PackBook b) => setState(() => _picked.remove(b) || _picked.add(b));

  Future<void> _go() async {
    final books = [for (final b in _all) if (_picked.contains(b)) b];
    await _prepare(books);
    if (!mounted) return;
    final wrong = {for (final b in books) if (_covers.wrongIsbn(b)) b};
    final others = books.where((b) => _here[b]?.coverFile == null && (_covers.found(b)?.otherEdition ?? false)).length;
    await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => ImportReviewPage(IncomingLibrary(IncomingSource.pack, [
              for (final b in books)
                b.incoming(found: _covers.found(b)?.image.bytes, here: _here[b]?.id, sameEdition: switch (_here[b]) { final r? => _same(b, r), _ => null }, wrongIsbn: wrong.contains(b)),
            ], remarks: [
              if (others > 0)
                '${plural(others, 'capa é', 'capas são')} de outra edição da mesma obra. Para trocar, toque na capa do livro depois de trazer.',
              if (wrong.isNotEmpty)
                '${wrong.length == 1 ? 'Um ISBN da lista é' : '${wrong.length} ISBNs da lista são'} de outro livro e ${wrong.length == 1 ? 'fica' : 'ficam'} de fora: '
                    '${wrong.take(5).map((b) => b.title).join('; ')}${wrong.length > 5 ? '…' : '.'}',
            ]))));
  }

  /// Antes de trazer, cada livro marcado passa pelas fontes: a capa que falta e, na lista
  /// de uma IA, que erra o ISBN com facilidade, se o código é dele mesmo. Quase todos já
  /// passaram enquanto se escolhia. Sem internet, ou se demorar, segue sem isso.
  Future<void> _prepare(List<PackBook> books) async {
    final todo = [for (final b in books) if (_needs(b)) b];
    if (todo.isEmpty) return;
    setState(() => _checked = (0, todo.length));
    var done = 0;
    await Future.wait([
      for (final b in todo)
        _covers.of(b).whenComplete(() {
          if (mounted && _checked != null) setState(() => _checked = (++done, todo.length));
        }),
    ]).timeout(const Duration(seconds: 45), onTimeout: () => const []);
    if (mounted) setState(() => _checked = null);
  }

  bool _needs(PackBook b) => (b.cover == null && _here[b]?.coverFile == null) || (widget.pack.fromAi && b.isbn13 != null);

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final asked = fold(_q.text.trim());
    final shown = [
      for (final b in _all)
        if ((_group == null || b.group == _group) && (asked.isEmpty || fold([b.title, ...b.authors].join(' ')).contains(asked))) b,
    ];
    // Marcar todos não mexe nos que já estão aqui completos.
    final offered = [for (final b in shown) if (!_here.containsKey(b) || _gaps.contains(b)) b];
    final all = offered.isNotEmpty && offered.every(_picked.contains);
    final width = MediaQuery.sizeOf(context).width - 32;
    const gap = 14.0;
    final cols = ((width + gap) ~/ (104 + gap)).clamp(3, 12);
    final cell = (width - gap * (cols - 1)) / cols;
    final text = MediaQuery.textScalerOf(context).scale(13);
    final groups = widget.pack.groups;
    return Scaffold(
      appBar: ClothBar(title: Text(widget.pack.name)),
      body: AbsorbPointer(
        absorbing: _checked != null,
        child: CustomScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 4),
            sliver: SliverList.list(children: [
              Text('Quais destes você tem?', style: context.display(TextStyle(fontSize: 27, height: 1.15, fontWeight: FontWeight.w600, color: p.text))),
              const SizedBox(height: 8),
              Text(
                [
                  'Toque nas capas para marcar.',
                  if (_marked > 0)
                    _marked == 1
                        ? 'Um livro da sua biblioteca está incompleto e já vem marcado, para receber o que falta. O que você preencheu não muda.'
                        : '$_marked livros da sua biblioteca estão incompletos e já vêm marcados, para receber o que falta. O que você preencheu não muda.',
                ].join(' '),
                style: TextStyle(color: p.text, fontSize: 15.5, height: 1.45),
              ),
              if (widget.pack.fromAi)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                      [
                        'A lista veio de uma IA, que pode errar. Confira os dados do que trouxer. As capas o Biblio procura sozinho e aparecem aos poucos.',
                        if (widget.pack.missing > 0)
                          '${widget.pack.missing == 1 ? 'Falta um livro que ela diz' : 'Faltam ${widget.pack.missing} livros que ela diz'} ter listado: peça a continuação e abra-a como fez com esta.',
                      ].join(' '),
                      style: TextStyle(color: p.muted, height: 1.4)),
                ),
              const SizedBox(height: 14),
              TextField(
                controller: _q,
                textAlignVertical: TextAlignVertical.center,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Título ou autor',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _q.text.isEmpty
                      ? null
                      : IconButton(tooltip: 'Limpar', icon: const Icon(Icons.close), onPressed: () => setState(_q.clear)),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                if (groups.length > 1)
                  for (final g in <String?>[null, ...groups])
                    ChoiceChip(label: Text(g ?? 'Todos'), selected: _group == g, showCheckmark: false, onSelected: (_) => setState(() => _group = g)),
                if (offered.length > 1)
                  TextButton(
                    onPressed: () => setState(() => all ? _picked.removeAll(offered) : _picked.addAll(offered)),
                    child: Text(all ? 'Desmarcar todos' : 'Marcar todos (${offered.length})'),
                  ),
              ]),
            ]),
          ),
          if (shown.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Text('Nenhum livro do pacote com “${_q.text.trim()}”.', textAlign: TextAlign.center, style: TextStyle(color: p.muted)),
              ),
            ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
            sliver: SliverGrid.builder(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: cols, crossAxisSpacing: gap, mainAxisSpacing: 14, mainAxisExtent: cell * 1.46 + 10 + text * 4),
              itemCount: shown.length,
              itemBuilder: (_, i) {
                final b = shown[i];
                return _Cell(
                  b,
                  key: ValueKey(b),
                  width: cell,
                  here: _here[b],
                  covers: _covers,
                  picked: _picked.contains(b),
                  note: _gaps.contains(b) ? 'Aqui, incompleto' : (_here.containsKey(b) ? 'Já está aqui' : (b.unsure ? 'A IA tem dúvida' : null)),
                  onTap: () => _toggle(b),
                );
              },
            ),
          ),
        ],
      )),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
          child: FilledButton(
            onPressed: _picked.isEmpty || _checked != null ? null : _go,
            child: Text(_checked != null
                ? 'Conferindo códigos e capas: ${_checked!.$1} de ${_checked!.$2}'
                : _picked.isEmpty ? 'Marque os seus' : 'Continuar com ${plural(_picked.length, 'livro', 'livros')}'),
          ),
        ),
      ),
    );
  }
}

class _Cell extends StatefulWidget {
  final PackBook book;
  final double width;
  final bool picked;
  final String? note;
  final VoidCallback onTap;

  /// O livro daqui, que já pode ter a capa; se não tem, ela é procurada.
  final BookRow? here;
  final PackCovers covers;
  const _Cell(this.book, {super.key, required this.here, required this.covers, required this.width, required this.picked, required this.note, required this.onTap});
  @override
  State<_Cell> createState() => _CellState();
}

class _CellState extends State<_Cell> {
  late PackCover? _found = widget.covers.found(widget.book);

  @override
  void initState() {
    super.initState();
    if (_found == null && widget.book.cover == null && widget.here?.coverFile == null) {
      unawaited(widget.covers.of(widget.book).then((c) {
        if (c != null && mounted) setState(() => _found = c);
      }));
    }
  }

  @override
  Widget build(BuildContext context) {
    final _Cell(:book, :width, :picked, :onTap, :here) = widget;
    final note = widget.note ?? (_found?.otherEdition ?? false ? 'Capa de outra edição' : null);
    final cover = book.cover ?? _found?.image.bytes;
    final p = context.pal;
    final h = width * 1.46;
    Widget art() => BookCoverArt(title: book.title, author: book.authors.firstOrNull, width: width, height: h);
    return Semantics(
      button: true,
      selected: picked,
      label: '${[book.title, ...book.authors].join(', ')}. ${note ?? book.group}',
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Stack(children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(
                width: width,
                height: h,
                child: cover == null
                    ? here?.coverFile == null ? art() : CoverImage(here!, width: width, radius: 0)
                    : Image.memory(cover,
                        cacheWidth: (width * MediaQuery.devicePixelRatioOf(context)).ceil(),
                        fit: BoxFit.cover,
                        gaplessPlayback: true,
                        errorBuilder: (_, _, _) => art()),
              ),
            ),
            if (picked) ...[
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(6),
                      color: p.primary.withValues(alpha: .35),
                      border: Border.all(color: p.primary, width: 3)),
                ),
              ),
              Positioned(
                right: 6,
                top: 6,
                child: DecoratedBox(
                  decoration: BoxDecoration(color: p.primary, shape: BoxShape.circle),
                  child: Padding(padding: const EdgeInsets.all(3), child: Icon(Icons.check, size: 16, color: p.onPrimary)),
                ),
              ),
            ],
          ]),
          const SizedBox(height: 6),
          Text(book.title,
              maxLines: note == null ? 3 : 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13, height: 1.2, fontWeight: FontWeight.w600, color: p.text)),
          if (note != null) Text(note, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, height: 1.25, color: p.muted)),
        ]),
      ),
    );
  }
}
