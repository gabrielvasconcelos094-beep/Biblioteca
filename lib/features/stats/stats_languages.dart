import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/languages.dart';
import '../../core/prefs.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/library_store.dart';
import '../../domain/insights.dart';
import '../../domain/origins.dart';
import '../../domain/stats.dart';
import '../books/book_list_page.dart';
import 'charts.dart';
import 'language_page.dart';
import 'stats_page.dart';
import 'stats_reading.dart' show SpeedBars;

enum LanguageMetric {
  books('Livros'),
  pages('Páginas'),
  hours('Horas');

  final String label;
  const LanguageMetric(this.label);
  double of(Metrics m) => switch (this) { books => m.books.toDouble(), pages => m.pages.toDouble(), hours => m.hours };
  String text(double v) => switch (this) {
        books => plural(v.round(), 'livro', 'livros'),
        pages => '${number(v)} ${v == 1 ? 'página' : 'páginas'}',
        hours => Fmt.span((v * 3600).round()),
      };
}

/// Leitura por idioma: participação, evolução, ritmo e comparação.
class LanguagesSection extends StatefulWidget {
  final Period period;
  final DateTime now;
  const LanguagesSection({super.key, required this.period, required this.now});
  @override
  State<LanguagesSection> createState() => _LanguagesSectionState();
}

class _LanguagesSectionState extends State<LanguagesSection> {
  LanguageMetric _metric = LanguageMetric.books;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final p = context.pal;
    final r = widget.period.range;
    final stats = [for (final x in languageStats(s, r)) if (x.m.books > 0 || x.m.pages > 0 || x.m.seconds > 0) x]
      ..sort((a, b) => _metric.of(b.m).compareTo(_metric.of(a.m)));
    if (stats.isEmpty) {
      return EmptyState(
          icon: Icons.translate, text: 'Nenhuma leitura registrada em ${widget.period.label.toLowerCase()}.');
    }
    final total = stats.fold<double>(0, (a, x) => a + _metric.of(x.m));
    final speeds = speedByLanguage(s, r);
    final yearly = yearlyByLanguage(s);
    final years = yearly.keys.toList()..sort();
    final shownYears = years.length > 10 ? years.sublist(years.length - 10) : years;
    final monthly = widget.period.kind == PeriodKind.year ? monthlyByLanguage(s, widget.period.year) : null;
    final read = {for (final f in finishedIn(s, r)) f.book.id: f.book}.values;
    final written = originalLanguages(read);
    final withOriginal = written.fold(0, (a, x) => a + x.$2.length);
    final named = stats.where((x) => x.code != null).length;

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 6, 4, 10),
        child: Text.rich(TextSpan(children: [
          TextSpan(text: '$named', style: context.display(TextStyle(fontSize: 56, height: 1.05, fontWeight: FontWeight.w600, color: p.text))),
          TextSpan(text: named == 1 ? '  idioma' : '  idiomas', style: TextStyle(fontSize: 18, color: p.text)),
        ])),
      ),
      SegmentedButton<LanguageMetric>(
        showSelectedIcon: false,
        style: const ButtonStyle(visualDensity: VisualDensity.compact),
        segments: [for (final m in LanguageMetric.values) ButtonSegment(value: m, label: FittedBox(fit: BoxFit.scaleDown, child: Text(m.label)))],
        selected: {_metric},
        onSelectionChanged: (v) => setState(() => _metric = v.first),
      ),
      StatCard(
        title: 'Participação de cada idioma',
        says: total == 0
            ? (_metric == LanguageMetric.hours ? 'Sem tempo cronometrado neste período' : 'Nada a mostrar neste período')
            : '${_metric.text(total)} no total',
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ShareBar(parts: [for (final x in stats) (languageColor(x.code, dark: p.dark), _metric.of(x.m))]),
          const SizedBox(height: 10),
          for (final x in stats)
            BarRow(
              leading: LanguageDot(x.code),
              label: languageLabel(x.code),
              value: total == 0 ? '0%' : '${(_metric.of(x.m) / total * 100).round()}%',
              fraction: total == 0 ? 0 : _metric.of(x.m) / total,
              color: languageColor(x.code, dark: p.dark),
              detail: [
                plural(x.m.books, 'livro', 'livros'),
                if (x.m.pages > 0) '${number(x.m.pages)} páginas',
                if (x.m.seconds >= 60) Fmt.span(x.m.seconds),
              ].join(', '),
              onTap: x.code == null
                  ? null
                  : () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => LanguagePage(code: x.code!, now: widget.now))),
            ),
        ]),
      ),
      if (monthly != null)
        StatCard(
          title: 'Mês a mês',
          says: '${_metric.label} em ${widget.period.year}',
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            StackedBars(
              labels: [for (var m = 1; m <= 12; m++) DateFormat.MMM('pt_BR').format(DateTime(2000, m)).substring(0, 1).toUpperCase()],
              columns: [for (var m = 1; m <= 12; m++) {for (final e in monthly[m]!.entries) e.key: _metric.of(e.value)}],
            ),
            const SizedBox(height: 10),
            LanguageLegend([for (final x in stats) x.code]),
          ]),
        ),
      if (shownYears.length > 1)
        StatCard(
          title: 'Ano a ano',
          says: _metric.label,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            StackedBars(
              labels: [for (final y in shownYears) '$y'],
              columns: [for (final y in shownYears) {for (final e in yearly[y]!.entries) e.key: _metric.of(e.value)}],
            ),
            const SizedBox(height: 10),
            LanguageLegend({for (final y in shownYears) ...yearly[y]!.keys}),
          ]),
        ),
      if (speeds.length > 1)
        StatCard(
          title: 'Ritmo em cada idioma',
          says: () {
            final l = [...speeds]..sort((a, b) => b.pagesPerHour.compareTo(a.pagesPerHour));
            final more = ((l.first.pagesPerHour / l.last.pagesPerHour - 1) * 100).round();
            return 'Em ${languageLabel(l.first.code).toLowerCase()} você anda $more% mais rápido que em ${languageLabel(l.last.code).toLowerCase()}';
          }(),
          child: SpeedBars(speeds),
        ),
      if (written.isNotEmpty)
        StatCard(
          title: 'Idiomas originais',
          says: '${plural(withOriginal, 'livro', 'livros')} com o idioma original anotado${withOriginal < read.length ? ', de ${read.length}' : ''}',
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final (code, books) in written.take(8))
              BarRow(
                leading: LanguageDot(code),
                label: languageLabel(code),
                value: plural(books.length, 'livro', 'livros'),
                fraction: books.length / written.first.$2.length,
                color: languageColor(code, dark: p.dark),
                detail: switch (books.where((b) => b.languageCode == code).length) {
                  0 => 'Todos em tradução',
                  final n when n == books.length => n == 1 ? 'Lido no original' : 'Todos lidos no original',
                  final n => '$n no original, ${books.length - n} em tradução',
                },
                onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => BookListPage(filter: BookFilter(only: {for (final b in books) b.id}), title: 'Escritos em ${languageLabel(code).toLowerCase()}'))),
              ),
            if (written.length > 8) Padding(padding: const EdgeInsets.only(top: 8), child: Text('e mais ${written.length - 8} idiomas.', style: TextStyle(color: p.muted))),
          ]),
        ),
      if (stats.length > 1) _Compare(key: ValueKey(widget.period.label), stats: stats, range: r),
    ]);
  }
}

class _Compare extends StatefulWidget {
  final List<LangStat> stats;
  final DateRange range;
  const _Compare({super.key, required this.stats, required this.range});
  @override
  State<_Compare> createState() => _CompareState();
}

class _CompareState extends State<_Compare> {
  late String? _a = widget.stats[0].code, _b = widget.stats[1].code;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final p = context.pal;
    final codes = [for (final x in widget.stats) x.code];
    Metrics of(String? c) => widget.stats.where((x) => x.code == c).firstOrNull?.m ?? Metrics();
    final a = of(_a), b = of(_b);
    final speeds = {for (final x in speedByLanguage(s, widget.range)) x.code: x.pagesPerHour};
    double? rating(String? c) {
      final l = [for (final x in {for (final f in finishedIn(s, widget.range)) f.book.id: f.book}.values) if (x.languageCode == c) ?x.rating];
      return l.isEmpty ? null : l.reduce((x, y) => x + y) / l.length;
    }

    Widget pick(String? value, ValueChanged<String?> on) => DropdownButtonHideUnderline(
          child: DropdownButton<String?>(
            isExpanded: true,
            value: codes.contains(value) ? value : codes.first,
            dropdownColor: p.card,
            items: [
              for (final c in codes)
                DropdownMenuItem(
                  value: c,
                  child: Row(children: [
                    LanguageDot(c, size: 10),
                    const SizedBox(width: 6),
                    Expanded(child: Text(languageLabel(c), overflow: TextOverflow.ellipsis, style: TextStyle(color: p.text, fontWeight: FontWeight.w600))),
                  ]),
                ),
            ],
            onChanged: on,
          ),
        );

    Widget row(String label, double? x, double? y, String Function(double) f) {
      if (x == null && y == null || (x == 0 && y == 0)) return const SizedBox.shrink();
      final top = math.max(x ?? 0, y ?? 0);
      Widget bar(double? v, String? code, Alignment side) => Expanded(
            child: Column(crossAxisAlignment: side == Alignment.centerRight ? CrossAxisAlignment.end : CrossAxisAlignment.start, children: [
              Text(v == null ? 'sem dados' : f(v), style: TextStyle(fontWeight: FontWeight.w700, color: v == null ? p.muted : p.text)),
              const SizedBox(height: 3),
              Align(
                alignment: side,
                child: FractionallySizedBox(
                  widthFactor: top == 0 ? 0.02 : ((v ?? 0) / top).clamp(0.02, 1.0),
                  child: Container(height: 7, decoration: BoxDecoration(color: languageColor(code, dark: p.dark), borderRadius: BorderRadius.circular(4))),
                ),
              ),
            ]),
          );
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Column(children: [
          Text(label, style: TextStyle(fontSize: 12.5, color: p.muted)),
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [bar(x, _a, Alignment.centerRight), const SizedBox(width: 14), bar(y, _b, Alignment.centerLeft)]),
        ]),
      );
    }

    return StatCard(
      title: 'Comparar dois idiomas',
      child: Column(children: [
        Row(children: [
          Expanded(child: pick(_a, (v) => setState(() => _a = v))),
          IconButton(
            tooltip: 'Trocar os lados',
            onPressed: () => setState(() {
              final a = _a;
              _a = _b;
              _b = a;
            }),
            icon: Icon(Icons.swap_horiz, color: p.muted),
          ),
          Expanded(child: pick(_b, (v) => setState(() => _b = v))),
        ]),
        row('Livros', a.books.toDouble(), b.books.toDouble(), number),
        row('Páginas', a.pages.toDouble(), b.pages.toDouble(), number),
        row('Tempo', a.seconds.toDouble(), b.seconds.toDouble(), (v) => Fmt.span(v.round())),
        row('Páginas por hora', speeds[_a], speeds[_b], number),
        row('Nota média', rating(_a), rating(_b), decimal),
      ]),
    );
  }
}
