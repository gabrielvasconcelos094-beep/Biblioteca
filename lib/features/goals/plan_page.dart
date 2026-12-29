import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/cloth.dart';
import '../../core/prefs.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/when.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/days.dart';
import '../../domain/possession.dart';
import '../../domain/reading_pace.dart';
import '../../domain/reading_plan.dart';
import '../../domain/report.dart';
import '../organize/ai_records_page.dart' show AiRecordsPage;
import '../settings/report_sheet.dart';
import '../../domain/snapshot.dart';
import '../books/book_detail_page.dart';
import '../books/page_sheet.dart';
import '../shelves/shelves_page.dart' show CodePlate;
import '../stats/stats_themes.dart' show GoalPortrait;
import 'goal_cards.dart' show closingLines;
import 'goal_widgets.dart';
import 'goals_page.dart';
import 'plan_chart.dart';
import 'plan_forecast.dart';
import 'plan_widgets.dart';
import 'year_shelf.dart';

Future<void> openReadingPlan(BuildContext context, int year, {DateTime? now}) => Navigator.of(context).push(
  MaterialPageRoute<void>(builder: (_) => ReadingPlanPage(year: year, now: now)),
);

void _openBook(BuildContext context, int id) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => BookDetailPage(bookId: id)));

/// As partes do plano, uma de cada vez.
enum PlanPart { today, books, progress, portrait }

/// O plano de leitura de um ano em quatro partes: o que ler hoje, os livros com as suas
/// datas, como vai o ano e do que a meta é feita.
class ReadingPlanPage extends StatefulWidget {
  final int year;
  final DateTime? now;
  final PlanPart start;
  const ReadingPlanPage({super.key, required this.year, this.now, this.start = PlanPart.today});
  @override
  State<ReadingPlanPage> createState() => _ReadingPlanPageState();
}

class _ReadingPlanPageState extends State<ReadingPlanPage> {
  late PlanPart _part = widget.start;
  int get year => widget.year;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final now = widget.now, t = now ?? DateTime.now();
    final goal = store.yearGoal(year, now: t);
    if (goal == null) {
      return Scaffold(
        appBar: ClothBar(title: Text('Plano de $year')),
        body: Center(
          child: FilledButton(onPressed: () => openGoalCeremony(context, year), child: Text(store.goalDraft(year, now: t) == null ? 'Definir a meta de $year' : 'Continuar a meta de $year')),
        ),
      );
    }
    final plan = buildPlan(store.snap, goal, t, pagesPerHour: store.goalSpeed);
    final books = goalBooks(store.snap, plan);
    void tidy() => Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => AiRecordsPage(scope: (ids: {for (final b in books) b.id}, title: 'Arrumar a meta de $year'))));
    final parts = <Widget>[
      ...switch (_part) {
        PlanPart.today => [
          PlanToday(plan),
          const SizedBox(height: 14),
          PlanYear(plan),
          const SizedBox(height: 14),
          _Tools([
            if (!plan.over) ...[
              (Icons.tune, 'Ajustar a meta', 'Quantos livros, os dias de leitura e os idiomas', () => openGoalCeremony(context, year, editing: true)),
              (Icons.playlist_play, 'Editar a lista', 'Pôr, tirar e mudar a ordem dos livros', () => openPlanEditor(context, year, now: now)),
            ],
            if (books.isNotEmpty) (Icons.auto_awesome_outlined, 'Arrumar com IA', 'Títulos, autores, séries, países e anos dos livros da meta', tidy),
            (
              Icons.picture_as_pdf_outlined,
              'Meta em PDF',
              'Os livros e um resumo, para guardar ou enviar',
              () => sendReport(
                context,
                goalReport(store.snap, goal, t, reader: store.readerName, pagesPerHour: store.goalSpeed),
                about: 'Os livros com a bandeira do país, o andamento e um resumo de países, idiomas, autores e épocas.',
              ),
            ),
          ]),
        ],
        PlanPart.books => [_Route(plan: plan, now: now, onTidy: books.isEmpty ? null : tidy)],
        PlanPart.progress => [
          if (!plan.over && plan.remainingPages > 0) ...[ForecastCard(plan), const SizedBox(height: 14)],
          if (plan.started) ...[PlanChart(plan), const SizedBox(height: 14)],
          _Months(plan),
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 16, 6, 0),
            child: Text(
              'As páginas vêm de cada página que você marca. '
              'Um livro marcado como lido sem páginas registradas entra inteiro no dia em que terminou.'
              '${plan.estimatedCount > 0 ? ' ${plan.estimatedCount == 1 ? 'Um livro está' : '${plan.estimatedCount} livros estão'} sem número de páginas e ${plan.estimatedCount == 1 ? 'conta' : 'contam'} com ${plan.avgPages}, ${plan.avgBasis.text}.' : ''}',
              style: TextStyle(color: context.pal.muted, fontSize: 13, height: 1.4),
            ),
          ),
        ],
        PlanPart.portrait => [
          GoalPortrait(books, year: year),
          if (books.every((b) => b.originCountry == null))
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 14, 6, 0),
              child: Text(
                books.isEmpty
                    ? 'Quando a meta tiver livros, aparecem aqui os gêneros, os temas e o mapa deles.'
                    : 'O mapa aparece quando os livros da meta têm o país preenchido. “Arrumar com IA”, em Livros, preenche todos de uma vez.',
                style: TextStyle(color: context.pal.muted, height: 1.4),
              ),
            ),
        ],
      },
    ];
    return Scaffold(
      appBar: ClothBar(
        titleSpacing: Navigator.canPop(context) ? 0 : null,
        title: FittedBox(fit: BoxFit.scaleDown, child: Text('Plano de $year')),
      ),
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: SegmentedButton<PlanPart>(
            showSelectedIcon: false,
            style: const ButtonStyle(visualDensity: VisualDensity.compact),
            segments: [
              for (final (v, name) in [
                (PlanPart.today, plan.over ? 'Resumo' : 'Hoje'),
                (PlanPart.books, 'Livros'),
                (PlanPart.progress, 'Andamento'),
                (PlanPart.portrait, 'Retrato'),
              ])
                ButtonSegment(value: v, label: FittedBox(fit: BoxFit.scaleDown, child: Text(name, maxLines: 1))),
            ],
            selected: {_part},
            onSelectionChanged: (v) => setState(() => _part = v.single),
          ),
        ),
        Expanded(
          child: ListView(
            key: ValueKey(_part),
            padding: EdgeInsets.fromLTRB(16, 10, 16, 32 + MediaQuery.paddingOf(context).bottom),
            children: parts,
          ),
        ),
      ]),
    );
  }
}

/// O que se pode fazer com o plano, cada coisa com o nome e para que serve.
class _Tools extends StatelessWidget {
  final List<(IconData, String, String, VoidCallback)> items;
  const _Tools(this.items);
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return SoftCard(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(children: [
        for (final (icon, name, about, onTap) in items)
          ListTile(
            leading: Icon(icon, color: p.primary),
            title: Text(name, style: TextStyle(color: p.text, fontWeight: FontWeight.w600)),
            subtitle: Text(about, style: TextStyle(color: p.muted, height: 1.3)),
            trailing: Icon(Icons.chevron_right, color: p.muted),
            onTap: onTap,
          ),
      ]),
    );
  }
}

/// O que fazer hoje, e o botão para começar.
class PlanToday extends StatelessWidget {
  final YearPlan plan;
  const PlanToday(this.plan, {super.key});

  static const _white = TextStyle(color: Colors.white, height: 1.35);
  static TextStyle _soft(BuildContext c) => TextStyle(color: c.pal.soft, height: 1.35);

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final steps = plan.todaySteps;
    // Sem lista, "Ler agora" abre o que se leu por último.
    final reading = s.withStatus(BookStatus.reading);
    final book = plan.current?.book ?? (reading.isEmpty ? null : lastRead(s, reading));

    String time(int pages, [BookRow? b]) {
      final secs = b == null ? (pages / plan.pagesPerHour * 3600).round() : speedFor(s, b, fallback: plan.pagesPerHour).secondsFor(pages);
      return 'cerca de ${Fmt.span(secs).replaceAll(' ', '\u00A0')}';
    }

    // Pedir seis vezes o ritmo de sempre não ajuda: aponta para a previsão.
    final times = plan.pace <= 0 ? 0 : (plan.neededPerDay / plan.pace).round();
    Widget big(String n, String unit) => Text.rich(
      TextSpan(children: [
        TextSpan(text: n, style: context.display(const TextStyle(fontSize: 58, fontWeight: FontWeight.w600, color: Colors.white, height: 1.05))),
        TextSpan(text: ' $unit', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: Colors.white)),
      ]),
    );
    Widget done(String title) => Row(children: [
      const Icon(Icons.check_circle_rounded, color: GoalColors.gold, size: 40),
      const SizedBox(width: 12),
      Expanded(
        child: Text(title, style: context.display(const TextStyle(fontSize: 25, fontWeight: FontWeight.w600, color: Colors.white, height: 1.15))),
      ),
    ]);
    Widget line(String t, {bool strong = false}) => Padding(padding: const EdgeInsets.only(top: 4), child: Text(t, style: strong ? _white : _soft(context)));

    final List<Widget> body;
    var act = false; // mostra os botões de ler
    if (!plan.started) {
      final wait = daysBetween(plan.now, plan.start);
      body = [
        Text('Começa em 1º de janeiro, ${wait == 1 ? 'amanhã' : 'daqui a $wait dias'}', style: _soft(context)),
        big('${plan.neededPerDay}', plan.neededPerDay == 1 ? 'página por dia' : 'páginas por dia'),
        line('${toSentence(time(plan.neededPerDay))} de leitura${plan.days.everyDay ? '' : ', ${plural(plan.days.perWeek, 'dia', 'dias')} por semana'}.', strong: true),
        if (plan.queue.firstOrNull case final e? when !plan.free) ...[const SizedBox(height: 14), _StepRow(e, 'O primeiro da lista')],
      ];
    } else if (plan.finished) {
      body = [
        done('Plano concluído!'),
        line('${plural(plan.booksDone, 'livro', 'livros')} e ${fmtN(plan.readPages)} páginas em ${plan.year}.', strong: true),
        if (plan.bonusBooks > 0) line('${plan.bonusBooks == 1 ? 'Um deles foi' : '${plan.bonusBooks} deles foram'} além da meta.'),
      ];
    } else if (plan.over) {
      body = [
        Text('${plan.year} terminou', style: _soft(context)),
        big('${plan.booksDone}', 'de ${plural(plan.goal.books, 'livro', 'livros')}'),
        line('${fmtN(plan.readPages)} de ${fmtN(plan.totalPages)} páginas lidas.', strong: true),
      ];
    } else if (plan.restToday) {
      act = true;
      body = [
        Text('Hoje é dia de descanso', style: context.display(const TextStyle(fontSize: 25, fontWeight: FontWeight.w600, color: Colors.white))),
        if (plan.pagesToday > 0) line('${plural(plan.pagesToday, 'página lida', 'páginas lidas')} mesmo assim: viram folga.', strong: true),
        line(_next(), strong: plan.pagesToday == 0),
      ];
    } else if (plan.outOfReach) {
      act = true;
      body = [
        ...closingLines(context, plan, more: 'A previsão, em Andamento, mostra com quantos livros dá para fechar.'),
        if (plan.pagesToday > 0) line('Hoje, ${plural(plan.pagesToday, 'página lida', 'páginas lidas')}.', strong: true),
      ];
    } else if (plan.todayLeft > 0) {
      act = true;
      body = [
        Text('Hoje', style: _soft(context)),
        big('${plan.todayLeft}', plan.todayLeft == 1 ? 'página' : 'páginas'),
        line(
          '${plan.behind ? 'Para fechar o ano em 31 de dezembro' : 'Para ficar no ritmo'}, ${time(plan.todayLeft, steps.length == 1 ? steps.first.entry.book : null)}.',
          strong: true,
        ),
        if (plan.pagesToday > 0) ...[
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: (plan.pagesToday / plan.neededPerDay).clamp(0.0, 1.0),
              minHeight: 7,
              backgroundColor: Colors.white24,
              color: GoalColors.gold,
            ),
          ),
          line('${plan.pagesToday == 1 ? 'Já foi 1' : 'Já foram ${plan.pagesToday}'} de ${plan.neededPerDay}.'),
        ],
        const SizedBox(height: 14),
        for (final x in steps.take(3)) _StepRow(x.entry, _pages(x)),
        if (steps.length > 3) line('E mais ${plural(steps.length - 3, 'livro', 'livros')}.'),
        if (plan.short && times >= 3) line('É $times vezes o seu ritmo. A previsão, em Andamento, mostra outro jeito de fechar o ano.'),
        if (steps.isEmpty) line(plan.queue.isEmpty ? 'Sem lista, vale qualquer livro.' : 'Comece qualquer um da lista, em Livros.'),
      ];
    } else {
      act = true;
      final extra = plan.pagesToday - plan.neededPerDay;
      body = [
        done(plan.behind ? 'Mínimo de hoje feito' : 'Meta de hoje cumprida'),
        line(
          '${plural(plan.pagesToday, 'página lida', 'páginas lidas')}${extra > 0 ? ', $extra a mais: ${plan.behind ? 'o atraso diminui' : 'viram folga'}' : ''}.',
          strong: true,
        ),
        line(_next()),
      ];
    }
    return ClothCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ...body,
        if (act && book != null) ...[
          const SizedBox(height: 14),
          Wrap(spacing: 10, runSpacing: 8, children: [
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: GoalColors.gold, foregroundColor: const Color(0xFF2A2210)),
              onPressed: () => showPageSheet(context, book.id),
              icon: const Icon(Icons.bookmark_outline),
              label: const Text('Marcar página'),
            ),
          ]),
        ],
      ]),
    );
  }

  /// "Amanhã bastam 46 páginas." ou "Na segunda-feira, 46 páginas."
  String _next() {
    final d = plan.days.nth(addDays(plan.now, 1), 0);
    if (!d.isBefore(plan.end)) return 'Hoje é o último dia do plano.';
    final n = plural(plan.neededNext, 'página', 'páginas');
    if (daysBetween(plan.now, d) == 1) return 'Amanhã, $n.';
    return '${d.weekday >= 6 ? 'No' : 'Na'} ${weekdayNames[d.weekday - 1]}, $n.';
  }

  static String _pages(DayStep x) {
    final e = x.entry;
    if (x.to >= e.pages) return x.from <= 0 ? 'Inteiro, ${plural(e.pages, 'página', 'páginas')}' : 'Da página ${x.from} até o fim, na ${e.pages}';
    return x.from <= 0 ? 'Até a página ${x.to}' : 'Da página ${x.from} à ${x.to}';
  }
}

/// Capa, título, as páginas de hoje e, se o livro ainda está na estante, onde.
class _StepRow extends StatelessWidget {
  final PlanEntry e;
  final String text;
  const _StepRow(this.e, this.text);
  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final code = e.state == EntryState.upcoming ? s.locationCode(e.book.id) : null;
    return InkWell(
      onTap: () => _openBook(context, e.book.id),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(children: [
          CoverImage(e.book, width: 42, radius: 4),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(e.book.title,
                  maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, height: 1.25)),
              Text(text, style: PlanToday._soft(context)),
            ]),
          ),
          if (code != null) ...[const SizedBox(width: 10), CodePlate(code, size: 12)],
        ]),
      ),
    );
  }
}

/// Como vai o ano, numa frase e numa prateleira.
class PlanYear extends StatelessWidget {
  final YearPlan plan;

  /// No lugar da frase sobre o andamento.
  final String? title;
  const PlanYear(this.plan, {super.key, this.title});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final live = plan.started && !plan.over && !plan.finished;
    final a = plan.aheadPages;
    final title = this.title ?? (!plan.started
        ? plural(plan.goal.books, 'livro', 'livros')
        : live
        ? plan.statusLabel
        : 'O ano em livros');
    final sub = !plan.started
        ? '${fmtN(plan.totalPages)} páginas${plan.emptySlots > 0 ? ', com ${plural(plan.emptySlots, 'vaga livre', 'vagas livres')}' : ''}'
        : live
        ? (a == 0 ? 'Exatamente na linha do plano' : '${plural2(a.abs(), 'página', 'páginas')} ${a > 0 ? 'à frente' : 'atrás'} do plano')
        : this.title != null && plan.readPages < plan.totalPages
        ? '${plural2(plan.totalPages - plan.readPages, 'página', 'páginas')} atrás do plano'
        : null;
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(title,
            style: context.display(TextStyle(fontSize: 24, fontWeight: FontWeight.w600, height: 1.15, color: live ? paceColor(p, plan.aheadDays) : p.text))),
        if (sub != null) Padding(padding: const EdgeInsets.only(top: 2), child: Text(sub, style: TextStyle(color: p.muted))),
        const SizedBox(height: 14),
        YearShelf(plan),
        if (plan.started) ...[
          const SizedBox(height: 10),
          Text(
            '${plan.booksDone} de ${plural(plan.goal.books, 'livro', 'livros')} e ${fmtN(plan.readPages)} de ${fmtN(plan.totalPages)} páginas.',
            style: TextStyle(color: p.text),
          ),
        ],
      ]),
    );
  }
}

/// Como [plural], com ponto de milhar.
String plural2(int n, String one, String many) => '${fmtN(n)} ${n == 1 ? one : many}';

/// Os livros da lista, com as datas que acompanham a leitura (quando há ordem).
class _Route extends StatelessWidget {
  final YearPlan plan;
  final DateTime? now;
  final VoidCallback? onTidy;
  const _Route({required this.plan, this.now, this.onTidy});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final queue = plan.queue;
    final done = [
      for (final e in plan.entries)
        if (e.state == EntryState.done) (book: e.book, at: e.finishedAt),
      for (final f in plan.filled) (book: f.book, at: f.at),
    ]..sort((a, b) => (b.at ?? plan.start).compareTo(a.at ?? plan.start));
    final gone = [for (final e in plan.entries) if (e.state == EntryState.gaveUp) e];
    // Com um livro por mês o cabeçalho só repetiria a data da linha.
    final months = {for (final e in queue) ?e.from?.month};
    final grouped = months.length > 1 && queue.length >= months.length * 1.5;
    final next = plan.free ? null : queue.where((e) => e.state == EntryState.upcoming).firstOrNull;
    final fmt = DateFormat.MMMM('pt_BR');

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.only(left: 4, bottom: 6),
        child: Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
          if (!plan.over)
            TextButton.icon(
              onPressed: () => openPlanEditor(context, plan.year, now: now),
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: Text(plan.entries.isEmpty ? 'Escolher os livros' : 'Editar a lista'),
            ),
          if (onTidy != null) TextButton.icon(onPressed: onTidy, icon: const Icon(Icons.auto_awesome_outlined, size: 18), label: const Text('Arrumar com IA')),
        ]),
      ),
      SoftCard(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (plan.entries.isEmpty)
            Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                'Sem lista, o plano conta qualquer livro que você terminar. Com os livros escolhidos, cada um ganha as suas datas e o plano diz até que página ir hoje.',
                style: TextStyle(color: p.muted, height: 1.4),
              ),
            ),
          if (plan.free && queue.length > 1)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
              child: Text('Sem ordem: comece por qualquer um.', style: TextStyle(color: p.muted)),
            ),
          for (final (i, e) in queue.indexed) ...[
            if (grouped && e.from != null && (i == 0 || queue[i - 1].from?.month != e.from!.month))
              Padding(
                padding: EdgeInsets.fromLTRB(16, i == 0 ? 6 : 14, 16, 2),
                child: Text(toSentence(fmt.format(e.from!)), style: context.display(TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: p.muted))),
              ),
            _QueueRow(plan: plan, e: e, next: identical(e, next)),
          ],
          if (!plan.over)
            for (final x in plan.taken)
              _Note(
                icon: Icons.auto_stories_outlined,
                title: x.book.title,
                text: 'Em leitura, fora da lista. Ocupa uma vaga: ${x.read >= x.pages ? 'só falta terminar' : '${x.pages - x.read == 1 ? 'falta' : 'faltam'} ${plural2(x.pages - x.read, 'página', 'páginas')}'}.',
                onTap: () => _openBook(context, x.book.id),
              ),
          if (plan.emptySlots > 0 && !plan.over)
            _Note(
              icon: Icons.add,
              title: plural(plan.emptySlots, 'vaga livre', 'vagas livres'),
              text: 'Para qualquer livro, ${plan.emptySlots == 1 ? 'contada' : 'contadas'} com ${plan.avgPages} páginas${plan.emptySlots == 1 ? '' : ' cada'}, ${plan.avgBasis.text}.',
              onTap: () => openPlanEditor(context, plan.year, now: now),
            ),
          for (final e in gone) _Note(icon: Icons.bookmark_remove_outlined, title: e.book.title, text: 'Largado. A vaga ficou livre.', onTap: () => _openBook(context, e.book.id)),
        ]),
      ),
      if (done.isNotEmpty) ...[
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
          child: Text(plural(done.length, 'livro lido', 'livros lidos'), style: context.display(TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: p.text))),
        ),
        SizedBox(
          height: 96 + MediaQuery.textScalerOf(context).scale(13) * 1.5,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            itemCount: done.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (_, i) => Semantics(
              button: true,
              label: '${done[i].book.title}${done[i].at == null ? '' : ', terminado ${onDay(done[i].at!, now: plan.now)}'}',
              excludeSemantics: true,
              onTap: () => _openBook(context, done[i].book.id),
              child: GestureDetector(
                onTap: () => _openBook(context, done[i].book.id),
                child: Column(children: [
                  CoverImage(done[i].book, width: 60, height: 90, radius: 5),
                  const SizedBox(height: 4),
                  Text(done[i].at == null ? '' : fmtDay(done[i].at!), style: TextStyle(color: p.muted, fontSize: 13, height: 1.2)),
                ]),
              ),
            ),
          ),
        ),
        if (plan.bonusBooks > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
            child: Text('E ${plural(plan.bonusBooks, 'livro', 'livros')} além da meta.', style: TextStyle(color: p.muted)),
          ),
      ],
    ]);
  }
}

class _QueueRow extends StatelessWidget {
  final YearPlan plan;
  final PlanEntry e;
  final bool next; // o próximo a sair da estante
  const _QueueRow({required this.plan, required this.e, required this.next});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final s = context.watch<LibraryStore>().snap;
    final pages = plural(e.pages, 'página', 'páginas');
    final text = switch (e.state) {
      EntryState.reading => 'Na página ${e.currentPage} de ${e.pages}${e.until == null ? '' : ', para terminar até ${dayMonth(e.until!)}'}',
      _ => '${e.estimated ? 'Sem número de páginas' : pages}${e.from == null ? '' : ', ${spanOfDays(e.from!, e.until!)}'}',
    };
    final loan = s.openLoan(e.book.id);
    final wish = !atHand(e.book) && const {BookStatus.wishlist, BookStatus.notStarted}.contains(s.statusOf(e.book));
    final code = next && loan == null ? s.locationCode(e.book.id) : null;
    return InkWell(
      onTap: () => _openBook(context, e.book.id),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
        child: Row(children: [
          CoverImage(e.book, width: 42, radius: 4),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(e.book.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.text, fontWeight: FontWeight.w700, height: 1.25)),
              const SizedBox(height: 1),
              Text(text, style: TextStyle(color: p.muted, fontSize: 13.5, height: 1.3)),
              if (wish || loan != null)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Row(children: [
                    Icon(wish ? Icons.shopping_bag_outlined : Icons.outbox_outlined, size: 15, color: p.text),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        loan != null ? 'Está com ${loan.person}' : 'Falta comprar${e.from == null ? '' : ' até ${dayMonth(e.from!)}'}',
                        style: TextStyle(color: p.text, fontSize: 13.5, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ]),
                ),
              if (e.state == EntryState.reading) ...[
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: e.progress,
                    minHeight: 4,
                    backgroundColor: p.muted.withValues(alpha: .2),
                    color: p.mark,
                  ),
                ),
              ],
            ]),
          ),
          if (code != null) ...[const SizedBox(width: 10), CodePlate(code, size: 12)],
        ]),
      ),
    );
  }
}

class _Note extends StatelessWidget {
  final IconData icon;
  final String title, text;
  final VoidCallback onTap;
  const _Note({required this.icon, required this.title, required this.text, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
        child: Row(children: [
          SizedBox(width: 42, child: Icon(icon, color: p.muted)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.text, fontWeight: FontWeight.w600)),
              Text(text, style: TextStyle(color: p.muted, fontSize: 13.5, height: 1.3)),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// O ano mês a mês: os livros lidos e, por cima, os que ainda vêm.
class _Months extends StatelessWidget {
  final YearPlan plan;
  const _Months(this.plan);
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final months = plan.months;
    final top = months.fold<int>(1, (a, m) => math.max(a, m.ahead + m.done));
    final cur = plan.now.year == plan.year ? plan.now.month : 0;
    final accent = p.mark;
    final ghost = Border.all(color: p.muted, width: 1.2);
    const cap = BorderRadius.vertical(top: Radius.circular(4));
    double h(int n) => 72 * n / top;
    Widget key(Widget mark, String label) => Row(mainAxisSize: MainAxisSize.min, children: [
      mark,
      const SizedBox(width: 7),
      Text(label, style: TextStyle(color: p.muted, fontSize: 13)),
    ]);
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Livros por mês', style: context.display(TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: p.text))),
        const SizedBox(height: 14),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (final m in months)
            Expanded(
              child: Semantics(
                label:
                    '${DateFormat.MMMM('pt_BR').format(DateTime(plan.year, m.month))}: ${plural(m.done, 'lido', 'lidos')}${m.ahead > 0 ? ', ${m.ahead} por ler' : ''}',
                excludeSemantics: true,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(m.done + m.ahead > 0 ? '${m.done + m.ahead}' : '',
                      textScaler: TextScaler.noScaling, style: TextStyle(color: p.muted, fontSize: 11.5, height: 1.3)),
                  const SizedBox(height: 2),
                  if (m.ahead > 0) Container(width: 15, height: h(m.ahead), decoration: BoxDecoration(border: ghost, borderRadius: cap)),
                  if (m.ahead > 0 && m.done > 0) const SizedBox(height: 2),
                  if (m.done > 0)
                    Container(width: 15, height: h(m.done), decoration: BoxDecoration(color: accent, borderRadius: m.ahead > 0 ? null : cap))
                  else if (m.ahead == 0)
                    Container(width: 15, height: 2, color: p.hairline),
                  const SizedBox(height: 5),
                  Text(
                    'JFMAMJJASOND'[m.month - 1],
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(fontSize: 11.5, height: 1.1, color: m.month == cur ? p.text : p.muted, fontWeight: m.month == cur ? FontWeight.w800 : FontWeight.w500),
                  ),
                ]),
              ),
            ),
        ]),
        const SizedBox(height: 12),
        Wrap(spacing: 16, runSpacing: 6, children: [
          key(Container(width: 10, height: 12, decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(2))), 'lidos'),
          if (months.any((m) => m.ahead > 0))
            key(Container(width: 10, height: 12, decoration: BoxDecoration(border: ghost, borderRadius: BorderRadius.circular(2))), 'por ler'),
        ]),
      ]),
    );
  }
}
