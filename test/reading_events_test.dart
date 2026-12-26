import 'package:biblioteca/core/prefs.dart';
import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/data/book_repository.dart';
import 'package:biblioteca/data/library_store.dart';
import 'package:biblioteca/domain/goals.dart';
import 'package:biblioteca/domain/reading_plan.dart';
import 'package:biblioteca/domain/snapshot.dart';
import 'package:biblioteca/domain/stats.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late LibraryStore store;
  late BookRepository repo;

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

  Future<int> book(String t, int? pages, {String? lang}) => repo.insert(BookDraft(
        isbn13: null,
        title: t,
        authors: const ['A'],
        pageCount: pages,
        languageCode: lang,
        status: MetadataStatus.manual,
      ));

  test('só marcar a página já conta páginas, dias ativos e sequência', () async {
    // Antes: sem cronômetro, quem anotava "estou na página 40" lia 0 páginas
    // nas estatísticas e nunca tinha sequência.
    final a = await book('A', 300, lang: 'pt');
    await store.setCurrentPage(a, 40, now: DateTime(2026, 12, 20, 22));
    await store.setCurrentPage(a, 65, now: DateTime(2026, 12, 21, 22));
    await store.setCurrentPage(a, 90, now: DateTime(2026, 12, 22, 22));
    await store.reload();
    final s = store.snap;
    expect(pagesPerDay(s, DateRange.month(2026, 12)).values, [40, 25, 25]);
    expect(totals(s, DateRange.month(2026, 12)).pages, 90);
    expect(languageStats(s, DateRange.year(2026)).single.m.pages, 90);
    expect(streak(s, DateTime(2026, 12, 23, 9)).current, 3);
    expect(pagesToday(s, DateTime(2026, 12, 22, 23)), 25);
  });

  test('livro com uma sessão e concluído sem mais registros soma o livro inteiro', () async {
    // Antes: bastava existir uma sessão para as páginas restantes sumirem.
    final a = await book('A', 300);
    await store.addSession(a, startedAt: DateTime(2026, 11, 2, 20), seconds: 1800, startPage: 0, endPage: 30);
    await store.setStatus(a, BookStatus.done, now: DateTime(2026, 11, 20, 21));
    await store.reload();
    final s = store.snap;
    expect(totals(s, DateRange.month(2026, 11)).pages, 300);
    // …mas não finge que 270 páginas foram lidas no dia 20
    expect(pagesPerDay(s, DateRange.month(2026, 11)), {DateTime(2026, 11, 2): 30});
    expect(activeDays(s), {DateTime(2026, 11, 2), DateTime(2026, 11, 20)});
  });

  test('concluir no dia seguinte ao último registro: as páginas são daquele dia', () async {
    final a = await book('A', 200);
    await store.setCurrentPage(a, 150, now: DateTime(2026, 11, 19, 23));
    await store.setStatus(a, BookStatus.done, now: DateTime(2026, 11, 20, 1));
    await store.reload();
    expect(pagesPerDay(store.snap, DateRange.month(2026, 11)), {DateTime(2026, 11, 19): 150, DateTime(2026, 11, 20): 50});
  });

  test('"já tinha lido antes" conta no progresso, não no dia', () async {
    final a = await book('A', 400);
    await store.setCurrentPage(a, 200, now: DateTime(2027, 1, 10, 9), undated: true);
    await store.setCurrentPage(a, 230, now: DateTime(2027, 1, 10, 22));
    await store.saveYearGoal(YearGoal(year: 2027, books: 1, bookIds: [a]));
    await store.reload();
    final s = store.snap;
    expect(s.currentPage(s.book(a)!), 230);
    expect(pagesPerDay(s, DateRange.month(2027, 1)), {DateTime(2027, 1, 10): 30});
    final p = buildPlan(s, store.yearGoal(2027)!, DateTime(2027, 1, 10, 23));
    expect(p.entries.single.baseline, 200, reason: 'ponto de partida do plano');
    expect(p.totalPages, 200);
    expect(p.pagesToday, 30);
  });

  test('sessão que começa além da página registrada: o meio não é "de hoje"', () async {
    final a = await book('A', 400);
    await store.addSession(a, startedAt: DateTime(2026, 12, 1, 20), seconds: 600, startPage: 200, endPage: 220);
    await store.reload();
    final ev = store.snap.eventsOf(store.snap.latestRead(a)!);
    expect(ev.map((e) => (e.pages, e.dated)), [(200, false), (20, true)]);
    expect(pagesPerDay(store.snap, DateRange.month(2026, 12)).values.single, 20);
  });

  test('reler um trecho soma tempo, não páginas novas; a sessão cruza a meia-noite no dia em que começou', () async {
    final a = await book('A', 400);
    await store.addSession(a, startedAt: DateTime(2026, 12, 1, 23, 30), seconds: 3600, startPage: 0, endPage: 50);
    await store.addSession(a, startedAt: DateTime(2026, 12, 2, 20), seconds: 1200, startPage: 30, endPage: 45);
    await store.reload();
    final s = store.snap;
    expect(pagesPerDay(s, DateRange.month(2026, 12)), {DateTime(2026, 12, 1): 50});
    expect(secondsPerDay(s, DateRange.month(2026, 12)), {DateTime(2026, 12, 1): 3600, DateTime(2026, 12, 2): 1200});
  });

  test('sequência de um ano inteiro não quebra em nenhum dia (horário de verão)', () async {
    // Rodar também com TZ=Europe/Berlin e TZ=America/New_York: com
    // difference().inDays a sequência quebrava na virada do horário.
    final a = await book('A', 5000);
    for (var i = 0; i < 365; i++) {
      await store.setCurrentPage(a, (i + 1) * 5, now: DateTime(2026, 1, 1 + i, 21));
    }
    await store.reload();
    final st = streak(store.snap, DateTime(2026, 12, 31, 23));
    expect(st.current, 365);
    expect(st.best, 365);
    expect(daysBetween(DateTime(2026, 1, 1), DateTime(2027)), 365);
    expect(addDays(DateTime(2026, 3, 28), 1), DateTime(2026, 3, 29));
    expect(mondayOf(DateTime(2026, 12, 23, 15)), DateTime(2026, 12, 21));
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('leituras abertas no mesmo instante: vale a última criada', () async {
    final a = await book('A', 100);
    final t = DateTime(2026, 5, 1);
    await db.into(db.reads).insert(ReadsCompanion.insert(bookId: a, status: 'done', startedAt: t));
    await db.into(db.reads).insert(ReadsCompanion.insert(bookId: a, status: 'reading', startedAt: t));
    await store.reload();
    expect(store.snap.statusOf(store.snap.book(a)!), BookStatus.reading);
  });

  test('corrigido o número de páginas para menos, ninguém leu além da última', () async {
    final a = await book('A', 400);
    await store.setStatus(a, BookStatus.reading, now: DateTime(2026, 5, 1, 9));
    await store.setCurrentPage(a, 350, now: DateTime(2026, 5, 9, 21));
    await store.setStatus(a, BookStatus.done, now: DateTime(2026, 5, 10, 21));
    await store.updateBook(a, const BooksCompanion(pageCount: Value(300)));
    await store.reload();
    expect(totals(store.snap, DateRange.year(2026)).pages, 300);
  });
}
