// A guia Metas da biblioteca: anos, números do plano e os livros de cada meta.
import 'package:biblioteca/core/prefs.dart';
import 'package:biblioteca/core/widgets.dart';
import 'package:biblioteca/domain/goal_books.dart';
import 'package:biblioteca/domain/goals.dart';
import 'package:biblioteca/domain/library_query.dart';
import 'package:biblioteca/domain/possession.dart';
import 'package:biblioteca/domain/reading_plan.dart';
import 'package:biblioteca/domain/reread.dart';
import 'package:biblioteca/domain/snapshot.dart';
import 'package:biblioteca/features/goals/goal_cards.dart';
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
  final metas = find.byKey(const ValueKey('metas'), skipOffstage: false);
  Finder status(String name) => find.byWidgetPredicate((w) => w is FilterChip && w.label is CountLabel && (w.label as CountLabel).name == name, skipOffstage: false);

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
    await t.ensureVisible(metas);
    await s.settle(t, 2);
    return (s, ids);
  }

  testWidgets('Metas abre no ano de agora, com o ritmo ideal, o gráfico e os livros; as situações continuam', (t) async {
    final (s, ids) = await open(t);
    await t.tap(metas);
    await s.settle(t, 4);
    expect(t.widget<FilterChip>(year(2030)).selected, isTrue);
    expect(status('Lendo'), findsOneWidget);
    expect(find.byKey(const ValueKey('ano 2029')), findsNothing, reason: 'uma faixa de anos por vez');
    // Só para olhar: o ritmo ideal e o gráfico. O resto está no plano completo.
    for (final x in [IdealPace, PlanChart]) {
      expect(find.byType(x, skipOffstage: false), findsOneWidget);
    }
    for (final x in [PlanToday, PlanYear, ForecastCard]) {
      expect(find.byType(x, skipOffstage: false), findsNothing);
    }
    final plan = buildPlan(s.store.snap, s.store.yearGoal(2030, now: now)!, now, pagesPerHour: s.store.goalSpeed);
    expect(find.textContaining('${plan.neededPerDay} página', findRichText: true), findsWidgets);
    await t.tap(find.text('Ir aos 2 livros'));
    await s.settle(t, 8);
    expect(find.byType(BookCell), findsNWidgets(2));
    expect(find.text('Para ler em 2030'), findsOneWidget);
    expect(find.textContaining('em leitura, ocupa uma vaga da meta'), findsOneWidget, reason: 'um livro da biblioteca de exemplo está aberto fora da lista');
    expect(find.text(s.store.snap.book(ids[3])!.title), findsWidgets);

    // Tocar numa situação volta aos livros.
    await t.ensureVisible(status('Lendo'));
    await s.settle(t, 2);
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
    // O que faltou vem em cima; o que se leu fica no fim, com o selo.
    expect(find.text('Ficaram sem ler'), findsOneWidget);
    expect(find.text(s.store.snap.book(ids[1])!.title), findsWidgets);
    await t.scrollUntilVisible(find.text('Lidos em 2029'), 200, scrollable: find.byType(Scrollable).first);
    await s.settle(t, 2);
    expect(find.byIcon(Icons.check_rounded), findsWidgets);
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
    expect([for (final x in past) x.title], ['Ficaram sem ler', 'Lidos em 2029']);
    expect([for (final b in past[1].books) b.id], [s.ids['Dom Casmurro'], ids[0]], reason: 'o mais recente primeiro');
    expect([for (final b in past[0].books) b.id], [ids[1], ids[2]]);
    // Escolhido para uma meta e ainda não aberto é "Quero ler"; o largado, não.
    expect(snap.statusOf(snap.book(ids[1])!), BookStatus.wishlist);
    expect(snap.book(ids[1])!.wishlist, isFalse, reason: 'nada foi gravado no livro');
    expect(goalYearToOpen(const [], 2030), 2030);
    expect(goalYearToOpen(const [2031, 2029], 2030), 2031);
    expect(goalYearToOpen(const [2029, 2027], 2030), 2029);
    await s.close(t);
  });

  testWidgets('as guias em ordem: Lido, Lendo, Quero ler, Metas e, no fim, Na estante, Pretendo reler e Nunca mais', (t) async {
    final (s, _) = await open(t, goals: false);
    final done = [for (final b in s.store.snap.books) if (s.store.snap.wasRead(b)) b.id];
    await t.runAsync(() async {
      await s.store.setReread(done[0], Reread.again);
      await s.store.setReread(done[1], Reread.never);
    });
    await s.settle(t, 4);
    final names = [
      for (final o in const LibraryQuery(ownedFirst: true).options(Facet.status, s.store.snap, s.store.snap.books)) o.label,
    ];
    expect(names.take(3), ['Lido', 'Lendo', 'Quero ler']);
    expect(names.skip(names.length - 3), ['Na estante', 'Pretendo reler', 'Nunca mais']);
    expect(names, isNot(contains('Não iniciado')));
    double x(Finder f) => t.getTopLeft(f).dx;
    expect(x(status('Lido')), lessThan(x(status('Lendo'))));
    expect(x(status('Lendo')), lessThan(x(status('Quero ler'))));
        expect(x(status('Quero ler')), lessThan(x(metas)));

    // "Na estante" traz tudo o que se tem em papel, lido ou não.
    await t.ensureVisible(status('Na estante'));
    await s.settle(t, 2);
    final snap = s.store.snap;
    final own = [for (final b in snap.books) if (hasPrint(b)) b];
    expect(own.where(snap.wasRead), isNotEmpty);
    expect(own.where((b) => !snap.wasRead(b)), isNotEmpty);
    expect(find.descendant(of: status('Na estante'), matching: find.textContaining('${own.length}', findRichText: true)), findsWidgets);
    await t.tap(status('Na estante'));
    await s.settle(t, 4);
    expect(find.text('${own.length} livros'), findsOneWidget);
    expect(find.textContaining('para “Quero ler”'), findsNothing);
    final picked = {Facet.status: {kShelfKey}};
    expect({for (final b in LibraryQuery(picked: picked, ownedFirst: true).run(snap, snap.books)) b.id}, {for (final b in own) b.id});
    LibraryQuery.togglePicked(picked, Facet.readYear, '2026');
    expect(picked[Facet.status] ?? const <String>{}, isEmpty, reason: 'o ano solta a guia');

    // Sem anos: Todos de saída, e dali só os lidos ou só os não lidos.
    expect(find.byWidgetPredicate((w) => w is FilterChip && '${w.key}'.contains('ano '), skipOffstage: false), findsNothing);
    Finder part(String k) => find.byKey(ValueKey('estante $k'), skipOffstage: false);
    expect(t.widget<FilterChip>(part('all')).selected, isTrue);
    for (final (k, want) in [('read', own.where(snap.wasRead).length), ('unread', own.where((b) => !snap.wasRead(b)).length), ('all', own.length)]) {
      await t.ensureVisible(part(k));
      await s.settle(t, 2);
      await t.tap(part(k));
      await s.settle(t, 3);
      expect(find.text(want == 1 ? '1 livro' : '$want livros'), findsOneWidget, reason: k);
    }

    // As de releitura, no fim, trazem só o que se marcou.
    for (final (name, id) in [('Pretendo reler', done[0]), ('Nunca mais', done[1])]) {
      await t.ensureVisible(status(name));
      await s.settle(t, 2);
      await t.tap(status(name));
      await s.settle(t, 4);
      expect(find.text('1 livro'), findsOneWidget);
      expect(find.text(snap.book(id)!.title), findsWidgets);
    }

    // "Por começar" passa tudo para "Quero ler" de uma vez, e dá para voltar atrás.
    await t.ensureVisible(status('Por começar'));
    await s.settle(t, 2);
    await t.tap(status('Por começar'));
    await s.settle(t, 4);
    List<int> loose() => [for (final b in s.store.snap.books) if (s.store.snap.statusOf(b) == BookStatus.notStarted) b.id];
    final before = loose();
    expect(before, isNotEmpty);
    await t.tap(find.textContaining('para “Quero ler”'));
    await s.settle(t, 8);
    expect(loose(), isEmpty);
    expect(status('Por começar'), findsOneWidget, reason: 'vazia, a guia aberta mantém o nome');
    await t.tap(find.text('Desfazer'));
    await s.settle(t, 8);
    expect(loose(), before);
    expect(t.takeException(), isNull);
    await s.close(t);
  });

  testWidgets('na ordem de leitura, Na estante é uma fila só: os anos não a partem', (t) async {
    final (s, _) = await open(t);
    await t.runAsync(() => s.store.setLibrarySort('read:desc'));
    await s.settle(t, 3);
    final years = find.textContaining(RegExp(r'^(20\d\d|Ainda não lidos)$'));
    await t.ensureVisible(status('Na estante'));
    await s.settle(t, 2);
    await t.tap(status('Na estante'));
    await s.settle(t, 4);
    for (var i = 0; i < 6; i++) {
      expect(years, findsNothing);
      await t.drag(find.byType(CustomScrollView).first, const Offset(0, -400));
      await s.settle(t, 2);
    }
    await s.close(t);
  });

  testWidgets('segurar uma guia e arrastar muda a ordem, que fica; dá para voltar à original', (t) async {
    final (s, _) = await open(t);
    double x(String n) => t.getTopLeft(status(n)).dx;
    await t.ensureVisible(status('Lido'));
    await s.settle(t, 2);
    final g = await t.startGesture(t.getCenter(status('Lido')));
    await t.pump(const Duration(milliseconds: 700));
    final way = t.getCenter(status('Lendo')).dx - t.getCenter(status('Lido')).dx + 40;
    for (var i = 0; i < 10; i++) {
      await g.moveBy(Offset(way / 10, 0));
      await t.pump(const Duration(milliseconds: 40));
    }
    await g.up();
    await s.settle(t, 8);
    expect(s.store.libraryTabOrder.take(3), ['reading', 'done', 'wishlist']);
    expect(x('Lendo'), lessThan(x('Lido')));
    expect(t.widget<FilterChip>(status('Lido')).selected, isFalse, reason: 'arrastar não escolhe');
    await t.tap(find.byTooltip('Ordem e aparência'));
    await s.settle(t, 5);
    final back = find.text('Voltar as guias à ordem original');
    await t.ensureVisible(back);
    await t.tap(back);
    await s.settle(t, 5);
    expect(s.store.libraryTabOrder, kLibraryTabs);
    await s.close(t);
  });

  test('a ordem das guias: a guardada, com as novas no lugar delas; mover conta só as que se veem', () {
    expect(libraryTabs(null), kLibraryTabs);
    expect(libraryTabs('reading,done,sumiu').take(4), ['reading', 'wishlist', 'goals', 'paused']);
    expect(libraryTabs('reading,done,sumiu').toSet(), kLibraryTabs.toSet());
    // 'paused' está escondida entre as metas e "Abandonado".
    const seen = ['done', 'reading', 'goals', 'gaveUp'];
    expect(moveTab(kLibraryTabs, seen, 3, 0).take(3), ['gaveUp', 'done', 'reading']);
    expect(moveTab(kLibraryTabs, seen, 0, 3).where(seen.contains), ['reading', 'goals', 'gaveUp', 'done']);
    expect(moveTab(kLibraryTabs, seen, 0, 3).length, kLibraryTabs.length);
  });
}
