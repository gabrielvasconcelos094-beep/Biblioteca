import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/book_tint.dart';
import '../../core/prefs.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/days.dart';
import '../../domain/goal_books.dart';
import '../../domain/possession.dart' show atHand;
import '../../domain/reading_pace.dart';
import '../../domain/reading_plan.dart';
import '../../domain/snapshot.dart';
import '../add_book/add_book_launcher.dart';
import '../books/book_detail_page.dart';
import '../books/book_list_page.dart';
import '../books/page_sheet.dart';
import '../books/random_draw_page.dart';
import '../notes/note_edit_page.dart';
import '../organize/collection_page.dart';
import '../organize/index_page.dart' show FannedCovers;
import '../organize/organize_pages.dart';

void _open(BuildContext c, Widget page) => Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => page));

/// Título de seção do Início, com ação opcional à direita.
class HomeTitle extends StatelessWidget {
  final String text;
  final String? action;
  final VoidCallback? onAction;
  const HomeTitle(this.text, {super.key, this.action, this.onAction});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 6, 0, 6),
        child: Row(children: [
          Expanded(
            child: Text(text,
                style: context.display(TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: context.pal.text))),
          ),
          if (action != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
              child: Text(action!),
            ),
        ]),
      );
}

/// Leituras em curso, da mais recente para a mais antiga. O primeiro cartão já é
/// o livro em que se está; sem nenhum, convida a escolher o próximo.
class ReadingPager extends StatefulWidget {
  final DateTime now;
  const ReadingPager({super.key, required this.now});

  /// Quanto do cartão sobra abaixo da faixa colorida.
  double get belowHeader => 78;

  @override
  State<ReadingPager> createState() => _ReadingPagerState();
}

class _ReadingPagerState extends State<ReadingPager> {
  final _c = PageController(viewportFraction: .915);
  int _page = 0;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final books = byLastRead(s, s.withStatus(BookStatus.reading));
    if (books.isEmpty) {
      return Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 4), child: _PickNext(all: nextBooks(store, widget.now).books));
    }
    final scale = MediaQuery.textScalerOf(context).scale(100) / 100;
    final height = 176 + 56 * scale.clamp(1.0, 1.6);
    if (books.length == 1) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
        child: SizedBox(height: height, child: _ReadingCard(book: books.first, now: widget.now)),
      );
    }
    final at = _page.clamp(0, books.length - 1);
    return Column(children: [
      SizedBox(
        height: height,
        child: PageView.builder(
          controller: _c,
          clipBehavior: Clip.none,
          itemCount: books.length,
          onPageChanged: (i) => setState(() => _page = i),
          itemBuilder: (_, i) =>
              Padding(padding: const EdgeInsets.symmetric(horizontal: 5), child: _ReadingCard(book: books[i], now: widget.now)),
        ),
      ),
      const SizedBox(height: 10),
      if (books.length <= 8)
        Semantics(
          label: 'Leitura ${at + 1} de ${books.length}',
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var i = 0; i < books.length; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: i == at ? 18 : 7,
                height: 7,
                margin: const EdgeInsets.symmetric(horizontal: 3),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(4),
                  color: i == at ? context.pal.mark : context.pal.muted.withValues(alpha: .4),
                ),
              ),
          ]),
        )
      else
        Text('${at + 1} de ${books.length}', style: TextStyle(color: context.pal.muted, fontSize: 13)),
    ]);
  }
}

class _ReadingCard extends StatelessWidget {
  final BookRow book;
  final DateTime now;
  const _ReadingCard({required this.book, required this.now});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final p = context.pal;
    final b = book;
    final page = s.currentPage(b);
    final total = b.pageCount;
    final speed = speedFor(s, b, fallback: store.pagesPerHour);
    final accent = p.accent;
    final r = s.latestRead(b.id);
    final day = r == null || !startKnown(r) ? null : daysBetween(r.startedAt, now) + 1;
    final left = total == null ? null : total - page;
    final knows = s.knowsProgress(b);
    final info = left != null && left > 0 && store.showRemainingTime
        ? 'Falta ${shortTime(speed.secondsFor(left))}'
        : (day == null ? null : (day <= 1 ? 'Começado hoje' : 'Dia $day de leitura'));

    Widget action(IconData i, String label, VoidCallback go) => Expanded(
          child: TextButton(
            onPressed: go,
            style: TextButton.styleFrom(
              foregroundColor: accent,
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
              shape: const RoundedRectangleBorder(),
            ),
            child: FittedBox(
              child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(i, size: 20), const SizedBox(width: 6), Text(label)]),
            ),
          ),
        );

    return Material(
      color: p.card,
      elevation: 5,
      shadowColor: Colors.black45,
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(
          child: InkWell(
            onTap: () => _open(context, BookDetailPage(bookId: b.id, flight: ('lendo', b.id))),
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              // A capa apoia numa faixa da cor dela.
              Container(
                width: 116,
                color: bookInk(b, p),
                alignment: Alignment.center,
                child: DecoratedBox(
                  decoration: const BoxDecoration(boxShadow: [BoxShadow(color: Colors.black45, blurRadius: 10, offset: Offset(0, 5))]),
                  child: CoverFlight(tag: ('lendo', b.id), child: CoverImage(b, width: 88, radius: 5)),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 14, 10),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Flexible(
                          child: Text(b.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: context.display(TextStyle(fontSize: 19, height: 1.18, fontWeight: FontWeight.w600, color: p.text))),
                        ),
                        if (s.authorsOf(b).isNotEmpty)
                          Text(s.authorsOf(b).join(', '), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.muted)),
                      ]),
                    ),
                    if (knows) ...[
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                            value: s.progress(b), minHeight: 7, backgroundColor: p.muted.withValues(alpha: .2), color: p.mark),
                      ),
                      const SizedBox(height: 7),
                    ],
                    Text(
                      s.placeOf(b),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: p.text, fontWeight: FontWeight.w600),
                    ),
                    if (info != null) Text(info, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.muted, fontSize: 13)),
                  ]),
                ),
              ),
            ]),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(border: Border(top: BorderSide(color: p.hairline))),
          child: Row(children: [
            // Marcar o progresso é o que mais se faz aqui: cheio, como na página do livro.
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 2, 4, 2),
                child: FilledButton(
                  onPressed: () => showPageSheet(context, b.id),
                  style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 12)),
                  child: const FittedBox(
                    child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.bookmark_outline, size: 20), SizedBox(width: 6), Text('Progresso')]),
                  ),
                ),
              ),
            ),
            action(Icons.edit_note, 'Nota', () => _open(context, NoteEditPage(bookId: b.id, page: page))),
          ]),
        ),
      ]),
    );
  }
}

/// "cerca de 7 h", "uns 40 min".
String shortTime(int seconds) {
  final m = (seconds / 60).round();
  if (m < 55) return 'uns ${m < 10 ? (m < 1 ? 1 : m) : (m / 5).round() * 5} min';
  final h = m / 60;
  final v = h < 9.75 ? (h * 2).round() / 2 : h.roundToDouble();
  return 'cerca de ${v % 1 == 0 ? '${v.toInt()}' : '${v.toInt()},5'} h';
}

/// Nada em leitura: escolher o próximo é a única coisa a fazer aqui.
class _PickNext extends StatelessWidget {
  final List<BookRow> all;
  const _PickNext({required this.all});
  @override
  Widget build(BuildContext context) {
    final books = all.take(4).toList();
    final store = context.read<LibraryStore>();
    final p = context.pal;
    return Material(
      color: p.card,
      elevation: 5,
      shadowColor: Colors.black45,
      borderRadius: BorderRadius.circular(22),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(books.isEmpty ? 'Nenhuma leitura em curso' : 'Qual será a próxima leitura?',
              style: context.display(TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: p.text))),
          const SizedBox(height: 12),
          if (books.isEmpty) ...[
            Text('Nenhum livro seu está por começar.',
                style: TextStyle(color: p.muted, height: 1.35)),
            const SizedBox(height: 12),
            FilledButton.icon(
                onPressed: () => showAddBookMenu(context), icon: const Icon(Icons.add), label: const Text('Adicionar um livro')),
          ] else ...[
            Row(children: [
              for (final b in books)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: LayoutBuilder(
                      builder: (_, box) => InkWell(
                        onTap: () => _open(context, BookDetailPage(bookId: b.id)),
                        child: Semantics(label: b.title, button: true, child: CoverImage(b, width: box.maxWidth, radius: 6)),
                      ),
                    ),
                  ),
                ),
              for (var i = books.length; i < 4; i++) const Expanded(child: SizedBox()),
            ]),
            const SizedBox(height: 12),
            OverflowBar(spacing: 8, overflowSpacing: 4, children: [
              FilledButton(
                onPressed: () => store.setStatus(books.first.id, BookStatus.reading),
                child: Text(
                    // Sem dados ainda, o título é só o código.
                    books.first.metadataStatus == MetadataStatus.pending.name ? 'Começar este livro' : 'Começar ${books.first.title}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
              ),
              TextButton(onPressed: () => _open(context, const RandomDrawPage(goalFirst: true)), child: const Text('Sortear')),
            ]),
          ],
        ]),
      ),
    );
  }
}

/// Os livros da meta numa fileira só: abre nos que esperam a vez, na ordem da lista, e
/// arrastando para o outro lado vêm os já lidos, a começar pelo último.
class GoalStrip extends StatelessWidget {
  final YearPlan plan;
  final DateTime now;
  const GoalStrip({super.key, required this.plan, required this.now});

  static const _cover = 84.0, _gap = 14.0, _side = 18.0;
  static const _here = ValueKey('por ler');

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap, p = context.pal;
    final read = goalRead(s, plan), done = {for (final b in read) b.id};
    // Só os desta meta: o que está aberto e, depois, os que esperam, com os que não
    // estão à mão por último. Os da meta seguinte ficam na dela.
    final open = [for (final e in plan.entries) if (e.state == EntryState.reading && !done.contains(e.book.id)) e.book];
    final waiting = [for (final e in plan.entries) if (e.state == EntryState.upcoming && !done.contains(e.book.id)) e.book];
    final books = [...open, ...waiting.where(atHand), ...waiting.where((b) => !atHand(b))];
    if (books.isEmpty && read.isEmpty) return const SizedBox.shrink();
    final all = {for (final x in goalSections(s, plan)) for (final b in x.books) b.id};
    final text = MediaQuery.textScalerOf(context).scale(12.5);
    final draw = waiting.length > 1;

    Widget item(BookRow b, {bool done = false}) {
      final tag = done ? 'lido' : 'próximo';
      void open() => _open(context, BookDetailPage(bookId: b.id, flight: (tag, b.id)));
      return Semantics(
        button: true,
        label: done ? '${b.title}, já lido' : b.title,
        excludeSemantics: true,
        onTap: open,
        child: InkWell(
          onTap: open,
          child: SizedBox(
            width: _cover,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Stack(children: [
                DecoratedBox(
                  decoration: const BoxDecoration(boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 6, offset: Offset(0, 3))]),
                  child: CoverFlight(tag: (tag, b.id), child: CoverImage(b, width: _cover, radius: 6)),
                ),
                if (done)
                  Positioned(
                    right: 5,
                    top: 5,
                    child: DecoratedBox(
                      decoration: BoxDecoration(color: p.card, shape: BoxShape.circle),
                      child: const Icon(Icons.check_circle, size: 22, color: BibliotecaColors.ok),
                    ),
                  ),
              ]),
              const SizedBox(height: 7),
              Text(b.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, height: 1.2, color: p.text)),
            ]),
          ),
        ),
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(_side, 12, 6, 0),
        child: Row(children: [
          Expanded(
            child: Text(books.isEmpty ? 'Lidos na meta' : (waiting.isEmpty ? 'Em leitura' : 'Próximos livros'),
                style: context.display(TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: p.text))),
          ),
          TextButton(
            style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
            onPressed: () => _open(context, BookListPage(filter: BookFilter(only: all), title: 'Livros da meta')),
            child: Text(all.length == 1 ? 'Ver o livro' : 'Ver os ${all.length}'),
          ),
        ]),
      ),
      if (books.isNotEmpty && read.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(_side, 0, _side, 4),
          child: Text(
            read.length == 1 ? 'O já lido está à esquerda.' : 'Os ${read.length} já lidos estão à esquerda.',
            style: TextStyle(color: p.muted, height: 1.25, fontSize: 13),
          ),
        ),
      SizedBox(
        height: _cover * 1.46 + 18 + text * 2.6,
        child: LayoutBuilder(builder: (_, box) {
          const step = _cover + _gap;
          final w = box.maxWidth;
          final ahead = books.length * step + (draw ? step : 0) + _side - _gap, behind = read.length * step + _side - _gap;
          // Uma ponta do último lido fica à vista; com poucos por ler, vêm mais lidos.
          final start = read.isEmpty ? _side : math.min(math.max(w - ahead, _side + 24), behind + _gap);
          return CustomScrollView(
            scrollDirection: Axis.horizontal,
            center: _here,
            anchor: (start / w).clamp(0.0, 1.0),
            slivers: [
              if (read.isNotEmpty)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(_side, 6, 0, 0),
                  sliver: SliverList.builder(
                    itemCount: read.length,
                    itemBuilder: (_, i) => Padding(padding: const EdgeInsets.only(right: _gap), child: item(read[i], done: true)),
                  ),
                ),
              SliverPadding(
                key: _here,
                padding: const EdgeInsets.fromLTRB(0, 6, _side - _gap, 0),
                sliver: SliverList.builder(
                  itemCount: books.length + (draw ? 1 : 0),
                  itemBuilder: (_, i) => Padding(
                    padding: const EdgeInsets.only(right: _gap),
                    child: i < books.length
                        ? item(books[i])
                        : Align(
                            alignment: Alignment.topCenter,
                            child: InkWell(
                              onTap: () => _open(context, const RandomDrawPage(goalFirst: true)),
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                width: _cover,
                                height: _cover * 1.46,
                                decoration: BoxDecoration(borderRadius: BorderRadius.circular(6), border: Border.all(color: p.muted.withValues(alpha: .6))),
                                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                                  Icon(Icons.casino_outlined, color: p.text, size: 30),
                                  const SizedBox(height: 6),
                                  Text('Sortear', style: TextStyle(color: p.text, fontSize: 13)),
                                ]),
                              ),
                            ),
                          ),
                  ),
                ),
              ),
            ],
          );
        }),
      ),
    ]);
  }
}

/// Listas curtas, uma linha cada; as vazias não aparecem.
class ShortLists extends StatelessWidget {
  const ShortLists({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final p = context.pal;
    final rows = [
      for (final (icon, label, filter) in const [
        (Icons.bookmark_border, 'Quero ler', BookFilter(status: BookStatus.wishlist)),
        (Icons.north_east, 'Emprestados', BookFilter(lent: true)),
        (Icons.pause, 'Pausados', BookFilter(status: BookStatus.paused)),
        (Icons.flag_outlined, 'Abandonados', BookFilter(status: BookStatus.gaveUp)),
        (Icons.shopping_bag_outlined, 'Comprados', BookFilter(acquisition: 'purchased')),
      ])
        if (filter.apply(s) case final l when l.isNotEmpty) (icon, label, filter, l),
    ];
    if (rows.isEmpty) return const SizedBox.shrink();
    return Material(
      color: p.card,
      elevation: 1.5,
      shadowColor: Colors.black26,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: Column(children: [
        for (final (icon, label, filter, l) in rows)
          InkWell(
            onTap: () => _open(context, BookListPage(filter: filter, title: label)),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 14, 8),
              child: Row(children: [
                Icon(icon, size: 21, color: p.accent),
                const SizedBox(width: 14),
                Expanded(child: Text(label, style: TextStyle(color: p.text, fontSize: 15.5))),
                FannedCovers(l.take(3).toList(), width: 24),
                const SizedBox(width: 12),
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 24),
                  child: Text('${l.length}', textAlign: TextAlign.end, style: TextStyle(color: p.muted, fontSize: 15)),
                ),
              ]),
            ),
          ),
      ]),
    );
  }
}

class CollectionsStrip extends StatelessWidget {
  const CollectionsStrip({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final p = context.pal;
    if (s.collections.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      HomeTitle('Coleções', action: 'Organizar', onAction: () => _open(context, const CollectionsPage())),
      SizedBox(
        height: 100 + MediaQuery.textScalerOf(context).scale(40),
        child: ListView(scrollDirection: Axis.horizontal, clipBehavior: Clip.none, children: [
          for (final c in s.collections)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: SizedBox(
                width: 158,
                child: SoftCard(
                  onTap: () => _open(context, CollectionPage(c.id)),
                  padding: const EdgeInsets.fromLTRB(14, 14, 10, 10),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    if (s.booksInCollection(c.id) case final l when l.isNotEmpty)
                      FannedCovers(l.take(4).toList(), width: 48)
                    else
                      Icon(collectionIcon(c), size: 44, color: p.muted.withValues(alpha: .5)),
                    const Spacer(),
                    Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w600, color: p.text)),
                    Text(plural(s.booksInCollection(c.id).length, 'livro', 'livros'), style: TextStyle(color: p.muted, fontSize: 13)),
                  ]),
                ),
              ),
            ),
        ]),
      ),
    ]);
  }
}
