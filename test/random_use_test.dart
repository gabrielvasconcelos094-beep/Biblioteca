import 'dart:math';
import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/data/book_repository.dart';
import 'package:biblioteca/data/library_store.dart';
import 'package:biblioteca/domain/book_history.dart';
import 'package:biblioteca/domain/snapshot.dart';
import 'package:biblioteca/domain/stats.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

/// Uso ao acaso, com semente fixa: começar, pausar, voltar, largar, retomar,
/// registrar página, minutos ou porcentagem, terminar, reler, apagar e desfazer. Em
/// qualquer ordem, o histórico de cada livro tem de continuar fazendo sentido.
void main() {
  for (final seed in [1, 2, 3, 4, 5, 6]) {
    test('uso ao acaso, semente $seed', () async {
      final db = AppDatabase(NativeDatabase.memory());
      final store = LibraryStore(db);
      addTearDown(() async {
        store.dispose();
        await db.close();
      });
      final rnd = Random(seed);
      final ids = [
        for (var i = 0; i < 6; i++)
          await BookRepository(db).insert(BookDraft(
              isbn13: null, title: 'L$i', authors: const ['A'], pageCount: i == 0 ? null : 60 + 50 * i, languageCode: 'pt', status: MetadataStatus.manual)),
      ];
      await store.start();
      var now = DateTime(2024, 1, 1, 9);
      final log = <String>[];
      final written = <String>{}, unknown = <int>{};
      for (var step = 0; step < 260; step++) {
        now = now.add(Duration(hours: 1 + rnd.nextInt(70), minutes: rnd.nextInt(60)));
        final id = ids[rnd.nextInt(ids.length)];
        final b = store.snap.book(id)!;
        final was = store.snap.statusOf(b);
        final reads = store.snap.readsOf(id).length;
        final open = store.snap.readsOf(id).where((r) => r.status == 'reading' || r.status == 'paused').firstOrNull;
        final page = open?.currentPage ?? 0;
        String? words() {
          if (rnd.nextInt(3) != 0) return null;
          final w = 'c$step';
          written.add(w);
          return w;
        }

        String op;
        switch (rnd.nextInt(10)) {
          case 0:
            op = 'lendo';
            await store.setStatus(id, BookStatus.reading, now: now);
          case 1:
            op = 'pausa';
            await store.setStatus(id, BookStatus.paused, now: now);
          case 2:
            op = 'larga';
            await store.setStatus(id, BookStatus.gaveUp, now: now);
          case 3 || 4:
            op = 'termina';
            if (open == null) {
              op = 'nada';
            } else {
              await store.finishWith(id, now: now, comment: words());
            }
          case 5 || 6:
            op = 'página';
            await store.setCurrentPage(id, page + rnd.nextInt(60), now: now, comment: words());
          case 7:
            op = 'por cento';
            await store.setCurrentPage(id, page, percent: 1 + rnd.nextInt(99), now: now, comment: words());
          case 8:
            op = 'sessão';
            final from = page;
            await store.addSession(id, startedAt: now.subtract(const Duration(minutes: 40)), seconds: 2400, startPage: from, endPage: from + rnd.nextInt(50), comment: words());
          default:
            op = 'desfaz';
            final undo = await store.undoable(id, () => store.setStatus(id, rnd.nextBool() ? BookStatus.done : BookStatus.notStarted, now: now));
            await undo();
            await store.reload();
            expect(store.snap.statusOf(store.snap.book(id)!), was);
            expect(store.snap.readsOf(id).length, reads);
        }
        await store.reload();
        log.add('$step L${ids.indexOf(id)} $op $now ($was)');
        final s = store.snap;
        if (step % 5 == 0) await _sameAsDisk(db, store, op);
        final why = 'semente $seed\n${log.where((l) => l.contains(' L${ids.indexOf(id)} ')).toList().reversed.take(8).join('\n')}';
        final rs = s.readsOf(id);
        expect(rs.where((r) => r.status == 'reading' || r.status == 'paused').length, lessThan(2), reason: why);
        expect(rs.length, greaterThanOrEqualTo(reads), reason: why);
        for (final (i, r) in rs.indexed) {
          if (r.finishedAt case final f?) expect(f.isBefore(r.startedAt), isFalse, reason: why);
          if (r.status == 'done' || r.status == 'gaveUp') expect(r.finishedAt, isNotNull, reason: why);
          if (r.status == 'reading' || r.status == 'paused') expect((r.finishedAt, i), (null, rs.length - 1), reason: why);
          if (i > 0) expect(r.startedAt.isBefore(rs[i - 1].finishedAt!), isFalse, reason: why);
          // Marcado de uma vez, sem ter começado: do começo nada se disse.
          if (op != 'larga' || was != BookStatus.notStarted) {
            if (!unknown.contains(r.id)) expect(startKnown(r), isTrue, reason: why);
          } else if (r == rs.last) {
            unknown.add(r.id);
          }
        }
        if (op == 'termina') {
          expect(s.statusOf(s.book(id)!), BookStatus.done, reason: why);
          expect(rs.last.finishedAt, now, reason: why);
          if (was != BookStatus.notStarted) expect(startKnown(rs.last), isTrue, reason: why);
        }
        final h = bookHistory(s, id);
        expect((h.whereType<ReadStarted>().length, h.whereType<ReadEnded>().length), (rs.where(startKnown).length, rs.where((r) => r.finishedAt != null).length), reason: why);
        expect({for (final x in bookDiary(s, id, onlyComments: true)) for (final e in x.entries) e.comment}.length,
            {for (final m in s.marksOf(id)) ?m.comment, for (final x in s.sessionsOf(id)) ?x.comment}.length, reason: why);
        for (final r in rs) {
          for (final x in bookDiary(s, id, readId: r.id)) {
            expect(x.day!.isBefore(dayOf(r.startedAt)), isFalse, reason: '$why\n${x.day} antes de ${r.startedAt}');
            if (r.finishedAt case final f?) expect(x.day!.isAfter(dayOf(f)), isFalse, reason: '$why\n${x.day} depois de $f');
          }
          final ev = s.eventsOf(r);
          if (r.status == 'done' && s.book(id)!.pageCount != null) {
            expect(ev.fold<int>(0, (a, e) => a + e.pages), s.book(id)!.pageCount, reason: why);
          }
        }
      }
      final s = store.snap;
      expect({for (final m in s.marks) ?m.comment, for (final x in s.sessions) ?x.comment}, written, reason: 'nenhum comentário se perde');
      expect(activityYears(s), contains(2024));
    });
  }
}

/// O que se guardou de leituras anteriores tem de ser igual ao que está no banco.
Future<void> _sameAsDisk(AppDatabase db, LibraryStore store, String op) async {
  final fresh = LibraryStore(db);
  await fresh.reload();
  final a = store.snap, b = fresh.snap;
  fresh.dispose();
  expect(a.books, b.books, reason: op);
  expect(a.reads, b.reads, reason: op);
  expect(a.sessions, b.sessions, reason: op);
  expect(a.marks, b.marks, reason: op);
  expect(a.notes, b.notes, reason: op);
  expect(a.allTags, b.allTags, reason: op);
  expect(a.bookTags, b.bookTags, reason: op);
  expect(a.settings, b.settings, reason: op);
}
