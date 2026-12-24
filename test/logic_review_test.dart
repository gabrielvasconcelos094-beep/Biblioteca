import 'package:biblioteca/core/prefs.dart';
import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/data/book_repository.dart';
import 'package:biblioteca/data/library_store.dart';
import 'package:biblioteca/domain/goals.dart';
import 'package:biblioteca/domain/insights.dart';
import 'package:biblioteca/domain/plan_ideas.dart';
import 'package:biblioteca/domain/reading_calendar.dart';
import 'package:biblioteca/domain/reading_plan.dart';
import 'package:biblioteca/domain/rewind.dart';
import 'package:biblioteca/domain/snapshot.dart';
import 'package:biblioteca/domain/stats.dart';
import 'package:biblioteca/domain/year_style.dart';
import 'package:biblioteca/features/books/finish_sheet.dart' show nextInList;
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

/// Defeitos de lógica encontrados na revisão da 1.11.1: cada um tem aqui o caso
/// em que a pessoa veria a informação errada.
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

  Future<int> book(String t, {int? pages = 200, String author = 'A', String? series, double? volume}) async {
    final id = await repo.insert(BookDraft(isbn13: null, title: t, authors: [author], pageCount: pages, status: MetadataStatus.manual));
    if (series != null) await store.updateBook(id, BooksCompanion(seriesName: Value(series), seriesIndex: Value(volume)));
    return id;
  }

  Future<void> read(int id, DateTime from, DateTime to) async {
    await store.setStatus(id, BookStatus.reading, now: from);
    await store.setStatus(id, BookStatus.done, now: to);
  }

  Future<YearPlan> plan(YearGoal g, DateTime now) async {
    await store.saveYearGoal(g);
    await store.reload();
    return buildPlan(store.snap, store.yearGoal(g.year, now: now)!, now);
  }

  Future<List<YearStyle>> styles(int year) async {
    await store.reload();
    final s = store.snap, r = DateRange.year(year);
    return yearStyles(s, year, finishedIn(s, r), languages: languageStats(s, r), heat: YearHeat.of(s, year), elapsed: 365, streak: 0);
  }

  group('quem só sabe o ano', () {
    test('o livro não vira leitura de dezembro na retrospectiva', () async {
      await store.addPastRead(await book('Março'), finishedAt: DateTime(2025, 3, 10, 12));
      for (final t in ['X', 'Y', 'Z']) {
        await store.addPastRead(await book(t), finishedAt: DateTime(2025, 12, 31, 12), yearOnly: true);
      }
      await store.reload();
      final y = yearStory(store.snap, 2025, now: DateTime(2026, 2));
      expect(y.books.length, 4);
      expect(y.bestMonth, 3);
      expect(y.months[11], isEmpty);
      expect(y.bestMonthBooks.single.title, 'Março');
    });

    test('nem acontecimento do dia 31 no calendário', () async {
      await store.addPastRead(await book('X'), finishedAt: DateTime(2025, 12, 31, 12), yearOnly: true);
      await store.reload();
      expect(dayStory(store.snap, DateTime(2025, 12, 31)), isEmpty);
    });

    test('nem data inventada no plano', () async {
      final a = await book('A'), b = await book('B');
      for (final id in [a, b]) {
        await store.addPastRead(id, finishedAt: DateTime(2025, 12, 31, 12), yearOnly: true);
      }
      final p = await plan(YearGoal(year: 2025, books: 2, bookIds: [a]), DateTime(2026, 2));
      expect((p.entries.single.state, p.entries.single.finishedAt), (EntryState.done, null));
      expect(p.filled.single.at, isNull);
    });
  });

  group('o plano olha a leitura do ano dele', () {
    test('livro lido em 2025 e relido em 2026 continua lido na meta de 2025', () async {
      final a = await book('A');
      await read(a, DateTime(2025, 2, 1), DateTime(2025, 3, 1));
      await store.setStatus(a, BookStatus.reading, now: DateTime(2026, 1, 5));
      final p = await plan(YearGoal(year: 2025, books: 1, bookIds: [a]), DateTime(2026, 2));
      expect(p.entries.single.state, EntryState.done);
      expect(p.entries.single.finishedAt, DateTime(2025, 3, 1));
    });

    test('livro da lista de 2025 lido só em 2026 não aparece lido em 2025', () async {
      final a = await book('A'), b = await book('B');
      await read(a, DateTime(2026, 1, 3), DateTime(2026, 1, 20));
      await store.setStatus(b, BookStatus.reading, now: DateTime(2025, 12, 20));
      await store.setCurrentPage(b, 80, now: DateTime(2025, 12, 28));
      await store.setStatus(b, BookStatus.done, now: DateTime(2026, 1, 9));
      final p = await plan(YearGoal(year: 2025, books: 2, bookIds: [a, b]), DateTime(2026, 2));
      expect([for (final e in p.entries) e.state], [EntryState.upcoming, EntryState.reading]);
      expect(p.entries[1].currentPage, 80);
      expect(p.booksDone, 0);
      expect(leftBehind(store.snap, 2026, now: DateTime(2026, 2)), isEmpty, reason: 'já foram lidos');
    });

    test('terminado em março e em releitura em novembro: a meta do ano continua cumprida', () async {
      final a = await book('A');
      await read(a, DateTime(2026, 2, 1), DateTime(2026, 3, 1));
      await store.setStatus(a, BookStatus.reading, now: DateTime(2026, 11, 5));
      final p = await plan(YearGoal(year: 2026, books: 1, bookIds: [a]), DateTime(2026, 11, 20));
      expect(p.entries.single.state, EntryState.done);
      expect(p.finished, isTrue);
    });

    test('lido em fevereiro, meta criada em março: já está lido, sem adiantar as páginas', () async {
      final a = await book('A'), b = await book('B', pages: 306);
      await read(a, DateTime(2026, 2, 1), DateTime(2026, 2, 20));
      final p = await plan(YearGoal(year: 2026, books: 2, bookIds: [a, b], setAt: DateTime(2026, 3, 1, 9)), DateTime(2026, 3, 1, 10));
      expect([for (final e in p.entries) e.state], [EntryState.done, EntryState.upcoming]);
      expect(p.totalPages, 306);
      expect(p.aheadPages, 0);
      expect(p.neededPerDay, 1);
    });

    test('mas quem o relê depois de criar a meta vê a releitura', () async {
      final a = await book('A');
      await read(a, DateTime(2026, 2, 1), DateTime(2026, 2, 20));
      await store.setStatus(a, BookStatus.reading, now: DateTime(2026, 4, 2));
      final p = await plan(YearGoal(year: 2026, books: 1, bookIds: [a], setAt: DateTime(2026, 3, 1)), DateTime(2026, 4, 5));
      expect(p.entries.single.state, EntryState.reading);
    });

    test('abandonado em 2025 e escolhido para 2026 está por ler', () async {
      final a = await book('A');
      await store.setStatus(a, BookStatus.reading, now: DateTime(2025, 5, 1));
      await store.setStatus(a, BookStatus.gaveUp, now: DateTime(2025, 6, 1));
      final p = await plan(YearGoal(year: 2026, books: 1, bookIds: [a]), DateTime(2026, 1, 10));
      expect(p.entries.single.state, EntryState.upcoming);
      expect(p.freeSlots, 0);
    });
  });

  group('meta criada no meio do ano', () {
    test('as páginas por dia da cerimônia são as que o plano vai pedir', () async {
      for (final (i, t) in ['P', 'Q'].indexed) {
        await store.addPastRead(await book(t), finishedAt: DateTime(2026, 1, 10 + i, 12));
      }
      final a = await book('A', pages: 300), now = DateTime(2026, 7, 1, 10);
      final g = YearGoal(year: 2026, books: 5, bookIds: [a], setAt: now);
      final p = await plan(g, now);
      // faltam A e duas vagas de 200, em 184 dias
      expect(p.neededPerDay, 4);
      expect(summarizeSelection(store.snap, [a], 5, 2026, 40, const ReadingDays(), now).perDay, 4);
      final pace = planFor(store.snap, 5, 2026, 40, const ReadingDays(), now);
      expect((pace.goal, pace.days), (3, 184));
      // Ano que ainda não começou: tudo como antes.
      expect(planFor(store.snap, 12, 2027, 40, const ReadingDays(), now).days, 365);
    });
  });

  group('jeito do ano', () {
    test('exigente: diz quantos levaram a nota máxima', () async {
      for (var i = 0; i < 21; i++) {
        final id = await book('L$i', author: 'Autor $i');
        await store.addPastRead(id, finishedAt: DateTime(2025, 1 + i % 10, 3, 12));
        await store.setRating(id, i < 2 ? 5 : 3);
      }
      final x = (await styles(2025)).firstWhere((e) => e.key == 'exigente');
      expect(x.reason, 'De 21 livros avaliados, só 2 levaram a nota máxima.');
    });

    test('descobertas: autor lido sem data conhecida não é novidade', () async {
      for (var i = 0; i < 10; i++) {
        await store.addPastRead(await book('Antigo $i', author: 'Autor $i'));
        await store.addPastRead(await book('Com data $i', author: 'Outro $i'), finishedAt: DateTime(2024, 1 + i, 3, 12));
      }
      for (var i = 0; i < 10; i++) {
        await store.addPastRead(await book('Novo $i', author: 'Autor $i'), finishedAt: DateTime(2025, 1 + i, 3, 12));
      }
      expect((await styles(2025)).where((e) => e.key == 'descobertas'), isEmpty);
    });

    test('saga: vale o que estava lido no fim daquele ano', () async {
      final ids = [for (var i = 1; i <= 4; i++) await book('V$i', series: 'Saga', volume: i + 0.0)];
      for (final (i, id) in ids.indexed) {
        await store.addPastRead(id, finishedAt: DateTime(i < 3 ? 2024 : 2025, 2 + i, 3, 12));
      }
      expect((await styles(2024)).where((e) => e.key == 'saga'), isEmpty, reason: 'o último só foi lido em 2025');

      final all = [for (var i = 1; i <= 3; i++) await book('T$i', series: 'Trilogia', volume: i + 0.0)];
      for (final (i, id) in all.indexed) {
        await store.addPastRead(id, finishedAt: DateTime(2023, 2 + i, 3, 12));
      }
      await store.setStatus(all.first, BookStatus.reading, now: DateTime(2026, 1, 3));
      expect((await styles(2023)).where((e) => e.key == 'saga'), isNotEmpty, reason: 'reler hoje não desfaz 2023');
    });
  });

  group('concluir a leitura em andamento', () {
    test('sem saber quando, ou só o ano: é a mesma leitura que termina', () async {
      final a = await book('A', pages: 300), b = await book('B', pages: 300);
      for (final id in [a, b]) {
        await store.setStatus(id, BookStatus.reading, now: DateTime(2025, 3, 1));
        await store.setCurrentPage(id, 100, now: DateTime(2025, 3, 5));
      }
      await store.finishRead(a);
      await store.finishRead(b, at: DateTime(2025, 12, 31, 12), yearOnly: true);
      await store.reload();
      final s = store.snap;
      for (final id in [a, b]) {
        expect(s.readsOf(id).length, 1);
        expect(s.statusOf(s.book(id)!), BookStatus.done);
        expect(s.eventsOf(s.latestRead(id)!).fold<int>(0, (n, e) => n + e.pages), 300);
      }
      expect(s.latestRead(a)!.finishedAt, isNull);
      expect(pagesPerDay(s, const DateRange.all())[DateTime(2025, 3, 5)], 200, reason: '100 de cada livro; o resto não tem dia');
      expect(s.latestRead(b)!.yearOnly, isTrue);
    });

    test('terminado antes do começo registrado: o começo deixa de ser conhecido', () async {
      final a = await book('A');
      await store.setStatus(a, BookStatus.reading, now: DateTime(2026, 5, 10, 20));
      await store.setStatus(a, BookStatus.done, now: DateTime(2026, 5, 1, 12));
      await store.reload();
      expect(startKnown(store.snap.latestRead(a)!), isFalse);

      // No mesmo dia, só a hora não bate: foi lido naquele dia.
      final b = await book('B');
      await store.setStatus(b, BookStatus.reading, now: DateTime(2026, 5, 10, 20));
      await store.setStatus(b, BookStatus.done, now: DateTime(2026, 5, 10, 12));
      await store.reload();
      final r = store.snap.latestRead(b)!;
      expect((startKnown(r), r.startedAt.isAfter(r.finishedAt!)), (true, false));
    });

    test('leitura antiga anotada durante uma releitura não toma o lugar dela', () async {
      final a = await book('A');
      await store.setStatus(a, BookStatus.reading, now: DateTime(2026, 3, 1));
      await store.addPastRead(a, finishedAt: DateTime(2026, 6, 1), yearOnly: true);
      await store.reload();
      expect(store.snap.statusOf(store.snap.book(a)!), BookStatus.reading);
    });
  });

  test('“ler de novo” antes do meio-dia do dia em que se marcou o término', () async {
    final a = await book('A');
    await store.addPastRead(a, finishedAt: DateTime(2026, 5, 10, 12));
    await store.setStatus(a, BookStatus.reading, now: DateTime(2026, 5, 10, 9));
    await store.reload();
    expect(store.snap.statusOf(store.snap.book(a)!), BookStatus.reading);
  });

  test('sessão anotada depois, num dia em que o livro já lido estava em leitura, é daquela leitura', () async {
    final a = await book('A', pages: 300);
    await read(a, DateTime(2026, 3, 1), DateTime(2026, 3, 20));
    await store.addSession(a, startedAt: DateTime(2026, 3, 10, 20), seconds: 1800, startPage: 100, endPage: 130);
    await store.reload();
    final s = store.snap;
    expect(s.readsOf(a).length, 1);
    expect(s.statusOf(s.book(a)!), BookStatus.done);
    expect(s.latestRead(a)!.currentPage, 300);
    // Depois do fim, é uma nova leitura.
    await store.addSession(a, startedAt: DateTime(2026, 4, 2, 20), seconds: 1800, startPage: 0, endPage: 30);
    await store.reload();
    expect(store.snap.statusOf(store.snap.book(a)!), BookStatus.reading);
  });

  test('“O próximo da lista” é um livro ainda por ler, e nunca o que acaba de terminar', () async {
    final a = await book('A'), b = await book('B'), c = await book('C'), d = await book('D');
    await store.addPastRead(b, finishedAt: DateTime(2026, 2, 1));
    await store.setStatus(c, BookStatus.reading, now: DateTime(2026, 3, 1));
    await store.reload();
    YearGoal goal({bool free = false}) => YearGoal(year: 2026, books: 4, bookIds: [a, b, c, d], free: free);
    expect(nextInList(store.snap, goal(), after: a)?.title, 'D');
    expect(nextInList(store.snap, goal(), after: b)?.title, 'A');
    expect(nextInList(store.snap, goal(free: true), after: b), isNull, reason: 'lista sem ordem não tem próximo');
    expect(nextInList(store.snap, null, after: a), isNull);
  });

  test('dia em que só se terminou um livro conta igual em todas as telas', () async {
    await store.addPastRead(await book('A'), finishedAt: DateTime(2025, 3, 10, 12));
    await store.reload();
    final s = store.snap, heat = YearHeat.of(s, 2025);
    expect(heat.activeDays, activeDays(s).length);
    expect(heat.level(DateTime(2025, 3, 10)), 1);
    expect(heat.longestStreak, 1);
    expect(yearRecap(s, s.settings, 2025, DateTime(2026)).activeDays, yearStory(s, 2025).heat.activeDays);
  });
}
