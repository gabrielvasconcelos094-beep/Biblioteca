// Dois exemplares do mesmo livro, com o mesmo ISBN: cadastro, ficha, cópia de segurança,
// planilha e importação.
import 'dart:io';

import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/data/book_repository.dart';
import 'package:biblioteca/data/cover_store.dart';
import 'package:biblioteca/data/library_store.dart';
import 'package:biblioteca/domain/copies.dart';
import 'package:biblioteca/features/books/book_detail_page.dart';
import 'package:biblioteca/services/backup.dart';
import 'package:biblioteca/services/csv_service.dart';
import 'package:biblioteca/services/import/importer.dart';
import 'package:biblioteca/services/import/incoming.dart';
import 'package:biblioteca/services/import/list_reader.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'support/screens.dart';

const _isbn = '9788535914849';

BookDraft _copy(String translator, String publisher) => BookDraft(
    isbn13: _isbn, title: 'O Romance', authors: const ['Autora Inventada'], translators: [translator], publisher: publisher, pageCount: 300, status: MetadataStatus.manual);

void main() {
  late Directory dir;
  late AppDatabase db;
  late LibraryStore store;
  setUp(() async {
    dir = Directory.systemTemp.createTempSync('bib_copies');
    db = AppDatabase(NativeDatabase.memory());
    store = LibraryStore(db);
  });
  tearDown(() async {
    store.dispose();
    await db.close();
    dir.deleteSync(recursive: true);
  });
  CoverStore covers() => CoverStore(dir, http.Client());

  Future<(int, int)> two() async {
    final a = await BookRepository(db).insert(_copy('Fulana', 'Casa Velha')), b = await BookRepository(db).insert(_copy('Beltrano', 'Casa Nova'));
    await store.addPastRead(a, finishedAt: DateTime(2020, 5, 5, 12));
    await store.reload();
    return (a, b);
  }

  test('a cópia de segurança guarda e devolve os dois, cada um com o seu ISBN', () async {
    final (a, b) = await two();
    final svc = BackupService(db, covers());
    final file = await svc.exportToFile(dir);
    await svc.restore(await BackupService.open(file.readAsBytesSync()));
    await store.reload();
    expect({for (final x in store.snap.books) x.id: x.isbn13}, {a: _isbn, b: _isbn});
    expect(copiesOf(store.snap, store.snap.book(a)!).single.id, b);
  });

  test('a planilha do Biblio leva os dois a outro aparelho, e trazê-la de novo não repete nenhum', () async {
    await two();
    final csv = CsvService.export(store.snap);
    final other = AppDatabase(NativeDatabase.memory()), there = LibraryStore(other);
    await there.reload();
    for (var i = 0; i < 2; i++) {
      final lib = readList(csv);
      expect(LibraryImporter.plan(there.snap, lib.books, copies: LibraryImporter.copiesApart(lib.source)).fresh, hasLength(i == 0 ? 2 : 0));
      await LibraryImporter(there, covers()).run(lib);
      await there.reload();
      expect([for (final b in there.snap.books) b.translators], ['["Fulana"]', '["Beltrano"]']);
      expect([for (final b in there.snap.books) there.snap.readsOf(b.id).length], [1, 0], reason: 'a leitura fica no exemplar lido');
    }
    there.dispose();
    await other.close();
  });

  test('numa lista comum, o ISBN repetido continua sendo um livro só', () async {
    await store.reload();
    final b = IncomingBook(title: 'O Romance', authors: const ['Autora Inventada'], isbn13: _isbn), c = IncomingBook(title: 'O Romance', authors: const ['Autora Inventada'], isbn13: _isbn);
    final rep = await LibraryImporter(store, covers()).run(IncomingLibrary(IncomingSource.sheet, [b, c]));
    expect(rep.added, hasLength(1));
  });

  test('apagar um exemplar não cancela a busca que o outro espera', () async {
    final (a, b) = await two();
    await db.into(db.pendingLookups).insert(PendingLookupsCompanion.insert(isbn13: _isbn, nextTryAt: DateTime(2026)));
    await store.deleteBook(a);
    expect(await db.select(db.pendingLookups).get(), hasLength(1));
    await store.deleteBook(b);
    expect(await db.select(db.pendingLookups).get(), isEmpty);
  });

  testWidgets('a ficha mostra o outro exemplar e leva a ele', (t) async {
    final s = await Screens.open(t);
    late int a, b;
    await t.runAsync(() async {
      a = await BookRepository(s.db).insert(_copy('Fulana', 'Casa Velha'));
      b = await BookRepository(s.db).insert(_copy('Beltrano', 'Casa Nova'));
      await s.store.reload();
    });
    await s.show(t, BookDetailPage(bookId: a));
    await t.scrollUntilVisible(find.text('Outro exemplar'), 300, scrollable: find.byType(Scrollable).first);
    final row = find.text('Tradução de Beltrano, Casa Nova');
    await t.ensureVisible(row);
    await s.settle(t, 2);
    await t.tap(row);
    await s.settle(t, 6);
    expect(t.widget<BookDetailPage>(find.byType(BookDetailPage).last).bookId, b);
    await t.tap(find.byTooltip('Mais opções').last);
    await s.settle(t, 3);
    await t.tap(find.text('Cadastrar outro exemplar'));
    await s.settle(t, 8);
    expect(find.textContaining('Outro exemplar com o mesmo ISBN'), findsOneWidget);
    expect(t.takeException(), isNull);
    await s.close(t);
  });

  testWidgets('sem ISBN: a ficha do outro exemplar abre com o que é da obra', (t) async {
    final s = await Screens.open(t);
    late int a;
    await t.runAsync(() async {
      a = await BookRepository(s.db).insert(const BookDraft(
          isbn13: null, title: 'O Romance', authors: ['Autora Inventada'], translators: ['Fulana'], publisher: 'Casa Velha', seriesName: 'Ciclo', seriesIndex: 2, originCountry: 'CO', status: MetadataStatus.manual));
      await s.store.reload();
    });
    await s.show(t, BookDetailPage(bookId: a));
    await t.tap(find.byTooltip('Mais opções').last);
    await s.settle(t, 3);
    await t.tap(find.text('Cadastrar outro exemplar'));
    await s.settle(t, 5);
    expect(find.text('Casa Velha'), findsNothing);
    final save = find.text('Adicionar à biblioteca');
    await Scrollable.ensureVisible(t.element(save));
    await t.pump();
    await t.tap(save);
    await s.settle(t, 10);
    final b = s.store.snap.books.firstWhere((b) => b.title == 'O Romance' && b.id != a);
    expect((b.seriesName, b.seriesIndex, b.originCountry, b.translators, b.publisher), ('Ciclo', 2.0, 'CO', '[]', null));
    await s.close(t);
  });
}
