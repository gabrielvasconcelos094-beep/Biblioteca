// A meta feita aos poucos: o número que acompanha a lista, o que fica guardado sem
// selar, e os livros sempre à vista na guia Metas.
import 'package:biblioteca/core/prefs.dart';
import 'package:biblioteca/domain/goals.dart';
import 'package:biblioteca/domain/snapshot.dart';
import 'package:biblioteca/features/goals/goal_ceremony_page.dart';
import 'package:biblioteca/features/goals/goal_widgets.dart';
import 'package:biblioteca/features/goals/goals_page.dart';
import 'package:biblioteca/features/goals/plan_widgets.dart';
import 'package:biblioteca/features/library/library_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/screens.dart';

void main() {
  final now = DateTime(2029, 12, 19, 10);

  Future<(Screens, List<int>)> open(WidgetTester t) async {
    final s = await Screens.open(t);
    final ids = [for (final b in s.store.snap.books) if (s.store.snap.statusOf(b) == BookStatus.notStarted) b.id];
    expect(ids.length, greaterThanOrEqualTo(5));
    return (s, ids);
  }

  Future<void> pick(WidgetTester t, Screens s, List<int> ids) async {
    t.widget<PlanListEditor>(find.byType(PlanListEditor)).onChanged(ids);
    await s.settle(t, 2);
  }

  testWidgets('o número marcado é uma base: sobe com a lista e volta a ela', (t) async {
    final (s, ids) = await open(t);
    final st = s.store;
    await t.runAsync(() async {
      await st.saveYearGoal(const YearGoal(year: 2030, books: 3));
      await st.setYearGoalList(2030, ids.take(5).toList());
      await st.reload();
      expect((st.yearGoal(2030)!.books, st.yearGoal(2030)!.base), (5, 3));
      await st.setYearGoalList(2030, ids.take(4).toList());
      await st.reload();
      expect(st.yearGoal(2030)!.books, 4);
      await st.setYearGoalList(2030, ids.take(2).toList());
      await st.reload();
      expect((st.yearGoal(2030)!.books, st.yearGoal(2030)!.base), (3, null), reason: 'nunca abaixo do que se marcou');

      // Um livro apagado da biblioteca não faz a meta subir quando outro entra.
      await st.setYearGoalList(2030, ids.take(3).toList());
      await st.deleteBook(ids[0]);
      await st.reload();
      await st.addToYearGoalList(2030, ids[3]);
      await st.reload();
      expect(st.yearGoal(2030)!.books, 3);

      // Um número novo, escolhido de propósito, passa a ser a base.
      await st.setYearGoalBooks(2030, 9);
      await st.reload();
      expect((st.yearGoal(2030)!.books, st.yearGoal(2030)!.base), (9, null));
    });
    await s.close(t);
  });

  testWidgets('salvar e continuar depois: volta no mesmo passo, com tudo, e os livros aparecem em Metas', (t) async {
    final (s, ids) = await open(t);
    await s.show(t, Builder(builder: (c) => Scaffold(body: Center(child: TextButton(onPressed: () => Navigator.push(c, MaterialPageRoute<void>(builder: (_) => GoalCeremonyPage(year: 2030, now: now))), child: const Text('abrir'))))));
    await t.tap(find.text('abrir'));
    await s.settle(t, 5);
    await t.tap(find.text('Planejar 2030').evaluate().isEmpty ? find.text('Escolher minha meta') : find.text('Planejar 2030'));
    await s.settle(t, 5);
    await t.tap(find.byTooltip('Mais um'));
    await t.pump(const Duration(milliseconds: 200));
    final marked = int.parse(t.widget<Text>(find.byWidgetPredicate((w) => w is Text && w.key is ValueKey<int>).last).data!);
    await t.tap(find.text('Continuar'));
    await s.settle(t, 5);
    await pick(t, s, ids.take(2).toList());
    await t.tap(find.text('Salvar e continuar depois'));
    await s.settle(t, 6);
    expect(find.text('abrir'), findsOneWidget, reason: 'saiu da cerimônia');
    expect(find.textContaining('ficou guardada'), findsOneWidget);
    await t.runAsync(s.store.reload);
    expect(s.store.yearGoal(2030), isNull, reason: 'nada foi selado');
    expect(parseIdList(s.store.setting(goalKey('list', 2030))), ids.take(2));
    expect((s.store.goalDraft(2030)!.books, s.store.goalDraft(2030)!.step), (marked, 2));

    // Um livro posto na lista por outra tela também está lá na volta.
    await t.runAsync(() async {
      await s.store.addToYearGoalList(2030, ids[2]);
      await s.store.reload();
    });
    await t.tap(find.text('abrir'));
    await s.settle(t, 5);
    expect(find.text('3 livros escolhidos de $marked', findRichText: true), findsOneWidget);

    // Fechar com o Voltar do aparelho também guarda.
    await pick(t, s, ids.take(4).toList());
    await t.binding.handlePopRoute(); // passo do número
    await s.settle(t, 4);
    await t.binding.handlePopRoute(); // o ano que termina
    await s.settle(t, 4);
    await t.binding.handlePopRoute();
    await s.settle(t, 5);
    await t.runAsync(s.store.reload);
    expect(parseIdList(s.store.setting(goalKey('list', 2030))), ids.take(4));

    await s.show(t, Scaffold(body: LibraryPage(now: now)));
    await t.ensureVisible(find.byKey(const ValueKey('metas'), skipOffstage: false));
    await s.settle(t, 2);
    await t.tap(find.byKey(const ValueKey('metas'), skipOffstage: false));
    await s.settle(t, 4);
    expect(find.text('Meta de 2030 por terminar'), findsOneWidget);
    expect(find.textContaining('4 livros escolhidos'), findsOneWidget);
    expect(find.text('Escolhidos para 2030', skipOffstage: false), findsOneWidget);
    expect(t.takeException(), isNull);
    await s.close(t);
  });

  testWidgets('descartar a meta por terminar, e desfazer', (t) async {
    final (s, ids) = await open(t);
    await t.runAsync(() async {
      await s.store.saveGoalDraft(const GoalDraft(year: 2030, step: 2, books: 40, pages: 500, hours: 10, langs: {'en': 1}, pagesOn: false, hoursOn: false, langOn: false, free: true, motto: 'devagar', days: ReadingDays({1, 2})), ids.take(3).toList());
      await s.store.reload();
    });
    final d = s.store.goalDraft(2030)!;
    expect((d.books, d.free, d.motto), (40, true, 'devagar'));
    expect(d.days.week, {1, 2});
    await s.show(t, GoalsPage(now: now));
    await t.scrollUntilVisible(find.text('Descartar'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.textContaining('meta de 40 livros'), findsOneWidget);
    await t.tap(find.text('Descartar'));
    await s.settle(t, 4);
    expect(s.store.goalDraft(2030), isNull);
    await t.tap(find.text('Desfazer'));
    await s.settle(t, 4);
    await t.runAsync(s.store.reload);
    expect(s.store.goalDraft(2030)!.books, 40);
    expect(parseIdList(s.store.setting(goalKey('list', 2030))), ids.take(3));
    await s.close(t);
  });

  testWidgets('ajustar uma meta selada e sair sem selar de novo não perde os livros que entraram', (t) async {
    final (s, ids) = await open(t);
    final sealed = DateTime(2029, 12, 1);
    await t.runAsync(() async {
      await s.store.saveYearGoal(YearGoal(year: 2030, books: 2, bookIds: ids.take(2).toList(), setAt: sealed, motto: 'clássicos'));
      await s.store.reload();
    });
    await s.show(t, Builder(builder: (c) => Scaffold(body: Center(child: TextButton(onPressed: () => Navigator.push(c, MaterialPageRoute<void>(builder: (_) => GoalCeremonyPage(year: 2030, editing: true, now: now))), child: const Text('abrir'))))));
    await t.tap(find.text('abrir'));
    await s.settle(t, 5);
    await t.tap(find.text('Continuar'));
    await s.settle(t, 5);
    await pick(t, s, ids.take(5).toList());
    await t.tap(find.byTooltip('Voltar'));
    await s.settle(t, 5);
    expect(find.textContaining('Você tinha marcado 2 e já escolheu 5 livros'), findsOneWidget);
    expect(t.widget<RepeatButton>(find.byWidgetPredicate((w) => w is RepeatButton && w.icon == Icons.remove)).onStep, isNull, reason: 'abaixo da lista não há o que marcar');
    await t.tap(find.byTooltip('Fechar'));
    await s.settle(t, 6);
    await t.runAsync(s.store.reload);
    final g = s.store.yearGoal(2030)!;
    expect((g.books, g.bookIds.length, g.motto, g.setAt), (5, 5, 'clássicos', sealed));
    await t.tap(find.text('Desfazer'));
    await s.settle(t, 4);
    await t.runAsync(s.store.reload);
    expect((s.store.yearGoal(2030)!.books, s.store.yearGoal(2030)!.bookIds.length), (2, 2));
    await s.close(t);
  });
}
