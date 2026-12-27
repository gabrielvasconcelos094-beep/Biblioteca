import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/cloth.dart';
import '../../core/prefs.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/book_repository.dart';
import '../../data/library_store.dart';
import '../../domain/library_query.dart';
import '../../domain/possession.dart';
import '../../domain/shelf_grid.dart';
import '../../domain/snapshot.dart';
import '../add_book/add_book_launcher.dart';
import '../books/book_detail_page.dart';
import '../books/book_list_page.dart';
import '../books/loan_sheet.dart';
import '../library/library_view.dart' show BookLine;
import '../scanner/scanner_page.dart';
import 'shelf_page.dart';
import 'shelf_picker.dart';
import 'shelves_page.dart';
import 'spines.dart';

void _open(BuildContext c, Widget page) => Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => page));

/// Localizador: por título, autor, ISBN ou código, mostra capa, título, autor,
/// estante, prateleira e posição, com o livro puxado para fora da fileira.
/// Também faz o caminho inverso: lê o código do livro na mão e diz onde ele vai.
class LocatorPage extends StatefulWidget {
  final bool autofocus;
  const LocatorPage({super.key, this.autofocus = false});
  @override
  State<LocatorPage> createState() => _LocatorPageState();
}

class _LocatorPageState extends State<LocatorPage> {
  final _q = TextEditingController();

  /// Resultado aberto (o primeiro, até tocar em outro).
  int? _openId;

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _scan() async {
    final labels = context.read<LibraryStore>().hasShelfLabels;
    final seen = await readBookOrShelf(context,
        title: 'Onde este livro fica?',
        idle: labels ? 'Aponte para o código do livro ou para a etiqueta da prateleira' : 'Aponte para o código de barras do livro que está na mão');
    if (seen == null || !mounted) return;
    if (seen.shelf case final sh?) return _open(context, ShelfPage(shelfId: sh.id));
    final isbn = seen.isbn!;
    final b = await context.read<BookRepository>().findByIsbn(isbn);
    if (!mounted) return;
    if (b == null) {
      final add = await confirmDialog(context, 'Este livro ainda não é da biblioteca', 'ISBN $isbn. Quer cadastrá-lo agora?', ok: 'Cadastrar');
      if (add && mounted) await addIsbn(context, isbn);
      return;
    }
    setState(() {
      _q.text = b.title;
      _openId = b.id;
    });
    FocusManager.instance.primaryFocus?.unfocus();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final q = _q.text.trim();
    final all = q.isEmpty ? const <BookRow>[] : [for (final b in s.books) if (LibraryQuery.matchesText(s, b, q)) b];
    // Só o livro de papel está em algum lugar da casa: o da pessoa ou o que está com ela.
    bool here(BookRow b) => b.acquisition != 'none' || s.locationOf(b.id) != null || s.openLoan(b.id) != null;
    final found = [for (final b in all) if (here(b)) b];
    // Quem tem lugar vem antes; o livro aberto de propósito, antes de todos.
    int rank(BookRow b) => b.id == _openId ? 0 : (s.locationOf(b.id) != null ? 1 : 2);
    final results = [for (var r = 0; r < 3; r++) for (final b in found) if (rank(b) == r) b];
    final shelves = q.length < 2 ? const <ShelfRow>[] : _shelvesFor(s, q);
    final opened = _openId ?? results.firstOrNull?.id;

    return Scaffold(
      appBar: ClothBar(title: const Text('Localizador')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: TextField(
            textAlignVertical: TextAlignVertical.center,
            controller: _q,
            autofocus: widget.autofocus,
            textInputAction: TextInputAction.search,
            onChanged: (_) => setState(() => _openId = null),
            decoration: InputDecoration(
              hintText: 'Título, autor, ISBN ou código',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _q.text.isEmpty
                  ? IconButton(tooltip: 'Ler o código do livro', icon: const Icon(Icons.qr_code_scanner), onPressed: _scan)
                  : IconButton(
                      tooltip: 'Limpar a busca',
                      icon: const Icon(Icons.clear),
                      onPressed: () => setState(() {
                            _q.clear();
                            _openId = null;
                          })),
            ),
          ),
        ),
        Expanded(
          child: q.isEmpty
              ? _Overview(onScan: _scan)
              : results.isEmpty && shelves.isEmpty && all.isNotEmpty
                  ? _NotOnPaper(all)
              : results.isEmpty && shelves.isEmpty
                  ? EmptyState(icon: Icons.search_off, text: 'Nenhum livro com “$q” na biblioteca.')
                  : ListView(
                      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: EdgeInsets.fromLTRB(16, 4, 16, bottomGap(context, 32)),
                      children: [
                        for (final sh in shelves)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: SoftCard(
                              onTap: () => _open(context, ShelfPage(shelfId: sh.id)),
                              padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
                              child: Row(children: [
                                CodePlate(s.shelfCode(sh), size: 15),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text('${shelfName(s, sh)}, ${plural(s.locationsOn(sh.id).length, 'livro', 'livros')}',
                                      style: TextStyle(color: context.pal.text)),
                                ),
                                Icon(Icons.chevron_right, color: context.pal.muted),
                              ]),
                            ),
                          ),
                        if (results.length > 1)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(4, 2, 4, 8),
                            child: Text(plural(results.length, 'livro', 'livros'), style: TextStyle(color: context.pal.muted, fontSize: 13)),
                          ),
                        for (final b in results.take(60))
                          Padding(
                            key: ValueKey('achado-${b.id}'),
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _Result(book: b, open: b.id == opened, onOpen: () => setState(() => _openId = b.id)),
                          ),
                        if (results.length > 60)
                          Padding(
                            padding: const EdgeInsets.all(12),
                            child: Text('Mostrando 60. Escreva mais uma palavra para chegar ao livro.',
                                textAlign: TextAlign.center, style: TextStyle(color: context.pal.muted)),
                          ),
                      ],
                    ),
        ),
      ]),
    );
  }

  /// Prateleiras cujo código foi escrito: "LF-B2" ou "lf b2".
  static List<ShelfRow> _shelvesFor(Snapshot s, String q) {
    final want = q.toUpperCase().replaceAll(RegExp('[^A-Z0-9]+'), '-');
    return [
      for (final sh in s.shelves)
        if (s.shelfCode(sh) == want) sh,
    ];
  }
}

/// O livro procurado existe na biblioteca, mas a pessoa não o tem impresso.
class _NotOnPaper extends StatelessWidget {
  final List<BookRow> books;
  const _NotOnPaper(this.books);
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final l = books.take(20).toList();
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.fromLTRB(16, 12, 16, bottomGap(context, 32)),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
          child: Text(
              '${books.length == 1 ? 'Este livro não está' : 'Estes livros não estão'} no seu acervo físico, por isso não ${books.length == 1 ? 'tem' : 'têm'} lugar na estante.',
              style: TextStyle(color: p.text, height: 1.4)),
        ),
        for (final (i, b) in l.indexed)
          BookLine(b,
              first: i == 0,
              last: i == l.length - 1,
              onTap: () => _open(context, BookDetailPage(bookId: b.id)),
              trailing: Padding(padding: const EdgeInsets.only(left: 8), child: Text(possessionText(b), style: TextStyle(color: p.muted, fontSize: 13)))),
      ],
    );
  }
}

/// Antes de procurar: o que está fora do lugar e o que falta pôr nele.
class _Overview extends StatelessWidget {
  final VoidCallback onScan;
  const _Overview({required this.onScan});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final p = context.pal;
    final now = DateTime.now();
    final lent = [for (final b in s.books) if (s.openLoan(b.id) != null) b]
      ..sort((a, b) => s.openLoan(a.id)!.lentAt.compareTo(s.openLoan(b.id)!.lentAt));
    final out = byLastRead(s, [for (final b in s.withStatus(BookStatus.reading)) if (s.locationOf(b.id) != null && !_onScreenNow(s, b)) b]);
    final loose = const BookFilter(unplaced: true).apply(s).length;
    Widget title(String t) => Padding(
          padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
          child: Text(t, style: context.display(TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: p.text))),
        );
    return ListView(padding: EdgeInsets.fromLTRB(16, 4, 16, bottomGap(context, 32)), children: [
      ClothCard(
        onTap: onScan,
        padding: const EdgeInsets.fromLTRB(18, 18, 16, 18),
        child: const Row(children: [
              Icon(Icons.qr_code_scanner, color: Colors.white, size: 34),
              SizedBox(width: 16),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Está com o livro na mão?', style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700)),
                  Text('Leia o código e veja em que prateleira guardar', style: TextStyle(color: Colors.white, height: 1.3)),
                ]),
              ),
            ]),
      ),
      if (s.bookcases.isNotEmpty) ...[
        title('Estantes'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final bc in s.bookcases)
            ActionChip(
              label: CountLabel(bc.name, s.shelvesOf(bc.id).fold<int>(0, (a, x) => a + s.locationsOn(x.id).length)),
              onPressed: () => _open(context, BookcasePage(bookcaseId: bc.id)),
            ),
        ]),
      ] else ...[
        const SizedBox(height: 14),
        SoftCard(
          padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
          child: Row(children: [
            Expanded(child: Text('Monte suas estantes para cada livro ter um endereço.', style: TextStyle(color: p.text, height: 1.35))),
            TextButton(onPressed: () => _open(context, const ShelvesPage()), child: const Text('Montar')),
          ]),
        ),
      ],
      if (loose > 0 && s.bookcases.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: SoftCard(
            padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
            child: Row(children: [
              Expanded(child: Text(plural(loose, 'livro sem lugar', 'livros sem lugar'), style: TextStyle(color: p.text))),
              TextButton(
                onPressed: () => _open(context, const BookListPage(filter: BookFilter(unplaced: true), title: 'Sem lugar')),
                child: const Text('Ver'),
              ),
            ]),
          ),
        ),
      if (lent.isNotEmpty) ...[
        title('Com outras pessoas'),
        for (final (i, b) in lent.indexed)
          BookLine(b,
              first: i == 0,
              last: i == lent.length - 1,
              onTap: () => _open(context, BookDetailPage(bookId: b.id)),
              trailing: Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Text('há ${loanDays(s.openLoan(b.id)!, now)}', style: TextStyle(color: p.muted, fontSize: 13)),
              )),
      ],
      if (out.isNotEmpty) ...[
        title('Fora da estante, em leitura'),
        for (final (i, b) in out.indexed)
          BookLine(b, first: i == 0, last: i == out.length - 1, onTap: () => _open(context, BookDetailPage(bookId: b.id))),
      ],
    ]);
  }
}

/// Lido na tela, o exemplar de papel continua no lugar dele.
bool _onScreenNow(Snapshot s, BookRow b) => switch (s.latestRead(b.id)) { final r? => mediumOf(b, r) == 'digital', _ => false };

class _Result extends StatelessWidget {
  final BookRow book;
  final bool open;
  final VoidCallback onOpen;
  const _Result({required this.book, required this.open, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final p = context.pal;
    final loc = s.locationOf(book.id);
    final sh = loc == null ? null : s.shelf(loc.shelfId);
    final code = s.locationCode(book.id);
    final loan = s.openLoan(book.id);
    final near = shelfNeighbors(s, book.id);
    final wish = s.onlyWished(book);
    return Material(
      color: p.card,
      elevation: 1.5,
      shadowColor: Colors.black26,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        InkWell(
          onTap: open || sh == null ? () => _open(context, BookDetailPage(bookId: book.id)) : onOpen,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              CoverImage(book, width: open ? 72 : 46, radius: 5),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(book.title,
                      maxLines: open ? 3 : 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.display(TextStyle(fontSize: open ? 18 : 16, height: 1.2, fontWeight: FontWeight.w600, color: p.text))),
                  Text([for (final a in s.authorsOf(book)) Fmt.author(a, store.authorLastFirst)].join(', '),
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.muted)),
                  const SizedBox(height: 6),
                  if (sh != null) ...[
                    if (open) CodePlate(code!, size: 20) else CodePlate(code!, size: 13),
                    if (open)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text('${s.bookcase(sh.bookcaseId)?.name}, ${spotText(sh.label) ?? 'prateleira ${sh.label}'}, posição ${s.hasLying(sh.id) ? s.spotName(book.id) : loc!.position}', style: TextStyle(color: p.text, height: 1.35)),
                      ),
                  ] else
                    Text(wish ? 'Você quer ler, mas ainda não tem' : book.acquisition == 'none' ? possessionText(book) : 'Sem lugar definido', style: TextStyle(color: p.muted)),
                ]),
              ),
            ]),
          ),
        ),
        if (loan != null)
          Container(
            color: BibliotecaColors.secondary.withValues(alpha: p.dark ? .18 : .28),
            padding: const EdgeInsets.fromLTRB(16, 2, 6, 2),
            child: Row(children: [
              Expanded(
                child: Text('Com ${loan.person} há ${loanDays(loan, DateTime.now())}', style: TextStyle(color: p.text, fontWeight: FontWeight.w600)),
              ),
              TextButton(onPressed: () => bookReturned(context, loan), child: const Text('Voltou')),
            ]),
          ),
        if (open && sh != null) ...[
          if (near != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
              child: Text(toSentence(near), style: TextStyle(color: p.muted, fontSize: 13, height: 1.3)),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
            child: ShelfStrip(shelfId: sh.id, highlight: book.id, height: 120, onTap: (b) => showShelfBook(context, b.id)),
          ),
          OverflowBar(alignment: MainAxisAlignment.end, children: [
            TextButton(onPressed: () => _open(context, ShelfPage(shelfId: sh.id)), child: const Text('Ver a prateleira')),
            TextButton(onPressed: () => editBookLocation(context, book.id), child: const Text('Mudar de lugar')),
          ]),
        ],
        if (sh == null && !wish && loan == null)
          Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(0, 0, 8, 6),
              child: TextButton(onPressed: () => editBookLocation(context, book.id), child: const Text('Escolher o lugar')),
            ),
          ),
      ]),
    );
  }
}
