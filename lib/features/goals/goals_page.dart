import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/cloth.dart';
import '../../core/languages.dart';
import '../../core/prefs.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/undo.dart';
import '../../core/when.dart';
import '../../core/widgets.dart';
import '../../data/library_store.dart';
import '../../domain/goals.dart';
import '../../domain/reading_plan.dart';
import '../../domain/stats.dart';
import 'goal_ceremony_page.dart';
import 'goal_widgets.dart';
import 'plan_page.dart';
import 'plan_widgets.dart' show fmtN;
import 'year_shelf.dart';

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

    return Scaffold(
      appBar: ClothBar(title: const Text('Metas anuais')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 16, 16, bottomGap(context, 40)),
        children: [
          if (current == null)
            GoalInvite(
              year: t.year,
              title: 'Sem meta para ${t.year}',
              text: 'Ainda dá tempo: escolha os livros que cabem até 31 de dezembro.',
              button: 'Definir meta de ${t.year}',
            )
          else
            _CurrentGoal(goal: current, now: t),
          const SizedBox(height: 16),
          // O ano seguinte fica sempre aberto para preparar.
          if (next == null)
            GoalInvite(
              year: t.year + 1,
              title: t.month >= 10 ? '${t.year + 1} está chegando' : 'Já pensando em ${t.year + 1}?',
              text: 'Escolha os livros, veja quantas páginas por dia eles pedem e sele o seu ano. A meta começa a valer em 1º de janeiro.',
              button: 'Planejar ${t.year + 1}',
              highlight: true,
            )
          else
            _NextGoal(goal: next, now: t),
          if (history.isNotEmpty) ...[
            const SizedBox(height: 22),
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 8),
              child: Text(
                'Anos anteriores',
                style: context.display(TextStyle(fontSize: 21, fontWeight: FontWeight.w600, color: p.text)),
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
                      onTap: () => openReadingPlan(context, y, now: now),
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

/// O convite a definir a meta de um ano.
class GoalInvite extends StatelessWidget {
  final int year;
  final String title, text, button;
  final bool highlight;
  const GoalInvite({super.key, required this.year, required this.title, required this.text, required this.button, this.highlight = false});
  @override
  Widget build(BuildContext context) {
    // Uma meta começada e não selada: o convite é para continuar.
    final store = context.watch<LibraryStore>();
    final draft = store.goalDraft(year);
    final chosen = parseIdList(store.setting(goalKey('list', year))).where((x) => store.snap.book(x) != null).length;
    final title = draft == null ? this.title : 'Meta de $year por terminar';
    final text = draft == null
        ? this.text
        : '${chosen == 0 ? 'Nenhum livro escolhido ainda' : plural(chosen, 'livro escolhido', 'livros escolhidos')}, meta de ${plural(draft.books > chosen ? draft.books : chosen, 'livro', 'livros')}. '
              'Está tudo guardado: continue aos poucos e sele quando estiver do seu jeito.';
    final button = draft == null ? this.button : 'Continuar a meta';
    return ClothCard(
      padding: const EdgeInsets.all(20),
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
                  style: context.display(const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w600)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(text, style: TextStyle(color: context.pal.soft, height: 1.35)),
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
          if (draft != null)
            TextButton(
              style: TextButton.styleFrom(foregroundColor: Colors.white),
              onPressed: () async {
                final messenger = ScaffoldMessenger.of(context);
                final undo = await store.dropGoalDraft(year);
                undoSnack(messenger, 'A meta de $year que estava por terminar foi descartada.', undo);
              },
              child: const Text('Descartar'),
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
    // O andamento vem do plano (páginas): livros "pulam" e dariam outro número.
    final plan = buildPlan(s, goal, now, pagesPerHour: store.goalSpeed);
    final usePlan = plan.started && !plan.over && !pace.reached;
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Meta de ${goal.year}', style: context.display(TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: p.text))),
          const SizedBox(height: 6),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '${pace.done}',
                  style: context.display(TextStyle(fontSize: 44, fontWeight: FontWeight.w600, height: 1.05, color: p.text)),
                ),
                TextSpan(
                  text: ' de ${plural(goal.books, 'livro', 'livros')}',
                  style: TextStyle(fontSize: 17, color: p.muted),
                ),
              ],
            ),
          ),
          Text(
            usePlan ? plan.statusLabel : pace.label,
            style: TextStyle(
              fontSize: 16,
              color: paceColor(p, usePlan ? plan.aheadDays : (pace.reached || pace.ahead >= 0 ? 1 : -1)),
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 14),
          YearShelf(plan),
          if (!pace.reached && now.year == goal.year) ...[
            const SizedBox(height: 10),
            Text(
              usePlan
                  ? '${plan.todayShort}. ${_planProjection(plan)}'
                  : 'No seu ritmo, você termina o ano com ${plural(pace.projected, 'livro', 'livros')}. '
                        '${_remainingText(goal.books - pace.done, now)}',
              style: TextStyle(color: p.text, height: 1.4),
            ),
          ],
          if (goal.pages != null) _bar(context, 'Páginas', m.pages, goal.pages!),
          if (goal.hours != null) _bar(context, 'Horas de leitura', m.seconds ~/ 3600, goal.hours!),
          if (goal.langCode != null && goal.langBooks != null)
            _bar(
              context,
              'Em ${languageLabel(goal.langCode).toLowerCase()}',
              booksInLanguage(s, goal.year, goal.langCode!),
              goal.langBooks!,
            ),
          if ((goal.motto ?? '').isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(
              '“${goal.motto}”',
              style: context.display(TextStyle(fontStyle: FontStyle.italic, color: p.text, fontSize: 16, height: 1.35)),
            ),
          ],
          const SizedBox(height: 16),
          FilledButton(onPressed: () => openReadingPlan(context, goal.year, now: now), child: const Text('Abrir o plano')),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 8,
            children: [
              TextButton(
                onPressed: () => openGoalCeremony(context, goal.year, editing: true),
                child: const Text('Ajustar a meta'),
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
    final proj = plan.projectedFinish;
    if (proj == null) return '${remaining(plan.remainingPages, 'página', 'páginas')} até 31 de dezembro.';
    if (proj.isBefore(plan.end)) return 'No seu ritmo, você termina ${onDay(proj, now: plan.now)}.';
    return 'No seu ritmo, o ano fecha com ${plural(plan.booksBy(plan.pace.round()), 'livro', 'livros')}.';
  }

  static String _remainingText(int left, DateTime now) {
    if (left <= 0) return '';
    final days = daysBetween(now, DateTime(now.year + 1));
    if (days <= 0) return '';
    if (left == 1) return 'Falta 1 livro, e ainda há ${days == 1 ? '1 dia' : '$days dias'} no ano.';
    final per = days / left;
    final pace = per < .75
        ? '${(left / days).ceil()} por dia'
        : per < 1.5
            ? 'um por dia'
            : per < 14
                ? 'um a cada ${per.round()} dias'
                : 'um a cada ${(per / 7).round()} semanas';
    return 'Faltam $left: $pace.';
  }

  Widget _bar(BuildContext context, String label, int done, int goal) {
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
              Text('${fmtN(done)} de ${fmtN(goal)}', style: TextStyle(color: p.muted)),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: LinearProgressIndicator(
              value: v,
              minHeight: 8,
              backgroundColor: p.muted.withValues(alpha: .18),
              color: v >= 1 ? BibliotecaColors.ok : p.mark,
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
    final p = context.pal;
    final extras = ticketExtras(
      pages: goal.pages,
      hours: goal.hours,
      langLabel: goal.langCode == null ? null : languageLabel(goal.langCode),
      langBooks: goal.langBooks,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 10),
          child: Text(
            'Sua ficha de ${goal.year}',
            style: context.display(TextStyle(fontSize: 21, fontWeight: FontWeight.w600, color: p.text)),
          ),
        ),
        GestureDetector(
          onTap: () => openGoalCeremony(context, goal.year, editing: true),
          child: GoalTicket(
            year: goal.year,
            books: goal.books,
            reader: store.readerName,
            lines: ticketLines(store, goal.bookIds, goal.books, goal.year, goal.days, extras, now: now),
            titles: [for (final id in goal.bookIds) ?store.snap.book(id)?.title],
            motto: goal.motto,
            stamped: goal.setAt != null,
            sealedOn: goal.setAt == null ? null : DateFormat('dd/MM/yy').format(goal.setAt!),
          ),
        ),
        const SizedBox(height: 14),
        FilledButton(onPressed: () => openReadingPlan(context, goal.year, now: now), child: Text('Abrir o plano de ${goal.year}')),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 8,
          children: [
            TextButton(
              onPressed: () => openGoalCeremony(context, goal.year, editing: true),
              child: const Text('Ajustar a meta'),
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
  final VoidCallback onTap;
  const _HistoryRow({required this.goal, required this.done, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final ok = done >= goal.books;
    final v = (done / goal.books).clamp(0.0, 1.0);
    return ListTile(
      onTap: onTap,
      leading: CircleAvatar(
        backgroundColor: ok ? BibliotecaColors.ok.withValues(alpha: .15) : p.muted.withValues(alpha: .12),
        child: Icon(ok ? Icons.emoji_events : Icons.flag_outlined, color: ok ? p.ok : p.muted),
      ),
      title: Text('${goal.year}', style: const TextStyle(fontWeight: FontWeight.w800)),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            ok
                ? '$done de ${plural(goal.books, 'livro', 'livros')}, meta batida'
                : '$done de ${plural(goal.books, 'livro', 'livros')}, ${goal.books - done == 1 ? 'faltou 1' : 'faltaram ${goal.books - done}'}',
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
/// [year]: o ano em que o livro terminou, quando não é o de agora (o último de
/// dezembro costuma ser registrado em janeiro).
Future<void> maybeCelebrateYearGoal(BuildContext context, {int? year}) async {
  final store = context.read<LibraryStore>();
  await store.reload();
  final today = DateTime.now();
  final past = year == today.year - 1;
  final now = past ? DateTime(year!, 12, 31) : today;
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
                      style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${plural(goal.books, 'livro', 'livros')} em ${goal.year}.${past ? '' : ' Divirta-se lendo o restante do ano.'}',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: context.pal.soft, height: 1.35),
                    ),
                    const SizedBox(height: 20),
                    FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: GoalColors.gold, foregroundColor: GoalColors.ink),
                      onPressed: () => Navigator.of(c).pop(),
                      child: const Text('Continuar'),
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
