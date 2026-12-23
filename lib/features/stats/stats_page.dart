import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/languages.dart';
import '../../core/prefs.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/library_store.dart';
import '../../domain/snapshot.dart';
import '../../domain/stats.dart';
import 'charts.dart';

enum Period { year, month, all }

/// Estatísticas tradicionais + por idioma, com filtro de período.
class StatsPage extends StatefulWidget {
  /// Aberta como aba do app (sem botão de voltar).
  final bool inShell;
  const StatsPage({super.key, this.inShell = false});
  @override
  State<StatsPage> createState() => _StatsPageState();
}

class _StatsPageState extends State<StatsPage> {
  Period _period = Period.year;
  int _year = DateTime.now().year;
  int _month = DateTime.now().month;

  DateRange get _range => switch (_period) {
        Period.year => DateRange.year(_year),
        Period.month => DateRange.month(_year, _month),
        Period.all => const DateRange.all(),
      };

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final years = {...activityYears(s), DateTime.now().year}.toList()..sort((a, b) => b.compareTo(a));
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Estatísticas'),
          bottom: TabBar(
            labelColor: Theme.of(context).appBarTheme.foregroundColor,
            unselectedLabelColor: Theme.of(context).appBarTheme.foregroundColor?.withValues(alpha: .7),
            indicatorColor: BibliotecaColors.secondary,
            tabs: const [Tab(text: 'Geral'), Tab(text: 'Por idioma')],
          ),
        ),
        body: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Row(children: [
              SegmentedButton<Period>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: Period.month, label: Text('Mês')),
                  ButtonSegment(value: Period.year, label: Text('Ano')),
                  ButtonSegment(value: Period.all, label: Text('Tudo')),
                ],
                selected: {_period},
                onSelectionChanged: (v) => setState(() => _period = v.first),
              ),
              const SizedBox(width: 8),
              if (_period != Period.all)
                DropdownButton<int>(
                  value: _year,
                  underline: const SizedBox.shrink(),
                  items: [for (final y in years) DropdownMenuItem(value: y, child: Text('$y'))],
                  onChanged: (v) => setState(() => _year = v ?? _year),
                ),
              if (_period == Period.month)
                DropdownButton<int>(
                  value: _month,
                  underline: const SizedBox.shrink(),
                  items: [for (var m = 1; m <= 12; m++) DropdownMenuItem(value: m, child: Text(Fmt.of(store).monthShort(m)))],
                  onChanged: (v) => setState(() => _month = v ?? _month),
                ),
            ]),
          ),
          Expanded(
            child: TabBarView(children: [
              _GeneralTab(range: _range, year: _year, period: _period),
              _LanguageTab(range: _range, year: _year, period: _period),
            ]),
          ),
        ]),
      ),
    );
  }
}

Widget statTile(BuildContext context, String value, String label, IconData icon) => Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
          child: Column(children: [
            Icon(icon, color: context.pal.primary),
            const SizedBox(height: 4),
            Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            Text(label, style: TextStyle(fontSize: 11, color: context.pal.muted)),
          ]),
        ),
      ),
      ),
    );

class _GeneralTab extends StatelessWidget {
  final DateRange range;
  final int year;
  final Period period;
  const _GeneralTab({required this.range, required this.year, required this.period});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final fmt = Fmt.of(store);
    final s = store.snap;
    final t = totals(s, range);
    final perMonth = [for (var m = 1; m <= 12; m++) totals(s, DateRange.month(year, m))];
    final st = streak(s, DateTime.now());
    final rated = s.books.where((b) => b.rating != null && s.statusOf(b) == BookStatus.done).toList();
    final avg = rated.isEmpty ? null : rated.fold<double>(0, (a, b) => a + b.rating!) / rated.length;
    final brackets = booksByPageBracket(s);
    final ratings = booksByRating(s);
    final spent = s.books.where((b) => b.acquisition == 'purchased' && b.price != null).fold<double>(0, (a, b) => a + b.price!);
    return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 40), children: [
      Row(children: [
        statTile(context, '${t.books}', 'livros lidos', Icons.check_circle_outline),
        statTile(context, '${t.pages}', 'páginas', Icons.menu_book),
        statTile(context, t.seconds == 0 ? '0h' : Fmt.duration(t.seconds), 'tempo lendo', Icons.timer_outlined),
      ]),
      const SizedBox(height: 8),
      Row(children: [
        statTile(context, '${st.current}', 'dias seguidos', Icons.local_fire_department),
        statTile(context, '${st.best}', 'melhor sequência', Icons.emoji_events_outlined),
        statTile(context, avg == null ? '—' : avg.toStringAsFixed(1).replaceAll('.', ','), 'nota média', Icons.star_outline),
      ]),
      const SectionTitle('Livros concluídos por mês'),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: SimpleBars(values: [for (final m in perMonth) m.books.toDouble()], labels: [for (var m = 1; m <= 12; m++) fmt.monthShort(m).substring(0, 1).toUpperCase()]),
        ),
      ),
      SectionTitle('Horas de leitura por mês ($year)'),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: SimpleBars(
            values: [for (final m in perMonth) m.hours],
            labels: [for (var m = 1; m <= 12; m++) fmt.monthShort(m).substring(0, 1).toUpperCase()],
            color: context.pal.primaryLight,
            format: (v) => v.toStringAsFixed(1).replaceAll('.', ','),
          ),
        ),
      ),
      const SectionTitle('Livros lidos por tamanho'),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: SimpleBars(values: [for (final v in brackets.values) v.toDouble()], labels: brackets.keys.toList(), height: 110),
        ),
      ),
      const SectionTitle('Livros por nota'),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: SimpleBars(
            values: [for (var i = 1; i <= 10; i++) (ratings[i / 2] ?? 0).toDouble()],
            labels: [for (var i = 1; i <= 10; i++) (i / 2).toString().replaceAll('.0', '')],
            height: 90,
            color: BibliotecaColors.secondary,
          ),
        ),
      ),
      if (spent > 0) ...[
        const SectionTitle('Compras'),
        Card(child: ListTile(leading: const Icon(Icons.shopping_bag_outlined), title: Text('R\$ ${spent.toStringAsFixed(2).replaceAll('.', ',')} em livros comprados'))),
      ],
    ]);
  }
}

enum _Metric { books, pages, hours }

class _LanguageTab extends StatefulWidget {
  final DateRange range;
  final int year;
  final Period period;
  const _LanguageTab({required this.range, required this.year, required this.period});
  @override
  State<_LanguageTab> createState() => _LanguageTabState();
}

class _LanguageTabState extends State<_LanguageTab> {
  _Metric _metric = _Metric.books;
  String? _a;
  String? _b;
  bool _cmpInit = false;

  double _v(Metrics m) => switch (_metric) {
        _Metric.books => m.books.toDouble(),
        _Metric.pages => m.pages.toDouble(),
        _Metric.hours => m.hours,
      };

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final fmt = Fmt.of(store);
    final stats = languageStats(s, widget.range);
    if (stats.isEmpty) {
      return const EmptyState(
          icon: Icons.translate,
          text: 'Sem leituras neste período.\nConclua livros ou registre sessões para ver livros, páginas e horas por idioma.');
    }
    final totalBooks = stats.fold<int>(0, (a, e) => a + e.m.books);
    final totalPages = stats.fold<int>(0, (a, e) => a + e.m.pages);
    final totalSecs = stats.fold<int>(0, (a, e) => a + e.m.seconds);
    String pct(num v, num t) => t == 0 ? '—' : '${(v / t * 100).toStringAsFixed(0)}%';
    final monthly = monthlyByLanguage(s, widget.year);
    final yearly = yearlyByLanguage(s);
    final yearKeys = yearly.keys.toList()..sort();
    final codes = stats.map((e) => e.code).toList();
    if (!_cmpInit) {
      _a = codes.isNotEmpty ? codes[0] : null;
      _b = codes.length > 1 ? codes[1] : null;
      _cmpInit = true;
    }
    return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 40), children: [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Participação de cada idioma', style: TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            ShareBar(parts: [for (final e in stats) (languageColor(e.code, dark: context.pal.dark), e.m.books.toDouble() + (totalBooks == 0 ? e.m.hours : 0))]),
            const SizedBox(height: 10),
            Table(
              columnWidths: const {0: FlexColumnWidth(2.2), 1: FlexColumnWidth(), 2: FlexColumnWidth(), 3: FlexColumnWidth(1.2), 4: FlexColumnWidth(0.8)},
              children: [
                TableRow(children: [
                  for (final h in ['Idioma', 'Livros', 'Págs.', 'Horas', '%'])
                    Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(h, style: TextStyle(fontSize: 11, color: context.pal.muted, fontWeight: FontWeight.w700))),
                ]),
                for (final e in stats)
                  TableRow(children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(children: [
                        Container(width: 10, height: 10, decoration: BoxDecoration(color: languageColor(e.code, dark: context.pal.dark), shape: BoxShape.circle)),
                        const SizedBox(width: 6),
                        Expanded(child: Text(languageLabel(e.code), overflow: TextOverflow.ellipsis)),
                      ]),
                    ),
                    Text('${e.m.books}'),
                    Text('${e.m.pages}'),
                    Text(e.m.hours.toStringAsFixed(1).replaceAll('.', ',')),
                    Text(pct(e.m.books, totalBooks)),
                  ]),
                TableRow(children: [
                  const Padding(padding: EdgeInsets.only(top: 6), child: Text('Total', style: TextStyle(fontWeight: FontWeight.w800))),
                  Padding(padding: const EdgeInsets.only(top: 6), child: Text('$totalBooks', style: const TextStyle(fontWeight: FontWeight.w800))),
                  Padding(padding: const EdgeInsets.only(top: 6), child: Text('$totalPages', style: const TextStyle(fontWeight: FontWeight.w800))),
                  Padding(padding: const EdgeInsets.only(top: 6), child: Text((totalSecs / 3600).toStringAsFixed(1).replaceAll('.', ','), style: const TextStyle(fontWeight: FontWeight.w800))),
                  const SizedBox.shrink(),
                ]),
              ],
            ),
          ]),
        ),
      ),
      const SizedBox(height: 10),
      SegmentedButton<_Metric>(
        showSelectedIcon: false,
        segments: const [
          ButtonSegment(value: _Metric.books, label: Text('Livros')),
          ButtonSegment(value: _Metric.pages, label: Text('Páginas')),
          ButtonSegment(value: _Metric.hours, label: Text('Horas')),
        ],
        selected: {_metric},
        onSelectionChanged: (v) => setState(() => _metric = v.first),
      ),
      SectionTitle('Distribuição mensal — ${widget.year}'),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: StackedBars(
            labels: [for (var m = 1; m <= 12; m++) fmt.monthShort(m).substring(0, 1).toUpperCase()],
            columns: [for (var m = 1; m <= 12; m++) {for (final e in monthly[m]!.entries) e.key: _v(e.value)}],
          ),
        ),
      ),
      const SectionTitle('Evolução por ano'),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: StackedBars(
            labels: [for (final y in yearKeys) '$y'],
            columns: [for (final y in yearKeys) {for (final e in yearly[y]!.entries) e.key: _v(e.value)}],
          ),
        ),
      ),
      const SizedBox(height: 8),
      Wrap(spacing: 12, runSpacing: 4, children: [
        for (final e in stats)
          Row(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 10, height: 10, decoration: BoxDecoration(color: languageColor(e.code, dark: context.pal.dark), shape: BoxShape.circle)),
            const SizedBox(width: 4),
            Text(languageLabel(e.code), style: const TextStyle(fontSize: 12)),
          ]),
      ]),
      if (codes.length > 1) ...[
        const SectionTitle('Comparar dois idiomas'),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(children: [
              Row(children: [
                Expanded(child: _langPicker(codes, _a, (v) => setState(() => _a = v))),
                const Padding(padding: EdgeInsets.symmetric(horizontal: 8), child: Text('×')),
                Expanded(child: _langPicker(codes, _b, (v) => setState(() => _b = v))),
              ]),
              const SizedBox(height: 10),
              _cmpRow('Livros', stats, (m) => m.books.toDouble(), 0),
              _cmpRow('Páginas', stats, (m) => m.pages.toDouble(), 0),
              _cmpRow('Horas', stats, (m) => m.hours, 1),
            ]),
          ),
        ),
      ],
    ]);
  }

  Widget _langPicker(List<String?> codes, String? value, ValueChanged<String?> on) => DropdownButton<String?>(
        isExpanded: true,
        value: codes.contains(value) ? value : null,
        items: [for (final c in codes) DropdownMenuItem(value: c, child: Text(languageLabel(c), overflow: TextOverflow.ellipsis))],
        onChanged: on,
      );

  Widget _cmpRow(String label, List<LangStat> stats, double Function(Metrics) f, int dec) {
    double of(String? c) => stats.where((e) => e.code == c).map((e) => f(e.m)).fold(0.0, (a, b) => a + b);
    final a = of(_a), b = of(_b);
    final diff = a - b;
    String fmt(double v) => v.toStringAsFixed(dec).replaceAll('.', ',');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        Expanded(child: Text(fmt(a), textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w800, color: context.pal.text))),
        Expanded(
          child: Column(children: [
            Text(label, style: TextStyle(fontSize: 11, color: context.pal.muted)),
            Text(diff == 0 ? 'empate' : '${diff > 0 ? '+' : '−'}${fmt(diff.abs())}', style: const TextStyle(fontSize: 11)),
          ]),
        ),
        Expanded(child: Text(fmt(b), textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w800, color: context.pal.text))),
      ]),
    );
  }
}
