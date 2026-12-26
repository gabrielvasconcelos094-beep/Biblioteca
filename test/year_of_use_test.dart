import 'package:biblioteca/core/prefs.dart';
import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/data/book_repository.dart';
import 'package:biblioteca/data/library_store.dart';
import 'package:biblioteca/domain/book_history.dart';
import 'package:biblioteca/domain/goal_books.dart';
import 'package:biblioteca/domain/goals.dart';
import 'package:biblioteca/domain/reading_plan.dart';
import 'package:biblioteca/domain/rewind.dart';
import 'package:biblioteca/domain/snapshot.dart';
import 'package:biblioteca/domain/stats.dart';
import 'package:biblioteca/features/home/home_rewind.dart' show favoritesYear, rewindInviteYear;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

/// Alguém usa o app por três anos seguidos: começa e termina livros, relê, abandona,
/// pausa, registra páginas, minutos e comentários, em seis idiomas, e prepara em
/// dezembro a meta do ano seguinte. A cada mês e em cada virada, tudo o que o app
/// mostra tem de bater com o que essa pessoa fez, anotado à parte.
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

  Future<int> book(String t, {String lang = 'pt', int? pages = 200}) => BookRepository(db)
      .insert(BookDraft(isbn13: null, title: t, authors: ['Autoria de $t'], pageCount: pages, languageCode: lang, status: MetadataStatus.manual));

  const langs = ['pt', 'en', 'es', 'fr', 'it', 'de'];

  test('três anos de uso: datas, releituras, idiomas, diário, metas e retrospectivas', () async {
    final ids = [for (var i = 0; i < 60; i++) await book('Livro $i', lang: langs[i % langs.length], pages: 120 + (i * 37) % 300)];
    await store.reload();

    // O caderno à parte: (livro, começo, fim).
    final done = <(int, DateTime, DateTime)>[];
    final days = <DateTime>{};
    var next = 0, comments = 0;
    final lists = <int, List<int>>{2026: ids.sublist(0, 30)};
    await store.saveYearGoal(YearGoal(year: 2026, books: 30, bookIds: lists[2026]!, setAt: DateTime(2026, 1, 1, 9)));

    DateTime at(DateTime d, [int h = 21]) => DateTime(d.year, d.month, d.day, h, 7);

    int? open;
    late DateTime began;
    var page = 0, turn = 0;
    var frozen = <int, (int, int, int)>{};

    for (var d = DateTime(2026, 1, 2); d.isBefore(DateTime(2029, 1, 10)); d = addDays(d, 1)) {
      final now = at(d);
      // Lê quatro de cada cinco dias.
      if (daysBetween(DateTime(2026), d) % 5 != 0) {
        if (open == null) {
          // A cada quatro, relê um dos primeiros; senão, o próximo da estante.
          final re = done.length % 4 == 3;
          open = re ? done[done.length ~/ 4].$1 : ids[next++ % ids.length];
          await store.setStatus(open, BookStatus.reading, now: at(d, 8));
          began = at(d, 8);
          page = 0;
        }
        final total = store.snap.book(open)!.pageCount!;
        page = (page + 23).clamp(0, total);
        days.add(d);
        final words = page % 5 == 0 ? 'Comentário ${++comments}' : null;
        if (page >= total) {
          // Três jeitos de terminar: a página final, o botão e o cronômetro.
          switch (turn++ % 3) {
            case 0:
              await store.setCurrentPage(open, total, now: now, comment: words);
            case 1:
              await store.finishWith(open, now: now, comment: words);
            default:
              await store.addSession(open, startedAt: at(d, 20), seconds: 67 * 60, startPage: page - 23, endPage: total, comment: words);
          }
          done.add((open, began, now));
          open = null;
        } else if (page % 2 == 0) {
          await store.setCurrentPage(open, page, now: now, comment: words);
        } else {
          await store.addSession(open, startedAt: at(d, 20), seconds: 1800, startPage: page - 23, endPage: page, comment: words);
        }
      }

      final y = d.year;
      // Dezembro: prepara a meta seguinte, com livros que não são os que sobraram.
      if (d.month == 12 && d.day == 10) {
        await store.reload();
        expect(goalPromptYear(store.snap.settings, now), y + 1, reason: 'o convite para o ano seguinte');
        final fresh = [for (var i = 0; i < ids.length; i++) ids[(next + 14 + i) % ids.length]].where((id) => !lists[y]!.contains(id));
        lists[y + 1] = fresh.take(10).toList();
        await store.saveYearGoal(YearGoal(year: y + 1, books: 10, bookIds: lists[y + 1]!, setAt: now));
      }

      // De mês em mês e em toda a virada do ano, confere.
      if (d.day != 1 && !(d.month == 12 && d.day == 31) && !(d.month == 11 && d.day == 30) && !(d.month == 1 && d.day < 6)) continue;
      await store.reload();
      final s = store.snap;
      final why = '$d';

      // Cada leitura terminada tem o começo e o fim do dia em que aconteceram.
      final reads = [for (final r in s.reads) if (r.status == 'done') (r.bookId, r.startedAt, r.finishedAt!)]..sort((a, b) => a.$3.compareTo(b.$3));
      expect(reads.length, done.length, reason: why);
      for (final (i, r) in reads.indexed) {
        expect((r.$1, dayOf(r.$2), dayOf(r.$3)), (done[i].$1, dayOf(done[i].$2), dayOf(done[i].$3)), reason: why);
      }
      expect(s.reads.every(startKnown), isTrue, reason: why);
      expect(activeDays(s), days, reason: why);

      for (var year = 2026; year <= y; year++) {
        final mine = [for (final x in done) if (x.$3.year == year) x];
        expect(booksDoneInYear(s, year), mine.length, reason: '$why, $year');
        expect([for (var m = 1; m <= 12; m++) totals(s, DateRange.month(year, m)).books].fold(0, (a, b) => a + b), mine.length);
        expect(languageStats(s, DateRange.year(year)).fold(0, (a, x) => a + x.m.books), mine.length);
        final pages = totals(s, DateRange.year(year)).pages;
        expect([for (var m = 1; m <= 12; m++) totals(s, DateRange.month(year, m)).pages].fold(0, (a, b) => a + b), pages);

        // A retrospectiva de cada ano, no dia certo e nunca antes.
        expect(openRewinds(s, now).contains(year), !now.isBefore(DateTime(year, 12)) && mine.isNotEmpty, reason: '$why, $year');
        if (rewindOpen(year, now)) {
          final story = yearStory(s, year, now: now);
          expect(story.totals.books, mine.length);
          expect({for (final b in story.books) b.id}, {for (final x in mine) x.$1});
          expect(story.months.fold(0, (a, l) => a + l.length), {for (final x in mine) (x.$1, x.$3.month)}.length);
          expect({for (final l in story.languages) l.code}, {for (final x in mine) s.book(x.$1)!.languageCode});
        }

        // A meta do ano tem só os livros que se escolheu para ela.
        final goal = store.yearGoal(year, now: now)!;
        expect(goal.bookIds, lists[year], reason: '$why, $year');
        final plan = buildPlan(s, goal, now);
        expect([for (final e in plan.entries) e.book.id], lists[year], reason: '$why, $year');
        expect(plan.booksDone, mine.length);
        for (final e in plan.entries) {
          expect(e.state == EntryState.done, mine.any((x) => x.$1 == e.book.id), reason: '$why, $year, ${e.book.title}');
        }
        // O ano que acabou não muda mais com o que se lê depois.
        if (year < y) {
          final sum = (plan.booksDone, plan.readPages, pages);
          expect(frozen.putIfAbsent(year, () => sum), sum, reason: '$why, $year');
        }
      }

      // Na virada, vale a meta preparada, do zero, e já se pode preparar outra.
      if (d.month == 1 && y > 2026) {
        expect(goalPromptYear(s.settings, now), isNull);
        expect(goalYearToOpen(goalYears(s.settings, now: now), y), y);
        final plan = buildPlan(s, store.yearGoal(y, now: now)!, now);
        expect((plan.started, plan.over, plan.goal.books, plan.start), (true, false, 10, DateTime(y)));
        expect(rewindInviteYear(s, now), y - 1);
        expect(favoritesYear(s, now), y - 1);
        final leftBehind = lists[y - 1]!.where((id) => !done.any((x) => x.$1 == id && x.$3.year == y - 1));
        expect(leftBehind, isNotEmpty);
        expect(plan.goal.bookIds.toSet().intersection(leftBehind.toSet()), isEmpty, reason: 'nada entra sozinho');
      }
      if (d.month == 12) expect(rewindInviteYear(s, now), y);
    }

    await store.reload();
    // O histórico de cada livro: um começo e um fim por leitura, em ordem.
    final s = store.snap;
    var written = 0, rereads = 0;
    for (final b in s.books) {
      final h = bookHistory(s, b.id);
      final mine = [for (final x in done) if (x.$1 == b.id) x];
      expect(h.whereType<ReadEnded>().length, mine.length, reason: b.title);
      expect(h.whereType<ReadStarted>().length, mine.length + (open == b.id ? 1 : 0), reason: b.title);
      for (var i = 1; i < h.length; i++) {
        expect(h[i].at!.isAfter(h[i - 1].at!), isFalse, reason: b.title);
      }
      final ends = h.whereType<ReadEnded>().toList().reversed.toList();
      for (final (i, e) in ends.indexed) {
        expect(e.days, daysBetween(mine[i].$2, mine[i].$3) + 1, reason: '${b.title}, ${i + 1}ª leitura');
      }
      // Cada releitura guarda o próprio diário; nada se perde nem se repete.
      final diary = bookDiary(s, b.id, onlyComments: true);
      written += diary.fold(0, (a, x) => a + x.entries.length);
      if (mine.length > 1) rereads++;
      for (final r in s.readsOf(b.id)) {
        for (final x in bookDiary(s, b.id, readId: r.id)) {
          expect(x.day!.isBefore(dayOf(r.startedAt)), isFalse);
          if (r.finishedAt case final f?) expect(x.day!.isAfter(dayOf(f)), isFalse);
        }
      }
    }
    expect(written, comments);
    expect(comments, greaterThan(20));
    expect(rereads, greaterThan(5));
    expect(done.any((x) => x.$2.year != x.$3.year), isTrue, reason: 'um livro atravessa a virada');
  }, timeout: const Timeout(Duration(minutes: 3)));
}
