import 'package:book_lookup/book_lookup.dart' show clubCovers, sameAuthor, titleKey;
import 'package:flutter/material.dart';
import 'package:isbn_core/isbn_core.dart';
import 'package:provider/provider.dart';

import '../../core/cloth.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart' show BookRow;
import '../../data/book_repository.dart';
import '../../data/library_store.dart';
import '../../services/import/book_pack.dart';
import '../../services/import/incoming.dart';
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
  late final Set<PackBook> _picked = {..._gaps};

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
  static bool _same(PackBook b, BookRow r) {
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
    _q.dispose();
    super.dispose();
  }

  void _toggle(PackBook b) => setState(() => _picked.remove(b) || _picked.add(b));

  Future<void> _go() => Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => ImportReviewPage(IncomingLibrary(IncomingSource.pack, [
            for (final b in _all)
              if (_picked.contains(b)) b.incoming(here: _here[b]?.id, sameEdition: switch (_here[b]) { final r? => _same(b, r), _ => null }),
          ]))));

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
      body: CustomScrollView(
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
                  if (_gaps.isNotEmpty)
                    _gaps.length == 1
                        ? 'Um livro da sua biblioteca está incompleto e já vem marcado, para receber o que falta. O que você preencheu não muda.'
                        : '${_gaps.length} livros da sua biblioteca estão incompletos e já vêm marcados, para receber o que falta. O que você preencheu não muda.',
                ].join(' '),
                style: TextStyle(color: p.text, fontSize: 15.5, height: 1.45),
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
                  picked: _picked.contains(b),
                  note: _gaps.contains(b) ? 'Aqui, incompleto' : (_here.containsKey(b) ? 'Já está aqui' : null),
                  onTap: () => _toggle(b),
                );
              },
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
          child: FilledButton(
            onPressed: _picked.isEmpty ? null : _go,
            child: Text(_picked.isEmpty ? 'Marque os seus' : 'Continuar com ${plural(_picked.length, 'livro', 'livros')}'),
          ),
        ),
      ),
    );
  }
}

class _Cell extends StatelessWidget {
  final PackBook book;
  final double width;
  final bool picked;
  final String? note;
  final VoidCallback onTap;
  const _Cell(this.book, {super.key, required this.width, required this.picked, required this.note, required this.onTap});

  @override
  Widget build(BuildContext context) {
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
                child: book.cover == null
                    ? art()
                    : Image.memory(book.cover!,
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
          if (note != null) Text(note!, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, height: 1.25, color: p.muted)),
        ]),
      ),
    );
  }
}
