import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/languages.dart';
import '../../core/prefs.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/insights.dart';
import '../../domain/possession.dart';
import '../../domain/reread.dart';
import '../../domain/rewind.dart' show mediumsOf;
import '../../domain/stats.dart';
import '../books/book_detail_page.dart';
import '../books/book_list_page.dart';
import '../organize/index_page.dart' show FannedCovers;
import 'charts.dart';
import 'ratings_page.dart';
import 'stats_page.dart';

const _weekdays = ['segunda', 'terça', 'quarta', 'quinta', 'sexta', 'sábado', 'domingo'];

void _open(BuildContext context, Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

/// O que se leu no período.
List<Widget> readingSection(BuildContext context, Period period, DateTime now) {
  final store = context.watch<LibraryStore>();
  final s = store.snap;
  final r = period.range;
  final t = totals(s, r);
  final done = finishedIn(s, r);
  if (t.books == 0 && t.pages == 0 && t.seconds == 0) {
    return [
      EmptyState(
        icon: Icons.insights_outlined,
        text: period.kind == PeriodKind.all
            ? 'Os números aparecem com a primeira página registrada.'
            : 'Nenhuma leitura registrada em ${period.label.toLowerCase()}.',
      ),
    ];
  }
  final perDay = pagesPerDay(s, r);
  final days = activeDays(s).where(r.contains).length;
  final hours = secondsByHour(s, r);
  final timed = hours.fold(0, (a, b) => a + b);
  final week = pagesByWeekday(s, r);
  final speeds = speedByLanguage(s, r);
  final authors = authorStats(s, r);
  final times = finishTimes(s, r);
  final rated = [for (final b in {for (final f in done) f.book.id: f.book}.values) if (b.rating != null) b];

  final books = {for (final f in done) f.book.id: f.book}.values.toList();
  final reread = rereadPicture(s, books);
  final mediums = mediumsOf(done);

  return [
    _Summary(period: period, now: now, t: t, days: days),
    if (period.kind == PeriodKind.all ? done.any((f) => isKnownDate(f.at)) : period.kind != PeriodKind.month && done.any((f) => !f.read.yearOnly)) _PilesCard(key: ValueKey(period.label), period: period, done: done),
    if (period.kind == PeriodKind.month && done.isNotEmpty) _MonthBooks(done: [for (final f in done) f.book]),
    if (period.kind == PeriodKind.year) _MapCard(key: ValueKey('mapa ${period.year}'), year: period.year, now: now),
    if (period.kind == PeriodKind.month)
      StatCard(
        title: 'Dia a dia',
        // Só as páginas de dia conhecido, que são as das barras.
        says: perDay.isEmpty ? null : '${number(perDay.values.fold(0, (a, n) => a + n) / perDay.length)} páginas por dia de leitura, em média',
        child: Builder(builder: (_) {
          final n = DateTime(period.year, period.month + 1, 0).day;
          return Bars(
            values: [for (var d = 1; d <= n; d++) math.max(0, perDay[DateTime(period.year, period.month, d)] ?? 0).toDouble()],
            labels: [for (var d = 1; d <= n; d++) d == 1 || d % 5 == 0 ? '$d' : ''],
            names: [for (var d = 1; d <= n; d++) 'Dia $d, páginas'],
          );
        }),
      ),
    if (timed >= 1800 || week.any((n) => n > 0)) _WhenCard(hours: hours, timed: timed, week: week),
    if (speeds.isNotEmpty)
      StatCard(
        title: 'Seu ritmo',
        says: () {
          final pages = speeds.fold(0, (a, x) => a + x.pages);
          final hoursRead = speeds.fold(0.0, (a, x) => a + x.pages / x.pagesPerHour);
          return '${number(pages / hoursRead)} páginas por hora, medidas em ${plural(pages, 'página', 'páginas')} com o tempo registrado';
        }(),
        child: speeds.length < 2 ? null : SpeedBars(speeds),
      ),
    if (authors.isNotEmpty)
      StatCard(
        title: 'Autores',
        says: '${plural(authors.length, 'autor', 'autores')} no período',
        child: Column(children: [
          for (final a in authors.take(5))
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => _open(context, BookListPage(filter: BookFilter(author: a.name), title: a.name)),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(Fmt.author(a.name, store.authorLastFirst), style: TextStyle(fontWeight: FontWeight.w600, color: context.pal.text)),
                      Text(
                        [
                          plural(a.books.length, 'livro', 'livros'),
                          if (a.pages > 0) '${number(a.pages)} páginas',
                          if (a.rating case final x?) 'nota ${decimal(x)}',
                        ].join(', '),
                        style: TextStyle(color: context.pal.muted, fontSize: 12.5),
                      ),
                    ]),
                  ),
                  const SizedBox(width: 10),
                  FannedCovers(a.books.take(4).toList(), width: 28),
                ]),
              ),
            ),
        ]),
      ),
    if (rated.isNotEmpty) _RatingsCard(books: rated, all: {for (final f in done) f.book.id}, period: period.label),
    if (mediums.keys.any((k) => k != 'print')) _WhereCard(mediums, unsaid: [for (final b in books) if (!mediums.values.any((l) => l.any((x) => x.id == b.id))) b]),
    if (!reread.isEmpty) RereadCard(reread),
    if (times.isNotEmpty || done.any((f) => f.book.pageCount != null)) _SizesCard(done: done, times: times),
  ];
}

/// Quantos livros foram lidos no papel, na tela e nos dois.
class _WhereCard extends StatelessWidget {
  final Map<String, List<BookRow>> by;
  final List<BookRow> unsaid;
  const _WhereCard(this.by, {required this.unsaid});

  @override
  Widget build(BuildContext context) {
    final print = by['print'] ?? const <BookRow>[], screen = by['digital'] ?? const <BookRow>[], both = by['both'] ?? const <BookRow>[];
    // O que se leu longe do exemplar que se tem.
    final away = screen.where((b) => hasPrint(b) && !hasDigital(b)).length;
    final kindle = screen.every((b) => b.digital == 'kindle');
    final rows = [('No impresso', print), (kindle ? 'No Kindle' : 'No digital', screen), ('Nos dois', both), ('Sem dizer', unsaid)];
    final top = rows.map((x) => x.$2.length).reduce(math.max);
    return StatCard(
      title: 'Onde você leu',
      says: away == 0 ? null : '${away == 1 ? 'Um livro que você tem só no papel foi lido' : '$away livros que você tem só no papel foram lidos'} na tela.',
      child: Column(children: [
        for (final (label, l) in rows)
          if (l.isNotEmpty)
            BarRow(
              label: label,
              value: plural(l.length, 'livro', 'livros'),
              fraction: l.length / top,
              color: l == unsaid ? context.pal.muted : null,
              onTap: () => _open(context, BookListPage(filter: BookFilter(only: {for (final b in l) b.id}), title: 'Lidos: ${label.toLowerCase().replaceFirst('kindle', 'Kindle')}')),
            ),
      ]),
    );
  }
}

class _Summary extends StatelessWidget {
  final Period period;
  final DateTime now;
  final Metrics t;
  final int days;
  const _Summary({required this.period, required this.now, required this.t, required this.days});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final p = context.pal;
    final all = period.kind == PeriodKind.all;
    String? versus;
    if (!all) {
      final before = previousRange(period.range, now);
      final prev = totals(s, before);
      // De quem só se sabe o ano não se sabe se foi antes desta data: aí vale dizer o
      // ano inteiro, em vez de comparar com menos do que se leu.
      final whole = DateRange.year(period.year - 1);
      if (period.kind == PeriodKind.year && period.range.contains(now) && finishedIn(s, whole).any((f) => f.read.yearOnly)) {
        versus = 'Em ${period.year - 1}, o ano inteiro teve ${plural(totals(s, whole).books, 'livro', 'livros')}.';
      } else if (prev.books > 0 || prev.pages > 0) {
        final running = period.range.contains(now);
        final name = period.kind == PeriodKind.year ? '${period.year - 1}' : DateFormat.MMMM('pt_BR').format(DateTime(period.year, period.month - 1));
        final books = t.books - prev.books, pages = t.pages - prev.pages;
        final until = running ? ', até esta data' : '';
        versus = books != 0
            ? '${plural(books.abs(), 'livro', 'livros')} a ${books > 0 ? 'mais' : 'menos'} que em $name$until.'
            : pages.abs() < 20
                ? 'No mesmo passo de $name$until.'
                : '${number(pages.abs())} páginas a ${pages > 0 ? 'mais' : 'menos'} que em $name$until.';
      }
    }
    final cm = stackHeightCm(t.pages);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text.rich(TextSpan(children: [
          TextSpan(text: number(t.books), style: context.display(TextStyle(fontSize: 56, height: 1.05, fontWeight: FontWeight.w600, color: p.text))),
          TextSpan(text: t.books == 1 ? '  livro lido' : '  livros lidos', style: TextStyle(fontSize: 18, color: p.text)),
        ])),
        const SizedBox(height: 4),
        Text(
          [
            '${plural(t.pages, 'página', 'páginas').replaceFirst('${t.pages}', number(t.pages))} em ${plural(days, 'dia', 'dias')} de leitura',
            if (t.seconds >= 60) ', ${Fmt.span(t.seconds)} registradas',
            '.',
            if (cm >= 5) ' Empilhadas, dariam cerca de ${cm >= 100 ? '${decimal(cm / 100)} m' : '${cm.round()} cm'}.',
          ].join(),
          style: TextStyle(fontSize: 15, height: 1.4, color: p.text),
        ),
        if (versus != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(versus, style: TextStyle(fontSize: 15, height: 1.4, color: p.muted))),
      ]),
    );
  }
}

class _PilesCard extends StatefulWidget {
  final Period period;
  final List<Finished> done;
  const _PilesCard({super.key, required this.period, required this.done});
  @override
  State<_PilesCard> createState() => _PilesCardState();
}

class _PilesCardState extends State<_PilesCard> {
  int? _at;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final yearly = widget.period.kind == PeriodKind.all;
    final List<Pile> piles;
    if (yearly) {
      final first = widget.done.firstWhere((f) => isKnownDate(f.at)).at.year, last = widget.done.last.at.year;
      // mais de 12 anos não cabem lado a lado: ficam os mais recentes
      piles = [
        for (var y = math.max(first, last - 11); y <= last; y++)
          Pile("${y % 100}".padLeft(2, '0'), '$y', [for (final f in widget.done) if (f.at.year == y) f.book]),
      ];
    } else {
      piles = [
        for (var m = 1; m <= 12; m++)
          Pile(DateFormat.MMM('pt_BR').format(DateTime(2000, m)).substring(0, 1).toUpperCase(),
              toBeginningOfSentenceCase(DateFormat.MMMM('pt_BR').format(DateTime(2000, m))), [for (final f in widget.done) if (!f.read.yearOnly && f.at.month == m) f.book]),
      ];
    }
    // Não se inventa o mês de quem só sabe o ano.
    final loose = widget.done.where((f) => yearly ? !isKnownDate(f.at) : f.read.yearOnly).length;
    final older = yearly ? widget.done.where((f) => isKnownDate(f.at) && f.at.year < int.parse(piles.first.name)).length : 0;
    final at = _at ?? piles.lastIndexWhere((x) => x.books.isNotEmpty);
    final x = piles[at.clamp(0, piles.length - 1)];
    return StatCard(
      title: yearly ? 'Pilhas de cada ano' : 'Pilhas do ano',
      says: 'Cada fatia é um livro, da grossura das páginas dele${loose == 0 ? '' : '. ${loose == 1 ? '1 livro fica' : '$loose livros ficam'} de fora: ${yearly ? 'sem data de término' : 'só se sabe o ano'}'}${older == 0 ? '' : '. Antes de ${piles.first.name}, ${plural(older, 'livro', 'livros')}'}',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        BookPiles(piles: piles, selected: at, onSelect: (i) => setState(() => _at = i)),
        const SizedBox(height: 14),
        Text(
          x.books.isEmpty
              ? '${x.name}: nenhum livro concluído'
              : '${x.name}: ${plural(x.books.length, 'livro', 'livros')}${x.pages > 0 ? ', ${number(x.pages)} páginas' : ''}',
          style: TextStyle(fontWeight: FontWeight.w600, color: p.text),
        ),
        if (x.books.isNotEmpty) ...[const SizedBox(height: 10), CoverStrip(x.books)],
      ]),
    );
  }
}

/// Capas lado a lado que abrem o livro.
class CoverStrip extends StatelessWidget {
  final List<BookRow> books;
  final double width;
  const CoverStrip(this.books, {super.key, this.width = 56});
  @override
  Widget build(BuildContext context) => SizedBox(
        height: width * 1.5,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: books.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (_, i) => Semantics(
            button: true,
            label: books[i].title,
            child: GestureDetector(
              onTap: () => _open(context, BookDetailPage(bookId: books[i].id)),
              child: CoverImage(books[i], width: width, radius: 5),
            ),
          ),
        ),
      );
}

class _MonthBooks extends StatelessWidget {
  final List<BookRow> done;
  const _MonthBooks({required this.done});
  @override
  Widget build(BuildContext context) =>
      StatCard(title: 'Concluídos no mês', says: plural(done.length, 'livro', 'livros'), child: CoverStrip(done, width: 70));
}

class _MapCard extends StatefulWidget {
  final int year;
  final DateTime now;
  const _MapCard({super.key, required this.year, required this.now});
  @override
  State<_MapCard> createState() => _MapCardState();
}

class _MapCardState extends State<_MapCard> {
  DateTime? _day;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final p = context.pal;
    final heat = YearHeat.of(s, widget.year);
    final streak = heat.longestStreak;
    final best = heat.best;
    final f = DateFormat("d 'de' MMMM", 'pt_BR');
    final d = _day;
    return StatCard(
      title: 'Dia a dia',
      says: [
        '${plural(heat.activeDays, 'dia', 'dias')} com leitura.',
        if (best != null) 'O maior foi ${f.format(best.$1)}, com ${plural(best.$2, 'página', 'páginas')}.',
        if (streak > 1) 'Maior sequência: $streak dias.',
      ].join(' '),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        YearMap(heat: heat, today: widget.now, selected: d, onSelect: (x) => setState(() => _day = x)),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: Text(
              d == null
                  ? 'Toque em um dia'
                  : '${toBeginningOfSentenceCase(f.format(d))}: ${() {
                      final n = heat.pages[d] ?? 0, t = heat.seconds[d] ?? 0;
                      final parts = [if (n > 0) plural(n, 'página', 'páginas'), if (t >= 60) Fmt.span(t), for (final b in heat.finished[d] ?? const <BookRow>[]) 'terminou ${b.title}'];
                      return parts.isEmpty ? 'sem leitura' : parts.join(', ');
                    }()}',
              style: TextStyle(color: d == null ? p.muted : p.text, fontWeight: d == null ? null : FontWeight.w600),
            ),
          ),
          Text('menos', style: TextStyle(fontSize: 11.5, color: p.muted)),
          for (var i = 0; i <= 4; i++)
            Container(
              width: 11,
              height: 11,
              margin: const EdgeInsets.only(left: 3),
              decoration: BoxDecoration(color: YearMap.shade(p, i), borderRadius: BorderRadius.circular(3)),
            ),
          const SizedBox(width: 4),
          Text('mais', style: TextStyle(fontSize: 11.5, color: p.muted)),
        ]),
      ]),
    );
  }
}

class _WhenCard extends StatelessWidget {
  final List<int> hours, week;
  final int timed;
  const _WhenCard({required this.hours, required this.timed, required this.week});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final h = hours.indexOf(hours.reduce(math.max));
    final d = week.indexOf(week.reduce(math.max));
    final byHour = timed >= 1800, byDay = week.any((n) => n > 0);
    final part = switch (h) { < 5 => 'na madrugada', < 12 => 'de manhã', < 18 => 'à tarde', _ => 'à noite' };
    return StatCard(
      title: 'Quando você lê',
      says: [
        if (byHour) 'Mais $part, perto das ${h}h',
        if (byDay) byHour ? ', e principalmente ${d >= 5 ? 'no' : 'na'} ${_weekdays[d]}' : 'Principalmente ${d >= 5 ? 'no' : 'na'} ${_weekdays[d]}',
      ].join(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (byHour)
          Bars(
            values: [for (final x in hours) x / 60],
            labels: [for (var i = 0; i < 24; i++) i % 6 == 0 ? '${i}h' : (i == 23 ? '23h' : '')],
            names: [for (var i = 0; i < 24; i++) '$i horas'],
            format: (v) => Fmt.span((v * 60).round()),
            height: 90,
            peak: true,
          ),
        if (byHour && byDay) const SizedBox(height: 18),
        if (byDay) ...[
          Text('Páginas por dia da semana', style: TextStyle(fontSize: 12.5, color: p.muted)),
          const SizedBox(height: 8),
          Bars(
            values: [for (final n in week) n.toDouble()],
            labels: const ['seg', 'ter', 'qua', 'qui', 'sex', 'sáb', 'dom'],
            names: _weekdays,
            height: 70,
            peak: true,
          ),
        ],
      ]),
    );
  }
}

/// Páginas por hora em cada idioma.
class SpeedBars extends StatelessWidget {
  final List<({String? code, double pagesPerHour, int pages})> speeds;
  const SpeedBars(this.speeds, {super.key});
  @override
  Widget build(BuildContext context) {
    final l = [...speeds]..sort((a, b) => b.pagesPerHour.compareTo(a.pagesPerHour));
    final top = l.first.pagesPerHour;
    return Column(children: [
      for (final x in l)
        BarRow(
          label: _languageName(x.code),
          value: '${number(x.pagesPerHour)} por hora',
          fraction: x.pagesPerHour / top,
          color: languageColor(x.code, dark: context.pal.dark),
        ),
    ]);
  }
}

String _languageName(String? c) => c == null ? 'Sem idioma' : languageLabel(c);

class _RatingsCard extends StatelessWidget {
  final List<BookRow> books;

  /// Todos os lidos no período, com ou sem nota.
  final Set<int> all;
  final String period;
  const _RatingsCard({required this.books, required this.all, required this.period});
  @override
  Widget build(BuildContext context) {
    final n = List.filled(10, 0.0);
    for (final b in books) {
      n[((b.rating! * 2).round() - 1).clamp(0, 9)]++;
    }
    final avg = books.fold<double>(0, (a, b) => a + b.rating!) / books.length;
    final best = [for (final b in books) if (b.rating! >= 5) b];
    return StatCard(
      title: 'Notas',
      trailing: books.length < 2 ? null : SeeButton(() => _open(context, RatingsPage(books: all, period: period)), label: 'Ver mais'),
      says: 'Média ${decimal(avg)} em ${plural(books.length, 'livro avaliado', 'livros avaliados')}',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Bars(
          values: n,
          labels: [for (var i = 1; i <= 10; i++) i.isEven ? '${i ~/ 2}' : ''],
          names: [for (var i = 1; i <= 10; i++) 'Nota ${decimal(i / 2)}, livros'],
          color: context.pal.dark ? BibliotecaColors.secondary : const Color(0xFFD79F00),
          height: 70,
        ),
        if (best.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text('Nota máxima', style: TextStyle(fontWeight: FontWeight.w600, color: context.pal.text)),
          const SizedBox(height: 8),
          CoverStrip(best),
        ],
      ]),
    );
  }
}

class _SizesCard extends StatelessWidget {
  final List<Finished> done;
  final List<({BookRow book, int days})> times;
  const _SizesCard({required this.done, required this.times});

  @override
  Widget build(BuildContext context) {
    // Relido no período, o livro conta uma vez: é do tamanho dele que se fala.
    final sized = [for (final b in {for (final f in done) f.book.id: f.book}.values) if (b.pageCount != null) b]..sort((a, b) => a.pageCount!.compareTo(b.pageCount!));
    const edges = [100, 200, 300, 400, 600];
    final n = List.filled(edges.length + 1, 0.0);
    for (final b in sized) {
      n[edges.where((e) => b.pageCount! >= e).length]++;
    }
    final mid = median([for (final x in times) x.days]).round();
    return StatCard(
      title: 'Tamanho e fôlego',
      says: [
        if (sized.isNotEmpty) '${number(sized.fold(0, (a, b) => a + b.pageCount!) / sized.length)} páginas por livro, em média.',
        if (times.length > 1) 'Metade deles levou até ${plural(mid, 'dia', 'dias')}.',
      ].join(' '),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (sized.length > 1) ...[
          Bars(
            values: n,
            labels: const ['até 99', '100', '200', '300', '400', '600+'],
            names: const ['Até 99 páginas', '100 a 199 páginas', '200 a 299 páginas', '300 a 399 páginas', '400 a 599 páginas', '600 páginas ou mais'],
            height: 70,
          ),
          const SizedBox(height: 8),
        ],
        if (sized.isNotEmpty) _Fact(sized.last, 'O maior', '${number(sized.last.pageCount!)} páginas'),
        if (times.length > 1) ...[
          _Fact(times.first.book, 'O mais rápido', times.first.days == 1 ? 'Em um dia' : 'Em ${times.first.days} dias'),
          _Fact(times.last.book, 'O mais demorado', 'Em ${number(times.last.days)} dias'),
        ],
      ]),
    );
  }
}

class _Fact extends StatelessWidget {
  final BookRow book;
  final String what, value;
  const _Fact(this.book, this.what, this.value);
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => _open(context, BookDetailPage(bookId: book.id)),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          CoverImage(book, width: 32, radius: 4),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(what, style: TextStyle(fontSize: 12.5, color: p.muted)),
              Text(book.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w600, color: p.text)),
            ]),
          ),
          const SizedBox(width: 8),
          Text(value, style: TextStyle(color: p.text)),
        ]),
      ),
    );
  }
}
