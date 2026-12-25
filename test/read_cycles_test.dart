import 'dart:io';

import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/data/book_repository.dart';
import 'package:biblioteca/data/library_store.dart';
import 'package:biblioteca/domain/book_history.dart';
import 'package:biblioteca/domain/reading_events.dart';
import 'package:biblioteca/domain/snapshot.dart';
import 'package:biblioteca/domain/stats.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

/// Cada leitura de um livro é um ciclo com as próprias datas, o próprio progresso e
/// o próprio diário. Tudo aqui se confere depois de fechar o banco e abrir de novo.
void main() {
  late Directory dir;
  late File file;
  late AppDatabase db;
  late LibraryStore store;

  Future<void> open() async {
    db = AppDatabase(NativeDatabase(file));
    store = LibraryStore(db);
    await store.reload();
  }

  Future<void> reopen() async {
    store.dispose();
    await db.close();
    await open();
  }

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('bib_cycles');
    file = File('${dir.path}/b.sqlite');
    await open();
  });
  tearDown(() async {
    store.dispose();
    await db.close();
    dir.deleteSync(recursive: true);
  });

  Future<int> book([String t = 'Livro', int pages = 200]) =>
      BookRepository(db).insert(BookDraft(isbn13: null, title: t, pageCount: pages, status: MetadataStatus.manual));

  String day(DateTime? d) => d == null ? '?' : d.toIso8601String().substring(0, 10);

  /// "done 2020-01-02..2020-02-03", com "?" no que não se sabe.
  List<String> cycles(int bookId) => [
        for (final r in store.snap.readsOf(bookId))
          '${r.status} ${startKnown(r) ? day(r.startedAt) : '?'}..${r.yearOnly ? r.finishedAt!.year : day(r.finishedAt)}',
      ];

  group('qualquer combinação de datas se guarda e volta', () {
    final d1 = DateTime(2023, 1, 22), d2 = DateTime(2023, 2, 10), noon = const Duration(hours: 12);
    // (o que se informou: início, término, só o ano) → o que se lê
    final cases = <(DateTime?, DateTime?, bool, String)>[
      (d1, d2.add(noon), false, 'done 2023-01-22..2023-02-10'),
      (d1, null, false, 'done 2023-01-22..?'),
      (null, d2.add(noon), false, 'done ?..2023-02-10'),
      (null, null, false, 'done ?..?'),
      (null, DateTime(2023, 12, 31, 12), true, 'done ?..2023'),
      (d1, DateTime(2023, 12, 31, 12), true, 'done 2023-01-22..2023'),
      (d1, d1.add(noon), false, 'done 2023-01-22..2023-01-22'),
      (d1, d1, false, 'done 2023-01-22..2023-01-22'), // as duas à meia-noite, como vêm de um arquivo
    ];

    for (final (start, end, year, want) in cases) {
      test('ao registrar: $want', () async {
        final a = await book();
        await store.addPastRead(a, startedAt: start, finishedAt: end, yearOnly: year);
        await reopen();
        expect(cycles(a), [want]);
      });
    }

    test('de qualquer uma para qualquer outra, sem que uma data atrapalhe a outra', () async {
      final a = await book();
      await store.addPastRead(a);
      await store.reload();
      final id = store.snap.latestRead(a)!.id;
      for (final (s0, e0, y0, _) in cases) {
        for (final (start, end, year, want) in cases) {
          await store.updateReadDates(id, s0, e0, yearOnly: y0);
          await store.updateReadDates(id, start, end, yearOnly: year);
          await store.reload();
          expect(cycles(a), [want], reason: 'vindo de $s0, $e0, $y0');
        }
      }
      await reopen();
      expect(cycles(a), [cases.last.$4]);
    });

    test('concluir a leitura em andamento guarda o que se disse', () async {
      for (final (start, end, year, want) in cases) {
        final a = await book();
        await store.setStatus(a, BookStatus.reading, now: DateTime(2023, 1, 5));
        await store.finishRead(a, at: end, yearOnly: year, start: start);
        await store.reload();
        // Sem dizer o começo, vale o que já estava anotado, se couber antes do fim.
        expect(cycles(a), [start == null ? want.replaceFirst('?', '2023-01-05') : want]);
      }
    });

    test('início posterior ao término: o término fica, e nada se inventa', () async {
      final a = await book();
      await store.addPastRead(a, startedAt: DateTime(2023, 5, 1), finishedAt: DateTime(2023, 2, 1, 12));
      await reopen();
      expect(cycles(a), ['done ?..2023-02-01']);
    });
  });

  test('primeira, segunda e várias releituras: cada ciclo com o que é seu', () async {
    final a = await book();
    await store.setStatus(a, BookStatus.reading, now: DateTime(2020, 1, 2));
    await store.setCurrentPage(a, 90, now: DateTime(2020, 1, 10), comment: 'primeira vez');
    await store.setStatus(a, BookStatus.done, now: DateTime(2020, 2, 3));

    await store.startReread(a, startedAt: DateTime(2022, 6, 1));
    await store.setCurrentPage(a, 50, now: DateTime(2022, 6, 5), comment: 'segunda vez');
    await reopen();
    expect(cycles(a), ['done 2020-01-02..2020-02-03', 'reading 2022-06-01..?']);
    expect((store.snap.currentPage(store.snap.book(a)!), store.snap.readsOf(a).first.currentPage), (50, 200));

    // Mudar as datas da primeira não toca na segunda, e vice-versa.
    final [first, second] = store.snap.readsOf(a);
    await store.updateReadDates(first.id, DateTime(2020, 1, 1), DateTime(2020, 2, 1, 12));
    await store.updateReadDates(second.id, null, null);
    await reopen();
    expect(cycles(a), ['done 2020-01-01..2020-02-01', 'reading ?..?']);
    expect(store.snap.statusOf(store.snap.book(a)!), BookStatus.reading);
    await store.updateReadDates(second.id, DateTime(2022, 6, 2), null);
    await store.finishRead(a, at: DateTime(2022, 7, 1, 12));

    // A terceira sem início, a quarta sem data nenhuma, a quinta em andamento.
    await store.addPastRead(a, finishedAt: DateTime(2023, 12, 31, 12), yearOnly: true);
    await store.startReread(a);
    await store.finishRead(a, at: null);
    await store.startReread(a, startedAt: DateTime(2026, 3, 1));
    await reopen();
    expect(cycles(a), ['done 2020-01-01..2020-02-01', 'done 2022-06-02..2022-07-01', 'done ?..2023', 'done ?..?', 'reading 2026-03-01..?']);

    // O diário de cada uma continua com ela.
    String written(int i) => [
          for (final d in bookDiary(store.snap, a, readId: store.snap.readsOf(a)[i].id))
            for (final e in d.entries) ?e.comment,
        ].join();
    expect([for (var i = 0; i < 5; i++) written(i)], ['primeira vez', 'segunda vez', '', '', '']);
    expect([for (final r in store.snap.readsOf(a)) readNumber(store.snap, a, r.id)], [1, 2, 3, 4, 5]);

    // Números: cada término no seu ano; o sem data, só no total.
    expect([for (final y in [2020, 2022, 2023, 2026]) booksDoneInYear(store.snap, y)], [1, 1, 1, 0]);

    // Apagar a terceira não muda as outras.
    await store.deleteRead(store.snap.readsOf(a)[2]);
    await reopen();
    expect(cycles(a), ['done 2020-01-01..2020-02-01', 'done 2022-06-02..2022-07-01', 'done ?..?', 'reading 2026-03-01..?']);
    expect([written(0), written(1)], ['primeira vez', 'segunda vez']);
  });

  test('não se abrem duas leituras ao mesmo tempo', () async {
    final a = await book();
    await store.startReread(a, startedAt: DateTime(2026, 1, 1));
    await store.startReread(a, startedAt: DateTime(2026, 2, 1));
    await store.reload();
    expect(cycles(a), ['reading 2026-01-01..?']);
  });

  test('leitura passada registrada com outra em andamento não toma o lugar dela', () async {
    final a = await book();
    await store.startReread(a, startedAt: DateTime(2026, 1, 1));
    await store.setCurrentPage(a, 30, now: DateTime(2026, 1, 2));
    await store.addPastRead(a, startedAt: DateTime(2026, 1, 5), finishedAt: DateTime(2026, 1, 9, 12));
    await store.setCurrentPage(a, 45, now: DateTime(2026, 1, 20));
    await reopen();
    expect(cycles(a), ['done 2026-01-05..2026-01-09', 'reading 2026-01-01..?']);
    expect(store.snap.currentPage(store.snap.book(a)!), 45);
  });

  test('um dia só, dito pela pessoa, conta páginas naquele dia; "já li" sem início, não', () async {
    final a = await book('A'), b = await book('B');
    final d = DateTime(2025, 3, 4);
    await store.addPastRead(a, startedAt: d, finishedAt: d);
    await store.addPastRead(b, finishedAt: d.add(const Duration(hours: 12)));
    await reopen();
    PageEvent only(int id) => store.snap.eventsOf(store.snap.readsOf(id).single).single;
    expect((only(a).dated, only(b).dated), (true, false));
    expect(isKnownDate(only(a).at), isTrue);
  });

  test('desfazer uma releitura devolve o que havia, e só isso', () async {
    final a = await book();
    await store.addPastRead(a, startedAt: DateTime(2020, 1, 1), finishedAt: DateTime(2020, 1, 9, 12));
    await store.reload();
    final undo = await store.undoable(a, () => store.startReread(a, startedAt: DateTime(2026, 1, 1)));
    await store.updateBook(a, const BooksCompanion(rating: Value(5)));
    await undo();
    await reopen();
    expect((cycles(a).join(), store.snap.book(a)!.rating), ('done 2020-01-01..2020-01-09', 5.0));
  });
}
