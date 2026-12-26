import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/cloth.dart';
import '../../core/prefs.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/library_store.dart';
import '../../domain/rewind.dart' show openRewinds;
import '../../domain/snapshot.dart';
import '../../domain/shelf_stats.dart';
import '../../domain/stats.dart';
import '../classes/ai_classes_page.dart';
import '../rewind/rewind_page.dart';
import '../settings/ai_review.dart';
import 'ai_origins_page.dart';
import 'fill_origins.dart';
import 'stats_collection.dart';
import 'stats_languages.dart';
import 'stats_origins.dart';
import 'stats_reading.dart';
import 'stats_themes.dart';

enum PeriodKind { month, year, all }

/// O trecho do tempo que as estatísticas mostram.
class Period {
  final PeriodKind kind;
  final int year, month;
  const Period.year(this.year)
      : kind = PeriodKind.year,
        month = 1;
  const Period.month(this.year, this.month) : kind = PeriodKind.month;
  const Period.all()
      : kind = PeriodKind.all,
        year = 0,
        month = 1;

  DateRange get range => switch (kind) {
        PeriodKind.month => DateRange.month(year, month),
        PeriodKind.year => DateRange.year(year),
        PeriodKind.all => const DateRange.all(),
      };

  String get label => switch (kind) {
        PeriodKind.month => toBeginningOfSentenceCase(DateFormat("MMMM 'de' y", 'pt_BR').format(DateTime(year, month))),
        PeriodKind.year => '$year',
        PeriodKind.all => 'Todos os anos',
      };

  Period? step(int by) => switch (kind) {
        PeriodKind.year => Period.year(year + by),
        PeriodKind.month => Period.month(DateTime(year, month + by).year, DateTime(year, month + by).month),
        PeriodKind.all => null,
      };
}

enum StatsSection { reading, languages, origins, themes, collection }

/// Aba Números: o que se leu, em que idiomas, de onde vieram os livros e o que há na biblioteca.
class StatsPage extends StatefulWidget {
  /// Aberta como aba do app (sem botão de voltar).
  final bool inShell;
  final DateTime? now;
  final StatsSection start;
  const StatsPage({super.key, this.inShell = false, this.now, this.start = StatsSection.reading});
  @override
  State<StatsPage> createState() => _StatsPageState();
}

class _StatsPageState extends State<StatsPage> {
  late StatsSection _section = widget.start;
  Holdings _holdings = Holdings.all;
  late DateTime _now = widget.now ?? DateTime.now();
  late Period _period = Period.year(_now.year);

  /// O fim das contas das origens: logo abaixo começa a relação dos que faltam.
  final _fillHead = GlobalKey();

  /// O último toque foi na relação dos livros sem país ou ano?
  bool _filling = false;

  void _toFill() {
    final at = _fillHead.currentContext;
    if (at != null) Scrollable.ensureVisible(at, duration: const Duration(milliseconds: 350), curve: Curves.easeOutCubic);
  }

  final _scroll = ScrollController();
  final _header = GlobalKey();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Outra guia, ou outro acervo, começa do começo, e não do meio de onde se estava.
  void _go(VoidCallback change) {
    setState(change);
    final head = _header.currentContext?.size?.height ?? 0;
    if (_scroll.hasClients && _scroll.offset > head) _scroll.jumpTo(head);
  }

  /// Do Acervo à relação dos livros sem país ou ano, que mora nas Origens.
  void _fillOrigins() {
    _go(() => _section = StatsSection.origins);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _toFill();
    });
  }

  @override
  Widget build(BuildContext context) {
    final now = widget.now ?? DateTime.now();
    // Virou o ano com o app aberto: quem via o ano corrente passa ao novo.
    if (now.year != _now.year && _period.kind == PeriodKind.year && _period.year == _now.year) _period = Period.year(now.year);
    _now = now;
    final s = context.watch<LibraryStore>().snap;
    final p = context.pal;
    final years = {...activityYears(s), _now.year}.toList()..sort((a, b) => b.compareTo(a));

    final open = openRewinds(s, _now);
    final rewind = _period.kind == PeriodKind.all || !open.contains(_period.year) ? open.firstOrNull : _period.year;

    final controls = Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SegmentedButton<StatsSection>(
          showSelectedIcon: false,
          style: const ButtonStyle(visualDensity: VisualDensity.compact),
          segments: const [
            ButtonSegment(value: StatsSection.reading, label: _Fit('Leitura')),
            ButtonSegment(value: StatsSection.languages, label: _Fit('Idiomas')),
            ButtonSegment(value: StatsSection.origins, label: _Fit('Origens')),
            ButtonSegment(value: StatsSection.themes, label: _Fit('Temas')),
            ButtonSegment(value: StatsSection.collection, label: _Fit('Acervo')),
          ],
          selected: {_section},
          onSelectionChanged: (v) => _go(() => _section = v.first),
        ),
        if (_section != StatsSection.collection)
          _PeriodBar(period: _period, years: years, now: _now, onChanged: (v) => setState(() => _period = v))
        else
          _HoldingsTabs(chosen: _holdings, count: (h) => s.books.where(h.has).length, onChanged: (h) => _go(() => _holdings = h)),
      ]),
    );

    // Só com as opções de desenvolvedor: abre no ano que se está vendo.
    final review = context.read<LibraryStore>().devMode && s.books.isNotEmpty;
    final seen = _period.kind == PeriodKind.all ? null : _period.year;

    final body = CustomScrollView(controller: _scroll, slivers: [
      if (widget.inShell)
        SliverToBoxAdapter(
          child: KeyedSubtree(key: _header, child: CurvedHeader(above: MediaQuery.paddingOf(context).top, title: 'Números', subtitle: 'O ano, os idiomas e o acervo', actions: [
            // a retrospectiva só existe a partir de 1º de dezembro; os números, sempre
            if (rewind != null) IconButton(
              tooltip: 'Retrospectiva de $rewind',
              icon: const Icon(Icons.auto_awesome_outlined),
              onPressed: () => Navigator.of(context)
                  .push(MaterialPageRoute<void>(builder: (_) => RewindPage(year: rewind))),
            ),
          ])),
        ),
      PinnedHeaderSliver(child: ColoredBox(color: p.background, child: controls)),
      if (_section == StatsSection.origins) ...[
        SteadySliver(
          hold: () => _filling,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (review)
                ReviewCard(
                  title: 'Rever países e anos com uma IA',
                  about: 'Também os já preenchidos, um ano de leitura por vez',
                  page: AiOriginsPage.review(year: seen),
                ),
              Listener(onPointerDown: (_) => _filling = false, child: OriginsSection(period: _period, onFill: _toFill)),
              SizedBox(key: _fillHead),
            ]),
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.paddingOf(context).bottom + 28),
          sliver: FillOrigins(onTouched: () => _filling = true),
        ),
      ] else SliverPadding(
        padding: EdgeInsets.fromLTRB(16, 4, 16, MediaQuery.paddingOf(context).bottom + 28),
        sliver: SliverList.list(children: [
          ...switch (_section) {
            StatsSection.reading => readingSection(context, _period, _now),
            StatsSection.languages => [LanguagesSection(period: _period, now: _now)],
            StatsSection.origins => const [],
            StatsSection.themes => [
                if (review)
                  ReviewCard(
                    title: 'Rever as tags com uma IA',
                    about: 'Também as já marcadas, um ano de leitura por vez',
                    page: AiClassesPage.review(year: seen),
                  ),
                ThemesSection(period: _period),
              ],
            StatsSection.collection => collectionSection(context, _now, _holdings, onFill: _fillOrigins),
          },
        ]),
      ),
    ]);

    if (!widget.inShell) return Scaffold(appBar: ClothBar(title: const Text('Números')), body: body);
    return Column(children: [
      Cloth(child: SizedBox(height: MediaQuery.paddingOf(context).top, width: double.infinity)),
      Expanded(child: MediaQuery.removePadding(context: context, removeTop: true, child: body)),
    ]);
  }
}

/// O acervo inteiro, o físico e o digital, com quantos livros há em cada um.
class _HoldingsTabs extends StatelessWidget {
  final Holdings chosen;
  final int Function(Holdings) count;
  final ValueChanged<Holdings> onChanged;
  const _HoldingsTabs({required this.chosen, required this.count, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(children: [
        for (final h in Holdings.values)
          Expanded(
            child: Semantics(
              button: true,
              inMutuallyExclusiveGroup: true,
              selected: h == chosen,
              label: '${h.label}, ${plural(count(h), 'livro', 'livros')}',
              excludeSemantics: true,
              onTap: () => onChanged(h),
              child: InkWell(
                onTap: () => onChanged(h),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 11),
                  decoration: BoxDecoration(
                    border: Border(bottom: BorderSide(color: h == chosen ? p.mark : p.hairline, width: h == chosen ? 3 : 1)),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(switch (h) { Holdings.all => Icons.auto_stories_outlined, Holdings.print => Icons.shelves, Holdings.digital => Icons.tablet_android_outlined }, size: 19, color: h == chosen ? p.accent : p.muted),
                      const SizedBox(width: 7),
                      Text(h.short, style: context.display(TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600, color: h == chosen ? p.text : p.muted))),
                      const SizedBox(width: 7),
                      Text('${count(h)}', style: TextStyle(fontSize: 14, color: p.muted)),
                    ]),
                  ),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}

class _Fit extends StatelessWidget {
  final String text;
  const _Fit(this.text);
  @override
  Widget build(BuildContext context) => FittedBox(fit: BoxFit.scaleDown, child: Text(text));
}

class _PeriodBar extends StatelessWidget {
  final Period period;
  final List<int> years;
  final DateTime now;
  final ValueChanged<Period> onChanged;
  const _PeriodBar({required this.period, required this.years, required this.now, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final back = period.step(-1), next = period.step(1);
    final canBack = back != null && back.year >= years.last;
    final canNext = next != null && !next.range.start!.isAfter(now);
    return Row(children: [
      IconButton(tooltip: 'Período anterior', onPressed: canBack ? () => onChanged(back) : null, icon: const Icon(Icons.chevron_left)),
      Expanded(
        child: TextButton(
          onPressed: () async {
            final v = await showSheet<Period>(
              context: context,
              showDragHandle: true,
              builder: (_) => _PeriodSheet(period: period, years: years, now: now),
            );
            if (v != null) onChanged(v);
          },
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Flexible(
              child: Text(period.label, style: context.display(TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: p.text))),
            ),
            Icon(Icons.expand_more, color: p.muted),
          ]),
        ),
      ),
      IconButton(tooltip: 'Próximo período', onPressed: canNext ? () => onChanged(next) : null, icon: const Icon(Icons.chevron_right)),
    ]);
  }
}

class _PeriodSheet extends StatefulWidget {
  final Period period;
  final List<int> years;
  final DateTime now;
  const _PeriodSheet({required this.period, required this.years, required this.now});
  @override
  State<_PeriodSheet> createState() => _PeriodSheetState();
}

class _PeriodSheetState extends State<_PeriodSheet> {
  late int _year = widget.period.kind == PeriodKind.all ? widget.now.year : widget.period.year;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final now = widget.now;
    Widget label(String t) =>
        Padding(padding: const EdgeInsets.fromLTRB(0, 14, 0, 8), child: Text(t, style: TextStyle(color: p.muted, fontSize: 13)));
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Escolha o período', style: context.display(TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: p.text))),
          label('Ano'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final y in widget.years)
              ChoiceChip(label: Text('$y'), selected: y == _year, showCheckmark: false, onSelected: (_) => setState(() => _year = y)),
          ]),
          const SizedBox(height: 12),
          FilledButton(onPressed: () => Navigator.pop(context, Period.year(_year)), child: Text('Ver $_year inteiro')),
          label('Um mês de $_year'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (var m = 1; m <= 12; m++)
              ActionChip(
                label: Text(toBeginningOfSentenceCase(DateFormat.MMMM('pt_BR').format(DateTime(_year, m)))),
                onPressed: DateTime(_year, m).isAfter(now) ? null : () => Navigator.pop(context, Period.month(_year, m)),
              ),
          ]),
          const SizedBox(height: 14),
          OutlinedButton(onPressed: () => Navigator.pop(context, const Period.all()), child: const Text('Ver todos os anos')),
        ]),
      ),
    );
  }
}

/// Cartão de uma pergunta: título, resposta em uma frase e o gráfico.
class StatCard extends StatelessWidget {
  final String title;
  final String? says;
  final Widget? child;
  final Widget? trailing;
  final VoidCallback? onTap;
  const StatCard({super.key, required this.title, this.says, this.child, this.trailing, this.onTap});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: SoftCard(
        onTap: onTap,
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: Text(title, style: context.display(TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: p.text)))),
            ?trailing,
          ]),
          if (says != null && says!.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text(says!, style: TextStyle(color: p.muted, height: 1.35))),
          if (child != null) ...[const SizedBox(height: 14), child!],
        ]),
      ),
    );
  }
}

/// "Ver" ao lado do título, sem empurrar o texto para baixo.
class SeeButton extends StatelessWidget {
  final VoidCallback onPressed;
  final String label;
  const SeeButton(this.onPressed, {super.key, this.label = 'Ver'});
  @override
  Widget build(BuildContext context) => TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(minimumSize: const Size(52, 34), padding: const EdgeInsets.symmetric(horizontal: 10), visualDensity: VisualDensity.compact, tapTargetSize: MaterialTapTargetSize.shrinkWrap),
        child: Text(label),
      );
}

/// Livro já lido alguma vez no período?
bool readIn(Snapshot s, int bookId, DateRange r) =>
    s.readsOf(bookId).any(r.finished);
