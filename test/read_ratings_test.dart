// A nota é de cada leitura: a do livro é a última que se deu, e cada ano guarda a sua.
import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/data/library_store.dart';
import 'package:biblioteca/domain/favorites.dart';
import 'package:biblioteca/domain/goal_books.dart';
import 'package:biblioteca/domain/goals.dart';
import 'package:biblioteca/domain/origins.dart';
import 'package:biblioteca/domain/reading_plan.dart';
import 'package:biblioteca/domain/report.dart';
import 'package:biblioteca/domain/insights.dart';
import 'package:biblioteca/domain/ratings.dart';
import 'package:biblioteca/domain/rewind.dart';
import 'package:biblioteca/domain/snapshot.dart';
import 'package:biblioteca/domain/stats.dart';
import 'package:biblioteca/features/books/book_detail_page.dart';
import 'package:biblioteca/features/library/library_page.dart';
import 'package:biblioteca/core/widgets.dart';
import 'package:biblioteca/services/backup.dart';
import 'package:biblioteca/data/cover_store.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'support/screens.dart';

void main() {
  group('regras', () {
    late AppDatabase db;
    late LibraryStore store;
    late int id;
    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      store = LibraryStore(db);
      id = await db.into(db.books).insert(BooksCompanion.insert(
          title: 'O livro relido', metadataStatus: 'manual', createdAt: DateTime(2020), updatedAt: DateTime(2020), pageCount: const Value(200)));
      await store.reload();
    });
    tearDown(() => db.close());

    test('a nota de um ano é a dele em toda parte: autores, origens, meta e PDF', () async {
      await store.updateBook(id, const BooksCompanion(authors: Value('["Autora"]'), originCountry: Value('BR')));
      await store.addPastRead(id, finishedAt: DateTime(2016, 3, 1));
      await store.setRating(id, 2);
      await store.reload();
      await store.addPastRead(id, finishedAt: DateTime(2019, 2, 1));
      await store.addPastRead(id, finishedAt: DateTime(2019, 8, 1));
      await store.reload();
      final last = (store.snap.readsOf(id).toList()..sort((a, b) => a.finishedAt!.compareTo(b.finishedAt!))).last;
      await store.setReadRating(last.id, 4);
      await store.reload();
      final s = store.snap;
      expect(s.book(id)!.rating, 4);
      for (final (year, rating) in [(2016, 2.0), (2019, 4.0)]) {
        final r = DateRange.year(year);
        expect(authorStats(s, r).single.rating, rating, reason: '$year');
        expect(originsOf(s, r).all.single.rating, rating);
        for (final list in [[id], <int>[]]) {
          final goal = YearGoal(year: year, books: 1, bookIds: list), now = DateTime(2026, 5, 5);
          final plan = buildPlan(s, goal, now);
          expect([for (final x in goalSections(s, plan)) for (final b in x.books) b.rating], [rating], reason: '$year, lista $list');
          expect(goalBooks(s, plan).single.rating, rating);
          expect(goalReport(s, goal, now).facts.firstWhere((f) => f.$1.contains('ota')).$2, startsWith(rating.toInt().toString()));
        }
      }
    });

    Future<BookRow> book() async {
      await store.reload();
      return store.snap.book(id)!;
    }

    double? inYear(int y) => finishedIn(store.snap, DateRange.year(y)).where((f) => f.book.id == id).lastOrNull?.book.rating;

    test('reler e largar não apaga a nota; largar e dar outra, sim', () async {
      await store.addPastRead(id, finishedAt: DateTime(2020, 5, 10, 12));
      await store.setRating(id, 5);
      expect((await book()).rating, 5);

      await store.startReread(id, startedAt: DateTime(2023, 2, 1));
      expect((await book()).rating, 5, reason: 'começar a reler não tira a nota');
      await store.setStatus(id, BookStatus.gaveUp, now: DateTime(2023, 2, 20));
      final b = await book();
      expect(store.snap.statusOf(b), BookStatus.gaveUp);
      expect(b.rating, 5, reason: 'vale a última nota dada');
      expect([for (final r in store.snap.readsOf(id)) r.rating], [5, null]);

      await store.setRating(id, 3);
      expect((await book()).rating, 3);
      expect(inYear(2020), 5, reason: 'o ano guarda a sua');
      expect(yearStory(store.snap, 2020).rating, 5);
      // Tirada a nota da leitura largada, volta a valer a de antes.
      await store.setRating(id, null);
      expect((await book()).rating, 5);
    });

    test('cada ano com a nota que o livro teve nele; em todos os tempos, a última', () async {
      await store.addPastRead(id, finishedAt: DateTime(2020, 5, 10, 12));
      await store.setRating(id, 5);
      await store.addPastRead(id, finishedAt: DateTime(2023, 8, 2, 12));
      expect((await book()).rating, 5);
      expect(inYear(2023), isNull, reason: 'sem avaliar a releitura, ela não ganha a nota da outra');
      await store.setRating(id, 4);
      expect((await book()).rating, 4);
      expect((inYear(2020), inYear(2023)), (5, 4));
      expect(ratingIn(store.snap, id, 2020), 5);
      expect(favoriteCandidates(store.snap, 2020).single.rating, 5);
      expect(yearRecap(store.snap, const {}, 2020, DateTime(2024)).favorite?.rating, 5);
      expect(meanRating([for (final f in finishedIn(store.snap, const DateRange.all())) f.book]), 4);

      // Corrigir a de 2020 não mexe na do livro.
      await store.setReadRating(store.snap.readsOf(id).first.id, 2.5);
      expect((await book()).rating, 4);
      expect((inYear(2020), inYear(2023)), (2.5, 4));

      // Apagada a releitura, a nota é a da que ficou; e desfazer traz tudo de volta.
      final undo = await store.deleteRead(store.snap.readsOf(id).last);
      expect((await book()).rating, 2.5);
      await undo();
      expect((await book()).rating, 4);
      expect((inYear(2020), inYear(2023)), (2.5, 4));
    });

    test('relido no mesmo ano: vale a última com nota', () async {
      await store.addPastRead(id, finishedAt: DateTime(2020, 2, 10, 12));
      await store.setRating(id, 4.5);
      await store.addPastRead(id, finishedAt: DateTime(2020, 11, 10, 12));
      await store.reload();
      expect(inYear(2020), 4.5);
      await store.setRating(id, 3.5);
      await store.reload();
      expect(inYear(2020), 3.5);
    });

    test('a data mudada pode mudar qual é a última', () async {
      await store.addPastRead(id, finishedAt: DateTime(2020, 5, 10, 12));
      await store.setRating(id, 5);
      await store.addPastRead(id, finishedAt: DateTime(2023, 8, 2, 12));
      await store.setRating(id, 4);
      await store.reload();
      await store.updateReadDates(store.snap.readsOf(id).last.id, null, DateTime(2018, 3, 3, 12));
      expect((await book()).rating, 5);
    });

    test('nota dada antes de haver leitura passa à primeira', () async {
      await store.setRating(id, 4);
      await store.addPastRead(id, finishedAt: DateTime(2021, 5, 10, 12));
      await store.reload();
      expect(inYear(2021), 4);
      // A única leitura apagada: a nota continua no livro, como sempre foi.
      await store.deleteRead(store.snap.readsOf(id).single);
      expect((await book()).rating, 4);
    });

    test('cópia de antes da nota por leitura: nenhum ano muda de número', () async {
      await store.addPastRead(id, finishedAt: DateTime(2020, 5, 10, 12));
      await store.addPastRead(id, finishedAt: DateTime(2022, 5, 10, 12));
      await store.setRating(id, 4.5);
      await store.startReread(id, startedAt: DateTime(2023, 2, 1));
      await store.setStatus(id, BookStatus.gaveUp, now: DateTime(2023, 2, 20));
      final dir = Directory.systemTemp.createTempSync('bib_notas');
      addTearDown(() => dir.deleteSync(recursive: true));
      final service = BackupService(db, CoverStore(dir, MockClient((_) async => http.Response('', 404))));
      final file = await service.exportToFile(dir);
      final content = await BackupService.open(await file.readAsBytes());
      final old = jsonDecode(jsonEncode(content.data)) as Map<String, dynamic>;
      old['version'] = 9;
      for (final r in old['reads'] as List) {
        (r as Map)
          ..remove('rating')
          ..remove('medium');
      }
      for (final b in old['books'] as List) {
        (b as Map)
          ..remove('spineColor')
          ..remove('edition');
      }
      await service.restore(BackupContent(old, const {}));
      final b = await book();
      expect(b.rating, 4.5);
      expect([for (final r in store.snap.readsOf(id)) r.rating], [4.5, 4.5, null], reason: 'a leitura largada não ganha nota que não se deu');
    });
  });

  testWidgets('na biblioteca, no ano e na ficha', (t) async {
    final s = await Screens.open(t);
    final id = s.ids['Dom Casmurro']!;
    await t.runAsync(() async {
      for (final r in s.store.snap.readsOf(id)) {
        await s.store.deleteRead(r);
      }
      await s.store.setRating(id, null);
      await s.store.addPastRead(id, finishedAt: DateTime(2029, 11, 9, 12));
      await s.store.setRating(id, 5);
      await s.store.startReread(id, startedAt: DateTime(2030, 1, 5));
      await s.store.setStatus(id, BookStatus.gaveUp, now: DateTime(2030, 1, 15));
      await s.store.reload();
    });
    final now = DateTime(2030, 3, 10, 12);
    await s.show(t, Scaffold(body: LibraryPage(now: now)));
    await t.enterText(find.byType(TextField).first, 'Dom Casmurro');
    await s.settle(t, 3);
    expect(t.widget<MiniStars>(find.byType(MiniStars)).value, 5);
    expect(find.text('Abandonado'), findsNothing);
    // Com o ano marcado, a nota é a dele, e o mês substitui o ano que já se vê.
    await t.enterText(find.byType(TextField).first, '');
    await s.settle(t, 2);
    await t.ensureVisible(find.byKey(const ValueKey('ano 2029')));
    await t.tap(find.byKey(const ValueKey('ano 2029')));
    await s.settle(t, 2);
    await t.enterText(find.byType(TextField).first, 'Dom Casmurro');
    await s.settle(t, 3);
    expect(t.widget<MiniStars>(find.byType(MiniStars)).value, 5);
    expect(find.text('nov'), findsOneWidget);

    await s.show(t, BookDetailPage(bookId: id));
    expect(find.text('Nota de 2029'), findsOneWidget);
    expect(find.byType(MiniStars, skipOffstage: false), findsOneWidget, reason: 'o histórico mostra a de cada leitura');
    expect(t.takeException(), isNull);
    await s.close(t);
  });
}
