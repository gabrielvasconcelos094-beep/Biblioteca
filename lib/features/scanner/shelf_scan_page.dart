import 'dart:async';

import 'package:book_lookup/book_lookup.dart';
import 'package:flutter/material.dart';
import 'package:isbn_core/isbn_core.dart';
import 'package:provider/provider.dart';

import '../../core/languages.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/undo.dart';
import '../../core/widgets.dart';
import '../../data/library_store.dart';
import '../../domain/shelf_label.dart';
import '../add_book/add_book_flow.dart';
import '../add_book/book_search_page.dart';
import '../books/book_list_page.dart' show pickBook;
import '../shelves/shelf_picker.dart';
import 'isbn_scanner.dart';
import 'printed_isbn.dart';
import 'scanner_page.dart' show unknownShelf;
import 'shelf_scan.dart';

/// Lê uma prateleira inteira: passe a câmera de livro em livro, na ordem da
/// estante, e confira tudo no fim.
Future<void> scanShelf(BuildContext context, {int? shelfId}) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ShelfScanPage(shelfId: shelfId)));

class ShelfScanPage extends StatefulWidget {
  final int? shelfId;
  const ShelfScanPage({super.key, this.shelfId});
  @override
  State<ShelfScanPage> createState() => _ShelfScanPageState();
}

class _ShelfScanPageState extends State<ShelfScanPage> {
  final _camera = GlobalKey<IsbnScannerState>();

  /// Prateleira de agora: a que abriu a tela ou a da última etiqueta lida.
  late int? _shelf = widget.shelfId;
  late ShelfScan _scan = _start(_shelf);

  ShelfScan _start(int? shelfId) => ShelfScan(flow: context.read<AddBookFlow>(), store: context.read<LibraryStore>(), origin: shelfId);

  @override
  void initState() {
    super.initState();
    final n = _scan.restore();
    if (n > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _camera.currentState?.say('Continuando de onde parou, no livro ${n + 1}.');
      });
    }
  }

  @override
  void dispose() {
    _scan.dispose();
    super.dispose();
  }

  Future<ScanReply> _onIsbn(Isbn13 isbn) async {
    final at = _scan.positionOf(isbn);
    if (at != null) return ScanReply(ScanNext.hold, 'Este já está na lista, no lugar $at.');
    final b = _scan.add(isbn)!;
    final title = b.bookId == null ? null : _scan.store.snap.book(b.bookId!)?.title;
    return ScanReply(ScanNext.hold, title == null ? 'Livro ${_scan.items.length} anotado.' : '${_scan.items.length}. $title');
  }

  /// Etiqueta colada na estante: os próximos livros vão para lá.
  Future<ScanReply> _onShelf(String code) async {
    final s = _scan.store.snap;
    final sh = shelfByCode(s, code);
    if (sh == null) return ScanReply(ScanNext.hold, unknownShelf(code));
    final name = shelfName(s, sh);
    if (sh.id == _shelf) return ScanReply(ScanNext.hold, 'Já estamos em $name.');
    final n = _scan.items.length;
    if (_shelf == null && n > 0) {
      setState(() => _shelf = sh.id);
      return ScanReply(ScanNext.hold, n == 1 ? 'Este livro vai para $name.' : 'Estes $n livros vão para $name.');
    }
    if (n > 0 && !await _review(leave: false)) {
      return const ScanReply(ScanNext.hold, 'Guarde estes livros antes de mudar de prateleira.');
    }
    if (!mounted) return const ScanReply(ScanNext.stop);
    final old = _scan;
    setState(() {
      _shelf = sh.id;
      _scan = _start(sh.id)..restore();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
    return ScanReply(ScanNext.hold, '$name: aponte para o primeiro livro.');
  }

  /// Abre outra tela por cima com a câmera em descanso.
  Future<T> _during<T>(Future<T> Function() f) => _camera.currentState?.during(f) ?? f();

  Future<void> _withoutCode() => _during(() async {
        final how = await showModalBottomSheet<int>(
          context: context,
          useSafeArea: true,
          builder: (ctx) => SafeArea(
            child: ListView(shrinkWrap: true, padding: const EdgeInsets.only(top: 10, bottom: 8), children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
                child: Text('Livro sem código de barras',
                    style: ctx.display(TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: ctx.pal.text))),
              ),
              ListTile(
                  leading: const Icon(Icons.document_scanner_outlined),
                  title: const Text('Fotografar o ISBN impresso'),
                  onTap: () => Navigator.pop(ctx, 3)),
              ListTile(
                  leading: const Icon(Icons.travel_explore),
                  title: const Text('Procurar pelo título'),
                  onTap: () => Navigator.pop(ctx, 0)),
              ListTile(
                  leading: const Icon(Icons.local_library_outlined),
                  title: const Text('Já está na biblioteca'),
                  onTap: () => Navigator.pop(ctx, 1)),
              ListTile(
                  leading: const Icon(Icons.edit_outlined),
                  title: const Text('Escrever só o título'),
                  onTap: () => Navigator.pop(ctx, 2)),
            ]),
          ),
        );
        if (!mounted || how == null) return;
        ScannedBook? added;
        switch (how) {
          case 0:
            final r = await _searchTitle();
            if (r == null) return;
            added = _scan.addFound(r);
          case 1:
            final b = await pickBook(context, title: 'Qual livro está na estante?');
            if (b == null) return;
            added = _scan.addOwned(b.id);
          case 3:
            final isbn = await isbnFromPhoto(context);
            if (isbn == null) return;
            if (_scan.positionOf(isbn) == null) added = _scan.add(isbn);
          case _:
            final t = await askText(context, 'Título do livro', ok: 'Anotar');
            if (t == null) return;
            added = _scan.addFound(BookSearchResult(title: t));
        }
        if (added == null) _camera.currentState?.say('Este já está na lista.');
      });

  Future<BookSearchResult?> _searchTitle({Isbn13? forIsbn}) =>
      Navigator.of(context).push<BookSearchResult>(MaterialPageRoute(builder: (_) => BookSearchPage(forIsbn: forIsbn)));

  void _details(ScannedBook b) => unawaited(_during(() => showScannedBook(context, _scan, b)));

  /// Verdadeiro se tudo foi guardado.
  Future<bool> _review({bool leave = true}) async {
    final done = await _during(() =>
        Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => ShelfScanReview(scan: _scan, shelfId: _shelf))));
    if (done == true && leave && mounted) Navigator.of(context).pop();
    return done == true;
  }

  void _leave() {
    final n = _scan.items.length;
    if (n > 0) toast(context, '${plural(n, 'livro lido fica', 'livros lidos ficam')} guardados para continuar depois.');
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.read<LibraryStore>().snap;
    final sh = _shelf == null ? null : s.shelf(_shelf!);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (did, _) {
        if (!did) _leave();
      },
      child: IsbnScanner(
        key: _camera,
        title: sh == null ? 'Vários livros' : shelfName(s, sh),
        idle: 'Um livro de cada vez, na ordem da estante',
        series: true,
        onIsbn: _onIsbn,
        onShelf: _onShelf,
        onClose: _leave,
        tray: ListenableBuilder(
          listenable: _scan,
          builder: (_, _) => ScanTray(
            scan: _scan,
            onTap: _details,
            onWithoutCode: _withoutCode,
            onType: () => _camera.currentState?.typeIsbn(),
            onReview: _review,
          ),
        ),
      ),
    );
  }
}

/// A prateleira se formando sob a câmera: as capas na ordem em que foram lidas.
class ScanTray extends StatefulWidget {
  final ShelfScan scan;
  final ValueChanged<ScannedBook> onTap;
  final VoidCallback onWithoutCode, onType, onReview;
  const ScanTray({
    super.key,
    required this.scan,
    required this.onTap,
    required this.onWithoutCode,
    required this.onType,
    required this.onReview,
  });
  @override
  State<ScanTray> createState() => _ScanTrayState();
}

class _ScanTrayState extends State<ScanTray> {
  final _scroll = ScrollController();
  int _count = 0;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.scan.items;
    if (items.length > _count) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) {
          _scroll.animateTo(_scroll.position.maxScrollExtent, duration: const Duration(milliseconds: 220), curve: Curves.easeOut);
        }
      });
    }
    _count = items.length;
    final waiting = widget.scan.searching;
    return Container(
      decoration: const BoxDecoration(color: Color(0xF21B1A18), borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      padding: const EdgeInsets.fromLTRB(0, 12, 0, 8),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(items.isEmpty ? 'Nenhum livro ainda' : plural(items.length, 'livro', 'livros'),
                    style: context.display(const TextStyle(fontSize: 19, color: Colors.white, fontWeight: FontWeight.w600))),
                if (waiting > 0)
                  Text(waiting == 1 ? 'Procurando os dados de um' : 'Procurando os dados de $waiting',
                      style: const TextStyle(color: Colors.white70, fontSize: 13)),
              ]),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                  backgroundColor: BibliotecaColors.secondary,
                  foregroundColor: const Color(0xFF1E1E1E),
                  disabledBackgroundColor: Colors.white12,
                  disabledForegroundColor: Colors.white38),
              onPressed: items.isEmpty ? null : widget.onReview,
              child: const Text('Conferir'),
            ),
          ]),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 98,
          child: items.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 28),
                    child: Text('Cada código lido vira um livro aqui. Você confere tudo antes de guardar.',
                        textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, height: 1.35)),
                  ),
                )
              : ListView.separated(
                  controller: _scroll,
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (_, i) => Semantics(
                    button: true,
                    label: '${i + 1}. ${scannedTitle(context.read<LibraryStore>(), items[i])}',
                    excludeSemantics: true,
                    onTap: () => widget.onTap(items[i]),
                    child: GestureDetector(
                      onTap: () => widget.onTap(items[i]),
                      child: Column(children: [
                        ScannedCover(items[i], width: 52),
                        const SizedBox(height: 3),
                        Text('${i + 1}', textScaler: TextScaler.noScaling, style: const TextStyle(color: Colors.white70, fontSize: 12)),
                      ]),
                    ),
                  ),
                ),
        ),
        Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
          Flexible(
            child: TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: Colors.white),
              onPressed: widget.onWithoutCode,
              icon: const Icon(Icons.menu_book, size: 20),
              label: const Text('Sem código', overflow: TextOverflow.ellipsis),
            ),
          ),
          Flexible(
            child: TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: Colors.white),
              onPressed: widget.onType,
              icon: const Icon(Icons.keyboard, size: 20),
              label: const Text('Digitar ISBN', overflow: TextOverflow.ellipsis),
            ),
          ),
        ]),
      ]),
    );
  }
}

String scannedTitle(LibraryStore store, ScannedBook b) =>
    (b.bookId == null ? b.data?.title : store.snap.book(b.bookId!)?.title) ?? 'ISBN ${b.isbn?.value ?? ''}';

/// Capa de um livro lido; enquanto não há dados, uma placa com o fim do código.
class ScannedCover extends StatelessWidget {
  final ScannedBook b;
  final double width;
  const ScannedCover(this.b, {super.key, required this.width});
  @override
  Widget build(BuildContext context) {
    final h = width * 1.48;
    final row = b.bookId == null ? null : context.read<LibraryStore>().snap.book(b.bookId!);
    if (row != null) return CoverImage(row, width: width, radius: 4);
    final Widget inner;
    if (b.cover case final c?) {
      inner = Image.memory(c.bytes, width: width, height: h, fit: BoxFit.cover);
    } else if (b.data case final d?) {
      inner = BookCoverArt(title: d.title, author: d.authors.firstOrNull, width: width, height: h);
    } else {
      inner = Container(
        width: width,
        height: h,
        color: const Color(0xFF45423D),
        alignment: Alignment.center,
        padding: const EdgeInsets.all(3),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (b.state == ScannedState.searching)
            SizedBox.square(dimension: width * .3, child: const CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
          else
            Icon(b.state == ScannedState.offline ? Icons.cloud_off : Icons.question_mark, color: Colors.white, size: width * .36),
          const SizedBox(height: 5),
          FittedBox(
            child: Text(b.isbn!.value.substring(8), style: const TextStyle(color: Colors.white, fontSize: 11)),
          ),
        ]),
      );
    }
    return ClipRRect(borderRadius: BorderRadius.circular(4), child: inner);
  }
}

/// Um livro lido: conferir, procurar pelo título, tentar de novo ou tirar.
Future<void> showScannedBook(BuildContext context, ShelfScan scan, ScannedBook b) async {
  final what = await showModalBottomSheet<int>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (ctx) {
      final p = ctx.pal;
      final store = ctx.read<LibraryStore>();
      final row = b.bookId == null ? null : store.snap.book(b.bookId!);
      final authors = row == null ? (b.data?.authors ?? const <String>[]) : store.snap.authorsOf(row);
      return SafeArea(
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(0, 20, 0, 8), children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              ScannedCover(b, width: 76),
              const SizedBox(width: 16),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(scannedTitle(store, b), style: ctx.display(TextStyle(fontSize: 20, height: 1.2, fontWeight: FontWeight.w600, color: p.text))),
                  if (authors.isNotEmpty) Text(authors.join(', '), style: TextStyle(color: p.muted)),
                  const SizedBox(height: 6),
                  Text(scannedNote(scan, b, null) ?? 'Livro novo', style: TextStyle(color: p.muted, height: 1.35)),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: 12),
          if (b.state == ScannedState.offline)
            ListTile(leading: const Icon(Icons.refresh), title: const Text('Tentar de novo'), onTap: () => Navigator.pop(ctx, 0)),
          if (b.bookId == null)
            ListTile(
                leading: const Icon(Icons.travel_explore),
                title: Text(b.data == null ? 'Procurar pelo título' : 'Não é este: procurar pelo título'),
                onTap: () => Navigator.pop(ctx, 1)),
          ListTile(leading: const Icon(Icons.delete_outline), title: const Text('Tirar da lista'), onTap: () => Navigator.pop(ctx, 2)),
        ]),
      );
    },
  );
  if (!context.mounted) return;
  switch (what) {
    case 0:
      scan.retry(b);
    case 1:
      final r = await Navigator.of(context)
          .push<BookSearchResult>(MaterialPageRoute(builder: (_) => BookSearchPage(forIsbn: b.isbn, initial: b.data?.title ?? '')));
      if (r != null) scan.describe(b, r);
    case 2:
      scan.remove(b);
  }
}

/// O que a pessoa precisa saber deste livro antes de guardar.
String? scannedNote(ShelfScan scan, ScannedBook b, int? shelfId) {
  final s = scan.store.snap;
  switch (b.state) {
    case ScannedState.searching:
      return 'Procurando os dados';
    case ScannedState.offline:
      return 'As fontes não responderam. Entra com o ISBN e se completa sozinho depois.';
    case ScannedState.unknown:
      return 'Nenhuma fonte conhece este código. Entra só com o ISBN.';
    case ScannedState.found:
      return null;
    case ScannedState.owned:
      final row = s.book(b.bookId!);
      if (row == null) return null;
      if (row.wishlist) return 'Sai da lista de desejos';
      final loc = s.locationOf(row.id);
      final sh = loc == null ? null : s.shelf(loc.shelfId);
      if (sh == null) return 'Já está na biblioteca';
      return sh.id == shelfId ? 'Já estava aqui' : 'Já está na biblioteca, em ${shelfName(s, sh)}';
  }
}

/// A conferência: ordem, lugar, o que falta e o que já foi lido.
class ShelfScanReview extends StatefulWidget {
  final ShelfScan scan;
  final int? shelfId;
  const ShelfScanReview({super.key, required this.scan, this.shelfId});
  @override
  State<ShelfScanReview> createState() => _ShelfScanReviewState();
}

class _ShelfScanReviewState extends State<ShelfScanReview> {
  late int? _shelf = widget.shelfId;
  RestOfShelf? _rest;
  bool _saving = false;

  ShelfScan get scan => widget.scan;

  Future<void> _pickShelf() async {
    final r = await showShelfPicker(context, current: _shelf, title: 'Em qual prateleira eles estão?', allowNone: true);
    if (r != null && mounted) {
      setState(() {
        _shelf = r.shelfId;
        _rest = null;
      });
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    final n = scan.items.length;
    final s = scan.store.snap;
    final sh = _shelf == null ? null : s.shelf(_shelf!);
    final where = sh == null ? '' : ' em ${shelfName(s, sh)}';
    final r = await scan.save(shelfId: _shelf, rest: _rest ?? scan.defaultRest(_shelf));
    nav.pop(true);
    undoSnack(messenger, '${plural(n, 'livro guardado', 'livros guardados')}$where.', r.undo);
  }

  @override
  Widget build(BuildContext context) {
    context.watch<LibraryStore>();
    return ListenableBuilder(
      listenable: scan,
      builder: (context, _) {
        final p = context.pal;
        final s = scan.store.snap;
        final items = scan.items;
        final sh = _shelf == null ? null : s.shelf(_shelf!);
        final others = scan.restOf(_shelf);
        final fresh = scan.fresh.toList();
        final offline = items.where((b) => b.state == ScannedState.offline).length;
        final allRead = fresh.isNotEmpty && fresh.every((b) => b.read);
        return Scaffold(
          appBar: AppBar(title: Text('Conferir ${plural(items.length, 'livro', 'livros')}')),
          body: items.isEmpty
              ? const EmptyState(icon: Icons.qr_code_scanner, text: 'A lista ficou vazia. Volte e leia mais livros.')
              : CustomScrollView(slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                    sliver: SliverList.list(children: [
                      SoftCard(
                        padding: EdgeInsets.zero,
                        child: Column(children: [
                          ListTile(
                            leading: Icon(Icons.shelves, color: p.accent),
                            title: Text(sh == null ? 'Sem lugar definido' : shelfName(s, sh)),
                            subtitle: Text(sh == null ? 'Escolha a prateleira para o Localizador achar cada um' : 'Entram na ordem abaixo'),
                            trailing: const Icon(Icons.expand_more),
                            onTap: _pickShelf,
                          ),
                          if (fresh.isNotEmpty)
                            SwitchListTile(
                              secondary: Icon(Icons.done_all, color: p.accent),
                              title: Text(fresh.length == 1 ? 'Já li o livro novo' : 'Já li os ${fresh.length} livros novos'),
                              subtitle: const Text('Ou marque um a um, no sinal ao lado de cada livro'),
                              value: allRead,
                              onChanged: (v) => scan.setRead(fresh, v),
                            ),
                        ]),
                      ),
                      if (others.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        SoftCard(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(
                              others.length == 1
                                  ? '${others.first.title} está nesta prateleira e não foi lido agora'
                                  : '${others.length} livros desta prateleira não foram lidos agora',
                              style: context.display(TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: p.text)),
                            ),
                            if (others.length > 1)
                              Padding(
                                padding: const EdgeInsets.only(top: 3),
                                child: Text(
                                  '${others.take(3).map((b) => b.title).join('; ')}${others.length > 3 ? ' e mais ${others.length - 3}' : ''}',
                                  style: TextStyle(color: p.muted, fontSize: 13.5, height: 1.35),
                                ),
                              ),
                            const SizedBox(height: 6),
                            RadioGroup<RestOfShelf>(
                              groupValue: _rest ?? scan.defaultRest(_shelf),
                              onChanged: (v) => setState(() => _rest = v),
                              child: Column(children: [
                                for (final r in RestOfShelf.values)
                                  RadioListTile(
                                    value: r,
                                    dense: true,
                                    visualDensity: VisualDensity.compact,
                                    contentPadding: EdgeInsets.zero,
                                    title: Text(r.label, style: const TextStyle(fontSize: 15)),
                                  ),
                              ]),
                            ),
                          ]),
                        ),
                      ],
                      if (offline > 0) ...[
                        const SizedBox(height: 12),
                        SoftCard(
                          child: Row(children: [
                            Icon(Icons.cloud_off, color: p.muted),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                offline == 1 ? 'Um livro ainda está sem dados.' : '$offline livros ainda estão sem dados.',
                                style: TextStyle(color: p.text),
                              ),
                            ),
                            TextButton(onPressed: scan.retryOffline, child: const Text('Tentar de novo')),
                          ]),
                        ),
                      ],
                      Padding(
                        padding: const EdgeInsets.fromLTRB(4, 16, 4, 6),
                        child: Text('Arraste pela alça para acertar a ordem.', style: TextStyle(color: p.muted, fontSize: 13)),
                      ),
                    ]),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                    sliver: SliverReorderableList(
                      itemCount: items.length,
                      onReorder: (from, to) => scan.move(from, to > from ? to - 1 : to),
                      itemBuilder: (_, i) => _row(context, i),
                    ),
                  ),
                ]),
          bottomNavigationBar: items.isEmpty
              ? null
              : SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                    child: FilledButton(
                      onPressed: _saving ? null : _save,
                      child: Text(_saving ? 'Guardando' : 'Guardar ${plural(items.length, 'livro', 'livros')}'),
                    ),
                  ),
                ),
        );
      },
    );
  }

  Widget _row(BuildContext context, int i) {
    final p = context.pal;
    final b = scan.items[i];
    final s = scan.store.snap;
    final row = b.bookId == null ? null : s.book(b.bookId!);
    final author = (row == null ? (b.data?.authors ?? const <String>[]) : s.authorsOf(row)).firstOrNull;
    final lang = row == null ? scan.languageOf(b) : row.languageCode;
    final facts = [?author, if (lang != null) languageLabel(lang).toLowerCase()].join(', ');
    final note = scannedNote(scan, b, _shelf);
    return Material(
      key: ObjectKey(b),
      color: p.card,
      borderRadius: BorderRadius.vertical(
          top: Radius.circular(i == 0 ? 18 : 0), bottom: Radius.circular(i == scan.items.length - 1 ? 18 : 0)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => showScannedBook(context, scan, b),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 0, 8),
          child: Row(children: [
            SizedBox(
                width: 26, child: Text('${i + 1}', style: context.display(TextStyle(fontSize: 17, color: p.muted, fontWeight: FontWeight.w600)))),
            ScannedCover(b, width: 38),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(scannedTitle(scan.store, b),
                    maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.text, fontWeight: FontWeight.w600, height: 1.2)),
                if (facts.isNotEmpty) Text(facts, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.muted, fontSize: 13)),
                if (note != null) Text(note, style: TextStyle(color: p.accent, fontSize: 13, height: 1.3)),
              ]),
            ),
            if (b.bookId == null)
              IconButton(
                tooltip: b.read ? 'Entra como lido' : 'Marcar como lido',
                onPressed: () => scan.setRead([b], !b.read),
                icon: Icon(b.read ? Icons.check_circle : Icons.check_circle_outline, color: b.read ? p.accent : p.muted),
              ),
            ReorderableDragStartListener(
              index: i,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                child: Icon(Icons.drag_handle, color: p.muted, semanticLabel: 'Arrastar ${scannedTitle(scan.store, b)}'),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
