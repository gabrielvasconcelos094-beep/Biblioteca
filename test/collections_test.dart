// Favoritos, livro em várias coleções e ranking: no banco, nas cópias e na tela.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/data/book_repository.dart';
import 'package:biblioteca/data/cover_store.dart';
import 'package:biblioteca/data/library_store.dart';
import 'package:biblioteca/domain/collections.dart';
import 'package:biblioteca/features/books/book_detail_page.dart';
import 'package:biblioteca/features/organize/collection_page.dart';
import 'package:biblioteca/features/organize/organize_pages.dart';
import 'package:biblioteca/services/backup.dart';
import 'package:biblioteca/services/csv_service.dart';
import 'package:biblioteca/services/import/importer.dart';
import 'package:biblioteca/services/import/list_reader.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'support/screens.dart';

void main() {
  late Directory dir;
  final opened = <(AppDatabase, LibraryStore)>[];

  (AppDatabase, LibraryStore) fresh() {
    final db = AppDatabase(NativeDatabase.memory());
    final it = (db, LibraryStore(db));
    opened.add(it);
    return it;
  }

  setUp(() => dir = Directory.systemTemp.createTempSync('bib_col'));
  tearDown(() async {
    for (final (db, store) in opened) {
      store.dispose();
      await db.close();
    }
    opened.clear();
    dir.deleteSync(recursive: true);
  });

  Future<int> book(AppDatabase db, String title) =>
      BookRepository(db).insert(BookDraft(isbn13: null, title: title, status: MetadataStatus.manual));

  /// A coleção [name] pelos títulos, na ordem guardada.
  List<String> order(LibraryStore s, String name) =>
      [for (final b in s.snap.rankedBooks(s.snap.collections.firstWhere((c) => c.name == name).id)) b.title];

  group('no banco', () {
    late AppDatabase db;
    late LibraryStore store;
    late int a, b, c;
    setUp(() async {
      (db, store) = fresh();
      a = await book(db, 'A');
      b = await book(db, 'B');
      c = await book(db, 'C');
    });

    test('o coração cria a coleção, uma só, que continua a mesma com outro nome', () async {
      await store.setFavorite([a], false);
      await store.reload();
      expect(store.snap.favorites, isNull, reason: 'desmarcar não cria nada');
      await store.setFavorite([a], true);
      await store.setFavorite([a, b], true);
      await store.reload();
      expect((store.snap.collections.single.name, store.snap.collections.single.kind), (kFavoritesName, kFavoritesKind));
      await store.renameCollection(store.snap.favorites!.id, 'Do coração');
      await store.setFavorite([c], true);
      await store.setFavorite([a], false);
      await store.reload();
      expect(store.snap.collections, hasLength(1));
      expect(order(store, 'Do coração'), ['B', 'C']);
      expect((store.snap.isFavorite(a), store.snap.isFavorite(c)), (false, true));
    });

    test('uma coleção já chamada Favoritos é adotada', () async {
      final id = await store.createCollection('Outra');
      await store.renameCollection(id, 'favoritos ');
      await store.setFavorite([a], true);
      await store.reload();
      expect((store.snap.favorites!.id, store.snap.collections.length), (id, 1));
    });

    test('ranking: a ordem resiste a tags e coleções salvas, a sair do ranking e a excluir e desfazer', () async {
      final id = await store.createCollection('Top'), other = await store.createCollection('Clube');
      await store.addBooksToCollection(id, [a, b, c]);
      await store.setCollectionRanked(id, true);
      final undo = await store.orderCollection(id, [c, a, b]);
      await store.reload();
      expect(order(store, 'Top'), ['C', 'A', 'B']);
      expect([for (final x in store.snap.booksInCollection(id)) x.id], [c, a, b]);
      expect((store.snap.rankIn(id, c), store.snap.rankIn(id, b), store.snap.rankIn(other, b)), (1, 3, null));

      await store.setBookCollections(c, {id, other});
      await store.reload();
      expect(order(store, 'Top'), ['C', 'A', 'B'], reason: 'pôr noutra coleção não muda o lugar nesta');
      expect(store.snap.collectionIdsOf(c), unorderedEquals([id, other]));

      final back = await store.deleteBook(a);
      await store.reload();
      expect(order(store, 'Top'), ['C', 'B']);
      await back();
      await store.reload();
      expect(order(store, 'Top'), ['C', 'A', 'B']);

      final whole = await store.deleteCollection(id);
      await whole();
      await store.setCollectionRanked(id, false);
      await store.reload();
      expect(order(store, 'Top'), ['C', 'A', 'B']);
      expect(store.snap.rankIn(id, c), isNull);

      final d = await book(db, 'D');
      await store.addBooksToCollection(id, [d]);
      await store.reload();
      expect(order(store, 'Top').last, 'D', reason: 'quem chega vai para o fim');
      await undo();
      await store.reload();
      expect(order(store, 'Top').take(3), ['A', 'B', 'C']);
    });
  });

  group('cópia e planilha', () {
    late AppDatabase db;
    late LibraryStore store;
    late int a, b, c;
    setUp(() async {
      (db, store) = fresh();
      a = await book(db, 'A');
      b = await book(db, 'B');
      c = await book(db, 'C');
      await store.setFavorite([a, c], true);
      await store.reload();
      await store.renameCollection(store.snap.favorites!.id, 'Do coração');
      final top = await store.createCollection('Top: 2026');
      await store.addBooksToCollection(top, [a, b, c]);
      await store.setCollectionRanked(top, true);
      await store.orderCollection(top, [b, c, a]);
      await store.createCollection('Vazia');
      await store.reload();
    });

    test('a cópia de segurança leva favoritos, ranking e ordem', () async {
      final covers = CoverStore(dir, http.Client());
      final f = await BackupService(db, covers).exportToFile(dir);
      final (db2, two) = fresh();
      await BackupService(db2, covers).restore(await BackupService.open(f.readAsBytesSync()));
      await two.reload();
      expect(two.snap.favorites?.name, 'Do coração');
      expect(order(two, 'Do coração'), ['A', 'C']);
      expect(order(two, 'Top: 2026'), ['B', 'C', 'A']);
      expect(two.snap.collections.firstWhere((c) => c.name.startsWith('Top')).ranked, isTrue);
      expect(two.snap.collections, hasLength(3));
    });

    test('a cópia da 1.17, sem esses campos e com uma ligação solta, entra do mesmo jeito', () async {
      final now = await BackupService.open((await BackupService(db, CoverStore(dir, http.Client())).exportToFile(dir)).readAsBytesSync());
      final m = jsonDecode(jsonEncode(now.data)) as Map<String, dynamic>;
      m['version'] = 7;
      for (final x in m['collections'] as List) {
        x as Map
          ..remove('kind')
          ..remove('ranked');
        if (x['name'] == 'Do coração') x['name'] = 'Favoritos';
      }
      for (final x in m['collectionBooks'] as List) {
        (x as Map).remove('position');
      }
      (m['collectionBooks'] as List).add({'collectionId': 999, 'bookId': 888});
      final (db2, two) = fresh();
      await BackupService(db2, CoverStore(dir, http.Client())).restore(await BackupService.open(Uint8List.fromList(utf8.encode(jsonEncode(m)))));
      await two.reload();
      expect(two.snap.favorites?.name, 'Favoritos');
      expect(order(two, 'Favoritos'), ['A', 'C']);
      expect({for (final r in two.snap.collectionBooks) if (r.collectionId != two.snap.favorites!.id) r.position}, {0, 1, 2});
    });

    test('a planilha leva e traz: num aparelho novo, a mesma ordem; no mesmo, nada muda', () async {
      final csv = CsvService.export(store.snap);
      final lib = readList(csv);
      expect((lib.favoritesName, lib.favorites), ('Do coração', 2));
      expect(lib.books.firstWhere((x) => x.title == 'C').ranks, {'Top: 2026': 2});

      final (db2, two) = fresh();
      final rep = await LibraryImporter(two, CoverStore(dir, http.Client())).run(lib);
      expect(two.snap.favorites?.name, 'Do coração');
      expect(order(two, 'Do coração')..sort(), ['A', 'C']);
      expect(order(two, 'Top: 2026'), ['B', 'C', 'A']);
      expect(two.snap.collections, hasLength(2));
      await rep.undo();
      await two.reload();
      expect(two.snap.books, isEmpty);
      expect(two.snap.collections, isEmpty);
      expect(await db2.select(db2.collectionBooks).get(), isEmpty);

      // Aqui a pessoa já mudou a ordem: o arquivo antigo não a desfaz.
      final top = store.snap.collections.firstWhere((c) => c.name.startsWith('Top')).id;
      await store.orderCollection(top, [a, b, c]);
      await LibraryImporter(store, CoverStore(dir, http.Client())).run(lib);
      expect(order(store, 'Top: 2026'), ['A', 'B', 'C']);
      expect(store.snap.collections, hasLength(3));
    });

    test('favoritos de outra lista entram nos daqui, mesmo com outro nome', () async {
      await LibraryImporter(store, CoverStore(dir, http.Client())).run(readList('Título,Autor,Favorito\nB,,sim\nNovo,Alguém,não\n'));
      expect(order(store, 'Do coração'), ['A', 'C', 'B']);
      expect(store.snap.collections, hasLength(3));
    });
  });

  testWidgets('o coração na ficha marca, avisa e desmarca', (t) async {
    final s = await Screens.open(t);
    final id = s.ids['Dom Casmurro']!;
    await s.show(t, BookDetailPage(bookId: id));
    await t.tap(find.byTooltip('Marcar como favorito'));
    await s.settle(t, 5);
    expect(s.store.snap.isFavorite(id), isTrue);
    expect(find.text('Está em Favoritos.'), findsOneWidget);
    await t.tap(find.byTooltip('Tirar dos favoritos'));
    await s.settle(t, 5);
    expect(s.store.snap.isFavorite(id), isFalse);
    await t.tap(find.text('Desfazer').last);
    await s.settle(t, 5);
    expect(s.store.snap.isFavorite(id), isTrue);
    await t.pump(const Duration(seconds: 8));
    await s.close(t);
  });

  testWidgets('os favoritos têm lugar nas coleções antes do primeiro coração', (t) async {
    final s = await Screens.open(t);
    await s.show(t, const CollectionsPage());
    expect(find.text('Escolher favoritos'), findsOneWidget);
    await t.tap(find.text('Escolher favoritos'));
    await s.settle(t, 6);
    await t.enterText(find.byType(TextField).last, 'casmurro');
    await s.settle(t, 2);
    await t.tap(find.text('Dom Casmurro').last);
    await t.pump();
    await t.tap(find.text('Favoritar 1 livro'));
    await s.settle(t, 6);
    expect(find.text('Escolher favoritos'), findsNothing);
    expect(t.getTopLeft(find.text('Favoritos')).dy, lessThan(t.getTopLeft(find.text('Prateleira de poesia')).dy));
    await s.close(t);
  });

  testWidgets('ranking na tela: liga, ordena por estrelas, arrasta e escolhe o lugar', (t) async {
    final s = await Screens.open(t);
    late int id;
    late List<int> books;
    await t.runAsync(() async {
      books = [for (final b in s.store.snap.books.take(4)) b.id];
      id = await s.store.createCollection('Melhores');
      await s.store.addBooksToCollection(id, books);
      for (final (i, b) in books.indexed) {
        await s.store.updateBook(b, BooksCompanion(rating: Value(i + 1.5)));
      }
      await s.store.reload();
    });
    List<int> now() => [for (final b in s.store.snap.rankedBooks(id)) b.id];
    final [a, b, c, d] = books;
    await s.show(t, CollectionPage(id));
    await t.tap(find.text('Ranking'));
    await s.settle(t, 4);
    expect(s.store.snap.collection(id)!.ranked, isTrue);
    expect(now(), books);

    await t.tap(find.text('Classificar por estrelas'));
    await s.settle(t, 4);
    expect(now(), [d, c, b, a]);
    await t.pump(const Duration(seconds: 8));

    // A alça do último, até o topo.
    final grip = find.byIcon(Icons.drag_handle);
    final g = await t.startGesture(t.getCenter(grip.last));
    await t.pump(const Duration(milliseconds: 100));
    for (var i = 0; i < 12; i++) {
      await g.moveBy(const Offset(0, -45));
      await t.pump(const Duration(milliseconds: 40));
    }
    await g.up();
    await t.pump(const Duration(milliseconds: 400));
    await s.settle(t, 5);
    expect(now(), [a, d, c, b]);

    await t.tap(find.text('4'));
    await s.settle(t, 4);
    await t.tap(find.text('Escolher o lugar'));
    await s.settle(t, 4);
    await t.enterText(find.byType(TextField).last, '2');
    await t.tap(find.text('Mudar'));
    await s.settle(t, 6);
    expect(now(), [a, b, d, c]);
    expect(find.text('Agora em 2º lugar.'), findsOneWidget);

    await t.tap(find.text('1'));
    await s.settle(t, 4);
    await t.tap(find.text('Tirar da coleção'));
    await s.settle(t, 5);
    expect(now(), [b, d, c]);
    await t.pump(const Duration(seconds: 8));

    // De volta à lista, a ordem fica guardada.
    await t.tap(find.text('Livros'));
    await s.settle(t, 4);
    expect(s.store.snap.collection(id)!.ranked, isFalse);
    expect(now(), [b, d, c]);
    expect(t.takeException(), isNull);
    await s.close(t);
  });
}
