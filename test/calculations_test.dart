// Os números do app refeitos por outro caminho: o que a tela diz tem de ser o que as
// leituras registradas somam. Livros e datas inventados.
import 'dart:math';

import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/data/book_repository.dart';
import 'package:biblioteca/data/library_store.dart';
import 'package:biblioteca/core/prefs.dart';
import 'package:biblioteca/domain/goals.dart';
import 'package:biblioteca/domain/insights.dart';
import 'package:biblioteca/domain/reading_calendar.dart';
import 'package:biblioteca/domain/reading_plan.dart';
import 'package:biblioteca/domain/snapshot.dart';
import 'package:biblioteca/domain/stats.dart';
import 'package:biblioteca/features/goals/goal_ceremony_page.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/screens.dart';

void main() {
  late AppDatabase db;
  late LibraryStore store;
  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    store = LibraryStore(db);
    await store.reload();
  });
  tearDown(() async {
    store.dispose();
    await db.close();
  });
  Future<int> book(String t, int? pages, {String? lang}) => BookRepository(db)
      .insert(BookDraft(isbn13: null, title: t, authors: const ['A'], pageCount: pages, languageCode: lang, status: MetadataStatus.manual));
  final dec = DateTime(2026, 12, 20, 10), mar1 = DateTime(2027, 3, 1, 10);

  group('meta: as páginas são as dos livros', () {
    test('com todos os livros escolhidos, a média não entra na conta', () async {
      // Quem só leu livros de 100 páginas escolhe dois bem maiores.
      for (var i = 0; i < 3; i++) {
        await store.setStatus(await book('Lido $i', 100), BookStatus.done, now: DateTime(2026, 5, 1 + i));
      }
      final a = await book('A', 900), b = await book('B', 925);
      await store.reload();
      final p = planFor(store.snap, 2, 2027, 40, const ReadingDays(), dec, [a, b]);
      expect((p.totalPages, p.pagesPerDay, p.totalHours), (1825, 5, 46));
      // As três contas da cerimônia dizem o mesmo.
      final sum = summarizeSelection(store.snap, [a, b], 2, 2027, 40, const ReadingDays(), dec);
      expect((sum.pages, sum.perDay), (1825, 5));
      expect(buildPlan(store.snap, YearGoal(year: 2027, books: 2, bookIds: [a, b]), dec).neededPerDay, 5);
      // Uma vaga sem livro, e só ela, conta com a média.
      expect(planFor(store.snap, 3, 2027, 40, const ReadingDays(), dec, [a, b]).totalPages, 1925);
    });

    test('a média vem dos lidos; sem eles, dos cadastrados; só sem nenhum é um chute', () async {
      expect(averageOf(store.snap), (pages: 250, basis: AverageBasis.guess));
      final a = await book('A', 500);
      await book('B', 700);
      await book('C', null);
      await store.reload();
      expect(averageOf(store.snap), (pages: 600, basis: AverageBasis.registered));
      await store.setStatus(a, BookStatus.done, now: DateTime(2026, 5, 1));
      await store.reload();
      expect(averageOf(store.snap), (pages: 500, basis: AverageBasis.read));
    });

    test('o livro que se está lendo fora da lista ocupa a vaga com o tamanho dele', () async {
      await store.setStatus(await book('Lido', 200), BookStatus.done, now: DateTime(2026, 5, 1));
      final big = await book('Enorme', 1000);
      await store.setStatus(big, BookStatus.reading, now: DateTime(2027, 1, 5));
      await store.setCurrentPage(big, 300, now: DateTime(2027, 2, 1));
      await store.reload();
      var p = buildPlan(store.snap, const YearGoal(year: 2027, books: 2), mar1);
      expect((p.emptySlots, p.taken.single.pages, p.taken.single.read), (1, 1000, 300));
      expect((p.totalPages, p.readPages, p.remainingPages), (1200, 300, 900));
      expect(p.booksBy(2), 0, reason: '612 páginas até dezembro não terminam o livro');
      expect(p.booksBy(3), 2);
      await store.setStatus(big, BookStatus.done, now: DateTime(2027, 2, 20));
      await store.reload();
      p = buildPlan(store.snap, const YearGoal(year: 2027, books: 2), mar1);
      expect((p.totalPages, p.readPages, p.taken.length), (1600, 1000, 0), reason: 'a vaga vazia segue a média nova, 600');
    });

    test('ano correndo: o que falta é de hoje em diante, e o do ano inteiro soma o já lido', () async {
      final a = await book('A', 400), b = await book('B', 600);
      await store.setCurrentPage(a, 100, now: DateTime(2027, 2, 1));
      await store.reload();
      final x = summarizeSelection(store.snap, [a, b], 2, 2027, 40, const ReadingDays(), mar1);
      expect((x.pages, x.yearPages, x.perDay), (900, 1000, (900 / 306).ceil()));
    });

    testWidgets('a tela da meta mostra a conta com os livros da lista', (t) async {
      final s = await Screens.open(t);
      final y = DateTime.now().year + 1, now = DateTime(y - 1, 12, 20, 10);
      late List<int> ids;
      await t.runAsync(() async {
        ids = [for (final n in [1100, 1455]) await BookRepository(s.db).insert(BookDraft(isbn13: null, title: 'T$n', authors: const ['A'], pageCount: n, status: MetadataStatus.manual))];
        await s.store.saveYearGoal(YearGoal(year: y, books: 2, bookIds: ids));
        await s.store.reload();
      });
      await s.show(t, GoalCeremonyPage(year: y, editing: true, now: now));
      final page = find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first;
      final n = (2555 / daysBetween(DateTime(y), DateTime(y + 1))).ceil();
      await t.scrollUntilVisible(find.textContaining('$n páginas por dia'), 200, scrollable: page);
      await t.scrollUntilVisible(find.textContaining('A conta soma as páginas dos 2 livros que já estão na meta'), 200, scrollable: page);
      expect(find.textContaining('páginas por livro'), findsNothing);
      await s.shot(t, 'conta_meta');
      await s.close(t);
    });
  });

  group('contagens', () {
    test('dia de leitura só em % conta igual na sequência, no mapa e no calendário', () async {
      final k = await book('Sem páginas', null);
      await store.setStatus(k, BookStatus.reading, now: DateTime(2027, 1, 10, 8));
      for (var d = 10; d < 14; d++) {
        await store.setCurrentPage(k, 0, percent: (d - 9) * 10, now: DateTime(2027, 1, d, 20));
      }
      await store.reload();
      final s = store.snap, r = DateRange.year(2027);
      expect(activeDays(s).length, 4);
      final heat = YearHeat.of(s, 2027);
      expect((heat.activeDays, heat.longestStreak, dayRecords(s, r).length), (4, 4, 4));
      expect(heat.level(DateTime(2027, 1, 11)), 1);
      expect(dayHeat(dayRecords(s, r)[DateTime(2027, 1, 11)], 40), greaterThan(0));
    });

    test('número de páginas corrigido para menos: ninguém está além da última', () async {
      final a = await book('A', 500);
      await store.setCurrentPage(a, 320, now: DateTime(2027, 1, 5));
      await store.updateBook(a, const BooksCompanion(pageCount: Value(300)), edited: {'pageCount'});
      await store.reload();
      final b = store.snap.book(a)!;
      expect((store.snap.currentPage(b), store.snap.progress(b), store.snap.placeOf(b)), (300, 1, 'Página 300 de 300'));
    });

    test('zero páginas é não saber quantas são', () async {
      final a = await book('A', 0);
      await store.setStatus(a, BookStatus.done, now: DateTime(2027, 1, 5));
      await store.reload();
      expect(store.snap.book(a)!.pageCount, isNull);
    });

    test('reler não dobra o livro na conta de original e tradução', () async {
      final a = await book('A', 100, lang: 'pt');
      await store.updateBook(a, const BooksCompanion(originalLanguage: Value('pt')));
      for (final m in [1, 6]) {
        await store.setStatus(a, BookStatus.reading, now: DateTime(2027, m, 1));
        await store.setStatus(a, BookStatus.done, now: DateTime(2027, m, 9));
      }
      await store.reload();
      expect(totals(store.snap, const DateRange.all()).books, 2);
      expect(originalShare(store.snap, const DateRange.all()).original, 1);
    });

    test('a velocidade diz só as páginas que mediu', () async {
      final a = await book('A', 900, lang: 'pt');
      await store.addSession(a, startedAt: DateTime(2027, 1, 1, 20), seconds: 3600, startPage: 0, endPage: 60);
      await store.addSession(a, startedAt: DateTime(2027, 1, 2, 20), seconds: 60, startPage: 60, endPage: 360); // folheado
      await store.reload();
      final v = speedByLanguage(store.snap, DateRange.year(2027)).single;
      expect((v.pages, v.pagesPerHour), (60, 60));
      expect(store.pagesPerHour, 40);
      expect(store.goalSpeed, 60, reason: 'a meta usa o ritmo medido, e não o número de fábrica');
    });

    test('ritmo recente: quem começou há um mês não divide por noventa dias', () async {
      final a = await book('A', 900);
      await store.setStatus(a, BookStatus.reading, now: DateTime(2027, 2, 1));
      await store.setCurrentPage(a, 290, now: DateTime(2027, 2, 1, 20));
      await store.reload();
      expect(recentPace(store.snap, mar1), 10); // 1º de fevereiro a 1º de março, 29 dias
    });
  });

  for (final seed in [1, 2, 3, 4, 5, 6, 7, 8]) {
    test('uso ao acaso: tudo soma igual, semente $seed', () async {
      final rnd = Random(seed);
      final ids = [for (var i = 0; i < 14; i++) await book('L$i', i % 6 == 0 ? null : 60 + rnd.nextInt(500), lang: i.isEven ? 'pt' : 'en')];
      await store.reload();
      var now = DateTime(2026, 11, 1, 9);
      while (now.isBefore(DateTime(2027, 8, 1))) {
        now = now.add(Duration(hours: 4 + rnd.nextInt(60)));
        final id = ids[rnd.nextInt(ids.length)];
        final open = store.snap.readsOf(id).where((r) => r.status == 'reading' || r.status == 'paused').firstOrNull;
        final page = open?.currentPage ?? 0;
        switch (rnd.nextInt(8)) {
          case 0:
            await store.setStatus(id, BookStatus.values[2 + rnd.nextInt(4)], now: now);
          case 1:
            await store.setCurrentPage(id, page, percent: 1 + rnd.nextInt(99), now: now);
          case 2 || 3:
            await store.addSession(id, startedAt: now.subtract(const Duration(minutes: 40)), seconds: 2400, startPage: page, endPage: page + rnd.nextInt(50));
          default:
            await store.setCurrentPage(id, page + rnd.nextInt(70), now: now);
        }
        await store.reload();
      }
      final s = store.snap;
      const from = 2026, to = 2027;
      for (var y = from; y <= to; y++) {
        final r = DateRange.year(y), why = 'semente $seed, $y';
        final t = totals(s, r);
        // Livros: leitura por leitura, mês a mês, idioma por idioma e nas metas.
        expect(t.books, s.reads.where((x) => x.status == 'done' && x.finishedAt?.year == y).length, reason: why);
        expect(t.books, [for (var m = 1; m <= 12; m++) totals(s, DateRange.month(y, m)).books].fold(0, (a, b) => a + b), reason: why);
        expect(languageStats(s, r).fold(0, (a, l) => a + l.m.books), t.books, reason: why);
        expect(finishedByDay(s, r).values.fold(0, (a, l) => a + l.length), t.books, reason: why);
        expect(t.seconds, s.sessions.where((x) => x.startedAt.year == y).fold(0, (a, x) => a + x.seconds), reason: why);
        // Dias: resumo, mapa e calendário.
        final days = activeDays(s).where((d) => d.year == y).toSet();
        final heat = YearHeat.of(s, y);
        expect(heat.activeDays, days.length, reason: why);
        expect(dayRecords(s, r).keys.toSet(), days, reason: why);
        var best = 0, run = 0;
        for (var d = DateTime(y); d.year == y; d = addDays(d, 1)) {
          run = days.contains(d) ? run + 1 : 0;
          best = max(best, run);
        }
        expect(heat.longestStreak, best, reason: why);
      }
      // O plano, com listas e metas de vários tamanhos, em vários dias.
      for (final n in [0, 3, 8]) {
        for (final goal in [n + 1, n + 6, 20]) {
          for (final week in [const ReadingDays(), const ReadingDays({1, 3, 6})]) {
            for (final at in [DateTime(2027, 1, 1, 8), DateTime(2027, 8, 2, 8), DateTime(2027, 12, 31, 22)]) {
              final list = ids.take(n).toList();
              final p = buildPlan(s, YearGoal(year: 2027, books: goal, bookIds: list, days: week), at);
              final why = 'semente $seed, lista $n, meta $goal, $at, ${week.perWeek} dias';
              if (at.month >= 8) expect(p.cumulative.last, p.readPages, reason: 'curva = páginas lidas. $why');
              expect(p.freeSlots, p.filled.length + p.taken.length + p.emptySlots, reason: why);
              expect(p.emptySlots, greaterThanOrEqualTo(0), reason: why);
              // Livro a livro, com as páginas de cada um.
              var left = p.emptySlots * p.avgPages;
              for (final e in p.queue) {
                left += (e.book.pageCount ?? p.avgPages) - e.currentPage;
              }
              for (final x in p.taken) {
                left += x.pages - x.read;
                if (x.book.pageCount case final total?) expect(x.pages, lessThanOrEqualTo(total), reason: why);
              }
              expect(p.remainingPages, left, reason: why);
              expect(p.neededPerDay * p.daysLeft, greaterThanOrEqualTo(p.daysLeft == 0 ? 0 : p.remainingPages), reason: why);
              if (p.daysLeft > 0 && p.remainingPages > 0) {
                expect((p.neededPerDay - 1) * p.daysLeft, lessThan(p.remainingPages + p.pagesToday), reason: 'nem uma página a mais. $why');
              }
              final sum = summarizeSelection(s, list, goal, 2027, 40, week, at), pace = planFor(s, goal, 2027, 40, week, at, list);
              expect((sum.pages, sum.perDay), (p.remainingPages, p.neededPerDay), reason: why);
              expect((pace.totalPages, pace.pagesPerDay), (p.remainingPages, p.neededPerDay), reason: why);
              expect(p.months.fold(0, (a, m) => a + m.done), p.booksDone, reason: why);
              expect(p.booksBy(0), greaterThanOrEqualTo(p.booksDone), reason: why);
              if (at.month < 12) expect(p.booksBy(100000), greaterThanOrEqualTo(p.booksDone + p.queue.length), reason: why);
            }
          }
        }
      }
    });
  }
}
