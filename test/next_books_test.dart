// Os próximos livros são os da meta; sem nenhum nela, os das estantes ainda não lidos.
// E a guia Acervo, com as contas que ela mostra.
import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/core/prefs.dart';
import 'package:biblioteca/core/widgets.dart';
import 'package:biblioteca/domain/goal_books.dart';
import 'package:biblioteca/domain/goals.dart';
import 'package:biblioteca/domain/possession.dart';
import 'package:biblioteca/domain/reading_plan.dart';
import 'package:biblioteca/domain/shelf_stats.dart';
import 'package:biblioteca/domain/snapshot.dart';
import 'package:biblioteca/features/books/book_list_page.dart';
import 'package:biblioteca/features/books/random_draw_page.dart';
import 'package:biblioteca/features/home/home_books.dart';
import 'package:biblioteca/features/home/home_numbers.dart';
import 'package:biblioteca/features/home/home_page.dart';
import 'package:biblioteca/features/shell/main_shell.dart';
import 'package:biblioteca/features/stats/fill_origins.dart';
import 'package:biblioteca/features/shelves/shelves_page.dart';
import 'package:biblioteca/features/shelves/spines.dart' show SpineStrip;
import 'package:biblioteca/features/stats/holdings_page.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'domain_rules_test.dart' show book, read;
import 'support/screens.dart';

void main() {
  final now = DateTime(2026, 12, 27, 20);

  testWidgets('próximos livros: a meta do ano, depois a do ano que vem, depois as estantes', (t) async {
    final s = await Screens.open(t);
    final free = [for (final b in s.store.snap.waiting) b.id];
    expect(free.length, greaterThan(4));
    Future<void> goal(int year, List<int> ids) async {
      await t.runAsync(() async {
        await s.store.saveYearGoal(YearGoal(year: year, books: 54, bookIds: ids));
        await s.store.reload();
      });
    }

    List<int> next() => [for (final b in nextBooks(s.store, now).books) b.id];
    await goal(2026, []);
    await goal(2027, []);
    expect(nextBooks(s.store, now).year, isNull);
    expect(next().toSet(), free.toSet(), reason: 'sem meta, vale o que está por ler');

    await goal(2027, [free[3]]);
    await goal(2026, [free[2], free[0]]);
    expect(nextBooks(s.store, now).year, 2026);
    expect(next(), [free[2], free[0]], reason: 'só os da meta, na ordem dela');
    expect([for (final c in drawPools(s.store, now)) if (c.label == 'Da meta') c.books.length], [2]);

    // Um deles não está com a pessoa: continua sendo da meta, no fim da fila.
    await t.runAsync(() => s.store.setPossession([free[2]], print: false, digital: const Value(null)));
    await s.settle(t, 6);
    expect(next(), [free[0], free[2]]);

    await s.show(t, Scaffold(body: ListView(children: [YearCard(now: now)])));
    expect(find.text('Meta de 2026'), findsOneWidget);
    expect(find.descendant(of: find.byType(GoalStrip), matching: find.text('Próximos livros')), findsOneWidget);

    await t.runAsync(() async {
      for (final id in [free[2], free[0]]) {
        await s.store.setStatus(id, BookStatus.reading, now: DateTime(2026, 12, 20));
      }
    });
    await s.settle(t, 6);
    expect(next(), [free[3]]);
    expect(nextBooks(s.store, now).year, 2027);
    // Mas o cartão da meta de 2026 é só dela, mesmo com todos lidos.
    void only(List<int> front) {
      final tags = [for (final w in t.widgetList<CoverFlight>(find.descendant(of: find.byType(GoalStrip), matching: find.byType(CoverFlight, skipOffstage: false), skipOffstage: false))) w.tag];
      expect([for (final x in tags) if (x case ('próximo', final int id)) id], front);
      expect(tags, isNot(contains(('próximo', free[3]))));
    }

    only([free[2], free[0]]);
    await t.runAsync(() async {
      for (final id in [free[2], free[0]]) {
        await s.store.setStatus(id, BookStatus.done, now: DateTime(2026, 12, 22));
      }
    });
    await s.settle(t, 6);
    only([]);
    final all = goalSections(s.store.snap, buildPlan(s.store.snap, s.store.yearGoal(2026, now: now)!, now)).expand((x) => x.books).length;
    expect(find.text('Lidos na meta'), findsOneWidget);
    expect(find.text('Ver os $all'), findsOneWidget);
    expect(find.textContaining('2027'), findsNothing);
    await s.close(t);
  });

  testWidgets('a meta no Início: lendo, por ler e, no fim, os lidos; sem meta, some', (t) async {
    final s = await Screens.open(t);
    final today = DateTime.now(), free = [for (final b in s.store.snap.waiting) b.id];
    await t.runAsync(() async {
      await s.store.saveYearGoal(YearGoal(year: today.year, books: 40, bookIds: free.take(4).toList()));
      await s.store.reload();
    });
    final plan = buildPlan(s.store.snap, s.store.yearGoal(today.year)!, today);
    final read = goalRead(s.store.snap, plan);
    expect(read.length, greaterThan(1));
    await s.show(t, Scaffold(body: ListView(children: [YearCard(now: today)])));
    final open = [for (final e in plan.entries) if (e.state == EntryState.reading) e.book.id];
    final seen = <(String, int)>[];
    for (var i = 0; i < 14; i++) {
      for (final w in t.widgetList<CoverFlight>(find.descendant(of: find.byType(GoalStrip), matching: find.byType(CoverFlight)))) {
        if (!seen.contains(w.tag)) seen.add(w.tag as (String, int));
      }
      await t.drag(find.byType(GoalStrip), const Offset(-200, 0));
      await s.settle(t, 2);
    }
    expect(seen, [
      for (final id in open) ('próximo', id),
      for (final id in free.take(4)) ('próximo', id),
      for (final b in read) ('lido', b.id),
    ]);

    await t.runAsync(() async {
      await s.store.removeYearGoal(today.year);
      await s.store.reload();
    });
    await s.show(t, const Scaffold(body: HomePage()));
    expect(find.byType(YearCard, skipOffstage: false), findsNothing);
    expect(find.byType(GoalStrip, skipOffstage: false), findsNothing);
    await s.close(t);
  });

  test('o acervo: situações, tamanhos, e chegadas', () {
    BookRow b(int id, int pages, {DateTime? got, int? written, String? digital, DateTime? digitalAt}) => book(id, 'L$id', pages: pages)
        .copyWith(acquisition: 'owned', acquiredAt: Value(got), originalYear: Value(written), digital: Value(digital), digitalAt: Value(digitalAt));
    final books = [
      b(1, 100, got: DateTime(2023, 3), written: -400),
      b(2, 280, got: DateTime(2025, 5), written: 1900),
      b(3, 900, got: DateTime(2025, 7), digital: 'kindle', digitalAt: DateTime(2023, 1)),
      b(4, 160),
    ];
    final s = Snapshot(books: books, reads: [
      read(1, 2, 'done', DateTime(2025, 6), to: DateTime(2025, 6, 9), page: 280),
      read(2, 2, 'done', DateTime(2026, 6), to: DateTime(2026, 6, 9), page: 280),
      read(3, 3, 'reading', DateTime(2026, 6)),
    ]);
    expect([for (final x in books) ShelfState.of(s, x)], [ShelfState.waiting, ShelfState.read, ShelfState.reading, ShelfState.waiting]);
    expect([for (final x in shelfSizes(s, books)) (x.name, x.books.length, x.read)],
        [('Até 150 páginas', 1, 0), ('De 151 a 300', 2, 1), ('Mais de 800', 1, 0)]);
    expect([for (final x in shelfArrivals(s, books, Holdings.all)) (x.year, x.came, x.read)], [(2023, 2, 0), (2024, 0, 0), (2025, 1, 1)]);
    expect([for (final x in shelfArrivals(s, books, Holdings.print)) (x.year, x.came)], [(2023, 1), (2024, 0), (2025, 2)]);
  });

  testWidgets('a guia Acervo: escolher uma situação, e completar as origens dos livros', (t) async {
    final s = await Screens.open(t);
    await s.show(t, const MainShell());
    await t.tap(find.text('Acervo'));
    await s.settle(t, 5);
    expect(find.byType(HoldingsPage), findsOneWidget);
    expect(find.byTooltip('Adicionar um livro'), findsOneWidget);
    final page = find.descendant(of: find.byType(HoldingsPage), matching: find.byType(Scrollable)).first;
    // Por escrito, sem estante desenhada; tocar abre a lista.
    expect(find.descendant(of: find.byType(HoldingsPage), matching: find.byType(SpineStrip)), findsNothing);
    final waiting = s.store.snap.books.where((b) => isOwned(b) && ShelfState.of(s.store.snap, b) == ShelfState.waiting).length;
    expect(waiting, greaterThan(0));
    await t.tap(find.text('por ler'));
    await s.settle(t, 6);
    expect(find.byType(BookListPage), findsOneWidget);
    await t.tap(find.byType(BackButton));
    await s.settle(t, 5);
    expect(find.text('Onde está…?'), findsOneWidget);
    // As estantes a um toque, à vista, logo abaixo da busca.
    final shelves = find.text('Ver suas estantes');
    await t.scrollUntilVisible(shelves, 200, scrollable: page);
    await Scrollable.ensureVisible(t.element(shelves), alignment: .5);
    await s.settle(t, 2);
    await t.tap(shelves);
    await s.settle(t, 6);
    expect(find.byType(ShelvesPage), findsOneWidget);
    await t.tap(find.byType(BackButton));
    await s.settle(t, 5);
    // Livro digital não tem lugar na estante.
    await t.tap(find.text('Digital'));
    await s.settle(t, 4);
    expect(find.text('Onde está…?'), findsNothing);
    await t.tap(find.text('Todos'));
    await s.settle(t, 4);
    final fill = find.textContaining('sem país ou ano');
    await t.scrollUntilVisible(fill, 300, scrollable: page);
    await Scrollable.ensureVisible(t.element(fill), alignment: .5);
    await s.settle(t, 2);
    await t.tap(fill);
    await s.settle(t, 8);
    expect(find.byType(FillOrigins), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.tap(find.byType(BackButton));
    await s.settle(t, 5);
    expect(find.byType(HoldingsPage), findsOneWidget, reason: 'volta ao Acervo, onde estava');
    await s.close(t);
  });
}
