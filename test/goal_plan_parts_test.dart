// O plano em partes; o retrato só com os livros da meta; a releitura que entra numa meta.
import 'package:biblioteca/core/prefs.dart';
import 'package:biblioteca/core/widgets.dart';
import 'package:biblioteca/domain/goals.dart';
import 'package:biblioteca/domain/origins.dart';
import 'package:biblioteca/domain/reread.dart';
import 'package:biblioteca/domain/snapshot.dart';
import 'package:biblioteca/features/books/book_list_page.dart';
import 'package:biblioteca/features/goals/plan_page.dart';
import 'package:biblioteca/features/organize/ai_records_page.dart';
import 'package:biblioteca/features/stats/ratings_page.dart';
import 'package:biblioteca/features/stats/stats_origins.dart';
import 'package:biblioteca/features/stats/stats_themes.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'domain_rules_test.dart' show book, read;
import 'support/screens.dart';

void main() {
  test('países novos: os da meta de que nada se tinha lido antes daquele ano', () {
    final books = [for (final (i, c) in ['BR', 'AO', 'JP', 'FR'].indexed) book(i + 1, 'L$i').copyWith(originCountry: Value(c))];
    final s = Snapshot(books: books, reads: [
      read(1, 1, 'done', DateTime(2020), to: DateTime(2020, 2)),
      read(2, 2, 'done', DateTime(2027), to: DateTime(2027, 2)),
      read(3, 3, 'reading', DateTime(2026)),
    ]);
    expect(newCountries(s, books, 2027), {'AO', 'JP', 'FR'}, reason: 'lido dentro do ano da meta ainda é novo nela');
    expect(newCountries(s, books, 2028), {'JP', 'FR'});
  });

  testWidgets('cada parte com o seu; o que se abre no retrato são só os livros da meta', (t) async {
    final s = await Screens.open(t);
    final year = DateTime.now().year + 1;
    final ids = [for (final b in s.store.snap.waiting.take(3)) b.id];
    await t.runAsync(() async {
      await s.store.saveYearGoal(YearGoal(year: year, books: 3, bookIds: ids));
      await s.store.reload();
    });
    await s.show(t, ReadingPlanPage(year: year));
    // O PDF também está no alto, em qualquer parte do plano.
    for (final part in ['Livros', 'Hoje']) {
      await t.tap(find.text(part));
      await s.settle(t, 4);
      await t.tap(find.byTooltip('Compartilhar a meta em PDF'));
      await s.settle(t, 5);
      expect(find.text('Lista dos livros'), findsOneWidget);
      await t.tapAt(const Offset(20, 20));
      await s.settle(t, 5);
    }
    for (final x in ['Ajustar a meta', 'Editar a lista', 'Arrumar com IA', 'Meta em PDF']) {
      await t.scrollUntilVisible(find.text(x), 200, scrollable: find.byType(Scrollable).last);
    }
    await Scrollable.ensureVisible(t.element(find.text('Arrumar com IA')), alignment: .5);
    await s.settle(t, 2);
    await t.tap(find.text('Arrumar com IA'));
    await s.settle(t, 5);
    expect(t.widget<AiRecordsPage>(find.byType(AiRecordsPage)).scope!.ids, ids.toSet());
    await t.tap(find.byType(BackButton));
    await s.settle(t, 5);

    await t.tap(find.text('Retrato'));
    await s.settle(t, 5);
    final map = find.byType(WorldCard, skipOffstage: false), made = find.byType(RankingCard, skipOffstage: false);
    if (map.evaluate().isNotEmpty && made.evaluate().isNotEmpty) expect(t.getTopLeft(map).dy, lessThan(t.getTopLeft(made).dy), reason: 'o mapa vem primeiro');
    await t.scrollUntilVisible(find.byType(RankingCard), 200, scrollable: find.byType(Scrollable).last);
    await s.settle(t, 2);
    final card = t.widget<RankingCard>(find.byType(RankingCard));
    expect(card.only, 'na meta de $year');
    final row = find.descendant(of: find.byType(RankingCard), matching: find.byType(InkWell));
    await Scrollable.ensureVisible(t.element(row.at(0)), alignment: .5);
    await t.tap(row.at(0));
    await s.settle(t, 6);
    if (find.byType(BookListPage).evaluate().isNotEmpty) {
      expect(ids.toSet().containsAll(t.widget<BookListPage>(find.byType(BookListPage)).filter.only!), isTrue);
      expect(find.byType(CoverImage), findsWidgets);
    }
    expect(find.byType(WorldCard, skipOffstage: false).evaluate().isNotEmpty || find.byType(BookListPage).evaluate().isNotEmpty, isTrue);
    expect(t.takeException(), isNull);
    await s.close(t);
  });

  testWidgets('pretendo reler: dali mesmo o livro vai para a meta de um ano, e sai dela', (t) async {
    final s = await Screens.open(t);
    final year = DateTime.now().year + 1;
    final id = s.store.snap.books.firstWhere(s.store.snap.wasRead).id;
    await s.show(t, Scaffold(body: Center(child: RereadChoice(id))));
    expect(find.text('Pôr na meta de um ano'), findsNothing);
    await t.runAsync(() => s.store.setReread(id, Reread.again));
    await s.settle(t, 6);
    await t.tap(find.text('Pôr na meta de um ano'));
    await s.settle(t, 5);
    expect(find.text('Reler na meta de que ano?'), findsOneWidget);
    await t.tap(find.text('$year'));
    await s.settle(t, 20);
    expect(plannedYears(s.store.snap.settings, id), contains(year));
    expect(find.text('Na meta de $year'), findsOneWidget);
    await t.tap(find.text('$year'));
    await s.settle(t, 20);
    expect(plannedYears(s.store.snap.settings, id), isNot(contains(year)));
    await t.pump(const Duration(seconds: 8));
    await s.close(t);
  });
}
