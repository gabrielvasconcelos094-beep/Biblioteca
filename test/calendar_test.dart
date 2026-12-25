// O calendário: o rastro de cada leitura, o dia esquecido e o ano.
import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/data/book_repository.dart';
import 'package:biblioteca/data/library_store.dart';
import 'package:biblioteca/domain/reading_calendar.dart';
import 'package:biblioteca/domain/snapshot.dart';
import 'package:biblioteca/domain/stats.dart';
import 'package:biblioteca/features/books/calendar_page.dart';
import 'package:biblioteca/features/books/calendar_year_page.dart';
import 'package:biblioteca/features/books/month_grid.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/screens.dart';

void main() {
  group('rastros', () {
    late AppDatabase db;
    late LibraryStore store;
    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      store = LibraryStore(db);
    });
    tearDown(() async {
      store.dispose();
      await db.close();
    });

    Future<int> book(String title) =>
        BookRepository(db).insert(BookDraft(isbn13: null, title: title, pageCount: 300, status: MetadataStatus.manual));
    Future<void> session(int id, DateTime at, int from, int to) =>
        store.addSession(id, startedAt: at, seconds: 1800, startPage: from, endPage: to);
    final march = DateRange.month(2026, 3);

    test('do primeiro ao último dia lido, com as páginas de cada dia', () async {
      final a = await book('A');
      await store.setStatus(a, BookStatus.reading, now: DateTime(2026, 2, 26));
      await store.reload();
      await session(a, DateTime(2026, 2, 26, 21), 0, 20);
      await session(a, DateTime(2026, 3, 2, 8), 20, 50);
      await session(a, DateTime(2026, 3, 2, 22), 50, 60);
      await store.reload();
      final t = bookTrails(store.snap, march).single;
      expect((t.from, t.to, t.finished), (DateTime(2026, 2, 26), DateTime(2026, 3, 2), null));
      expect((t.pagesIn(march), t.daysIn(march)), (40, 1));
      expect(bookTrails(store.snap, DateRange.month(2026, 4)), isEmpty, reason: 'parado não deixa rastro');
    });

    test('livro só marcado como lido aparece no dia em que terminou', () async {
      final a = await book('A');
      await store.addPastRead(a, finishedAt: DateTime(2026, 3, 9, 12));
      await store.reload();
      final t = bookTrails(store.snap, march).single;
      expect((t.from, t.to, t.finished), (DateTime(2026, 3, 9), DateTime(2026, 3, 9), DateTime(2026, 3, 9)));
      final day = dayRecords(store.snap, march)[DateTime(2026, 3, 9)]!;
      expect(day.finished.single.id, a);
    });

    test('duas leituras no mesmo dia nunca dividem a faixa; a que terminou libera a dela', () {
      BookTrail trail(int from, int to) => BookTrail(
          book: _row(from), read: _read(from), from: DateTime(2026, 3, from), to: DateTime(2026, 3, to), days: const {});
      expect(trailLanes([trail(1, 10), trail(3, 5), trail(5, 8), trail(6, 9), trail(11, 12)]), [0, 1, 2, 1, 0]);
    });

    test('intensidade: o tempo vale quando não há páginas, e dia sem leitura é zero', () {
      expect(dayHeat(null, 40), 0);
      expect(dayHeat(const DayRecord(40, 0, []), 40), 1);
      expect(dayHeat(const DayRecord(0, 1800, []), 40, pagesPerHour: 40), .5);
      expect(dayHeat(const DayRecord(1, 0, []), 100), .12, reason: 'um dia lido nunca parece vazio');
      expect(fullDay({DateTime(2026): const DayRecord(30, 0, []), DateTime(2026, 1, 2): const DayRecord(10, 0, [])}), 40);
    });
  });

  testWidgets('registrar no calendário um dia que passou sem anotação', (t) async {
    final s = await Screens.open(t);
    final now = DateTime.now(), month = DateTime(now.year, now.month - 1);
    await s.show(t, CalendarPage(initialMonth: month));
    final before = s.store.snap.sessions.length;
    final free = [for (var d = 1; d <= 28; d++) d].firstWhere((d) => dayStory(s.store.snap, DateTime(month.year, month.month, d)).isEmpty);
    await t.tap(find.descendant(of: find.byType(MonthGrid), matching: find.text('$free')), warnIfMissed: false);
    await s.settle(t, 4);
    expect(find.textContaining('Nada registrado'), findsOneWidget);
    await t.tap(find.text('Registrar leitura'));
    await s.settle(t, 5);
    expect(find.text('O que você leu neste dia?'), findsOneWidget);
    await t.enterText(find.widgetWithText(TextField, 'Título ou autor'), 'crime');
    await s.settle(t, 2);
    await t.tap(find.text('Crime e Castigo').last);
    await s.settle(t, 5);
    await t.enterText(find.widgetWithText(TextField, 'À página'), '240');
    await t.tap(find.widgetWithText(FilledButton, 'Registrar sessão'));
    await s.settle(t, 5);
    final added = s.store.snap.sessions.reduce((a, b) => a.id > b.id ? a : b);
    expect(s.store.snap.sessions, hasLength(before + 1));
    expect(dayOf(added.startedAt), DateTime(month.year, month.month, free));
    await t.pump(const Duration(seconds: 6));
    await s.close(t);
  });

  testWidgets('“Terminei um livro” num dia passado conclui a leitura naquela data', (t) async {
    final s = await Screens.open(t);
    final now = DateTime.now(), day = dayOf(now.subtract(const Duration(days: 1)));
    await t.runAsync(() => s.store.putSetting('congrats', '0'));
    await s.show(t, Scaffold(body: Builder(builder: (c) => TextButton(onPressed: () => openDay(c, day), child: const Text('abrir')))));
    await t.tap(find.text('abrir'));
    await s.settle(t, 4);
    await t.ensureVisible(find.text('Terminei um livro'));
    await t.tap(find.text('Terminei um livro'));
    await s.settle(t, 5);
    await t.enterText(find.widgetWithText(TextField, 'Título ou autor'), 'crime');
    await s.settle(t, 2);
    await t.tap(find.text('Crime e Castigo').last);
    await s.settle(t, 6);
    final read = s.store.snap.latestRead(s.ids['Crime e Castigo']!)!;
    expect((read.status, dayOf(read.finishedAt!)), ('done', day));
    await t.pump(const Duration(seconds: 6));
    await s.close(t);
  });

  testWidgets('“Terminei um livro” com um livro pausado conclui a leitura que estava parada', (t) async {
    final s = await Screens.open(t);
    final id = s.ids['Crime e Castigo']!, day = dayOf(DateTime.now().subtract(const Duration(days: 1)));
    await t.runAsync(() async {
      await s.store.putSetting('congrats', '0');
      await s.store.setStatus(id, BookStatus.paused);
      await s.store.reload();
    });
    final before = s.store.snap.readsOf(id).length;
    await s.show(t, Scaffold(body: Builder(builder: (c) => TextButton(onPressed: () => openDay(c, day), child: const Text('abrir')))));
    await t.tap(find.text('abrir'));
    await s.settle(t, 4);
    await t.ensureVisible(find.text('Terminei um livro'));
    await t.tap(find.text('Terminei um livro'));
    await s.settle(t, 5);
    await t.enterText(find.widgetWithText(TextField, 'Título ou autor'), 'crime');
    await s.settle(t, 2);
    await t.tap(find.text('Crime e Castigo').last);
    await s.settle(t, 6);
    final reads = s.store.snap.readsOf(id);
    expect(reads, hasLength(before));
    expect(reads.any((r) => r.status == 'paused'), isFalse);
    expect(dayOf(s.store.snap.latestRead(id)!.finishedAt!), day);
    await t.pump(const Duration(seconds: 6));
    await s.close(t);
  });

  testWidgets('o ano: tocar num mês volta para ele', (t) async {
    final s = await Screens.open(t);
    await s.show(t, const CalendarPage());
    await t.tap(find.text('${DateTime.now().year}').first);
    await s.settle(t, 4);
    expect(find.byType(CalendarYearPage), findsOneWidget);
    await t.tap(find.text('Mar'));
    await s.settle(t, 5);
    expect(find.text('Março'), findsOneWidget);
    if (DateTime.now().month != 3) {
      await t.tap(find.text('Voltar para hoje'));
      await s.settle(t, 5);
      expect(find.text('Março'), findsNothing);
    }
    await s.close(t);
  });
}

BookRow _row(int id) => BookRow(
    id: id,
    title: 'Livro $id',
    authors: '',
    translators: '',
    userEditedFields: '',
    metadataStatus: MetadataStatus.manual.name,
    acquisition: 'owned',
    wishlist: false,
    createdAt: DateTime(2026),
    updatedAt: DateTime(2026));
ReadRow _read(int id) => ReadRow(id: id, bookId: id, startedAt: DateTime(2026), status: 'reading', currentPage: 0, yearOnly: false, startKnown: true);
