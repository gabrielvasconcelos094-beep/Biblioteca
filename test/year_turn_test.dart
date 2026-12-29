// Na tela: a virada do ano, a meta seguinte sempre aberta, o fim de um ano em que a
// meta já não cabe, e uma aba de cima por vez na biblioteca.
import 'package:biblioteca/core/prefs.dart';
import 'package:biblioteca/core/widgets.dart';
import 'package:biblioteca/domain/goals.dart';
import 'package:biblioteca/domain/reading_plan.dart';
import 'package:biblioteca/domain/snapshot.dart';
import 'package:biblioteca/domain/stats.dart' show booksDoneInYear;
import 'package:biblioteca/features/goals/goal_cards.dart';
import 'package:biblioteca/features/goals/goals_page.dart';
import 'package:biblioteca/features/home/home_invites.dart';
import 'package:biblioteca/features/home/home_page.dart';
import 'package:biblioteca/features/home/home_rewind.dart';
import 'package:biblioteca/features/library/library_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/screens.dart';

void main() {
  final chips = find.byWidgetPredicate((w) => w is FilterChip && (w.label is CountLabel || w.key == const ValueKey('metas')));
  List<String> on(WidgetTester t) => [
        for (final c in t.widgetList<FilterChip>(chips))
          if (c.selected) c.label is CountLabel ? (c.label as CountLabel).name : 'Metas',
      ];

  testWidgets('biblioteca: escolher uma aba de cima solta a anterior; tocar de novo solta a própria', (t) async {
    final s = await Screens.open(t);
    await s.show(t, const Scaffold(body: LibraryPage()));
    Future<void> tap(String name) async {
      final f = name == 'Metas'
          ? find.byKey(const ValueKey('metas'), skipOffstage: false)
          : find.byWidgetPredicate((w) => w is FilterChip && w.label is CountLabel && (w.label as CountLabel).name == name, skipOffstage: false);
      await t.ensureVisible(f);
      await s.settle(t, 2);
      await t.tap(f);
      await s.settle(t, 4);
    }

    for (final name in ['Lendo', 'Lido', 'Quero ler', 'Metas', 'Lendo']) {
      await tap(name);
      expect(on(t), [name]);
    }
    await tap('Lendo');
    expect(on(t), isEmpty);
    await s.close(t);
  });

  testWidgets('metas: em qualquer mês dá para preparar o ano seguinte', (t) async {
    final s = await Screens.open(t);
    await t.runAsync(() async {
      await s.store.saveYearGoal(const YearGoal(year: 2030, books: 12));
      await s.store.reload();
    });
    for (final (month, title) in [(2, 'Já pensando em 2031?'), (11, '2031 está chegando')]) {
      await s.show(t, GoalsPage(now: DateTime(2030, month, 10, 12)));
      await t.scrollUntilVisible(find.text('Planejar 2031'), 200, scrollable: find.byType(Scrollable).first);
      expect(find.text(title), findsOneWidget);
    }
    await s.close(t);
  });

  testWidgets('virada: em 31 de dezembro vale um ano; em 1º de janeiro, o preparado, sem os que sobraram', (t) async {
    final s = await Screens.open(t);
    late List<int> ids;
    await t.runAsync(() async {
      ids = [for (final b in s.store.snap.books) if (s.store.snap.statusOf(b) == BookStatus.notStarted) b.id].take(5).toList();
      await s.store.saveYearGoal(YearGoal(year: 2030, books: 3, bookIds: ids.take(3).toList(), setAt: DateTime(2030)));
      await s.store.setStatus(ids[0], BookStatus.reading, now: DateTime(2030, 11, 2, 20));
      await s.store.setStatus(ids[0], BookStatus.done, now: DateTime(2030, 12, 20, 20));
      await s.store.saveYearGoal(YearGoal(year: 2031, books: 2, bookIds: ids.skip(3).toList(), setAt: DateTime(2030, 12, 28)));
      await s.store.reload();
    });
    final list = find.byType(Scrollable).first;

    await s.show(t, Scaffold(body: HomePage(now: DateTime(2030, 12, 31, 23, 50))));
    expect(find.byType(RewindInvite), findsOneWidget);
    expect(find.text('O seu 2030'), findsOneWidget);
    expect(find.byType(GoalPromptCard), findsNothing, reason: '2031 já está pronto');

    await s.show(t, Scaffold(body: HomePage(now: DateTime(2031, 1, 1, 0, 10))));
    expect(find.text('O seu 2030'), findsOneWidget);
    await t.scrollUntilVisible(find.textContaining(' de 2 livros', findRichText: true), 200, scrollable: list);

    final now = DateTime(2031, 1, 1, 0, 10);
    final plan = buildPlan(s.store.snap, s.store.yearGoal(2031, now: now)!, now);
    expect(([for (final e in plan.entries) e.book.id], plan.booksDone, plan.aheadDays).toString(), (ids.skip(3).toList(), 0, 0).toString());

    // 2030 fica no histórico, e 2032 já pode ser preparado.
    await s.show(t, GoalsPage(now: now));
    expect(find.text('Meta de 2031'), findsOneWidget);
    await t.scrollUntilVisible(find.text('Planejar 2032'), 200, scrollable: list);
    await t.scrollUntilVisible(find.textContaining('1 de 3 livros'), 200, scrollable: list);
    await s.close(t);
  });

  testWidgets('fim do ano com a meta longe: diz com quantos o ano fecha, e não centenas de páginas por dia', (t) async {
    final s = await Screens.open(t);
    final now = DateTime(2030, 12, 27, 12);
    await t.runAsync(() async {
      await s.store.saveYearGoal(YearGoal(year: 2030, books: 54, setAt: DateTime(2030)));
      await s.store.reload();
    });
    final plan = buildPlan(s.store.snap, s.store.yearGoal(2030, now: now)!, now, pagesPerHour: s.store.pagesPerHour);
    expect(plan.outOfReach, isTrue);
    await s.show(t, Scaffold(body: SingleChildScrollView(child: GoalCards(year: 2030, plan: plan, now: now, books: 0, onBooks: () {}))));
    expect(find.textContaining('5 dias até o fim do ano', findRichText: true), findsOneWidget);
    expect(find.textContaining('Faltam 54 livros para a meta.'), findsOneWidget);
    expect(find.textContaining('No começo eram'), findsNothing);

    // Em março, a mesma meta ainda é um ritmo, e não um aviso.
    final mar = DateTime(2030, 3, 1, 12);
    expect(buildPlan(s.store.snap, s.store.yearGoal(2030, now: mar)!, mar, pagesPerHour: s.store.pagesPerHour).outOfReach, isFalse);
    await s.close(t);
  });

  testWidgets('a meta que sobe depois da festa volta a ter festa', (t) async {
    final s = await Screens.open(t);
    await t.runAsync(() async {
      final id = s.ids['Dom Casmurro']!;
      await s.store.addPastRead(id, finishedAt: DateTime(2030, 5, 9, 12));
      await s.store.saveYearGoal(const YearGoal(year: 2030, books: 1));
      await s.store.reload();
      final now = DateTime(2030, 5, 9, 13);
      bool party() => shouldCelebrateYearGoal(s.store.snap, s.store.snap.settings, now);
      expect(party(), isTrue);
      await s.store.markYearGoalCelebrated(2030);
      await s.store.reload();
      expect(party(), isFalse);
      await s.store.setYearGoalBooks(2030, 2);
      await s.store.addPastRead(id, finishedAt: DateTime(2030, 6, 9, 12));
      await s.store.reload();
      expect(party(), isTrue);
    });
    await s.close(t);
  });

  testWidgets('o último livro de dezembro, registrado em janeiro, dá a festa da meta do ano dele', (t) async {
    final s = await Screens.open(t);
    final last = DateTime.now().year - 1;
    await t.runAsync(() async {
      await s.store.addPastRead(s.ids['Dom Casmurro']!, finishedAt: DateTime(last, 12, 30, 12));
      await s.store.reload();
      await s.store.saveYearGoal(YearGoal(year: last, books: booksDoneInYear(s.store.snap, last)));
      await s.store.reload();
    });
    await s.show(
      t,
      Scaffold(body: Builder(builder: (context) => TextButton(onPressed: () => maybeCelebrateYearGoal(context, year: last), child: const Text('registrar')))),
    );
    await t.tap(find.text('registrar'));
    await s.settle(t, 6);
    expect(find.text('Você atingiu sua meta anual!'), findsOneWidget);
    expect(find.textContaining('em $last.'), findsOneWidget);
    expect(find.textContaining('restante do ano'), findsNothing);
    await t.tap(find.text('Continuar'));
    await s.settle(t, 6);
    await t.tap(find.text('registrar'));
    await s.settle(t, 6);
    expect(find.text('Você atingiu sua meta anual!'), findsNothing, reason: 'uma vez só');
    await s.close(t);
  });
}
