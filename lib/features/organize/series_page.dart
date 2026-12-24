import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/cloth.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/undo.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/series.dart';
import '../../domain/snapshot.dart';
import '../add_book/add_book_sheet.dart';
import '../add_book/book_search_page.dart';
import '../books/book_detail_page.dart';
import '../books/book_list_page.dart';
import '../books/book_picker.dart';
import '../scanner/scanner_page.dart';

/// Séries: os volumes em ordem, com o lugar dos que faltam, e o que vem agora.
class SeriesPage extends StatelessWidget {
  const SeriesPage({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final views = seriesViews(s);
    return Scaffold(
      appBar: ClothBar(title: const Text('Séries')),
      floatingActionButton: views.isEmpty
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _open(context, const SeriesEditPage()), icon: const Icon(Icons.add), label: const Text('Nova série')),
      body: views.isEmpty
          ? EmptyState(
              icon: Icons.format_list_numbered,
              text: 'Junte os volumes de uma série para ver quais faltam e qual ler em seguida.',
              action: FilledButton(onPressed: () => _open(context, const SeriesEditPage()), child: const Text('Montar uma série')),
            )
          : ListView(padding: EdgeInsets.fromLTRB(16, 14, 16, bottomGap(context, 100)), children: [
              for (final v in views) Padding(padding: const EdgeInsets.only(bottom: 14), child: SeriesCard(v)),
            ]),
    );
  }
}

void _open(BuildContext context, Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

/// "3 volumes, 2 lidos. Falta o 4."
String seriesSummary(SeriesView v) {
  final n = plural(v.books.length, 'volume', 'volumes');
  if (v.complete) return v.books.length == 1 ? '$n, já lido.' : '$n, todos lidos.';
  final gaps = [for (final x in v.slots) if (x.book == null) x];
  final missing = [for (final g in gaps) if (g.to - g.from == 1) ...['${g.from}', '${g.to}'] else _gapName(g)];
  return [
    v.read == 0 ? '$n.' : '$n, ${plural(v.read, 'lido', 'lidos')}.',
    if (missing.isNotEmpty) '${v.missing == 1 ? 'Falta o' : 'Faltam'} ${_list(missing.take(4).toList())}${missing.length > 4 ? ' e outros' : ''}.',
  ].join(' ');
}

/// "3", "3 e 4" ou "3 a 7".
String _gapName(SeriesSlot g) => switch (g.to - g.from) { 0 => '${g.from}', 1 => '${g.from} e ${g.to}', _ => '${g.from} a ${g.to}' };

String _list(List<String> l) => l.length < 2 ? l.join() : '${l.sublist(0, l.length - 1).join(', ')} e ${l.last}';

class SeriesCard extends StatelessWidget {
  final SeriesView view;

  /// Dentro da lista da própria série, o nome já está no alto da tela.
  final bool titled;
  const SeriesCard(this.view, {super.key, this.titled = true});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final p = context.pal;
    final v = view;
    final authors = {for (final b in v.books) s.authorsOf(b).firstOrNull}..remove(null);
    final open = v.reading ?? v.next;
    final wished = v.reading == null && v.next != null && s.statusOf(v.next!) == BookStatus.wishlist;
    String the(BookRow b) => b.seriesIndex == null ? b.title : 'o volume ${volumeText(b.seriesIndex!)}';
    return SoftCard(
      padding: EdgeInsets.zero,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        InkWell(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
          onTap: titled ? () => _open(context, BookListPage(filter: BookFilter(series: v.name), title: v.name)) : null,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 6, 0),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (titled)
                    Text(v.name, style: context.display(TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: p.text, height: 1.2))),
                  if (titled && authors.length == 1) Text(authors.single!, style: TextStyle(color: p.muted, fontSize: 14)),
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(seriesSummary(v), style: TextStyle(color: p.text, fontSize: 14)),
                  ),
                ]),
              ),
              IconButton(
                tooltip: 'Editar a série',
                icon: Icon(Icons.edit_outlined, color: p.muted, size: 21),
                onPressed: () => _open(context, SeriesEditPage(series: v.name)),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 10),
        SeriesStrip(v),
        if (open != null || v.nextMissing != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
            child: Align(
              alignment: Alignment.centerLeft,
              child: switch (0) {
                _ when v.reading != null => FilledButton.tonal(
                    onPressed: () => _open(context, BookDetailPage(bookId: v.reading!.id)), child: Text('Continuar ${the(v.reading!)}')),
                _ when wished => Text('${toSentence(the(v.next!))} está na lista de desejos.', style: TextStyle(color: p.muted)),
                _ when v.next != null => FilledButton.tonal(
                    onPressed: () async {
                      await store.setStatus(v.next!.id, BookStatus.reading);
                      if (context.mounted) _open(context, BookDetailPage(bookId: v.next!.id));
                    },
                    child: Text('Começar ${the(v.next!)}')),
                _ => FilledButton.tonal(
                    onPressed: () => _findVolume(context, v, v.nextMissing!), child: Text('Procurar o volume ${v.nextMissing}')),
              },
            ),
          )
        else
          const SizedBox(height: 4),
      ]),
    );
  }
}

/// A fileira de volumes: capas numeradas, com o vão dos que faltam.
class SeriesStrip extends StatefulWidget {
  final SeriesView view;
  const SeriesStrip(this.view, {super.key});
  @override
  State<SeriesStrip> createState() => _SeriesStripState();
}

class _SeriesStripState extends State<SeriesStrip> {
  static const _w = 66.0, _gap = 10.0;
  late final _c = ScrollController(initialScrollOffset: _start());

  double _start() {
    final v = widget.view, at = v.reading ?? v.next;
    final i = v.slots.indexWhere((x) => at != null ? x.book?.id == at.id : x.book == null && x.from == v.nextMissing);
    return i < 3 ? 0 : (i - 1.5) * (_w + _gap);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final p = context.pal;
    final label = MediaQuery.textScalerOf(context).scale(13) * 1.3;
    const h = _w * 1.46;
    Widget number(String t) => Text(t, maxLines: 1, style: TextStyle(fontSize: 13, height: 1.3, color: p.text));
    return SizedBox(
      height: h + 6 + label + 12,
      child: ListView.builder(
        controller: _c,
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: widget.view.slots.length,
        itemBuilder: (_, i) {
          final x = widget.view.slots[i], b = x.book;
          if (b == null) {
            final name = _gapName(x);
            return Padding(
              padding: const EdgeInsets.only(right: _gap),
              child: Semantics(
                button: true,
                label: x.from == x.to ? 'Falta o volume $name' : 'Faltam os volumes $name',
                excludeSemantics: true,
                onTap: () => _findVolume(context, widget.view, x.from, to: x.to),
                child: InkWell(
                  onTap: () => _findVolume(context, widget.view, x.from, to: x.to),
                  borderRadius: BorderRadius.circular(6),
                  child: Column(children: [
                    CustomPaint(
                      painter: _Dashes(p.muted.withValues(alpha: .7)),
                      child: SizedBox(width: _w, height: h, child: Icon(Icons.add, color: p.muted)),
                    ),
                    const SizedBox(height: 6),
                    number(name),
                  ]),
                ),
              ),
            );
          }
          final status = s.statusOf(b);
          return Padding(
            padding: const EdgeInsets.only(right: _gap),
            child: Semantics(
              button: true,
              label: '${b.title}, ${statusLabel(status).toLowerCase()}',
              excludeSemantics: true,
              onTap: () => _open(context, BookDetailPage(bookId: b.id)),
              child: InkWell(
                onTap: () => _open(context, BookDetailPage(bookId: b.id)),
                child: Column(children: [
                  SizedBox(
                    width: _w,
                    height: h,
                    child: Stack(clipBehavior: Clip.none, children: [
                      Opacity(opacity: status == BookStatus.wishlist ? .5 : 1, child: CoverImage(b, width: _w, radius: 5)),
                      if (status == BookStatus.wishlist) const Positioned(right: -4, top: -4, child: _Wished()),
                      if (status == BookStatus.done) const Positioned(right: -4, top: -4, child: _Read()),
                      if (status == BookStatus.reading || status == BookStatus.paused)
                        Positioned(
                          left: 5,
                          right: 5,
                          bottom: 5,
                          child: LinearProgressIndicator(
                              value: s.progress(b),
                              minHeight: 5,
                              borderRadius: BorderRadius.circular(3),
                              color: BibliotecaColors.secondary,
                              backgroundColor: Colors.black45),
                        ),
                    ]),
                  ),
                  const SizedBox(height: 6),
                  number(b.seriesIndex == null ? 'sem nº' : volumeText(b.seriesIndex!)),
                ]),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Ainda não é meu: está na lista de desejos.
class _Wished extends StatelessWidget {
  const _Wished();
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Container(
      width: 21,
      height: 21,
      decoration: BoxDecoration(shape: BoxShape.circle, color: p.card, border: Border.all(color: p.muted.withValues(alpha: .5))),
      child: Icon(Icons.favorite, size: 12, color: p.accent),
    );
  }
}

class _Read extends StatelessWidget {
  const _Read();
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Container(
      width: 21,
      height: 21,
      decoration: BoxDecoration(color: p.primary, shape: BoxShape.circle, border: Border.all(color: p.card, width: 2)),
      child: const Icon(Icons.check, size: 13, color: Colors.white),
    );
  }
}

class _Dashes extends CustomPainter {
  final Color color;
  const _Dashes(this.color);
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..addRRect(RRect.fromRectAndRadius((Offset.zero & size).deflate(.7), const Radius.circular(6)));
    final pen = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 9) {
        canvas.drawPath(m.extractPath(d, d + 5), pen);
      }
    }
  }

  @override
  bool shouldRepaint(_Dashes o) => o.color != color;
}

/// Um volume que falta: procurar, ler o código ou apontar um que já está aqui.
Future<void> _findVolume(BuildContext context, SeriesView v, int from, {int? to}) async {
  final store = context.read<LibraryStore>();
  var n = from.toDouble();
  if (to != null && to > from) {
    final typed = await askVolume(context, n);
    if (typed == null || !context.mounted) return;
    n = typed;
  }
  final how = await showSheet<int>(
    context: context,
    builder: (ctx) => SafeArea(
      child: ListView(shrinkWrap: true, padding: const EdgeInsets.only(bottom: 8), children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
          child: Text('Volume ${volumeText(n)} de ${v.name}',
              style: ctx.display(TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: ctx.pal.text))),
        ),
        for (final (i, icon, title, sub) in const [
          (0, Icons.favorite_border, 'Quero ler', 'Buscar pelo nome e pôr na lista de desejos'),
          (1, Icons.qr_code_scanner, 'Está comigo', 'Ler o código de barras e cadastrar'),
          (2, Icons.menu_book_outlined, 'Já está na biblioteca', 'Escolher o livro e pôr nesta série'),
        ])
          ListTile(
            leading: Icon(icon),
            title: Text(title),
            subtitle: Text(sub),
            onTap: () => Navigator.pop(ctx, i),
          ),
      ]),
    ),
  );
  if (how == null || !context.mounted) return;
  final author = v.books.map((b) => store.snap.authorsOf(b).firstOrNull).whereType<String>().firstOrNull;
  final int? id;
  if (how == 0) {
    id = (await searchAndAddBook(context, initial: [v.name, ?author].join(' '), addAs: AddAs.wishlist, passing: true))?.bookId;
  } else if (how == 1) {
    id = (await Navigator.of(context).push<AddOutcome>(MaterialPageRoute(builder: (_) => const ScannerPage(passing: true))))?.bookId;
  } else {
    id = (await pickBook(context, title: 'Qual é o volume ${volumeText(n)}?', where: (b) => b.seriesName?.trim() != v.name))?.id;
  }
  if (id == null || !context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  final undo = await store.saveSeries(v.name, {id: n});
  undoSnack(messenger, 'Agora é o volume ${volumeText(n)} de ${v.name}.', undo);
}

/// Pede o número de um volume (aceita 2,5).
Future<double?> askVolume(BuildContext context, double? initial) {
  final c = TextEditingController(text: initial == null ? '' : volumeText(initial));
  c.selection = TextSelection(baseOffset: 0, extentOffset: c.text.length);
  return showDialog<double>(
    context: context,
    builder: (ctx) {
      void done() {
        final v = double.tryParse(c.text.trim().replaceAll(',', '.'));
        if (v != null && v >= 0) Navigator.pop(ctx, v);
      }

      return AlertDialog(
        title: const Text('Número do volume'),
        content: TextField(
          controller: c,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onSubmitted: (_) => done(),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(onPressed: done, child: const Text('Guardar')),
        ],
      );
    },
  );
}

/// Monta (ou muda) uma série: nome, livros e o número de cada um.
class SeriesEditPage extends StatefulWidget {
  final String? series;
  const SeriesEditPage({super.key, this.series});
  @override
  State<SeriesEditPage> createState() => _SeriesEditPageState();
}

class _SeriesEditPageState extends State<SeriesEditPage> {
  late final _name = TextEditingController(text: widget.series ?? '');
  final _books = <int>[];

  /// O número é do lugar na fila: arrastar um livro lhe dá o do novo lugar.
  final _numbers = <double?>[];

  @override
  void initState() {
    super.initState();
    final s = context.read<LibraryStore>().snap;
    for (final b in s.series[widget.series] ?? const <BookRow>[]) {
      _books.add(b.id);
      _numbers.add(b.seriesIndex);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final s = context.read<LibraryStore>().snap;
    final name = fold(_name.text.trim());
    final picked = await pickBooks(
      context,
      title: 'Livros da série',
      hint: 'Toque na ordem dos volumes',
      ok: (n) => 'Pôr ${plural(n, 'livro', 'livros')}',
      where: (b) => !_books.contains(b.id),
      // Os que falam da série no título costumam ser os procurados.
      first: name.length < 3 ? null : (b) => fold(b.title).contains(name) || fold(b.seriesName ?? '').contains(name),
      firstLabel: 'Com esse nome',
      otherLabel: 'Os outros',
    );
    if (picked == null) return;
    setState(() {
      for (final id in picked) {
        final b = s.book(id)!;
        final told = volumeInTitle(b.title) ?? (b.seriesName == null ? null : b.seriesIndex);
        final top = _numbers.whereType<double>().fold(0.0, (a, x) => x > a ? x : a);
        _books.add(id);
        _numbers.add(told != null && !_numbers.contains(told) ? told : top.floorToDouble() + 1);
      }
      _sort();
    });
  }

  void _sort() {
    final all = [for (var i = 0; i < _books.length; i++) (_books[i], _numbers[i])]
      ..sort((a, b) => (a.$2 ?? 1e9).compareTo(b.$2 ?? 1e9));
    _books.setAll(0, [for (final x in all) x.$1]);
    _numbers.setAll(0, [for (final x in all) x.$2]);
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) return toast(context, 'Dê um nome à série.');
    if (_books.isEmpty) return toast(context, 'Ponha ao menos um livro na série.');
    final messenger = ScaffoldMessenger.of(context);
    final store = context.read<LibraryStore>();
    final undo = await store.saveSeries(name, {for (final (i, id) in _books.indexed) id: _numbers[i]}, was: widget.series);
    if (!mounted) return;
    Navigator.pop(context);
    undoSnack(messenger, 'Série guardada.', undo);
  }

  Future<void> _dissolve() async {
    final messenger = ScaffoldMessenger.of(context);
    final store = context.read<LibraryStore>();
    final nav = Navigator.of(context);
    final undo = await store.saveSeries(widget.series!, const {}, was: widget.series);
    nav.pop();
    undoSnack(messenger, 'Série desfeita. Os livros continuam na biblioteca.', undo);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final p = context.pal;
    return Scaffold(
      appBar: ClothBar(
        title: Text(widget.series == null ? 'Nova série' : 'Editar série'),
        actions: [
          if (widget.series != null)
            PopupMenuButton<int>(
              onSelected: (_) => _dissolve(),
              itemBuilder: (_) => const [PopupMenuItem(value: 0, child: Text('Desfazer a série'))],
            ),
          TextButton(
            onPressed: _save,
            style: TextButton.styleFrom(foregroundColor: Colors.white),
            child: const Text('Guardar'),
          ),
        ],
      ),
      body: ReorderableListView.builder(
        padding: EdgeInsets.fromLTRB(16, 16, 16, bottomGap(context, 32)),
        header: Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: TextField(
            controller: _name,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Nome da série'),
          ),
        ),
        footer: Padding(
          padding: const EdgeInsets.only(top: 10),
          child: OutlinedButton.icon(onPressed: _add, icon: const Icon(Icons.add), label: const Text('Pôr livros')),
        ),
        itemCount: _books.length,
        onReorder: (from, to) => setState(() => _books.insert(to > from ? to - 1 : to, _books.removeAt(from))),
        itemBuilder: (_, i) {
          final b = s.book(_books[i]);
          return Padding(
            key: ValueKey(_books[i]),
            padding: const EdgeInsets.only(bottom: 8),
            child: SoftCard(
              padding: const EdgeInsets.fromLTRB(8, 8, 0, 8),
              child: Row(children: [
                Semantics(
                  button: true,
                  label: 'Mudar o número do volume',
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () async {
                      final n = await askVolume(context, _numbers[i]);
                      if (n != null) {
                        setState(() {
                          _numbers[i] = n;
                          _sort();
                        });
                      }
                    },
                    child: Container(
                      constraints: const BoxConstraints(minWidth: 46, minHeight: 46),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: p.sunken, borderRadius: BorderRadius.circular(10)),
                      child: Text(_numbers[i] == null ? '?' : volumeText(_numbers[i]!),
                          style: context.display(TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: p.text))),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                if (b != null) CoverImage(b, width: 34, radius: 4),
                const SizedBox(width: 10),
                Expanded(child: Text(b?.title ?? '', maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.text))),
                IconButton(
                  tooltip: 'Tirar da série',
                  icon: Icon(Icons.close, size: 20, color: p.muted),
                  onPressed: () => setState(() {
                    _books.removeAt(i);
                    _numbers.removeAt(i);
                  }),
                ),
                ReorderableDragStartListener(
                  index: i,
                  child: Padding(padding: const EdgeInsets.all(12), child: Icon(Icons.drag_handle, color: p.muted)),
                ),
              ]),
            ),
          );
        },
        buildDefaultDragHandles: false,
      ),
    );
  }
}
