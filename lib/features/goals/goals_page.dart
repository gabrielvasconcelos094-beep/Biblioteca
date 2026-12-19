import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/languages.dart';
import '../../core/prefs.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/library_store.dart';
import '../../domain/goals.dart';
import '../../domain/stats.dart';
import 'goal_ceremony_page.dart';
import '../../domain/reading_plan.dart';
import 'goal_widgets.dart';
import 'plan_page.dart';

/// Abre a cerimônia da meta do [year].
Future<void> openGoalCeremony(BuildContext context, int year, {bool editing = false}) => Navigator.of(context).push(
  PageRouteBuilder<void>(
    transitionDuration: const Duration(milliseconds: 450),
    pageBuilder: (_, _, _) => GoalCeremonyPage(year: year, editing: editing),
    transitionsBuilder: (_, a, _, child) => FadeTransition(
      opacity: a,
      child: SlideTransition(
        position: Tween(
          begin: const Offset(0, .06),
          end: Offset.zero,
        ).animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)),
        child: child,
      ),
    ),
  ),
);

/// "Metas anuais": a meta do ano com ritmo, a do próximo e o histórico.
class GoalsPage extends StatelessWidget {
  final DateTime? now;
  const GoalsPage({super.key, this.now});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final t = now ?? DateTime.now();
    final p = context.pal;
    final current = store.yearGoal(t.year, now: t);
    final next = store.yearGoal(t.year + 1, now: t);
    final history = goalYears(s.settings, now: t).where((y) => y < t.year).toList();
    final showNext = next != null || t.month >= 10;

    return Scaffold(
      appBar: AppBar(title: const Text('Metas anuais')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
        children: [
          if (current == null)
            _PlanCard(
              year: t.year,
              title: 'Sem meta para ${t.year}',
              text: 'Ainda dá tempo: escolha quantos livros quer ler até 31 de dezembro.',
              button: 'Definir meta de ${t.year}',
            )
          else
            _CurrentGoal(goal: current, now: t),
          if (showNext) ...[
            const SizedBox(height: 16),
            if (next == null)
              _PlanCard(
                year: t.year + 1,
                title: '${t.year + 1} está chegando',
                text: 'Olhe para trás, escolha o número e sele sua ficha de compromisso.',
                button: 'Planejar ${t.year + 1}',
                highlight: true,
              )
            else
              _NextGoal(goal: next, now: t),
          ],
          if (history.isNotEmpty) ...[
            const SizedBox(height: 22),
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 8),
              child: Text(
                'Anos anteriores',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: p.text),
              ),
            ),
            SoftCard(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                children: [
                  for (final y in history)
                    _HistoryRow(
                      goal: readGoal(s.settings, y, now: t)!,
                      done: booksDoneInYear(s, y),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  final int year;
  final String title, text, button;
  final bool highlight;
  const _PlanCard({required this.year, required this.title, required this.text, required this.button, this.highlight = false});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [p.primary, p.primaryDark], begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 10, offset: Offset(0, 4))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(highlight ? Icons.celebration : Icons.flag_outlined, color: GoalColors.gold, size: 30),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(text, style: const TextStyle(color: Colors.white70, height: 1.35)),
          const SizedBox(height: 16),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: GoalColors.gold,
              foregroundColor: GoalColors.ink,
              textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w800),
            ),
            onPressed: () => openGoalCeremony(context, year),
            child: Text(button),
          ),
        ],
      ),
    );
  }
}

class _CurrentGoal extends StatelessWidget {
  final YearGoal goal;
  final DateTime now;
  const _CurrentGoal({required this.goal, required this.now});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final p = context.pal;
    final pace = goalPace(s, goal.year, goal.books, now);
    final m = totals(s, DateRange.year(goal.year));
    final fmtN = NumberFormat.decimalPattern('pt_BR');
    // O andamento vem do plano (páginas): livros "pulam" e dariam outro número.
    final plan = buildPlan(s, goal, now, pagesPerHour: store.pagesPerHour);
    final usePlan = plan.started && !plan.over && !pace.reached;
    final ok = usePlan ? plan.aheadDays >= 0 : (pace.reached || pace.ahead >= 0);
    final paceColor = ok ? const Color(0xFF2E7D5B) : const Color(0xFFB8432F);
    return SoftCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Meta de ${goal.year}', style: TextStyle(color: p.muted)),
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: '${pace.done}',
                            style: TextStyle(fontSize: 44, fontWeight: FontWeight.w900, color: p.text),
                          ),
                          TextSpan(
                            text: ' de ${goal.books} livros',
                            style: TextStyle(fontSize: 17, color: p.muted),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(
                          pace.reached ? Icons.emoji_events : (ok ? Icons.trending_up : Icons.trending_down),
                          size: 18,
                          color: paceColor,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            usePlan ? plan.statusLabel : pace.label,
                            style: TextStyle(color: paceColor, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              RingProgress(
                value: pace.percent.clamp(0, 1),
                size: 86,
                color: pace.reached ? BibliotecaColors.ok : null,
                child: Text(
                  '${(pace.percent * 100).round()}%',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.primary),
                ),
              ),
            ],
          ),
          if (!pace.reached && now.year == goal.year) ...[
            const SizedBox(height: 10),
            Text(
              usePlan
                  ? _planProjection(plan)
                  : 'No ritmo atual, você termina o ano com ${pace.projected} ${pace.projected == 1 ? 'livro' : 'livros'}. '
                        '${_remainingText(goal.books - pace.done, now)}',
              style: TextStyle(color: p.muted, height: 1.35),
            ),
          ],
          if (goal.pages != null) _bar(context, 'Páginas', m.pages, goal.pages!, fmtN),
          if (goal.hours != null) _bar(context, 'Horas de leitura', m.seconds ~/ 3600, goal.hours!, fmtN),
          if (goal.langCode != null && goal.langBooks != null)
            _bar(
              context,
              'Em ${languageLabel(goal.langCode).toLowerCase()}',
              booksInLanguage(s, goal.year, goal.langCode!),
              goal.langBooks!,
              fmtN,
            ),
          if ((goal.motto ?? '').isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(
              '“${goal.motto}”',
              style: TextStyle(fontStyle: FontStyle.italic, color: p.text, fontSize: 15),
            ),
          ],
          const SizedBox(height: 16),
          _PlanButton(goal: goal, now: now),
          const SizedBox(height: 4),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 8,
            children: [
              TextButton.icon(
                onPressed: () => openGoalCeremony(context, goal.year, editing: true),
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Ajustar meta'),
              ),
              TextButton(
                onPressed: () => _confirmRemove(context, goal.year),
                child: Text('Remover', style: TextStyle(color: p.muted)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Projeção em páginas, coerente com o andamento do plano.
  static String _planProjection(YearPlan plan) {
    final f = NumberFormat.decimalPattern('pt_BR');
    final proj = plan.projectedFinish;
    if (proj == null) return 'Faltam ${f.format(plan.remainingPages)} páginas: ${plan.neededPerDay} por dia até 31/12.';
    if (!proj.isBefore(plan.end)) {
      final short = (plan.remainingPages - plan.pace * plan.daysLeft).ceil();
      return 'No ritmo atual, faltariam ${f.format(short)} páginas em 31/12. Para fechar: ${plan.neededPerDay} por dia.';
    }
    return 'No ritmo atual, você termina o plano em ${DateFormat('dd/MM').format(proj)}.';
  }

  static String _remainingText(int left, DateTime now) {
    if (left <= 0) return '';
    final days = DateTime(now.year + 1).difference(now).inDays;
    if (days <= 0) return '';
    if (left == 1) return 'Falta 1 livro, e ainda há ${days == 1 ? '1 dia' : '$days dias'} no ano.';
    final per = days / left;
    return per >= 7
        ? 'Faltam $left: um a cada ${(per / 7).toStringAsFixed(per < 14 ? 1 : 0).replaceAll('.', ',')} semanas.'
        : 'Faltam $left: um a cada ${per.round()} dias.';
  }

  Widget _bar(BuildContext context, String label, int done, int goal, NumberFormat f) {
    final p = context.pal;
    final v = goal == 0 ? 0.0 : (done / goal).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(fontWeight: FontWeight.w600, color: p.text),
                ),
              ),
              Text('${f.format(done)} / ${f.format(goal)}', style: TextStyle(color: p.muted)),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: LinearProgressIndicator(
              value: v,
              minHeight: 8,
              backgroundColor: p.muted.withValues(alpha: .18),
              color: v >= 1 ? BibliotecaColors.ok : p.primary,
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> _confirmRemove(BuildContext context, int year) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text('Remover a meta de $year?'),
      content: const Text(
        'O número, as metas extras e a frase da ficha serão apagados. Seus livros e leituras continuam como estão.',
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Remover meta')),
      ],
    ),
  );
  if (ok == true && context.mounted) await context.read<LibraryStore>().removeYearGoal(year);
}

class _NextGoal extends StatelessWidget {
  final YearGoal goal;
  final DateTime now;
  const _NextGoal({required this.goal, required this.now});
  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final plan = planFor(store.snap, goal.books, goal.year, store.pagesPerHour);
    final p = context.pal;
    final extras = ticketExtras(
      pages: goal.pages,
      hours: goal.hours,
      langLabel: goal.langCode == null ? null : languageLabel(goal.langCode),
      langBooks: goal.langBooks,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 10),
          child: Text(
            'Sua ficha de ${goal.year}',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: p.text),
          ),
        ),
        GestureDetector(
          onTap: () => openGoalCeremony(context, goal.year, editing: true),
          child: GoalTicket(
            year: goal.year,
            books: goal.books,
            reader: store.readerName,
            lines: [
              if (goal.bookIds.isEmpty)
                'Ritmo: ${plan.everyText}'
              else
                'Roteiro: ${goal.bookIds.length} escolhido${goal.bookIds.length == 1 ? '' : 's'} · '
                    '${summarizeSelection(store.snap, goal.bookIds, goal.books, goal.year, store.pagesPerHour).perDay} pág/dia',
              if (extras.isNotEmpty) 'Além: $extras',
            ],
            motto: goal.motto,
            stamped: goal.setAt != null,
            sealedOn: goal.setAt == null ? null : DateFormat('dd/MM/yy').format(goal.setAt!),
          ),
        ),
        const SizedBox(height: 14),
        _PlanButton(goal: goal, now: now),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 8,
          children: [
            TextButton.icon(
              onPressed: () => openGoalCeremony(context, goal.year, editing: true),
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Ajustar'),
            ),
            TextButton(
              onPressed: () => _confirmRemove(context, goal.year),
              child: Text('Remover', style: TextStyle(color: p.muted)),
            ),
          ],
        ),
      ],
    );
  }
}

class _HistoryRow extends StatelessWidget {
  final YearGoal goal;
  final int done;
  const _HistoryRow({required this.goal, required this.done});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final ok = done >= goal.books;
    final v = (done / goal.books).clamp(0.0, 1.0);
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: ok ? BibliotecaColors.ok.withValues(alpha: .15) : p.muted.withValues(alpha: .12),
        child: Icon(ok ? Icons.emoji_events : Icons.flag_outlined, color: ok ? BibliotecaColors.ok : p.muted),
      ),
      title: Text('${goal.year}', style: const TextStyle(fontWeight: FontWeight.w800)),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            ok
                ? '$done de ${goal.books} — meta batida'
                : '$done de ${goal.books} — ${goal.books - done == 1 ? 'faltou 1' : 'faltaram ${goal.books - done}'}',
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: v,
              minHeight: 5,
              backgroundColor: p.muted.withValues(alpha: .15),
              color: ok ? BibliotecaColors.ok : p.primaryLight,
            ),
          ),
        ],
      ),
      trailing: Text(
        '${(done / goal.books * 100).round()}%',
        style: TextStyle(fontWeight: FontWeight.w800, color: p.text),
      ),
    );
  }
}

/// Comemoração ao atingir a meta do ano (uma vez por ano; respeita "Parabéns").
Future<void> maybeCelebrateYearGoal(BuildContext context) async {
  final store = context.read<LibraryStore>();
  await store.reload();
  final now = DateTime.now();
  if (!store.congrats || !shouldCelebrateYearGoal(store.snap, store.snap.settings, now)) return;
  await store.markYearGoalCelebrated(now.year);
  if (!context.mounted) return;
  final goal = store.yearGoal(now.year)!;
  await showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Fechar',
    barrierColor: Colors.black54,
    pageBuilder: (c, _, _) => Stack(
      children: [
        Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Material(
              color: c.pal.primaryDark,
              borderRadius: BorderRadius.circular(26),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.emoji_events, color: GoalColors.gold, size: 64),
                    const SizedBox(height: 12),
                    const Text(
                      'Você atingiu sua meta anual!',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${goal.books} livros em ${goal.year}. Divirta-se lendo o restante do ano.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white70, height: 1.35),
                    ),
                    const SizedBox(height: 20),
                    FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: GoalColors.gold, foregroundColor: GoalColors.ink),
                      onPressed: () => Navigator.of(c).pop(),
                      child: const Text('Obrigado!'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const Positioned.fill(child: ConfettiBurst()),
      ],
    ),
  );
}

/// Botão do plano com a linha de hoje ("Hoje: 18 págs · 3 dias adiantado").
class _PlanButton extends StatelessWidget {
  final YearGoal goal;
  final DateTime now;
  const _PlanButton({required this.goal, required this.now});
  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final plan = buildPlan(store.snap, goal, now, pagesPerHour: store.pagesPerHour);
    final p = context.pal;
    final line = plan.started && !plan.finished ? '${plan.todayShort} · ${plan.statusLabel.toLowerCase()}' : plan.todayShort;
    return Material(
      color: p.primary,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => openReadingPlan(context, goal.year, now: now),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
          child: Row(
            children: [
              const Icon(Icons.route, color: Colors.white),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Plano de leitura de ${goal.year}',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15),
                    ),
                    Text(line, style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: Colors.white),
            ],
          ),
        ),
      ),
    );
  }
}
