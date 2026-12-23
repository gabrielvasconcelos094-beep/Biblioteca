import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/prefs.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/library_store.dart';
import '../../domain/reading_plan.dart';
import '../books/book_detail_page.dart';
import 'goal_widgets.dart';
import 'goals_page.dart';
import 'plan_widgets.dart';

const _green = Color(0xFF2E9E6B);
const _red = Color(0xFFD0543F);

Future<void> openReadingPlan(BuildContext context, int year, {DateTime? now}) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    builder: (_) => ReadingPlanPage(year: year, now: now),
  ),
);

/// Painel do plano de leitura de um ano.
class ReadingPlanPage extends StatelessWidget {
  final int year;
  final DateTime? now;
  const ReadingPlanPage({super.key, required this.year, this.now});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final t = now ?? DateTime.now();
    final goal = store.yearGoal(year, now: t);
    if (goal == null) {
      return Scaffold(
        appBar: AppBar(title: Text('Plano de $year')),
        body: Center(
          child: FilledButton(onPressed: () => openGoalCeremony(context, year), child: Text('Definir a meta de $year')),
        ),
      );
    }
    final plan = buildPlan(store.snap, goal, t, pagesPerHour: store.pagesPerHour);
    return Scaffold(
      appBar: AppBar(
        title: Text('Plano de $year'),
        actions: [
          IconButton(
            tooltip: 'Editar roteiro',
            icon: const Icon(Icons.playlist_play),
            onPressed: () => openPlanEditor(context, year, now: now),
          ),
          IconButton(
            tooltip: 'Ajustar meta',
            icon: const Icon(Icons.tune),
            onPressed: () => openGoalCeremony(context, year, editing: true),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
        children: [
          _TodayHero(plan: plan),
          const SizedBox(height: 12),
          if (plan.started && !plan.finished) _StatusStrip(plan: plan),
          if (plan.catchUpPerDay() != null) ...[const SizedBox(height: 10), _CatchUp(plan: plan)],
          const SizedBox(height: 12),
          _StatsGrid(plan: plan),
          const SizedBox(height: 16),
          if (plan.started) ...[_BurnUpCard(plan: plan), const SizedBox(height: 16)],
          _Route(plan: plan, now: now),
          const SizedBox(height: 16),
          _Months(plan: plan),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Text(
              'As páginas contam pelas sessões do cronômetro e por cada atualização de página. '
              'Livros marcados como lidos sem atualizar as páginas entram inteiros no dia da conclusão.'
              '${plan.estimatedCount > 0 ? ' ${plan.estimatedCount == 1 ? '1 livro está' : '${plan.estimatedCount} livros estão'} sem nº de páginas: usamos a média de ${plan.avgPages}.' : ''}',
              style: TextStyle(color: context.pal.muted, fontSize: 12, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}

class _TodayHero extends StatelessWidget {
  final YearPlan plan;
  const _TodayHero({required this.plan});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final c = plan.current;
    late final Widget body;
    if (!plan.started) {
      body = _HeroLayout(
        kicker: 'Começa em 1º de janeiro',
        big: '${plan.neededPerDay}',
        unit: plan.neededPerDay == 1 ? 'página por dia' : 'páginas por dia',
        lines: [
          '≈ ${plan.minutesPerDay} min de leitura por dia',
          '${fmtN(plan.totalPages)} páginas em ${plan.goal.books} livros',
          if (c != null) 'Primeiro da lista: ${c.book.title}',
        ],
        ring: null,
      );
    } else if (plan.finished) {
      body = _HeroLayout(
        kicker: 'Plano de ${plan.year}',
        big: '✓',
        unit: 'plano concluído!',
        lines: [
          '${plan.booksDone} livros e ${fmtN(plan.readPages)} páginas.',
          if (plan.bonusBooks > 0) '+ ${plan.bonusBooks} além do plano.',
        ],
        ring: 1,
      );
    } else {
      final left = plan.todayLeft;
      final target = plan.targetPage;
      body = _HeroLayout(
        kicker: 'Hoje',
        big: left > 0 ? '$left' : '✓',
        unit: left > 0
            ? (plan.behind
                  ? (left == 1 ? 'página para fechar o ano em 31/12' : 'páginas para fechar o ano em 31/12')
                  : (left == 1 ? 'página para ficar no ritmo' : 'páginas para ficar no ritmo'))
            : (plan.behind ? 'mínimo de hoje feito' : 'meta de hoje cumprida!'),
        lines: [
          if (c != null && target != null)
            target >= c.pages
                ? 'Termine ${c.book.title}${plan.entries.indexOf(c) + 1 < plan.entries.length ? ' e comece o próximo' : ''}.'
                : 'Em ${c.book.title}, chegue à página $target.',
          'Lidas hoje: ${plan.pagesToday} de ${plan.neededPerDay} · ≈ ${plan.minutesPerDay} min/dia',
          if (plan.behind && plan.catchUpPerDay() != null)
            'Para sair do atraso: ${plan.catchUpPerDay()} págs/dia por ${plan.catchUpDays == 14 ? '2 semanas' : '${plan.catchUpDays} dias'}.'
          else if (left == 0 && plan.pagesToday > plan.neededPerDay)
            '${plan.pagesToday - plan.neededPerDay} páginas além — isso vira folga.',
        ],
        ring: plan.neededPerDay <= 0 ? 1 : (plan.pagesToday / plan.neededPerDay).clamp(0.0, 1.0),
      );
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 18, 20),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [p.primary, p.primaryDark], begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 12, offset: Offset(0, 5))],
      ),
      child: body,
    );
  }
}

class _HeroLayout extends StatelessWidget {
  final String kicker, big, unit;
  final List<String> lines;
  final double? ring;
  const _HeroLayout({required this.kicker, required this.big, required this.unit, required this.lines, required this.ring});
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        kicker.toUpperCase(),
        style: const TextStyle(color: GoalColors.gold, fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1.4),
      ),
      const SizedBox(height: 4),
      Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (big == '✓')
                  const Icon(Icons.check_circle_rounded, color: GoalColors.gold, size: 66)
                else
                  Text(
                    big,
                    style: const TextStyle(color: Colors.white, fontSize: 64, fontWeight: FontWeight.w900, height: 1.05),
                  ),
                Text(
                  unit,
                  style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
          if (ring != null)
            SizedBox(
              width: 74,
              height: 74,
              child: CircularProgressIndicator(
                value: ring,
                strokeWidth: 8,
                strokeCap: StrokeCap.round,
                backgroundColor: Colors.white24,
                color: ring! >= 1 ? GoalColors.gold : Colors.white,
              ),
            ),
        ],
      ),
      const SizedBox(height: 10),
      for (final l in lines)
        Padding(
          padding: const EdgeInsets.only(top: 3),
          child: Text(l, style: const TextStyle(color: Colors.white70, fontSize: 14, height: 1.3)),
        ),
    ],
  );
}

class _StatusStrip extends StatelessWidget {
  final YearPlan plan;
  const _StatusStrip({required this.plan});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final a = plan.aheadPages;
    final color = plan.aheadDays >= 1 ? _green : (plan.aheadDays <= -1 ? _red : p.primary);
    final icon = plan.aheadDays >= 1 ? Icons.trending_up : (plan.aheadDays <= -1 ? Icons.trending_down : Icons.trending_flat);
    final detail = a == 0
        ? 'exatamente na linha do plano'
        : '${a > 0 ? '+' : '−'}${fmtN(a.abs())} ${a.abs() == 1 ? 'página' : 'páginas'} em relação à linha do plano';
    return SoftCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: color.withValues(alpha: .12), shape: BoxShape.circle),
            child: Icon(icon, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  plan.statusLabel,
                  style: TextStyle(color: color, fontSize: 17, fontWeight: FontWeight.w800),
                ),
                Text(detail, style: TextStyle(color: p.muted, fontSize: 13)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CatchUp extends StatelessWidget {
  final YearPlan plan;
  const _CatchUp({required this.plan});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final n = plan.catchUpPerDay()!;
    final d = plan.catchUpDays;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: GoalColors.gold.withValues(alpha: .16),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: GoalColors.gold.withValues(alpha: .6)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.bolt, color: p.text),
          const SizedBox(width: 10),
          Expanded(
            child: Text.rich(
              TextSpan(
                style: TextStyle(color: p.text, height: 1.4),
                children: [
                  const TextSpan(
                    text: 'Para voltar ao ritmo: ',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  TextSpan(text: 'leia $n págs/dia por ${d == 14 ? '2 semanas' : '$d dias'}. '),
                  TextSpan(
                    text: 'Ou mantenha ${plan.neededPerDay} págs/dia até 31/12 e termine no limite.',
                    style: TextStyle(color: p.muted),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatsGrid extends StatelessWidget {
  final YearPlan plan;
  const _StatsGrid({required this.plan});
  @override
  Widget build(BuildContext context) {
    final pace = plan.pace;
    final proj = plan.projectedFinish;
    final late = proj != null && !proj.isBefore(plan.end);
    final shortBy = late ? (plan.remainingPages - pace * plan.daysLeft).ceil() : 0;
    final tiles = <Widget>[
      _Stat(
        label: 'Páginas',
        value: '${fmtN(plan.readPages)} / ${fmtN(plan.totalPages)}',
        sub: '${plan.totalPages == 0 ? 0 : (plan.readPages / plan.totalPages * 100).round()}% do plano',
        progress: plan.totalPages == 0 ? 0 : plan.readPages / plan.totalPages,
      ),
      _Stat(
        label: 'Livros',
        value: '${plan.booksDone} de ${plan.goal.books}',
        sub: [
          if (plan.entries.isNotEmpty) '${plan.listDone} da lista',
          if (plan.filledSlots > 0) '${plan.filledSlots} livre${plan.filledSlots == 1 ? '' : 's'}',
          if (plan.bonusBooks > 0) '+${plan.bonusBooks} bônus',
        ].join(' · '),
        progress: plan.goal.books == 0 ? 0 : plan.booksDone / plan.goal.books,
      ),
      _Stat(
        label: plan.started ? 'Preciso ler' : 'Ritmo do plano',
        value: '${plan.neededPerDay} págs/dia',
        sub: '≈ ${plan.minutesPerDay} min por dia',
      ),
      _Stat(
        label: 'Seu ritmo',
        value: plan.paceDays == 0 ? '—' : '${pace.toStringAsFixed(1).replaceAll('.', ',')} págs/dia',
        sub: plan.paceDays == 0 ? 'começa a contar em janeiro' : 'últimos ${plan.paceDays} dias',
      ),
      _Stat(
        label: 'Previsão de término',
        value: !plan.started
            ? '—'
            : plan.finished
            ? 'Concluído'
            : proj == null
            ? 'Sem ritmo'
            : late
            ? 'Não fecha'
            : DateFormat('dd/MM').format(proj),
        sub: !plan.started
            ? 'depois das primeiras páginas'
            : proj == null
            ? 'leia um pouco para estimar'
            : late
            ? 'faltariam ${fmtN(shortBy)} págs em 31/12'
            : 'no seu ritmo atual',
        color: late ? _red : (proj != null ? _green : null),
      ),
      _Stat(label: 'Dias restantes', value: '${plan.daysLeft}', sub: plan.started ? 'contando hoje' : 'em ${plan.year}'),
    ];
    return LayoutBuilder(
      builder: (_, c) {
        final w = (c.maxWidth - 10) / 2;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [for (final t in tiles) SizedBox(width: w, child: t)],
        );
      },
    );
  }
}

class _Stat extends StatelessWidget {
  final String label, value, sub;
  final double? progress;
  final Color? color;
  const _Stat({required this.label, required this.value, required this.sub, this.progress, this.color});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(color: p.muted, fontSize: 12.5)),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(color: color ?? p.text, fontSize: 20, fontWeight: FontWeight.w800),
            ),
          ),
          if (progress != null) ...[
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: progress!.clamp(0.0, 1.0),
                minHeight: 5,
                backgroundColor: p.primary.withValues(alpha: .12),
                color: p.primary,
              ),
            ),
          ],
          const SizedBox(height: 4),
          Text(
            sub,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: p.muted, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _BurnUpCard extends StatelessWidget {
  final YearPlan plan;
  const _BurnUpCard({required this.plan});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Previsto × lido',
            style: TextStyle(color: p.text, fontSize: 17, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 14,
            runSpacing: 4,
            children: [
              _Legend(color: p.primary, label: 'páginas lidas'),
              _Legend(color: p.muted, label: 'linha do plano', dashed: true),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 170,
            child: CustomPaint(
              size: Size.infinite,
              painter: _BurnUpPainter(plan: plan, line: p.primary, muted: p.muted, grid: p.primary.withValues(alpha: .08)),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(DateFormat("d 'de' MMM", 'pt_BR').format(plan.start), style: TextStyle(color: p.muted, fontSize: 11)),
              Text('31 de dez', style: TextStyle(color: p.muted, fontSize: 11)),
            ],
          ),
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  final Color color;
  final String label;
  final bool dashed;
  const _Legend({required this.color, required this.label, this.dashed = false});
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 16,
        height: 3,
        decoration: BoxDecoration(color: dashed ? color.withValues(alpha: .6) : color, borderRadius: BorderRadius.circular(2)),
      ),
      const SizedBox(width: 6),
      Text(label, style: TextStyle(color: context.pal.muted, fontSize: 12)),
    ],
  );
}

class _BurnUpPainter extends CustomPainter {
  final YearPlan plan;
  final Color line, muted, grid;
  _BurnUpPainter({required this.plan, required this.line, required this.muted, required this.grid});

  @override
  void paint(Canvas canvas, Size size) {
    final days = plan.planDays;
    final top = math.max(plan.totalPages, plan.cumulative.isEmpty ? 0 : plan.cumulative.last).toDouble();
    if (top <= 0) return;
    double x(num d) => size.width * d / days;
    double y(num v) => size.height - size.height * v / top;
    final g = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var i = 1; i < 4; i++) {
      canvas.drawLine(Offset(0, size.height * i / 4), Offset(size.width, size.height * i / 4), g);
    }
    // linha do plano (tracejada)
    final dash = Paint()
      ..color = muted.withValues(alpha: .7)
      ..strokeWidth = 2;
    const steps = 48;
    for (var i = 0; i < steps; i += 2) {
      canvas.drawLine(
        Offset(x(days * i / steps), y(plan.totalPages * i / steps)),
        Offset(x(days * (i + 1) / steps), y(plan.totalPages * (i + 1) / steps)),
        dash,
      );
    }
    if (plan.cumulative.isEmpty) return;
    final path = Path()..moveTo(0, size.height);
    for (var d = 0; d < plan.cumulative.length; d++) {
      path.lineTo(x(d + 1), y(plan.cumulative[d]));
    }
    final area = Path.from(path)
      ..lineTo(x(plan.cumulative.length), size.height)
      ..close();
    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [line.withValues(alpha: .35), line.withValues(alpha: .02)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = line
        ..strokeWidth = 3
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round,
    );
    final end = Offset(x(plan.cumulative.length), y(plan.cumulative.last));
    canvas.drawCircle(end, 6, Paint()..color = Colors.white);
    canvas.drawCircle(end, 4, Paint()..color = line);
  }

  @override
  bool shouldRepaint(covariant _BurnUpPainter old) => old.plan != plan;
}

class _Route extends StatelessWidget {
  final YearPlan plan;
  final DateTime? now;
  const _Route({required this.plan, this.now});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final current = plan.current;
    final free = plan.freeSlots - plan.filledSlots;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Text(
                  'Seu roteiro',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: p.text),
                ),
              ),
            ),
            TextButton.icon(
              onPressed: () => openPlanEditor(context, plan.year, now: now),
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: Text(plan.entries.isEmpty ? 'Montar lista' : 'Editar'),
            ),
          ],
        ),
        SoftCard(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            children: [
              if (plan.entries.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    'Sem lista: o plano conta qualquer livro que você terminar. Escolha os livros para ganhar prazos e a página-alvo de cada dia.',
                    style: TextStyle(color: p.muted, height: 1.4),
                  ),
                ),
              for (final e in plan.entries) _EntryRow(e: e, plan: plan, highlight: identical(e, current)),
              if (plan.filledSlots > 0)
                _SlotRow(
                  icon: Icons.auto_awesome,
                  text: plan.filledSlots == 1
                      ? '1 vaga preenchida por um livro fora da lista'
                      : '${plan.filledSlots} vagas preenchidas por livros fora da lista',
                ),
              if (free > 0)
                _SlotRow(
                  icon: Icons.add_circle_outline,
                  text: free == 1
                      ? '1 vaga livre (≈ ${plan.avgPages} págs) — vale qualquer livro'
                      : '$free vagas livres (≈ ${plan.avgPages} págs cada) — vale qualquer livro',
                ),
              if (plan.bonusBooks > 0)
                _SlotRow(
                  icon: Icons.star_outline,
                  text: plan.bonusBooks == 1 ? '1 livro bônus, além da meta' : '${plan.bonusBooks} livros bônus, além da meta',
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _EntryRow extends StatelessWidget {
  final PlanEntry e;
  final YearPlan plan;
  final bool highlight;
  const _EntryRow({required this.e, required this.plan, required this.highlight});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final slack = e.slackDays(plan.now);
    final (String text, String? chip, Color? chipColor) = switch (e.state) {
      EntryState.done => (
        'Lido em ${fmtDay(e.finishedAt ?? plan.now)}',
        slack >= 0 ? (slack == 0 ? 'no prazo' : '$slack d antes') : '${-slack} d depois',
        slack >= 0 ? _green : _red,
      ),
      EntryState.reading => (
        'Pág. ${e.currentPage} de ${e.pages} · prazo ${fmtDay(e.dueBy)}',
        !plan.started ? null : (slack >= 0 ? 'no prazo' : '${-slack} d de atraso'),
        slack >= 0 ? _green : _red,
      ),
      EntryState.upcoming => ('${e.estimated ? '≈ ' : ''}${e.pages} págs · começar até ${fmtDay(e.startBy)}', null, null),
      EntryState.gaveUp => ('Abandonado — abriu uma vaga livre', null, null),
    };
    return InkWell(
      onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => BookDetailPage(bookId: e.book.id))),
      child: Container(
        color: highlight ? p.primary.withValues(alpha: .07) : null,
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        child: Row(
          children: [
            Opacity(opacity: e.state == EntryState.gaveUp ? .45 : 1, child: CoverImage(e.book, width: 40, radius: 5)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (e.state == EntryState.done)
                        const Padding(
                          padding: EdgeInsets.only(right: 4),
                          child: Icon(Icons.check_circle, color: _green, size: 16),
                        ),
                      if (highlight)
                        Padding(
                          padding: const EdgeInsets.only(right: 4),
                          child: Icon(Icons.play_circle_fill, color: p.primary, size: 16),
                        ),
                      Expanded(
                        child: Text(
                          e.book.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: p.text,
                            fontWeight: FontWeight.w700,
                            decoration: e.state == EntryState.gaveUp ? TextDecoration.lineThrough : null,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(text, style: TextStyle(color: p.muted, fontSize: 12.5)),
                  if (e.state == EntryState.reading) ...[
                    const SizedBox(height: 5),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: LinearProgressIndicator(
                        value: e.progress,
                        minHeight: 4,
                        backgroundColor: p.primary.withValues(alpha: .12),
                        color: p.primary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (chip != null) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: chipColor!.withValues(alpha: .12), borderRadius: BorderRadius.circular(10)),
                child: Text(
                  chip,
                  style: TextStyle(color: chipColor, fontSize: 11.5, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SlotRow extends StatelessWidget {
  final IconData icon;
  final String text;
  const _SlotRow({required this.icon, required this.text});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      child: Row(
        children: [
          SizedBox(width: 40, child: Icon(icon, color: p.primary)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(text, style: TextStyle(color: p.text, fontSize: 13.5)),
          ),
        ],
      ),
    );
  }
}

class _Months extends StatelessWidget {
  final YearPlan plan;
  const _Months({required this.plan});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final fmt = Fmt.of(context.read<LibraryStore>());
    final top = plan.months.fold<int>(1, (a, m) => math.max(a, math.max(m.planned, m.done)));
    final cur = plan.now.year == plan.year ? plan.now.month : 0;
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Mês a mês',
            style: TextStyle(color: p.text, fontSize: 17, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 14,
            runSpacing: 4,
            children: [
              _Legend(color: p.primary.withValues(alpha: .25), label: 'livros com prazo no mês'),
              _Legend(color: p.primary, label: 'livros lidos'),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 100,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final m in plan.months)
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        SizedBox(
                          height: 14,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(m.done > 0 ? '${m.done}' : '', style: TextStyle(color: p.muted, fontSize: 9.5)),
                          ),
                        ),
                        const SizedBox(height: 2),
                        SizedBox(
                          height: 60,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              _bar(p.primary.withValues(alpha: .25), m.planned / top),
                              const SizedBox(width: 2),
                              _bar(p.primary, m.done / top),
                            ],
                          ),
                        ),
                        const SizedBox(height: 4),
                        SizedBox(
                          height: 16,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              fmt.monthShort(m.month).substring(0, 1).toUpperCase(),
                              style: TextStyle(
                                color: m.month == cur ? p.primary : p.muted,
                                fontSize: 11,
                                fontWeight: m.month == cur ? FontWeight.w900 : FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _bar(Color c, double f) => Container(
    width: 7,
    height: math.max(2, 60 * f.clamp(0.0, 1.0)),
    decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(3)),
  );
}
