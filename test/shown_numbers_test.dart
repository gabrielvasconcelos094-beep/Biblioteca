// O que uma tela diz de dois jeitos (no texto e no desenho, num cartão e no
// outro) tem de ser a mesma coisa.
import 'package:biblioteca/features/books/book_detail_page.dart';
import 'package:biblioteca/features/goals/plan_page.dart';
import 'package:biblioteca/features/goals/plan_widgets.dart';
import 'package:biblioteca/core/prefs.dart';
import 'package:biblioteca/domain/reading_plan.dart';
import 'package:biblioteca/features/stats/charts.dart';
import 'package:biblioteca/features/stats/stats_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/screens.dart';

void main() {
  /// Os números de um texto da tela, pelo padrão.
  List<int> numbers(WidgetTester t, RegExp r) => [
        for (final e in find.textContaining(r, findRichText: true).evaluate())
          for (final m in r.allMatches(e.widget is Text ? (e.widget as Text).data ?? (e.widget as Text).textSpan!.toPlainText() : (e.widget as RichText).text.toPlainText()))
            for (var i = 1; i <= m.groupCount; i++) int.parse(m[i]!.replaceAll('.', '')),
      ];

  testWidgets('plano: as páginas de atraso são a distância entre as duas linhas do gráfico', (t) async {
    final s = await Screens.open(t);
    await s.show(t, ReadingPlanPage(year: DateTime.now().year));
    final behind = numbers(t, RegExp(r'([\d.]+) páginas (?:atrás do|à frente do) plano')).first;
    await t.tap(find.text('Andamento'));
    await s.settle(t, 3);
    await t.scrollUntilVisible(find.text('Páginas ao longo do ano'), 300, scrollable: find.byType(Scrollable).first);
    final [read, due, ...] = numbers(t, RegExp(r'Hoje: ([\d.]+) lidas, ([\d.]+) no plano'));
    expect((due - read).abs(), closeTo(behind, 1)); // cada um arredonda o seu
    await s.close(t);
  });

  testWidgets('números do ano: os dias de leitura são os mesmos no resumo e no mapa', (t) async {
    final s = await Screens.open(t);
    await s.show(t, const StatsPage());
    final top = numbers(t, RegExp(r'páginas em (\d+) dias de leitura')).first;
    await t.scrollUntilVisible(find.text('Dia a dia'), 300, scrollable: find.byType(Scrollable).first);
    expect(numbers(t, RegExp(r'(\d+) dias com leitura')).first, top);
    await s.close(t);
  });

  testWidgets('lista do ano em curso: vagas e páginas por dia são as do plano', (t) async {
    final s = await Screens.open(t);
    final year = DateTime.now().year;
    await s.show(t, ReadingPlanPage(year: year));
    final plan = buildPlan(s.store.snap, s.store.yearGoal(year)!, DateTime.now(), pagesPerHour: s.store.pagesPerHour);
    await s.show(t, PlanEditPage(year: year));
    expect(numbers(t, RegExp(r'([\d.]+) páginas? (?:por dia|em cada dia de leitura), ')).first, plan.neededPerDay);
    final free = numbers(t, RegExp(r'(\d+) vagas? livres?'));
    expect(free.isEmpty ? 0 : free.first, plan.emptySlots);
    await s.close(t);
  });

  testWidgets('ficha: livro da meta já lido, sem data, não tem prazo para terminar', (t) async {
    final s = await Screens.open(t);
    final year = DateTime.now().year, id = s.store.yearGoal(year)!.bookIds.first;
    await t.runAsync(() async {
      await s.store.finishRead(id);
      await s.store.reload();
    });
    await s.show(t, BookDetailPage(bookId: id));
    await t.scrollUntilVisible(find.text('Na meta de $year'), 300, scrollable: find.byType(Scrollable).first);
    expect(find.textContaining('Já lido, mas sem data'), findsOneWidget);
    await s.close(t);
  });

  testWidgets('idiomas: a barra tem o tamanho da porcentagem, e elas somam cem', (t) async {
    final s = await Screens.open(t);
    await s.show(t, const StatsPage());
    await t.tap(find.text('Idiomas'));
    await s.settle(t, 4);
    final rows = [for (final r in t.widgetList<BarRow>(find.byType(BarRow))) if (r.value.endsWith('%')) r];
    expect(rows.length, greaterThan(2));
    var sum = 0;
    for (final r in rows) {
      final percent = int.parse(r.value.replaceAll('%', ''));
      expect(r.fraction * 100, closeTo(percent, .51), reason: r.label);
      sum += percent;
    }
    expect(sum, closeTo(100, rows.length / 2));
    await s.close(t);
  });
}
