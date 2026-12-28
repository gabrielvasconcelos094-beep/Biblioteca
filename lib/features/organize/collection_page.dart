import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/cloth.dart';
import '../../core/heart.dart';
import '../../core/prefs.dart';
import '../../core/text.dart' show plural;
import '../../core/theme.dart';
import '../../core/undo.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/collections.dart';
import '../../domain/library_query.dart';
import '../../domain/snapshot.dart';
import '../books/book_detail_page.dart';
import '../books/book_picker.dart';
import '../library/library_view.dart';
import '../../core/countries.dart';
import '../../domain/origins.dart' show originalYearText;
import '../../services/report_pdf.dart' show BookList, ListedBook, listPdf;
import '../settings/files.dart' show bytesToShare, shareText;
import '../settings/report_sheet.dart' show deliver;

IconData collectionIcon(CollectionRow c) => c.kind == kFavoritesKind
    ? Icons.favorite
    : c.ranked
        ? Icons.emoji_events_outlined
        : Icons.collections_bookmark_outlined;

/// Escolhe livros para uma coleção, dentre os que ainda não estão nela.
Future<void> fillCollection(BuildContext context, int id) async {
  final store = context.read<LibraryStore>();
  await store.reload();
  final c = store.snap.collection(id);
  if (c == null || !context.mounted) return;
  final ids = await pickBooks(
    context,
    title: c.name,
    hint: 'Toque nos livros que entram na coleção',
    ok: (n) => 'Pôr ${plural(n, 'livro', 'livros')}',
    where: (b) => !store.snap.collectionIdsOf(b.id).contains(id),
  );
  if (ids != null) await store.addBooksToCollection(id, ids);
}

/// O que se faz com uma coleção, na lista delas e dentro dela.
List<PopupMenuEntry<String>> collectionMenu({bool share = false}) => [
      const PopupMenuItem(value: 'add', child: Text('Pôr livros')),
      if (share) const PopupMenuItem(value: 'share', child: Text('Compartilhar a lista')),
      const PopupMenuItem(value: 'rename', child: Text('Mudar o nome')),
      const PopupMenuItem(value: 'delete', child: Text('Excluir coleção')),
    ];

Future<void> collectionAction(BuildContext context, String v, CollectionRow c) async {
  final store = context.read<LibraryStore>();
  final messenger = ScaffoldMessenger.of(context);
  switch (v) {
    case 'add':
      await fillCollection(context, c.id);
    case 'share':
      await shareCollection(context, c);
    case 'rename':
      final n = await askText(context, 'Mudar o nome', initial: c.name);
      if (n != null) await store.renameCollection(c.id, n);
    case 'delete':
      undoSnack(messenger, 'Coleção excluída. Os livros continuam na biblioteca.', await store.deleteCollection(c.id));
  }
}

/// Como mandar a lista a alguém: um PDF com as capas ou só o texto.
Future<void> shareCollection(BuildContext context, CollectionRow c) async {
  final store = context.read<LibraryStore>();
  final how = await showSheet<String>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
          child: Text('Compartilhar ${c.name}', maxLines: 2, overflow: TextOverflow.ellipsis, style: ctx.display(TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: ctx.pal.text))),
        ),
        ListTile(
          leading: const Icon(Icons.picture_as_pdf_outlined),
          title: const Text('Enviar em PDF'),
          subtitle: Text(c.ranked ? 'Com as capas, os lugares, os autores e as bandeiras' : 'Com as capas, os autores e as bandeiras'),
          onTap: () => Navigator.pop(ctx, 'pdf'),
        ),
        ListTile(leading: const Icon(Icons.download), title: const Text('Guardar o PDF em Downloads'), onTap: () => Navigator.pop(ctx, 'save')),
        ListTile(leading: const Icon(Icons.notes), title: const Text('Enviar como texto'), onTap: () => Navigator.pop(ctx, 'text')),
        const SizedBox(height: 8),
      ]),
    ),
  );
  if (how == null || !context.mounted) return;
  if (how == 'text') {
    await shareText(collectionText(store.snap, c));
    return;
  }
  final list = collectionList(store, c);
  await deliver(context, () async => bytesToShare(list.file, await listPdf(list)), save: how == 'save', subject: c.name);
}

/// O que vai no PDF da coleção.
BookList collectionList(LibraryStore store, CollectionRow c) {
  final s = store.snap;
  return BookList(
    title: c.name,
    reader: store.readerName,
    ranked: c.ranked,
    books: [
      for (final b in s.booksInCollection(c.id))
        ListedBook(
          title: b.title,
          author: s.authorsOf(b).join(', '),
          country: b.originCountry,
          details: [if (b.originCountry case final x?) countryName(x), if (b.originalYear case final y?) originalYearText(y)].join(', '),
          rating: b.rating,
          cover: b.coverFile == null ? null : store.covers?.resolve(b.coverFile!),
        ),
    ],
  );
}

/// A coleção como texto; num ranking, numerada.
String collectionText(Snapshot s, CollectionRow c) => [
      c.name,
      '',
      for (final (i, b) in s.booksInCollection(c.id).indexed)
        '${c.ranked ? '${i + 1}. ' : ''}${[b.title, if (s.authorsOf(b).isNotEmpty) s.authorsOf(b).first].join(', ')}',
    ].join('\n');

/// Uma coleção: os livros dela com busca e filtros, como em toda lista, ou em
/// ranking, na ordem que a pessoa lhes der.
class CollectionPage extends StatelessWidget {
  final int id;
  const CollectionPage(this.id, {super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final c = s.collection(id);
    if (c == null) {
      return Scaffold(
        appBar: ClothBar(),
        body: const EmptyState(icon: Icons.collections_bookmark_outlined, text: 'Esta coleção não existe mais.'),
      );
    }
    final books = s.booksInCollection(id);
    final header = books.length < 2 && !c.ranked
        ? null
        : Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: false, icon: Icon(Icons.auto_stories_outlined, size: 18), label: Text('Livros')),
                ButtonSegment(value: true, icon: Icon(Icons.emoji_events_outlined, size: 18), label: Text('Ranking')),
              ],
              selected: {c.ranked},
              onSelectionChanged: (v) => store.setCollectionRanked(id, v.single),
            ),
          );
    return Scaffold(
      appBar: ClothBar(
        title: Text(c.name),
        actions: [
          if (books.isNotEmpty)
            IconButton(tooltip: 'Compartilhar em PDF', icon: const Icon(Icons.share_outlined), onPressed: () => shareCollection(context, c)),
          IconButton(tooltip: 'Pôr livros', icon: const Icon(Icons.add), onPressed: () => fillCollection(context, id)),
          PopupMenuButton<String>(
            tooltip: 'Opções da coleção',
            onSelected: (v) async {
              final nav = Navigator.of(context);
              await collectionAction(context, v, c);
              if (v == 'delete' && nav.canPop()) nav.pop();
            },
            itemBuilder: (_) => collectionMenu(),
          ),
        ],
      ),
      body: c.ranked && books.isNotEmpty
          ? _Ranking(collection: c, books: books, header: header!)
          : LibraryView(
              key: ValueKey(id),
              filter: BookFilter(collectionId: id),
              header: header,
              empty: EmptyState(
                icon: collectionIcon(c),
                text: c.kind == kFavoritesKind
                    ? 'Toque no coração na página de um livro, ou escolha vários de uma vez.'
                    : 'Esta coleção ainda está vazia.',
                action: FilledButton(onPressed: () => fillCollection(context, id), child: const Text('Pôr livros')),
              ),
            ),
    );
  }
}

class _Ranking extends StatefulWidget {
  final CollectionRow collection;
  final List<BookRow> books;
  final Widget header;
  const _Ranking({required this.collection, required this.books, required this.header});
  @override
  State<_Ranking> createState() => _RankingState();
}

class _RankingState extends State<_Ranking> {
  /// A ordem na tela: muda na hora, antes de o banco responder.
  late List<int> _ids = [for (final b in widget.books) b.id];
  int _saving = 0;

  @override
  void didUpdateWidget(_Ranking old) {
    super.didUpdateWidget(old);
    if (_saving == 0) _ids = [for (final b in widget.books) b.id];
  }

  Future<void> _save(List<int> ids, {String? said}) async {
    final store = context.read<LibraryStore>();
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _ids = ids;
      _saving++;
    });
    try {
      final undo = await store.orderCollection(widget.collection.id, ids);
      await store.reload();
      if (said != null) undoSnack(messenger, said, undo);
    } finally {
      _saving--;
      if (mounted) setState(() {});
    }
  }

  void _move(int from, int to, {bool tell = false}) {
    final at = to.clamp(0, _ids.length - 1);
    if (at == from) return;
    final l = [..._ids];
    final id = l.removeAt(from);
    l.insert(at, id);
    _save(l, said: tell ? 'Agora em ${at + 1}º lugar.' : null);
  }

  /// As notas mais altas primeiro; empatados ficam na ordem em que estão, e os
  /// sem nota, no fim.
  void _byStars(Snapshot s) {
    final now = {for (final (i, id) in _ids.indexed) id: i};
    double grade(int id) => s.book(id)?.rating ?? -1;
    final l = [..._ids]..sort((a, b) => grade(a) != grade(b) ? grade(b).compareTo(grade(a)) : now[a]!.compareTo(now[b]!));
    _save(l, said: 'Classificado por estrelas.');
  }

  Future<void> _place(int i, BookRow b) async {
    final store = context.read<LibraryStore>();
    final messenger = ScaffoldMessenger.of(context);
    final to = await showSheet<int>(
      context: context,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 4),
              child: Text('${i + 1}º lugar: ${b.title}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: ctx.display(TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: ctx.pal.text))),
            ),
            if (i > 0) ListTile(leading: const Icon(Icons.vertical_align_top), title: const Text('Pôr em primeiro'), onTap: () => Navigator.pop(ctx, 0)),
            if (i > 1) ListTile(leading: const Icon(Icons.arrow_upward), title: const Text('Subir um lugar'), onTap: () => Navigator.pop(ctx, i - 1)),
            if (i < _ids.length - 1)
              ListTile(leading: const Icon(Icons.arrow_downward), title: const Text('Descer um lugar'), onTap: () => Navigator.pop(ctx, i + 1)),
            if (_ids.length > 3)
              ListTile(
                leading: const Icon(Icons.pin_outlined),
                title: const Text('Escolher o lugar'),
                onTap: () async {
                  final n = await _askPlace(ctx, _ids.length);
                  if (n != null && ctx.mounted) Navigator.pop(ctx, n - 1);
                },
              ),
            ListTile(leading: const Icon(Icons.remove_circle_outline), title: const Text('Tirar da coleção'), onTap: () => Navigator.pop(ctx, -1)),
            const SizedBox(height: 8),
          ]),
        ),
      ),
    );
    if (to == null || !mounted) return;
    if (to >= 0) return _move(_ids.indexOf(b.id), to, tell: true);
    final undo = await store.undoable(b.id, () => store.removeFromCollection(widget.collection.id, [b.id]));
    undoSnack(messenger, 'Saiu de ${widget.collection.name}.', undo);
  }

  static Future<int?> _askPlace(BuildContext context, int count) {
    final c = TextEditingController();
    return showDialog<int>(
      context: context,
      builder: (ctx) {
        void done() {
          final n = int.tryParse(c.text);
          if (n != null && n > 0) Navigator.pop(ctx, n.clamp(1, count));
        }

        return AlertDialog(
          title: const Text('Para qual lugar?'),
          content: TextField(
            controller: c,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(5)],
            onSubmitted: (_) => done(),
            decoration: InputDecoration(labelText: 'De 1 a $count'),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            FilledButton(onPressed: done, child: const Text('Mudar')),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final p = context.pal;
    final books = [for (final id in _ids) ?s.book(id)];
    final rated = books.any((b) => b.rating != null);
    return CustomScrollView(slivers: [
      SliverToBoxAdapter(child: widget.header),
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 12, 6),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Segure um livro e arraste, ou toque no número dele.', style: TextStyle(color: p.muted, height: 1.3, fontSize: 13.5)),
            if (rated && books.length > 1)
              TextButton.icon(style: TextButton.styleFrom(padding: const EdgeInsets.only(right: 12)), onPressed: () => _byStars(s), icon: const Icon(Icons.star_outline_rounded, size: 18), label: const Text('Classificar por estrelas')),
          ]),
        ),
      ),
      SliverPadding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, bottomGap(context, 32)),
        sliver: SliverReorderableList(
          itemCount: books.length,
          onReorderStart: (_) => HapticFeedback.selectionClick(),
          onReorder: (from, to) => _move(from, to > from ? to - 1 : to),
          proxyDecorator: (child, _, _) => Material(color: Colors.transparent, elevation: 8, borderRadius: BorderRadius.circular(18), child: child),
          itemBuilder: (_, i) => ReorderableDelayedDragStartListener(
            key: ValueKey(books[i].id),
            index: i,
            child: _RankLine(
              books[i],
              index: i,
              favorite: widget.collection.kind != kFavoritesKind && s.isFavorite(books[i].id),
              authors: [for (final a in s.authorsOf(books[i])) Fmt.author(a, store.authorLastFirst)].join(', '),
              onPlace: () => _place(i, books[i]),
            ),
          ),
        ),
      ),
    ]);
  }
}

class _RankLine extends StatelessWidget {
  final BookRow book;
  final int index;
  final bool favorite;
  final String authors;
  final VoidCallback onPlace;
  const _RankLine(this.book, {required this.index, required this.favorite, required this.authors, required this.onPlace});

  /// Ouro, prata e bronze: a luz e a sombra da medalha.
  static const _medals = [
    (Color(0xFFFBE08A), Color(0xFFD69A1E)),
    (Color(0xFFF1F3F6), Color(0xFFA9B1BC)),
    (Color(0xFFEFC19A), Color(0xFFB4703C)),
  ];

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final top = index < _medals.length;
    final flight = ('ranking', book.id);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: p.card,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => BookDetailPage(bookId: book.id, flight: flight))),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
            child: Row(children: [
              Tooltip(
                message: 'Mudar o lugar',
                child: InkResponse(
                  onTap: onPlace,
                  radius: 28,
                  child: Semantics(
                    button: true,
                    label: '${index + 1}º lugar',
                    excludeSemantics: true,
                    child: SizedBox(
                      width: 56,
                      height: 56,
                      child: Center(
                        child: Container(
                          width: top ? 38 : 44,
                          height: 38,
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          alignment: Alignment.center,
                          decoration: top
                              ? BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [_medals[index].$1, _medals[index].$2]),
                                )
                              : null,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('${index + 1}',
                                style: context.display(TextStyle(
                                    fontSize: top ? 18 : 17, fontWeight: FontWeight.w700, color: top ? const Color(0xFF3A2A10) : p.muted))),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              CoverFlight(tag: flight, child: CoverImage(book, width: index == 0 ? 62 : top ? 52 : 42, radius: 5)),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(book.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.display(TextStyle(fontSize: index == 0 ? 18 : 16, height: 1.2, fontWeight: FontWeight.w600, color: p.text))),
                  if (authors.isNotEmpty)
                    Text(authors, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.text.withValues(alpha: .8))),
                  if (book.rating != null || favorite)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Row(children: [
                        if (book.rating != null) MiniStars(book.rating!, size: 14),
                        if (favorite) const Padding(padding: EdgeInsets.only(left: 6), child: MiniHeart()),
                      ]),
                    ),
                ]),
              ),
              ReorderableDragStartListener(
                index: index,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Icon(Icons.drag_handle, color: p.muted, semanticLabel: 'Arrastar'),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
