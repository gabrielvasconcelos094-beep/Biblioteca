// Regras do plano do ano: dias de leitura, datas que acompanham a leitura,
// previsão, sugestões, ordem da lista e fechamento do ano.
import 'package:biblioteca/core/prefs.dart';
import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/data/book_repository.dart';
import 'package:biblioteca/data/library_store.dart';
import 'package:biblioteca/domain/days.dart';
import 'package:biblioteca/domain/goals.dart';
import 'package:biblioteca/domain/plan_ideas.dart';
import 'package:biblioteca/domain/reading_plan.dart';
import 'package:biblioteca/domain/snapshot.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late LibraryStore store;
  late BookRepository repo;
  final mar1 = DateTime(2027, 3, 1, 10); // segunda-feira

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

  Future<int> book(String t, {int? pages = 200, String author = 'A', String? series, double? vol, String lang = 'pt'}) => repo.insert(
    BookDraft(
      isbn13: null,
      title: t,
      authors: [author],
      pageCount: pages,
      languageCode: lang,
      seriesName: series,
      seriesIndex: vol,
      status: MetadataStatus.manual,
    ),
  );

  Future<YearPlan> plan(YearGoal g, DateTime now) async {
    await store.saveYearGoal(g);
    await store.reload();
    return buildPlan(store.snap, store.yearGoal(g.year, now: now)!, now);
  }

  group('dias de leitura', () {
    test('contar e achar o n-ésimo dia dá o mesmo que olhar dia a dia', () {
      for (final week in <Set<int>>[{}, {1}, {6, 7}, {1, 2, 3, 4, 5}, {2, 4, 7}, {1, 2, 3, 4, 5, 6, 7}]) {
        final days = ReadingDays(week);
        for (final from in [DateTime(2027), DateTime(2027, 2, 27), DateTime(2028, 2, 28)]) {
          final all = [
            for (var i = 0; i < 400; i++)
              if (days.on(addDays(from, i))) i,
          ];
          for (final n in [0, 1, 6, 7, 8, 30, 365]) {
            expect(days.count(from, addDays(from, n)), all.where((i) => i < n).length, reason: '$week, $n dias');
          }
          for (final n in [0, 1, 2, 5, 13, 50]) {
            expect(days.nth(from, n), addDays(from, all[n]), reason: '$week, dia $n');
          }
        }
      }
    });

    test('no dia de descanso nada é cobrado e o atraso não cresce', () async {
      final a = await book('A', pages: 522); // 2 páginas por dia útil de 2027
      final g = YearGoal(year: 2027, books: 1, bookIds: [a], days: const ReadingDays({1, 2, 3, 4, 5}));
      final sat = await plan(g, DateTime(2027, 3, 6, 10));
      final sun = await plan(g, DateTime(2027, 3, 7, 10));
      final mon = await plan(g, DateTime(2027, 3, 8, 10));
      expect([sat.restToday, sun.restToday, mon.restToday], [true, true, false]);
      expect(sat.planDays, 261);
      expect(sat.todayLeft, 0);
      expect(sat.todayShort, 'Hoje é dia de descanso');
      expect(sat.expectedPages, sun.expectedPages);
      expect(sun.expectedPages, mon.expectedPages);
      expect(sat.aheadDays, mon.aheadDays);
      expect(sat.nextDay, DateTime(2027, 3, 8));
      expect(mon.daysLeft, sat.daysLeft, reason: 'o fim de semana não conta');
      // Ler no descanso vira folga: não some da conta.
      await store.addSession(a, startedAt: DateTime(2027, 3, 6, 9), seconds: 1800, startPage: 0, endPage: 40);
      final read = await plan(g, DateTime(2027, 3, 6, 22));
      expect(read.pagesToday, 40);
      expect(read.aheadPages, sat.aheadPages + 40);
    });
  });

  group('datas que acompanham a leitura', () {
    test('o que falta é repartido de hoje a 31 de dezembro, sem buraco', () async {
      final ids = [for (final (t, n) in [('A', 300), ('B', 150), ('C', 450)]) await book(t, pages: n)];
      final p = await plan(YearGoal(year: 2027, books: 4, bookIds: ids), mar1);
      expect(p.queue.map((e) => e.book.title), ['A', 'B', 'C']);
      expect(p.queue.first.from, DateTime(2027, 3, 1));
      for (var i = 1; i < 3; i++) {
        final gap = daysBetween(p.queue[i - 1].until!, p.queue[i].from!);
        expect(gap, inInclusiveRange(0, 1), reason: 'um livro começa onde o outro acaba');
      }
      expect(p.slotUntil.single, DateTime(2027, 12, 31), reason: 'a vaga livre fecha o ano');
      // A linha original não se mexe: é ela que diz o atraso.
      expect(p.queue.first.dueBy.isBefore(p.queue.first.until!), isTrue);
      expect(p.months.fold<int>(0, (a, m) => a + m.ahead), 4);
    });

    test('livro começado vem primeiro, mesmo no fim da lista', () async {
      final a = await book('A'), b = await book('B');
      await store.setCurrentPage(b, 50, now: DateTime(2027, 2, 20));
      final p = await plan(YearGoal(year: 2027, books: 2, bookIds: [a, b]), mar1);
      expect(p.queue.map((e) => e.book.title), ['B', 'A']);
      expect(p.queue.first.from, DateTime(2027, 3, 1));
    });

    test('a leitura de hoje atravessa de um livro para o outro', () async {
      final a = await book('A', pages: 30), b = await book('B', pages: 2000);
      await store.setCurrentPage(a, 27, now: DateTime(2027, 2, 20));
      final p = await plan(YearGoal(year: 2027, books: 2, bookIds: [a, b]), mar1);
      expect(p.todayLeft, 7); // 2003 páginas em 306 dias
      expect(p.todaySteps.map((x) => '${x.entry.book.title} ${x.from}-${x.to}'), ['A 27-30', 'B 0-4']);
    });

    test('meses: o que foi lido mais o que falta soma a meta', () async {
      final ids = [for (var i = 0; i < 12; i++) await book('L$i')];
      for (final (i, id) in ids.take(3).indexed) {
        await store.setStatus(id, BookStatus.done, now: DateTime(2027, 1 + i ~/ 2, 10));
      }
      final p = await plan(YearGoal(year: 2027, books: 12, bookIds: ids), mar1);
      expect(p.months.map((m) => m.done).take(3), [2, 1, 0]);
      expect(p.months.fold<int>(0, (a, m) => a + m.done + m.ahead), 12);
      expect(p.months.take(2).every((m) => m.ahead == 0), isTrue, reason: 'nada por ler em mês que passou');
    });
  });

  group('previsão', () {
    test('o que o plano pede por dia fecha o ano; menos do que isso deixa livros de fora', () async {
      final ids = [for (var i = 0; i < 6; i++) await book('L$i', pages: 300)];
      final p = await plan(YearGoal(year: 2027, books: 6, bookIds: ids), mar1);
      expect(p.neededPerDay, 6); // 1800 em 306 dias
      expect(p.finishAt(p.neededPerDay)!.isBefore(p.end), isTrue);
      expect(p.booksBy(p.neededPerDay), greaterThanOrEqualTo(6));
      expect(p.leftOver(p.neededPerDay), isEmpty);
      // Metade do ritmo: metade dos livros, e os que sobram são os últimos.
      expect(p.booksBy(3), 3); // 918 páginas
      expect(p.leftOver(3).map((e) => e.book.title), ['L3', 'L4', 'L5']);
      expect(p.finishAt(3)!.year, 2028);
      expect(p.finishAt(0), isNull);
    });

    test('vagas livres contam na previsão com a média de páginas', () async {
      final done = await book('Lido', pages: 200);
      await store.setStatus(done, BookStatus.done, now: DateTime(2026, 5, 1));
      final a = await book('A', pages: 400);
      final p = await plan(YearGoal(year: 2027, books: 3, bookIds: [a]), mar1);
      expect(p.avgPages, 200);
      expect(p.booksBy(1), 0, reason: '306 páginas não fecham um livro de 400');
      expect(p.booksBy(2), 2); // 612: o de 400 e uma vaga
      expect(p.booksBy(4), greaterThan(3)); // 1224: a meta e mais
    });
  });

  group('sugestões para a lista', () {
    test('cada livro vem com o motivo, do mais forte ao mais fraco', () async {
      final going = await book('Começado', pages: 300, author: 'Um');
      await store.setCurrentPage(going, 120, now: DateTime(2026, 12, 1));
      final v1 = await book('Volume 1', author: 'Dois', series: 'Saga', vol: 1), v2 = await book('Volume 2', author: 'Dois', series: 'Saga', vol: 2);
      await store.setStatus(v1, BookStatus.done, now: DateTime(2026, 4, 1));
      final loved = await book('Amado', author: 'Três'), same = await book('Outro do Três', author: 'Três');
      await store.setStatus(loved, BookStatus.done, now: DateTime(2026, 5, 1));
      await store.updateBook(loved, const BooksCompanion(rating: Value(5)));
      final german = await book('Der Prozess', author: 'Kafka', lang: 'de');
      final left = await book('Ficou', author: 'Quatro');
      await store.saveYearGoal(YearGoal(year: 2026, books: 3, bookIds: [left]));
      await store.reload();

      final now = DateTime(2026, 12, 19);
      final ideas = planIdeas(store.snap, year: 2027, chosen: const [], now: now, langs: {'de'});
      final why = {for (final x in ideas) x.book.id: x.why};
      expect(ideas.map((x) => x.book.id).take(5), [going, left, v2, german, same]);
      expect(why[going], 'Já começado, faltam 180 páginas');
      expect(why[left], 'Ficou da lista de 2026');
      expect(why[v2], 'O próximo de Saga');
      expect(why[german], 'Em idioma da meta extra');
      expect(why[same], 'De Três, como Amado');
      expect(why.keys, isNot(contains(v1)), reason: 'lido não volta');
      // Escolhido sai das sugestões.
      expect(planIdeas(store.snap, year: 2027, chosen: [going], now: now).map((x) => x.book.id), isNot(contains(going)));
    });

    test('um autor de cada vez: os outros livros dele vão para o fim', () async {
      for (var i = 0; i < 3; i++) {
        await book('Mesmo $i', author: 'Repetido', pages: 100);
      }
      await book('Diferente', author: 'Outra pessoa', pages: 700);
      await store.reload();
      final titles = planIdeas(store.snap, year: 2027, chosen: const [], now: DateTime.now()).map((x) => x.book.title).toList();
      expect(titles, ['Mesmo 0', 'Diferente', 'Mesmo 1', 'Mesmo 2']);
    });

    test('o que ficou do ano anterior: só o que não foi lido nem largado', () async {
      final a = await book('Lido'), b = await book('Largado'), c = await book('No meio'), d = await book('Intocado');
      await store.setStatus(a, BookStatus.done, now: DateTime(2026, 3, 1));
      await store.setStatus(b, BookStatus.reading, now: DateTime(2026, 4, 1));
      await store.setStatus(b, BookStatus.gaveUp, now: DateTime(2026, 4, 9));
      await store.setCurrentPage(c, 30, now: DateTime(2026, 11, 1));
      await store.saveYearGoal(YearGoal(year: 2026, books: 4, bookIds: [a, b, c, d]));
      await store.reload();
      final now = DateTime(2026, 12, 19);
      expect(leftBehind(store.snap, 2027, now: now).map((x) => x.id), [c, d]);
      expect(leftBehind(store.snap, 2025, now: now), isEmpty);
    });
  });

  group('ordem da lista', () {
    test('curtos, longos ou intercalados; o começado fica na frente e a série em ordem', () async {
      final going = await book('Começado', pages: 900);
      await store.setCurrentPage(going, 10, now: mar1);
      final v2 = await book('V2', pages: 100, series: 'Saga', vol: 2), v1 = await book('V1', pages: 500, series: 'Saga', vol: 1);
      final mid = await book('Médio', pages: 300), long = await book('Longo', pages: 800);
      await store.reload();
      List<String> by(PlanOrder o) => [for (final id in orderPlan(store.snap, [v2, long, going, mid, v1], o)) store.snap.book(id)!.title];
      // V2 é o mais curto, mas V1 vem antes dele.
      expect(by(PlanOrder.shortFirst), ['Começado', 'V1', 'Médio', 'V2', 'Longo']);
      expect(by(PlanOrder.longFirst), ['Começado', 'Longo', 'V1', 'Médio', 'V2']);
      expect(by(PlanOrder.alternate), ['Começado', 'Longo', 'V1', 'V2', 'Médio']);
    });
  });

  group('fechar o ano com menos livros', () {
    test('o que não cabe vai para a lista do ano seguinte, e dá para desfazer', () async {
      final y = DateTime.now().year;
      final ids = [for (var i = 0; i < 5; i++) await book('L$i')];
      await store.saveYearGoal(YearGoal(year: y, books: 5, bookIds: ids, motto: 'x', days: const ReadingDays({1, 2})));
      final undo = await store.closeYearWith(y, 3, ids.sublist(3), carry: true);
      await store.reload();
      expect(store.yearGoal(y)!.books, 3);
      expect(store.yearGoal(y)!.bookIds, ids.take(3));
      expect(store.yearGoal(y)!.motto, 'x');
      expect(store.yearGoal(y)!.days.week, {1, 2});
      expect(store.yearGoal(y + 1), isNull, reason: 'não inventa uma meta');
      expect(parseIdList(store.snap.settings[goalKey('list', y + 1)]), ids.sublist(3), reason: 'mas guarda os livros para quando houver');
      await undo();
      await store.reload();
      expect(store.yearGoal(y)!.books, 5);
      expect(store.yearGoal(y)!.bookIds, ids);
      expect(store.snap.settings[goalKey('list', y + 1)], isNull);
    });

    test('sem dizer que sim, nenhum livro passa para o ano seguinte', () async {
      final y = DateTime.now().year;
      final ids = [for (var i = 0; i < 4; i++) await book('L$i')];
      await store.saveYearGoal(YearGoal(year: y, books: 4, bookIds: ids));
      final other = await book('Escolhido');
      await store.saveYearGoal(YearGoal(year: y + 1, books: 2, bookIds: [other]));
      await store.closeYearWith(y, 1, ids.sublist(1), carry: false);
      await store.reload();
      expect(store.yearGoal(y)!.bookIds, [ids.first]);
      expect((store.yearGoal(y + 1)!.books, store.yearGoal(y + 1)!.bookIds.single), (2, other));
    });

    test('com meta no ano seguinte, a lista dela cresce sem repetir', () async {
      final y = DateTime.now().year;
      final ids = [for (var i = 0; i < 4; i++) await book('L$i')];
      await store.saveYearGoal(YearGoal(year: y, books: 4, bookIds: ids));
      await store.saveYearGoal(YearGoal(year: y + 1, books: 2, bookIds: [ids[3], await book('Já lá')]));
      final undo = await store.closeYearWith(y, 1, ids.sublist(1), carry: true);
      await store.reload();
      final next = store.yearGoal(y + 1)!;
      expect(next.bookIds.toSet().length, 4);
      expect(next.books, 4, reason: 'a meta acompanha a lista');
      await undo();
      await store.reload();
      expect(store.yearGoal(y + 1)!.books, 2);
      expect(store.yearGoal(y)!.bookIds, ids);
    });
  });
}
