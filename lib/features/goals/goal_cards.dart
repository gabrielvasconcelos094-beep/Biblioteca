import 'package:flutter/material.dart';

import '../../domain/reading_plan.dart';
import 'goals_page.dart' show GoalInvite;
import 'plan_chart.dart';
import 'plan_forecast.dart';
import 'plan_page.dart';

/// A meta de um ano dentro da biblioteca: os números e a previsão, acima dos livros.
/// Do ano que passou fica só o que aconteceu.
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
        else ...[
          PlanToday(x),
          const SizedBox(height: 14),
          PlanYear(x),
          if (x.remainingPages > 0) ...[const SizedBox(height: 14), ForecastCard(x, key: ValueKey('previsão $year'))],
        ],
        if (x.over) ...[const SizedBox(height: 14), PlanChart(x, key: ValueKey('páginas $year'))],
      ]),
    );
  }
}
