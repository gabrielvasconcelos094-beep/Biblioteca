// A guia Metas da biblioteca: anos, números do plano e os livros de cada meta.
import 'package:biblioteca/core/prefs.dart';
import 'package:biblioteca/core/widgets.dart';
import 'package:biblioteca/domain/goal_books.dart';
import 'package:biblioteca/domain/goals.dart';
import 'package:biblioteca/domain/reading_plan.dart';
import 'package:biblioteca/domain/snapshot.dart';
import 'package:biblioteca/features/goals/plan_chart.dart';
import 'package:biblioteca/features/goals/plan_forecast.dart';
import 'package:biblioteca/features/goals/plan_page.dart';
import 'package:biblioteca/features/library/library_page.dart';
import 'package:biblioteca/features/library/library_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/screens.dart';

void main() {
  final now = DateTime(2030, 3, 10, 12);
  Finder year(int y) => find.byKey(ValueKey('meta $y'));
  final metas = find.byKey(const ValueKey('metas'));
  Finder status(String name) => find.byWidgetPredicate((w) => w is FilterChip && w.label is CountLabel && (w.label as CountLabel).name == name);

  /// 2029: três livros escolhidos, um lido, um largado no meio, um nem aberto; e
  /// outro lido fora da lista. 2030: dois por ler.
  Future<(Screens, List<int>)> open(WidgetTester t, {bool goals = true}) async {
    final s = await Screens.open(t);
    late List<int> ids;
    await t.runAsync(() async {
      ids = [for (final b in s.store.snap.books) if (s.store.snap.statusOf(b) == BookStatus.notStarted) b.id].take(5).toList();
      if (goals) {
        for (final g in [YearGoal(year: 2029, books: 4, bookIds: ids.take(3).toList()), YearGoal(year: 2030, books: 3, bookIds: ids.skip(3).take(2).toList())]) {
          await s.store.saveYearGoal(g);
        }
        await s.store.addPastRead(ids[0], finishedAt: DateTime(2029, 5, 9, 12));
        await s.store.addPastRead(s.ids['Dom Casmurro']!, finishedAt: DateTime(2029, 7, 9, 12));
      }
      await s.store.reload();
    });
    await s.show(t, Scaffold(body: LibraryPage(now: now)));
    return (s, ids);
  }

  testWidgets('Metas abre no ano de agora, com os números, a previsão e os livros; as situações continuam', (t) async {
    final (s, ids) = await open(t);
    await t.tap(metas);
    await s.settle(t, 4);
    expect(t.widget<FilterChip>(year(2030)).selected, isTrue);
    expect(status('Lendo'), findsOneWidget);
    expect(find.byKey(const ValueKey('ano 2029')), findsNothing, reason: 'uma faixa de anos por vez');
    for (final x in [PlanToday, PlanYear, ForecastCard]) {
      expect(find.byType(x, skipOffstage: false), findsOneWidget);
    }
    await t.tap(find.text('Ir aos 2 livros'));
    await s.settle(t, 8);
    expect(find.byType(BookCell), findsNWidgets(2));
    expect(find.text('Para ler em 2030'), findsOneWidget);
    expect(find.textContaining('vaga livre'), findsOneWidget);
    expect(find.text(s.store.snap.book(ids[3])!.title), findsWidgets);

    // Tocar numa situação volta aos livros.
    await t.tap(status('Lendo'));
    await s.settle(t, 4);
    expect(t.widget<FilterChip>(metas).selected, isFalse);
    expect(t.widget<FilterChip>(status('Lendo')).selected, isTrue);
    expect(year(2030), findsNothing);
    expect(t.takeException(), isNull);
    await s.close(t);
  });

  testWidgets('a meta de um ano que passou: sem previsão, com o que se leu e o que ficou sem ler', (t) async {
    final (s, ids) = await open(t);
    await t.tap(metas);
    await s.settle(t, 4);
    await t.ensureVisible(year(2029));
    await s.settle(t, 2);
    await t.tap(year(2029));
    await s.settle(t, 4);
    expect((t.widget<FilterChip>(year(2029)).selected, t.widget<FilterChip>(year(2030)).selected), (true, false));
    expect(find.byType(ForecastCard, skipOffstage: false), findsNothing);
    expect(find.byType(PlanToday, skipOffstage: false), findsNothing);
    expect(find.byType(PlanChart, skipOffstage: false), findsOneWidget);
    expect(find.text('Faltaram 2 livros'), findsOneWidget);
    expect(find.text('Editar a lista', skipOffstage: false), findsNothing);
    await t.tap(find.text('Ir aos 4 livros'));
    await s.settle(t, 8);
    expect(find.text('Lidos em 2029'), findsOneWidget);
    await t.scrollUntilVisible(find.text('Ficaram sem ler'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text(s.store.snap.book(ids[1])!.title), findsWidgets);
    await s.close(t);
  });

  testWidgets('sem meta nenhuma, a guia convida a definir; a busca na meta mostra só os livros', (t) async {
    final (s, _) = await open(t, goals: false);
    await t.tap(metas);
    await s.settle(t, 4);
    await t.tap(year(2030));
    await s.settle(t, 4);
    expect(find.text('Definir a meta de 2030'), findsOneWidget);
    await s.close(t);

    final (r, ids) = await open(t);
    await t.tap(metas);
    await r.settle(t, 4);
    await t.enterText(find.byType(TextField).first, r.store.snap.book(ids[4])!.title);
    await r.settle(t, 3);
    expect(find.byType(PlanYear, skipOffstage: false), findsNothing);
    expect(find.byType(BookCell), findsOneWidget);
    await r.close(t);
  });

  testWidgets('os trechos da meta: o lido fora da lista entra nos lidos, e nada aparece duas vezes', (t) async {
    final (s, ids) = await open(t);
    final snap = s.store.snap;
    final past = goalSections(snap, buildPlan(snap, s.store.yearGoal(2029, now: now)!, now));
    expect([for (final x in past) x.title], ['Lidos em 2029', 'Ficaram sem ler']);
    expect([for (final b in past[0].books) b.id], [s.ids['Dom Casmurro'], ids[0]], reason: 'o mais recente primeiro');
    expect([for (final b in past[1].books) b.id], [ids[1], ids[2]]);
    expect(goalYearToOpen(const [], 2030), 2030);
    expect(goalYearToOpen(const [2031, 2029], 2030), 2031);
    expect(goalYearToOpen(const [2029, 2027], 2030), 2029);
    await s.close(t);
  });
}
