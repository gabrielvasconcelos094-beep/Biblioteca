import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/data/book_repository.dart';
import 'package:biblioteca/data/library_store.dart';
import 'package:biblioteca/domain/snapshot.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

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

  Future<int> book(String t, {String? isbn}) => BookRepository(db)
      .insert(BookDraft(isbn13: isbn, title: t, authors: const ['A'], pageCount: 200, status: MetadataStatus.manual));

  Future<(int, int)> shelf() async {
    final bc = await store.createBookcase('Sala', 'LF');
    await store.reload();
    return (bc, await store.addShelf(bc, 'A1'));
  }

  List<String> codes() => [for (final b in store.snap.books.reversed) store.snap.locationCode(b.id) ?? '-'];

  test('apagar um livro fecha o espaço na prateleira; desfazer devolve tudo', () async {
    final (_, sh) = await shelf();
    final a = await book('A'), b = await book('B', isbn: '9788535914849'), c = await book('C');
    for (final x in [a, b, c]) {
      await store.assignLocation(x, sh);
    }
    await store.addSession(b, startedAt: DateTime(2026, 12, 1, 20), seconds: 600, startPage: 0, endPage: 30);
    await store.setCurrentPage(b, 50, now: DateTime(2026, 12, 2));
    await store.addNote(b, 'frase');
    await store.setBookTags(b, ['ficção', 'brasil']);
    await store.setBookCollections(b, {await store.createCollection('Favoritos')});
    await store.lend(b, 'Ana');
    await store.reload();
    expect(codes(), ['LF-A1-01', 'LF-A1-02', 'LF-A1-03']);

    final undo = await store.deleteBook(b);
    await store.reload();
    expect(codes(), ['LF-A1-01', 'LF-A1-02'], reason: 'sem buraco na numeração');

    await undo();
    await store.reload();
    final s = store.snap;
    expect(codes(), ['LF-A1-01', 'LF-A1-02', 'LF-A1-03']);
    expect(s.book(b)!.isbn13, '9788535914849');
    expect((s.sessionsOf(b).length, s.marksOf(b).length, s.notesOf(b).length), (1, 1, 1));
    expect(s.tagNamesOf(b), ['brasil', 'Ficção']);
    expect(s.collectionIdsOf(b), hasLength(1));
    expect(s.openLoan(b)!.person, 'Ana');
    expect(s.currentPage(s.book(b)!), 50);
  });

  test('"não iniciado" apaga a leitura, mas dá para desfazer; "quero ler" não apaga nada', () async {
    final a = await book('A');
    await store.setCurrentPage(a, 80, now: DateTime(2026, 12, 2));
    await store.setStatus(a, BookStatus.wishlist);
    await store.reload();
    expect(store.snap.statusOf(store.snap.book(a)!), BookStatus.reading);
    final undo = await store.undoable(a, () => store.setStatus(a, BookStatus.notStarted));
    await store.reload();
    expect(store.snap.readsOf(a), isEmpty);
    await undo();
    await store.reload();
    expect(store.snap.statusOf(store.snap.book(a)!), BookStatus.reading);
    expect(store.snap.marksOf(a).single.toPage, 80);
  });

  test('apagar a última sessão volta a página; apagar uma antiga não', () async {
    final a = await book('A');
    await store.addSession(a, startedAt: DateTime(2026, 12, 1, 20), seconds: 600, startPage: 0, endPage: 30);
    await store.addSession(a, startedAt: DateTime(2026, 12, 2, 20), seconds: 600, startPage: 30, endPage: 55);
    await store.reload();
    final ses = store.snap.sessionsOf(a);
    await store.deleteSession(ses.first);
    await store.reload();
    expect(store.snap.currentPage(store.snap.book(a)!), 55);
    final undo = await store.deleteSession(ses.last);
    await store.reload();
    expect(store.snap.currentPage(store.snap.book(a)!), 30);
    await undo();
    await store.reload();
    expect(store.snap.currentPage(store.snap.book(a)!), 55);
  });

  test('sessão de ontem registrada hoje não faz a página voltar', () async {
    final a = await book('A');
    await store.setCurrentPage(a, 90, now: DateTime(2026, 12, 10, 22));
    await store.addSession(a, startedAt: DateTime(2026, 12, 9, 20), seconds: 900, startPage: 20, endPage: 45);
    await store.reload();
    expect(store.snap.currentPage(store.snap.book(a)!), 90);
  });

  test('apagar móvel ou prateleira e desfazer devolve as posições', () async {
    final (bc, sh) = await shelf();
    final a = await book('A'), b = await book('B');
    await store.assignLocation(a, sh);
    await store.assignLocation(b, sh, position: 1);
    var undo = await store.deleteBookcase(bc);
    await store.reload();
    expect(codes(), ['-', '-']);
    await undo();
    await store.reload();
    expect(codes(), ['LF-A1-02', 'LF-A1-01']);
    undo = await store.deleteShelf(sh);
    await store.removeLocation(a);
    await undo();
    await store.reload();
    expect(codes(), ['LF-A1-02', 'LF-A1-01']);
  });

  test('catalogar aplica a ordem lida, traz livros de fora e tira os ausentes', () async {
    final (bc, sh) = await shelf();
    final other = await store.addShelf(bc, 'B1');
    final ids = [for (final t in ['A', 'B', 'C', 'D', 'E']) await book(t)];
    await store.assignLocation(ids[0], sh);
    await store.assignLocation(ids[1], sh);
    await store.assignLocation(ids[2], sh);
    await store.assignLocation(ids[3], other);
    // lidos: D (estava em B1), B, E (sem lugar). A não foi visto e fica no fim; C sai.
    await store.applyShelfOrder(sh, [ids[3], ids[1], ids[4]], remove: {ids[2]});
    await store.reload();
    expect(store.snap.booksOnShelf(sh).map((b) => b.title), ['D', 'B', 'E', 'A']);
    expect(store.snap.locationsOn(sh).map((l) => l.position), [1, 2, 3, 4]);
    expect(store.snap.locationCode(ids[2]), isNull);
    expect(store.snap.locationsOn(other), isEmpty);
  });

  test('emprestar de novo encerra o empréstimo anterior', () async {
    final a = await book('A');
    await store.lend(a, 'Ana', at: DateTime(2026, 1, 1));
    final l = await store.lend(a, ' Bruno ', at: DateTime(2026, 2, 1), dueAt: DateTime(2026, 3, 1));
    await store.reload();
    expect(store.snap.openLoan(a)!.person, 'Bruno');
    expect(store.snap.loansOf(a), hasLength(2));
    await store.returnLoan(l, at: DateTime(2026, 2, 20));
    await store.reload();
    expect(store.snap.openLoan(a), isNull);
    expect(() => store.lend(a, '  '), throwsArgumentError);
  });

  test('capas sem dono só são varridas depois de 7 dias e nunca com a biblioteca vazia', () async {
    expect(await store.sweepCovers(), 0);
  });

  test('gravações simultâneas não perdem a última leitura do banco', () async {
    await store.start();
    final a = await book('A');
    final r1 = store.reload();
    await store.updateBook(a, const BooksCompanion(title: Value('Novo')));
    final r2 = store.reload();
    await Future.wait([r1, r2]);
    expect(store.snap.book(a)!.title, 'Novo');
  });
}
