import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/data/library_store.dart';
import 'package:biblioteca/domain/snapshot.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late LibraryStore store;
  late int a, b, c;

  Future<int> add(String title, {int? pages}) => db.into(db.books).insert(BooksCompanion.insert(
        title: title,
        metadataStatus: 'manual',
        createdAt: DateTime(2026, 1, 1),
        updatedAt: DateTime(2026, 1, 1),
        pageCount: Value(pages),
      ));

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    store = LibraryStore(db);
    a = await add('A', pages: 100);
    b = await add('B', pages: 200);
    c = await add('C');
    await store.reload();
  });
  tearDown(() async => db.close());

  test('status: fluxo lendo → pausado → lido → ler de novo', () async {
    expect(store.snap.statusOf(store.snap.book(a)!), BookStatus.notStarted);
    await store.setStatus(a, BookStatus.reading);
    await store.reload();
    expect(store.snap.statusOf(store.snap.book(a)!), BookStatus.reading);
    await store.setStatus(a, BookStatus.paused);
    await store.reload();
    expect(store.snap.statusOf(store.snap.book(a)!), BookStatus.paused);
    await store.setStatus(a, BookStatus.done);
    await store.reload();
    expect(store.snap.statusOf(store.snap.book(a)!), BookStatus.done);
    expect(store.snap.latestRead(a)!.currentPage, 100);
    await store.setStatus(a, BookStatus.reading); // ler de novo
    await store.reload();
    expect(store.snap.readsOf(a), hasLength(2));
    expect(store.snap.statusOf(store.snap.book(a)!), BookStatus.reading);
    expect(store.snap.currentPage(store.snap.book(a)!), 0);
  });

  test('página final conclui a leitura; sessão registra e atualiza página', () async {
    await store.addSession(b,
        startedAt: DateTime(2026, 3, 1, 20), seconds: 1800, startPage: 0, endPage: 50);
    await store.reload();
    expect(store.snap.statusOf(store.snap.book(b)!), BookStatus.reading);
    expect(store.snap.currentPage(store.snap.book(b)!), 50);
    expect(store.snap.sessionsOf(b), hasLength(1));
    await store.setCurrentPage(b, 999);
    await store.reload();
    expect(store.snap.statusOf(store.snap.book(b)!), BookStatus.done);
  });

  test('desejo e não iniciado', () async {
    await store.setStatus(c, BookStatus.wishlist);
    await store.reload();
    expect(store.snap.statusOf(store.snap.book(c)!), BookStatus.wishlist);
    await store.setStatus(c, BookStatus.reading);
    await store.reload();
    expect(store.snap.book(c)!.wishlist, isFalse);
  });

  test('estantes: código, inserção desloca, reordenar, remover, transferir', () async {
    final bc = await store.createBookcase('Sala', 'lf');
    final s1 = await store.addShelf(bc, 'b2');
    final s2 = await store.addShelf(bc, 'A1');
    await store.assignLocation(a, s1);
    await store.assignLocation(b, s1);
    await store.assignLocation(c, s1, position: 1); // entra na frente
    await store.reload();
    expect(store.snap.locationCode(c), 'LF-B2-01');
    expect(store.snap.locationCode(a), 'LF-B2-02');
    expect(store.snap.locationCode(b), 'LF-B2-03');

    await store.moveWithinShelf(b, 1);
    await store.reload();
    expect(store.snap.locationCode(b), 'LF-B2-01');
    expect(store.snap.locationCode(c), 'LF-B2-02');

    await store.removeLocation(b); // compacta
    await store.reload();
    expect(store.snap.locationCode(b), isNull);
    expect(store.snap.locationCode(c), 'LF-B2-01');
    expect(store.snap.locationCode(a), 'LF-B2-02');

    await store.assignLocation(b, s2);
    await store.transferShelf(s1, s2);
    await store.reload();
    expect(store.snap.locationCode(b), 'LF-A1-01');
    expect(store.snap.locationCode(c), 'LF-A1-02');
    expect(store.snap.locationCode(a), 'LF-A1-03');

    // mover para outra prateleira reaproveita assignLocation (remove da antiga)
    await store.assignLocation(a, s1);
    await store.reload();
    expect(store.snap.locationCode(a), 'LF-B2-01');
    expect(store.snap.locationCode(c), 'LF-A1-02');
    // apagar a estante apaga prateleiras e localizações
    await store.deleteBookcase(bc);
    await store.reload();
    expect(store.snap.locations, isEmpty);
  });

  test('tags e coleções; edição do usuário protege campos', () async {
    await store.setBookTags(a, ['ficção', ' clássico ', 'ficção']);
    await store.reload();
    // "ficção" é a classificação do vocabulário; "clássico", uma tag livre.
    expect(store.snap.tagNamesOf(a), ['clássico', 'Ficção']);
    await store.setBookTags(a, ['ficção']);
    await store.reload();
    expect(store.snap.freeTags, isEmpty);
    expect(store.snap.tagNamesOf(a), ['Ficção']);
    final col = await store.createCollection('Favoritos');
    await store.setBookCollections(a, {col});
    await store.reload();
    expect(store.snap.booksInCollection(col).map((e) => e.id), [a]);
    await store.updateBook(a, const BooksCompanion(title: Value('Novo')), edited: {'title'});
    await store.reload();
    expect(store.snap.book(a)!.userEditedFields, contains('title'));
  });
}
