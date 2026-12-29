import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/cloth.dart';
import '../../core/countries.dart';
import '../../core/country_field.dart' show Flag;
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/ratings.dart';
import '../../domain/reread.dart';
import '../../domain/goals.dart' show plannedYears;
import '../books/book_list_page.dart';
import '../goals/plan_widgets.dart' show showGoalYears;
import 'charts.dart';
import 'stats_page.dart';
import 'stats_reading.dart' show CoverStrip;

void _list(BuildContext context, Iterable<BookRow> books, String title) => Navigator.of(context)
    .push(MaterialPageRoute<void>(builder: (_) => BookListPage(filter: BookFilter(only: {for (final b in books) b.id}), title: title)));

/// As notas por dentro: extremos e médias por país, continente, época, idioma e
/// autor, sempre com o tamanho da amostra.
class RatingsPage extends StatefulWidget {
  /// Livros lidos no período; os sem nota só são contados.
  final Set<int> books;
  final String period;
  const RatingsPage({super.key, required this.books, required this.period});
  @override
  State<RatingsPage> createState() => _RatingsPageState();
}

class _RatingsPageState extends State<RatingsPage> {
  RatingBy _by = RatingBy.country;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final p = context.pal;
    final books = [for (final id in widget.books) ?s.book(id)];
    final rated = [for (final b in books) if (b.rating != null) b];
    final mean = meanRating(books);
    if (mean == null) {
      return Scaffold(
        appBar: ClothBar(title: const Text('Notas')),
        body: const EmptyState(icon: Icons.star_outline_rounded, text: 'Nenhum livro avaliado neste período.'),
      );
    }
    final ends = ratingEnds(books);
    final groups = ratingGroups(s, books, _by);
    final solid = [for (final g in groups) if (g.solid) g], thin = [for (final g in groups) if (!g.solid) g];
    final out = rated.length - {for (final g in groups) for (final b in g.rated) b.id}.length;
    final unrated = books.length - rated.length;

    Widget end(String title, List<BookRow> l) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text(title, style: TextStyle(fontWeight: FontWeight.w600, color: p.text))),
            Text(decimal(l.first.rating!), style: context.display(TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: p.text))),
          ]),
          const SizedBox(height: 8),
          if (l.length == 1)
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => _list(context, l, title),
              child: Row(children: [
                CoverImage(l.single, width: 46, radius: 4),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(l.single.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.text, fontWeight: FontWeight.w600)),
                    Text(s.authorsOf(l.single).join(', '), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.muted, fontSize: 13)),
                  ]),
                ),
              ]),
            )
          else
            CoverStrip(l, width: 46),
        ]);

    Widget row(RatingGroup g) => BarRow(
          leading: _by == RatingBy.country ? Flag(g.key, size: 32) : null,
          label: g.name,
          value: decimal(g.mean),
          fraction: g.mean / 5,
          detail: g.rated.length == g.books.length
              ? plural(g.books.length, 'livro avaliado', 'livros, todos avaliados')
              : '${g.rated.length} de ${g.books.length} livros avaliados',
          onTap: () => _list(context, g.books, g.name),
        );

    return Scaffold(
      appBar: ClothBar(title: const Text('Notas')),
      body: ListView(padding: EdgeInsets.fromLTRB(16, 12, 16, bottomGap(context, 28)), children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 0),
          child: Text.rich(TextSpan(children: [
            TextSpan(text: decimal(mean), style: context.display(TextStyle(fontSize: 56, height: 1.05, fontWeight: FontWeight.w600, color: p.text))),
            TextSpan(text: '  de média', style: TextStyle(fontSize: 18, color: p.text)),
          ])),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 2, 4, 0),
          child: Text(
            [
              '${widget.period}, ${plural(rated.length, 'livro avaliado', 'livros avaliados')}.',
              if (unrated > 0) unrated == 1 ? '1 sem nota não entra na conta.' : '$unrated sem nota não entram na conta.',
            ].join(' '),
            style: TextStyle(color: p.muted, height: 1.35),
          ),
        ),
        if (ends.worst.isNotEmpty)
          StatCard(
            title: 'Os extremos',
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              end(ends.best.length == 1 ? 'O mais bem avaliado' : 'Os ${ends.best.length} mais bem avaliados', ends.best),
              const SizedBox(height: 18),
              end(ends.worst.length == 1 ? 'O menos bem avaliado' : 'Os ${ends.worst.length} menos bem avaliados', ends.worst),
            ]),
          ),
        StatCard(
          title: 'Média por',
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Wrap(spacing: 8, runSpacing: 2, children: [
              for (final x in RatingBy.values)
                ChoiceChip(label: Text(x.label), selected: x == _by, showCheckmark: false, onSelected: (_) => setState(() => _by = x)),
            ]),
            const SizedBox(height: 8),
            for (final g in solid) row(g),
            if (thin.isNotEmpty) ...[
              Padding(
                padding: EdgeInsets.only(top: solid.isEmpty ? 0 : 14, bottom: 2),
                child: Text('Com menos de ${RatingGroup.enough} avaliados, a média ainda diz pouco:', style: TextStyle(color: p.muted, height: 1.35)),
              ),
              for (final g in thin.take(12)) row(g),
              if (thin.length > 12) Padding(padding: const EdgeInsets.only(top: 8), child: Text('e mais ${thin.length - 12} nesta situação.', style: TextStyle(color: p.muted))),
            ],
            if (out > 0)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  '${plural(out, 'livro avaliado está', 'livros avaliados estão')} sem ${switch (_by) {
                    RatingBy.country || RatingBy.continent => 'o país',
                    RatingBy.era => 'o ano em que ${out == 1 ? 'foi escrito' : 'foram escritos'}',
                    RatingBy.language => 'idioma',
                    RatingBy.author => 'autor',
                  }}.',
                  style: TextStyle(color: p.muted, height: 1.35),
                ),
              ),
          ]),
        ),
      ]),
    );
  }
}

/// O que as marcas "Pretendo reler" e "Nunca mais" contam. Sem nenhuma, não aparece.
class RereadCard extends StatelessWidget {
  final RereadPicture x;
  const RereadCard(this.x, {super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final again = x.again.length, never = x.never.length;
    String shares(List<(String, int)> l, String Function(String) name) => joinWords([for (final (k, n) in l.take(3)) '${name(k)} ($n)']);
    final facts = [
      if (x.authors.isNotEmpty) ('Autores a que se quer voltar', shares(x.authors, (a) => a)),
      if (x.countries.isNotEmpty) ('Países a que se quer voltar', shares(x.countries, countryName)),
      if (x.againRating != null && x.neverRating != null)
        ('Nota média', '${decimal(x.againRating!)} entre os que você quer reler e ${decimal(x.neverRating!)} entre os que não quer'),
      if (x.lovedOnce.isNotEmpty) ('Nota alta, mas uma vez basta', joinWords([for (final b in x.lovedOnce.take(3)) b.title])),
      if (x.secondChance.isNotEmpty) ('Nota baixa, mas com outra chance', joinWords([for (final b in x.secondChance.take(3)) b.title])),
    ];
    Widget strip(Reread r, List<BookRow> l) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: Text('${r.label}, ${l.length}', style: TextStyle(fontWeight: FontWeight.w600, color: p.text))),
              SeeButton(() => _list(context, l, r.label)),
            ]),
            const SizedBox(height: 4),
            CoverStrip(l, width: 50),
          ]),
        );
    return StatCard(
      title: 'Vontade de reler',
      says: again == 0
          ? null
          : never == 0
              ? '${plural(again, 'livro pede', 'livros pedem')} outra leitura'
              : '${plural(again, 'livro pede', 'livros pedem')} outra leitura, ${never == 1 ? '1 não' : '$never não'}',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (again > 0) strip(Reread.again, x.again),
        if (never > 0) strip(Reread.never, x.never),
        for (final (what, value) in facts)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(what, style: TextStyle(color: p.muted, fontSize: 13)),
              Text(value, style: TextStyle(color: p.text, height: 1.3)),
            ]),
          ),
      ]),
    );
  }
}

/// "Pretendo reler" e "Nunca mais", um ou nenhum. Tocar de novo desmarca.
class RereadChoice extends StatelessWidget {
  final int bookId;
  final WrapAlignment alignment;
  const RereadChoice(this.bookId, {super.key, this.alignment = WrapAlignment.start});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final b = store.snap.book(bookId);
    if (b == null) return const SizedBox.shrink();
    final now = rereadOf(store.snap, b);
    final years = [for (final y in plannedYears(store.snap.settings, bookId)) if (y >= DateTime.now().year) '$y'];
    final chips = Wrap(alignment: alignment, spacing: 8, runSpacing: 0, children: [
      for (final r in Reread.values)
        ChoiceChip(
          avatar: Icon(r == Reread.again ? Icons.replay : Icons.do_not_disturb_on_outlined, size: 18),
          label: Text(r.label),
          selected: r == now,
          showCheckmark: false,
          onSelected: (_) => store.setReread(bookId, r == now ? null : r),
        ),
    ]);
    if (now != Reread.again) return chips;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: alignment == WrapAlignment.center ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      children: [
        chips,
        TextButton.icon(
          onPressed: () => showGoalYears(context, bookId),
          icon: Icon(years.isEmpty ? Icons.flag_outlined : Icons.flag, size: 19),
          label: Text(years.isEmpty ? 'Pôr na meta de um ano' : 'Na meta de ${joinWords(years)}'),
        ),
      ],
    );
  }
}
