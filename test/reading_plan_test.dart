import 'dart:io';

import 'package:biblioteca/core/prefs.dart';
import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/data/book_repository.dart';
import 'package:biblioteca/data/library_store.dart';
import 'package:biblioteca/domain/goals.dart';
import 'package:biblioteca/domain/reading_plan.dart';
import 'package:biblioteca/domain/snapshot.dart';
import 'package:biblioteca/services/backup.dart';
import 'package:biblioteca/data/cover_store.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

void main() {
  late AppDatabase db;
  late LibraryStore store;
  late BookRepository repo;
  final mar1 = DateTime(2027, 3, 1, 10);

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    store = LibraryStore(db);
    repo = BookRepository(db);
    await store.reload();
  });
  tearDown(() async {
    store.dispose();
    await db.close();
  });

  Future<int> book(String t, int? pages) => repo.insert(
    BookDraft(isbn13: null, title: t, authors: const ['A'], pageCount: pages, status: MetadataStatus.manual),
  );

  Future<YearPlan> plan(YearGoal g, DateTime now) async {
    await store.saveYearGoal(g);
    await store.reload();
    return buildPlan(store.snap, store.yearGoal(g.year, now: now)!, now);
  }

  group('registro de páginas', () {
    test('marcar a página grava um avanço datado; a sessão não duplica', () async {
      final a = await book('A', 300);
      await store.setCurrentPage(a, 40, now: DateTime(2027, 1, 2));
      await store.addSession(a, startedAt: DateTime(2027, 1, 3, 20), seconds: 600, startPage: 40, endPage: 60);
      await store.setCurrentPage(a, 55, now: DateTime(2027, 1, 4)); // correção para trás
      await store.reload();
      expect(store.snap.marksOf(a).map((m) => (m.fromPage, m.toPage)), [(0, 40), (60, 55)]);
      final ev = store.snap.eventsOf(store.snap.latestRead(a)!);
      expect(ev.map((e) => e.pages), [40, 20, -5]);
    });

    test('livro marcado como lido sem páginas: o resto entra na conclusão', () async {
      final a = await book('A', 300);
      await store.setCurrentPage(a, 100, now: DateTime(2027, 1, 2));
      await store.setStatus(a, BookStatus.done, now: DateTime(2027, 1, 20));
      await store.reload();
      final ev = store.snap.eventsOf(store.snap.latestRead(a)!);
      expect(ev.map((e) => (e.at.day, e.pages)), [(2, 100), (20, 200)]);
    });
  });

  group('plano de leitura', () {
    test('adiantado: páginas, dias, ritmo, prazos e meta de hoje', () async {
      final a = await book('A', 365), b = await book('B', 365);
      await store.setCurrentPage(a, 100, now: DateTime(2027, 1, 10));
      await store.setCurrentPage(a, 120, now: DateTime(2027, 2, 28));
      await store.addSession(a, startedAt: DateTime(2027, 3, 1, 8), seconds: 1800, startPage: 120, endPage: 130);
      final p = await plan(YearGoal(year: 2027, books: 2, bookIds: [a, b], setAt: DateTime(2026, 12, 19)), mar1);

      expect(p.start, DateTime(2027));
      expect(p.totalPages, 730);
      expect(p.readPages, 130);
      expect(p.pagesToday, 10);
      expect(p.expectedPages, closeTo(118, .01)); // 730 × 59/365
      expect(p.aheadPages, 12);
      expect(p.aheadDays, 6);
      expect(p.statusLabel, '6 dias de vantagem');
      expect(p.daysLeft, 306);
      expect(p.neededPerDay, 2);
      expect(p.todayLeft, 0, reason: 'já leu 10 hoje');
      expect(p.paceDays, 30);
      expect(p.pagesLast, 30);
      expect(p.catchUpPerDay(), isNull);
      expect(p.current!.book.id, a);
      expect(p.entries[0].dueBy, DateTime(2027, 7, 2));
      expect(p.entries[1].startBy, DateTime(2027, 7, 3));
      expect(p.entries[1].dueBy, DateTime(2027, 12, 31));
      expect(p.cumulative.length, 60);
      expect(p.cumulative.last, 130);
    });

    test('atrasado: recuperação em 2 semanas e página-alvo de hoje', () async {
      final x = await book('X', 730);
      final p = await plan(YearGoal(year: 2027, books: 1, bookIds: [x]), mar1);
      expect(p.aheadPages, -118);
      expect(p.aheadDays, -59);
      expect(p.statusLabel, '59 dias de atraso');
      expect(p.catchUpPerDay(), 11); // 2 + 118/14
      expect(p.neededPerDay, 3); // 730 / 306
      expect(p.todayLeft, 3);
      expect(p.current!.state, EntryState.upcoming);
      expect(p.targetPage, 3);
      expect(p.projectedFinish, isNull, reason: 'sem ritmo');
    });

    test('livro começado no ano anterior entra só com o que faltava', () async {
      final c = await book('C', 400);
      await store.setCurrentPage(c, 150, now: DateTime(2026, 12, 20));
      await store.setCurrentPage(c, 200, now: DateTime(2027, 1, 5));
      final p = await plan(YearGoal(year: 2027, books: 1, bookIds: [c]), mar1);
      final e = p.entries.single;
      expect(e.baseline, 150);
      expect(e.planPages, 250);
      expect(e.read, 50);
      expect(e.currentPage, 200);
      expect(p.totalPages, 250);
    });

    test('lido antes do plano vira releitura; abandonado abre vaga', () async {
      final h = await book('H', 200), g = await book('G', 300);
      await store.setStatus(h, BookStatus.done, now: DateTime(2026, 5, 1));
      await store.setStatus(g, BookStatus.reading, now: DateTime(2027, 1, 2));
      await store.setCurrentPage(g, 50, now: DateTime(2027, 1, 3));
      await store.setStatus(g, BookStatus.gaveUp, now: DateTime(2027, 1, 9));
      final p = await plan(YearGoal(year: 2027, books: 2, bookIds: [h, g]), mar1);
      expect(p.entries[0].state, EntryState.upcoming);
      expect(p.entries[0].remaining, 200);
      expect(p.entries[1].state, EntryState.gaveUp);
      expect(p.entries[1].planPages, 50, reason: 'só o que foi lido');
      expect(p.freeSlots, 1);
    });

    test('vagas livres: fora da lista preenche, o excesso é bônus; sem nº de páginas usa a média', () async {
      // média de páginas: 200 (livros concluídos)
      final d = await book('D', 200), f = await book('F', 200), z = await book('Z', 200);
      final list = await book('Sem páginas', null);
      await store.setStatus(d, BookStatus.done, now: DateTime(2027, 2, 1));
      await store.setStatus(f, BookStatus.done, now: DateTime(2027, 2, 3));
      await store.setStatus(z, BookStatus.done, now: DateTime(2027, 2, 5));
      final p = await plan(YearGoal(year: 2027, books: 3, bookIds: [list]), mar1);
      expect(p.avgPages, 200);
      expect(p.entries.single.estimated, isTrue);
      expect(p.estimatedCount, 1);
      expect(p.freeSlots, 2);
      expect(p.filled.length, 2);
      expect(p.bonusBooks, 1);
      expect(p.totalPages, 600);
      expect(p.readPages, 400);
      expect(p.booksDone, 3);
    });

    test('antes de começar (dezembro, meta do ano seguinte): só a prévia', () async {
      final x = await book('X', 730);
      final p = await plan(YearGoal(year: 2027, books: 1, bookIds: [x]), DateTime(2026, 12, 19, 10));
      expect(p.started, isFalse);
      expect(p.statusLabel, 'Começa em 1º de janeiro');
      expect(p.neededPerDay, 2);
      expect(p.aheadPages, 0);
      expect(p.catchUpPerDay(), isNull);
      expect(p.cumulative, isEmpty);
    });

    test('meta criada no meio do ano: a linha reta começa no dia da criação', () async {
      final x = await book('X', 200);
      final p = await plan(YearGoal(year: 2027, books: 1, bookIds: [x], setAt: DateTime(2027, 3, 1, 9)), mar1);
      expect(p.start, DateTime(2027, 3, 1));
      expect(p.planDays, 306);
      expect(p.aheadPages, 0);
    });

    test('resumo da seleção compara com as páginas do ano anterior', () async {
      final old = await book('Velho', 100);
      await store.setStatus(old, BookStatus.done, now: DateTime(2026, 6, 1));
      final a = await book('A', 300), b = await book('B', null);
      await store.reload();
      final r = summarizeSelection(store.snap, [a, b], 3, 2027, 40);
      expect(r.pages, 500); // 300 + 100 (média) + 1 vaga × 100
      expect(r.estimated, 1);
      expect(r.perDay, 2);
      expect(r.vsLastYear, 5);
    });
  });

  test('lista sem ordem: as mesmas contas do ano, sem data nem indicação para o que não começou', () async {
    final ids = [for (final (t, p) in [('A', 300), ('B', 200), ('C', 500)]) await book(t, p)];
    final g = YearGoal(year: 2027, books: 4, bookIds: ids, setAt: DateTime(2026, 12, 20));
    await store.setCurrentPage(ids[1], 50, now: DateTime(2027, 2, 10));
    final a = await plan(g, mar1), b = await plan(g.copyWith(free: true), mar1);
    expect(b.free, isTrue);
    expect((b.totalPages, b.neededPerDay, b.todayLeft, b.aheadDays, b.projectedFinish), (a.totalPages, a.neededPerDay, a.todayLeft, a.aheadDays, a.projectedFinish));
    expect([for (final m in b.months) m.ahead], [for (final m in a.months) m.ahead], reason: 'a previsão por mês não depende da ordem');
    expect(b.entries.every((e) => e.from == null && e.until == null), isTrue);
    expect(b.current!.book.title, 'B', reason: 'o que já está em leitura continua sendo o da vez');
    expect([for (final x in b.todaySteps) x.entry.book.title], ['B']);
    // Nada começado: quem escolhe é a pessoa.
    await store.setStatus(ids[1], BookStatus.done, now: DateTime(2027, 2, 20));
    await store.reload();
    final c = buildPlan(store.snap, store.yearGoal(2027, now: mar1)!, mar1);
    expect(c.current, isNull);
    expect(c.todaySteps, isEmpty);
    expect(c.todayLeft, greaterThan(0));
    // Mexer no número ou na lista não muda o jeito dela.
    await store.setYearGoalBooks(2027, 6);
    await store.removeFromYearGoalList(2027, ids[0]);
    await store.reload();
    expect(store.yearGoal(2027)!.free, isTrue);
    expect(store.yearGoal(2027)!.bookIds, [ids[1], ids[2]]);
    await store.setYearGoalList(2027, ids, free: false);
    await store.reload();
    expect(store.snap.settings.containsKey(goalKey('free', 2027)), isFalse);
  });

  group('lista guardada', () {
    test('ordem, edição da lista e ajuste do número preservam tudo', () async {
      final a = await book('A', 100), b = await book('B', 100), c = await book('C', 100);
      await store.saveYearGoal(YearGoal(year: 2027, books: 2, bookIds: [c, a], motto: 'x'));
      await store.reload();
      expect(store.yearGoal(2027)!.bookIds, [c, a]);
      await store.setYearGoalBooks(2027, 5);
      await store.reload();
      expect(store.yearGoal(2027)!.bookIds, [c, a], reason: 'mudar o número não apaga a lista');
      await store.addToYearGoalList(2027, b);
      await store.removeFromYearGoalList(2027, c);
      await store.reload();
      expect(store.yearGoal(2027)!.bookIds, [a, b]);
      await store.setYearGoalList(2027, [a, b, c, 999]);
      await store.reload();
      expect(store.yearGoal(2027)!.books, 5);
      // livro apagado some do plano
      await (db.delete(db.books)..where((x) => x.id.equals(c))).go();
      await store.reload();
      expect(buildPlan(store.snap, store.yearGoal(2027)!, mar1).entries.map((e) => e.book.id), [a, b]);
    });

    test('backup leva a lista e as marcações de página', () async {
      final dir = Directory.systemTemp.createTempSync('bib_plan');
      addTearDown(() => dir.deleteSync(recursive: true));
      final a = await book('A', 100);
      await store.setCurrentPage(a, 30, now: DateTime(2027, 1, 2));
      await store.saveYearGoal(YearGoal(year: 2027, books: 1, bookIds: [a]));
      final svc = BackupService(db, CoverStore(dir, http.Client()));
      final file = await svc.exportToFile(dir);
      await store.removeYearGoal(2027);
      await db.delete(db.pageMarks).go();
      await svc.restore(await BackupService.open(file.readAsBytesSync()));
      await store.reload();
      expect(store.yearGoal(2027)!.bookIds, [a]);
      expect(store.snap.marksOf(a).single.toPage, 30);
    });
  });
}
