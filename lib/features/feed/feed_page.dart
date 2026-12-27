import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/book_tint.dart';
import '../../core/cloth.dart';
import '../../core/prefs.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/when.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/book_history.dart';
import '../../domain/days.dart';
import '../../domain/feed.dart';
import '../../domain/medals.dart' show MedalState;
import '../../domain/snapshot.dart';
import '../achievements/medals_page.dart' show showMedal;
import '../achievements/seal.dart';
import '../books/book_detail_page.dart';
import '../books/calendar_page.dart' show CalendarPage, monthName;
import '../books/diary.dart' show DiaryComment, pageOf;
import '../books/history_text.dart';
import '../books/liking.dart';
import '../books/reading_card_page.dart';
import '../notes/memorize_page.dart';
import '../notes/note_page.dart' show openNote;
import '../notes/note_tile.dart';
import '../notes/quote_card_page.dart' show openCommentCard;

/// O Feed, aberto pelo card do Início: o ritmo das últimas semanas e, dia a dia, tudo o que aconteceu entre a
/// pessoa e os livros dela.
class FeedPage extends StatefulWidget {
  final DateTime? now;
  const FeedPage({super.key, this.now});
  @override
  State<FeedPage> createState() => _FeedPageState();
}

class _FeedPageState extends State<FeedPage> {
  FeedFilter _only = FeedFilter.all;

  // Refeito só quando a biblioteca, o dia ou o filtro mudam.
  (Snapshot, DateTime, FeedFilter)? _of;
  List<FeedItem> _items = const [];

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final now = widget.now ?? DateTime.now();
    final key = (s, dayOf(now), _only);
    if (key != _of) {
      _of = key;
      _items = feed(s, now, only: _only);
    }
    final p = context.pal;
    return Scaffold(
      appBar: ClothBar(title: const Text('Feed'), actions: [
        IconButton(tooltip: 'Calendário', icon: const Icon(Icons.calendar_month_outlined), onPressed: () => _go(context, const CalendarPage())),
        IconButton(tooltip: 'Notas', icon: const Icon(Icons.sticky_note_2_outlined), onPressed: () => openNotes(context)),
      ]),
      floatingActionButton: s.books.isEmpty
          ? null
          : FloatingActionButton(tooltip: 'Escrever uma nota', onPressed: () => writeNote(context), child: const Icon(Icons.edit_outlined)),
      body: CustomScrollView(slivers: [
      if (s.books.isEmpty)
        const SliverFillRemaining(
          hasScrollBody: false,
          child: EmptyState(icon: Icons.dynamic_feed_outlined, text: 'Aqui vai aparecer o que você ler, terminar e anotar, dia a dia.'),
        )
      else ...[
        SliverPadding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 0), sliver: SliverToBoxAdapter(child: RhythmCard(rhythm(s, now)))),
        SliverToBoxAdapter(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Row(children: [
              for (final f in FeedFilter.values)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(label: Text(f.label), showCheckmark: false, selected: f == _only, onSelected: (_) => setState(() => _only = f)),
                ),
            ]),
          ),
        ),
        if (_items.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: EmptyState(
              icon: Icons.dynamic_feed_outlined,
              text: switch (_only) {
                FeedFilter.finished => 'Nenhum livro terminado com o dia certo.',
                FeedFilter.written => 'O que você escrever no diário e nas notas aparece aqui.',
                FeedFilter.medals => 'A primeira medalha vem com o primeiro livro.',
                FeedFilter.all => 'Nada registrado ainda.',
              },
            ),
          )
        else
          SliverPadding(
            padding: EdgeInsets.fromLTRB(16, 6, 16, bottomGap(context, 110)),
            sliver: SliverList.builder(
              itemCount: _items.length,
              itemBuilder: (context, i) {
                final item = _items[i];
                final before = i == 0 ? null : _items[i - 1];
                final newDay = item is! FeedMonth && (before == null || before is FeedMonth || before.day != item.day);
                return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (newDay)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
                      child: Text(toSentence(item.day.year == now.year || daysBetween(item.day, now) < 2 ? dayName(item.day, now: now) : fullDate(item.day)),
                          style: context.display(TextStyle(fontSize: 17.5, fontWeight: FontWeight.w600, color: p.text))),
                    ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: switch (item) {
                      FeedBook(finished: true) => _Finished(item),
                      FeedBook() => _Book(item),
                      FeedMedals(:final medals) => _Medals(medals),
                      FeedAdded(:final books) => _Added(item.day, books.length, covers: books.take(6).toList()),
                      FeedMonth() => _Month(item),
                    },
                  ),
                ]);
              },
            ),
          ),
      ],
    ]));
  }
}

void _go(BuildContext c, Widget page) => Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => page));

/// Quatro semanas em barras, a comparação com a semana anterior e o costume.
class RhythmCard extends StatelessWidget {
  final Rhythm r;
  const RhythmCard(this.r, {super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final unit = r.inPages ? ('página', 'páginas') : ('minuto', 'minutos');
    final top = r.days.fold(0, math.max);
    final diff = r.week - r.before;
    final compare = r.week == 0
        ? 'Nenhuma leitura registrada nos últimos sete dias.'
        : r.before == 0
        ? 'nos últimos sete dias.'
        : diff == 0
        ? 'nos últimos sete dias, o mesmo que nos sete anteriores.'
        : 'nos últimos sete dias, ${thousands(diff.abs())} a ${diff > 0 ? 'mais' : 'menos'} que nos sete anteriores.';
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      radius: 22,
      onTap: () => _go(context, const CalendarPage()),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text('Seu ritmo', style: context.display(TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: p.text)))),
          if (r.streak.current > 1) ...[
            const Icon(Icons.local_fire_department, size: 20, color: Color(0xFFE2622B)),
            const SizedBox(width: 3),
            Text('${r.streak.current} dias seguidos', style: TextStyle(color: p.text, fontWeight: FontWeight.w600)),
          ],
        ]),
        const SizedBox(height: 6),
        if (r.week > 0)
          Text.rich(TextSpan(children: [
            TextSpan(text: thousands(r.week), style: context.display(TextStyle(fontSize: 28, height: 1.15, fontWeight: FontWeight.w600, color: p.text))),
            TextSpan(text: ' ${r.week == 1 ? unit.$1 : unit.$2} ', style: TextStyle(color: p.text, fontSize: 15)),
            TextSpan(text: compare, style: TextStyle(color: p.muted, height: 1.35)),
          ]))
        else
          Text(compare, style: TextStyle(color: p.muted, height: 1.35)),
        if (!r.empty) ...[
          const SizedBox(height: 16),
          Semantics(
            label: 'As últimas quatro semanas: ${r.days.where((d) => d > 0).length} dias com leitura, o maior com ${thousands(top)} ${unit.$2}.',
            child: SizedBox(height: 62, width: double.infinity, child: CustomPaint(painter: _Bars(r.days, top, on: p.mark, past: p.mark.withValues(alpha: p.dark ? .42 : .34), rest: p.muted.withValues(alpha: .28)))),
          ),
          const SizedBox(height: 6),
          ExcludeSemantics(
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text('Há 4 semanas', style: TextStyle(color: p.muted, fontSize: 12)),
              Text('Hoje', style: TextStyle(color: p.muted, fontSize: 12)),
            ]),
          ),
        ],
        if (r.habit case final h?) Padding(padding: const EdgeInsets.only(top: 10), child: Text(h, style: TextStyle(color: p.text, height: 1.35))),
      ]),
    );
  }
}

class _Bars extends CustomPainter {
  final List<int> days;
  final int top;
  final Color on, past, rest;
  const _Bars(this.days, this.top, {required this.on, required this.past, required this.rest});
  @override
  void paint(Canvas canvas, Size size) {
    final slot = size.width / days.length, w = math.min(slot * .64, 9.0);
    for (final (i, d) in days.indexed) {
      final x = slot * i + (slot - w) / 2;
      if (d == 0) {
        canvas.drawCircle(Offset(x + w / 2, size.height - 2), 1.6, Paint()..color = rest);
        continue;
      }
      final h = math.max(5.0, size.height * d / top);
      canvas.drawRRect(RRect.fromRectAndCorners(Rect.fromLTWH(x, size.height - h, w, h), topLeft: const Radius.circular(4), topRight: const Radius.circular(4)),
          Paint()..color = i >= days.length - 7 ? on : past);
    }
  }

  @override
  bool shouldRepaint(_Bars old) => old.days != days || old.on != on;
}

/// O livro que se terminou: a cor dele, a capa, as estrelas e a imagem para mandar.
class _Finished extends StatelessWidget {
  final FeedBook item;
  const _Finished(this.item);

  @override
  Widget build(BuildContext context) {
    final s = context.read<LibraryStore>().snap;
    final b = item.book, end = item.ended!, read = end.read;
    final ink = bookInk(b, context.pal);
    final last = [for (final e in item.written) e].lastOrNull;
    final review = item.notes.where((n) => n.kind == 'review' || n.kind == 'summary').lastOrNull;
    final how = [
      if (end.days == 1) 'Em um dia' else if (end.days > 1) 'Em ${end.days} dias',
      if (b.pageCount case final n?) plural(n, 'página', 'páginas'),
    ].join(', ');
    return Material(
      color: ink,
      elevation: 1.5,
      shadowColor: Colors.black26,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _go(context, BookDetailPage(bookId: b.id)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 10, 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            DecoratedBox(
              decoration: const BoxDecoration(boxShadow: [BoxShadow(color: Colors.black45, blurRadius: 12, offset: Offset(0, 5))]),
              child: CoverImage(b, width: 84, radius: 6),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(end.number == null ? 'Você terminou' : 'Você terminou a ${nthRead(end.number!)} de', style: const TextStyle(color: Colors.white70, fontSize: 13.5)),
                Text(b.title,
                    maxLines: 3, overflow: TextOverflow.ellipsis, style: context.display(const TextStyle(color: Colors.white, fontSize: 20, height: 1.18, fontWeight: FontWeight.w600))),
                if (s.authorsOf(b).isNotEmpty)
                  Text(s.authorsOf(b).join(', '), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70)),
                if (read.rating case final v?) Padding(padding: const EdgeInsets.only(top: 8), child: StarRating(value: v, size: 20, onDark: true)),
                if (how.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(how, style: const TextStyle(color: Colors.white70, fontSize: 13.5))),
                if (review != null || last != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8, right: 6),
                    child: Text(review?.body.trim() ?? last?.comment ?? quoted(last?.quote ?? ''),
                        maxLines: 5, overflow: TextOverflow.ellipsis, style: context.display(const TextStyle(color: Colors.white, fontSize: 15.5, height: 1.4))),
                  ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    style: TextButton.styleFrom(foregroundColor: Colors.white),
                    onPressed: () => openReadingCard(context, b.id, readId: read.id),
                    icon: const Icon(Icons.ios_share, size: 18),
                    label: const Text('Compartilhar'),
                  ),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Um dia comum com um livro.
class _Book extends StatelessWidget {
  final FeedBook item;
  const _Book(this.item);

  String? _what() {
    final x = item;
    final read = [
      if (x.pages > 0) plural(x.pages, 'página lida', 'páginas lidas'),
      if (x.seconds >= 60) x.pages > 0 ? 'em ${Fmt.duration(x.seconds)}' : '${Fmt.duration(x.seconds)} de leitura',
    ].join(' ');
    final end = x.ended;
    final first = switch (x.started) { null => null, final e => historyText(e).text };
    if (end != null) return historyText(end).text;
    if (first != null) return read.isEmpty ? first : '$first: $read';
    if (read.isNotEmpty) return read;
    final other = x.entries.lastOrNull;
    return other == null ? null : historyText(other).text;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final b = item.book;
    final place = [for (final e in item.entries) if (e is SessionDone || e is PageMarked) e].lastOrNull;
    final face = [for (final e in item.entries) if (e.liking != null) e.liking!].lastOrNull;
    final where = item.pages <= 0 || item.ended != null
        ? null
        : switch (place) {
            SessionDone(:final session) => session.percent != null ? 'Até ${session.percent}%' : 'Até a página ${session.endPage}',
            PageMarked(:final mark) => mark.percent != null ? 'Até ${mark.percent}%' : 'Até a página ${mark.toPage}',
            _ => null,
          };
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 8, 14),
      onTap: () => _go(context, BookDetailPage(bookId: b.id)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        CoverImage(b, width: 50, radius: 4),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Text(b.title,
                    maxLines: 2, overflow: TextOverflow.ellipsis, style: context.display(TextStyle(fontSize: 16.5, height: 1.22, fontWeight: FontWeight.w600, color: p.text))),
              ),
              if (face != null) Padding(padding: const EdgeInsets.only(left: 8, right: 6), child: Tooltip(message: face.label, child: LikingFace(face, size: 24, spoken: true))),
            ]),
            if (_what() case final w?) Padding(padding: const EdgeInsets.only(top: 3), child: Text(w, style: TextStyle(color: p.text, height: 1.35))),
            if (where != null) Text(where, style: TextStyle(color: p.muted, fontSize: 13)),
            for (final e in item.written)
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: DiaryComment(e.comment, quote: e.quote, maxLines: 8)),
                IconButton(
                  tooltip: 'Compartilhar em imagem',
                  icon: Icon(Icons.ios_share, size: 18, color: p.muted),
                  onPressed: () => openCommentCard(context, b.id, comment: e.comment, quote: e.quote, page: pageOf(e)),
                ),
              ]),
            for (final n in item.notes.take(3))
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => openNote(context, n, among: item.notes),
                child: Padding(
                  padding: const EdgeInsets.only(top: 9, bottom: 2),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    SizedBox(width: 26, child: Align(alignment: Alignment.topLeft, child: NoteMark(n.kind, color: noteTint(b, p)))),
                    Expanded(child: Text(n.body.trim(), maxLines: 5, overflow: TextOverflow.ellipsis, style: noteStyle(context, n.kind, 15.5))),
                    const SizedBox(width: 8),
                  ]),
                ),
              ),
            if (item.notes.length > 3)
              Padding(padding: const EdgeInsets.only(top: 6), child: Text('e mais ${noteCount(item.notes.length - 3)}', style: TextStyle(color: p.muted, fontSize: 13))),
          ]),
        ),
      ]),
    );
  }
}

class _Medals extends StatelessWidget {
  final List<MedalState> medals;
  const _Medals(this.medals);
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(6, 6, 6, 6),
      child: Column(children: [
        for (final m in medals)
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => showMedal(context, m),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Row(children: [
                MedalSeal.of(m, size: 48),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(m.medal.title, style: context.display(TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600, color: p.text))),
                    Text('Medalha nova', style: TextStyle(color: p.muted, fontSize: 13)),
                  ]),
                ),
              ]),
            ),
          ),
      ]),
    );
  }
}

class _Added extends StatelessWidget {
  final DateTime day;
  final int count;
  final List<BookRow> covers;
  const _Added(this.day, this.count, {required this.covers});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.library_add_outlined, size: 19, color: p.muted),
          const SizedBox(width: 9),
          Expanded(child: Text(count == 1 ? 'Um livro novo na biblioteca' : '${thousands(count)} livros novos na biblioteca', style: TextStyle(color: p.text))),
        ]),
        const SizedBox(height: 11),
        LayoutBuilder(builder: (context, box) {
          const gap = 8.0;
          final fit = math.min(6, ((box.maxWidth + gap) / (48 + gap)).floor());
          return Row(children: [
            for (final (i, b) in covers.take(fit).indexed)
              Padding(
                padding: EdgeInsets.only(left: i == 0 ? 0 : gap),
                child: Semantics(
                  button: true,
                  label: b.title,
                  excludeSemantics: true,
                  onTap: () => _go(context, BookDetailPage(bookId: b.id)),
                  child: GestureDetector(onTap: () => _go(context, BookDetailPage(bookId: b.id)), child: CoverImage(b, width: 48, radius: 4)),
                ),
              ),
          ]);
        }),
      ]),
    );
  }
}

/// O mês que passou, em uma faixa.
class _Month extends StatelessWidget {
  final FeedMonth m;
  const _Month(this.m);
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final t = m.total;
    final said = [
      if (t.books > 0) plural(t.books, 'livro terminado', 'livros terminados'),
      if (t.pages > 0) plural(t.pages, 'página', 'páginas'),
      if (t.seconds >= 3600) Fmt.span(t.seconds),
      if (m.days > 0) plural(m.days, 'dia de leitura', 'dias de leitura'),
    ].join(', ');
    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 13, 16, 14),
        decoration: BoxDecoration(color: p.chosen, borderRadius: BorderRadius.circular(18)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${monthName(m.day)} de ${m.day.year}', style: context.display(TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: p.text))),
          const SizedBox(height: 2),
          Text(toSentence(said), style: TextStyle(color: p.text, height: 1.35)),
        ]),
      ),
    );
  }
}
