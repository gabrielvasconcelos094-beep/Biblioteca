import 'package:flutter/material.dart';

import '../../core/cloth.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/prefs.dart';
import '../../domain/reading_plan.dart';
import 'goal_widgets.dart' show GoalColors;
import 'goals_page.dart' show GoalInvite;
import 'plan_chart.dart';
import 'plan_page.dart';
import 'plan_widgets.dart' show fmtN;

/// A meta de um ano dentro da biblioteca, só para olhar: o ritmo ideal e o gráfico
/// do ano, acima dos livros. Previsão, prateleira e ajustes ficam no plano completo.
/// Do ano que passou fica o que aconteceu.
class GoalCards extends StatelessWidget {
  final int year;

  /// Nulo = o ano ainda não tem meta.
  final YearPlan? plan;
  final DateTime now;

  /// Quantos livros há abaixo, e como ir até eles.
  final int books;
  final VoidCallback onBooks;
  const GoalCards({super.key, required this.year, required this.plan, required this.now, required this.books, required this.onBooks});

  @override
  Widget build(BuildContext context) {
    final x = plan;
    if (x == null) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: GoalInvite(
          year: year,
          title: 'Sem meta para $year',
          text: 'Escolha os livros, veja quantas páginas por dia eles pedem e acompanhe o ano por aqui.',
          button: 'Definir a meta de $year',
        ),
      );
    }
    final missing = x.goal.books - x.booksDone;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Wrap(alignment: WrapAlignment.spaceBetween, children: [
          if (books > 0)
            TextButton.icon(
              onPressed: onBooks,
              icon: const Icon(Icons.south, size: 17),
              label: Text(books == 1 ? 'Ir ao livro' : 'Ir aos $books livros'),
            ),
          TextButton.icon(
            onPressed: () => openReadingPlan(context, year, now: now),
            icon: const Icon(Icons.event_note_outlined, size: 18),
            label: const Text('Plano completo'),
          ),
        ]),
        if (x.over)
          PlanYear(x, title: missing <= 0 ? 'Meta cumprida' : (missing == 1 ? 'Faltou 1 livro' : 'Faltaram $missing livros'))
        else
          IdealPace(x),
        const SizedBox(height: 14),
        PlanChart(x, key: ValueKey('páginas $year')),
      ]),
    );
  }
}

/// Quantas páginas por dia cumprem a meta, contando de hoje. Só mostra: o número
/// sobe quando se lê devagar e desce quando se lê depressa.
class IdealPace extends StatelessWidget {
  final YearPlan plan;
  const IdealPace(this.plan, {super.key});

  @override
  Widget build(BuildContext context) {
    const white = TextStyle(color: Colors.white, height: 1.35);
    final soft = TextStyle(color: context.pal.soft, height: 1.35);
    final n = plan.neededPerDay, first = plan.plannedPerDay.ceil();
    final missing = plan.goal.books - plan.booksDone;
    final minutes = (n / plan.pagesPerHour * 60).round();

    if (n <= 0 || plan.finished) {
      return ClothCard(
        child: Row(children: [
          const Icon(Icons.check_circle_rounded, color: GoalColors.gold, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(missing <= 0 ? 'Meta cumprida' : 'Todas as páginas lidas',
                  style: context.display(const TextStyle(fontSize: 25, fontWeight: FontWeight.w600, color: Colors.white, height: 1.15))),
              Text(missing <= 0 ? '${plural(plan.booksDone, 'livro lido', 'livros lidos')} em ${plan.year}.' : 'Falta terminar ${plural(missing, 'livro', 'livros')}.', style: soft),
            ]),
          ),
        ]),
      );
    }
    if (plan.outOfReach) {
      return ClothCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: closingLines(context, plan, more: 'No plano completo dá para fechar ${plan.year} com os livros que cabem.')));
    }
    return ClothCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(plan.started ? 'Ritmo ideal para cumprir a meta' : 'Ritmo ideal, a partir de 1º de janeiro', style: soft),
        Text.rich(TextSpan(children: [
          TextSpan(text: '$n', style: context.display(const TextStyle(fontSize: 58, fontWeight: FontWeight.w600, color: Colors.white, height: 1.05))),
          TextSpan(text: n == 1 ? ' página por dia' : ' páginas por dia', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: Colors.white)),
        ])),
        const SizedBox(height: 4),
        Text('Cerca de ${Fmt.span(minutes * 60).replaceAll(' ', '\u00A0')} de leitura${plan.days.everyDay ? '' : ', ${plural(plan.days.perWeek, 'dia', 'dias')} por semana'}.', style: white),
        if (plan.started && n != first) ...[
          const SizedBox(height: 4),
          Text(n > first ? 'No começo eram $first. Subiu porque a leitura está atrás do plano.' : 'No começo eram $first. Desceu porque a leitura está à frente do plano.', style: soft),
        ],
      ]),
    );
  }
}

/// O fim de um ano em que a meta já não cabe: quantos dias há, quantos livros faltam
/// e com quantos o ano fecha, em vez de centenas de páginas por dia.
List<Widget> closingLines(BuildContext context, YearPlan plan, {required String more}) {
  final soft = TextStyle(color: context.pal.soft, height: 1.35);
  final n = plan.calendarLeft;
  return [
    Text.rich(TextSpan(children: [
      TextSpan(text: '$n', style: context.display(const TextStyle(fontSize: 58, fontWeight: FontWeight.w600, color: Colors.white, height: 1.05))),
      TextSpan(text: n == 1 ? ' dia até o fim do ano' : ' dias até o fim do ano', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: Colors.white)),
    ])),
    const SizedBox(height: 4),
    Text(plan.closingText, style: const TextStyle(color: Colors.white, height: 1.35)),
    const SizedBox(height: 4),
    Text('Cumprir tudo pediria ${fmtN(plan.neededPerDay)} páginas por dia. $more', style: soft),
  ];
}
