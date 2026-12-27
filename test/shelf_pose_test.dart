// Deitar, mover e colorir livros na estante sem estragar a ordem dela, e apagar uma
// estante sem perder livro nenhum.
import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/data/book_repository.dart';
import 'package:biblioteca/data/library_store.dart';
import 'package:biblioteca/domain/shelf_order.dart';
import 'package:biblioteca/domain/shelf_pose.dart';
import 'package:biblioteca/domain/snapshot.dart';
import 'package:biblioteca/features/shelves/shelf_page.dart';
import 'package:biblioteca/features/shelves/shelves_page.dart';
import 'package:biblioteca/features/shelves/spines.dart';
import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'domain_rules_test.dart' show book, titles;
import 'support/screens.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  const v = Pose.v, h = Pose.h, hv = Pose.hv;

  test('trechos e nomes dos lugares', () {
    List<(List<int>, List<int>)> blocks(List<Pose> l) => [for (final b in shelfBlocks(l)) (b.standing, b.pile)];
    expect('${blocks([v, v, v])}', '${[([0, 1, 2], <int>[])]}');
    expect('${blocks([v, v, h, h, v])}', '${[([0, 1], <int>[]), (<int>[], [2, 3]), ([4], <int>[])]}');
    expect('${blocks([v, v, hv, hv, v, hv])}', '${[([0, 1], [2, 3]), ([4], [5])]}');
    expect('${blocks([hv, hv, v])}', '${[(<int>[], [0, 1]), ([2], <int>[])]}', reason: 'sem ninguém em pé antes, ficam na tábua');
    expect(spotNames([v, v]), ['01', '02']);
    expect(spotNames([v, v, hv, h, h, v]), ['V01', 'V02', 'HV01', 'H01', 'H02', 'V03']);
  });

  group('no banco', () {
    late AppDatabase db;
    late LibraryStore store;
    late int sala, a1, a2;
    late List<int> ids;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      store = LibraryStore(db);
      await store.reload();
      sala = await store.createBookcase('Sala', 'SA');
      a1 = await store.addShelf(sala, 'A1');
      a2 = await store.addShelf(sala, 'A2');
      final repo = BookRepository(db);
      ids = [for (final t in ['Um', 'Dois', 'Três', 'Quatro']) await repo.insert(BookDraft(isbn13: null, title: t, authors: const [], status: MetadataStatus.manual))];
      for (final id in ids) {
        await store.assignLocation(id, a1);
      }
      await store.reload();
    });
    tearDown(() async {
      store.dispose();
      await db.close();
    });

    Future<List<String?>> codes() async {
      await store.reload();
      return [for (final id in ids) store.snap.locationCode(id)];
    }

    test('sem ninguém deitado, o código é o de sempre; deitar não muda a ordem, e se desfaz', () async {
      expect(await codes(), ['SA-A1-01', 'SA-A1-02', 'SA-A1-03', 'SA-A1-04']);
      final undo = await store.setPoses({ids[2]: 'hv', ids[3]: 'h'});
      expect(await codes(), ['SA-A1-V01', 'SA-A1-V02', 'SA-A1-HV01', 'SA-A1-H01']);
      expect([for (final b in store.snap.booksOnShelf(a1)) b.id], ids);
      await undo();
      expect(await codes(), ['SA-A1-01', 'SA-A1-02', 'SA-A1-03', 'SA-A1-04']);
    });

    test('reler a prateleira em sequência mantém deitado quem estava deitado', () async {
      await store.setPoses({ids[1]: 'h'});
      await store.applyShelfOrder(a1, [ids[3], ids[1], ids[0], ids[2]]);
      expect(await codes(), ['SA-A1-V02', 'SA-A1-H01', 'SA-A1-V03', 'SA-A1-V01']);
    });

    test('tirar, apagar o livro ou mover, e desfazer, devolve também o jeito de estar', () async {
      await store.setPoses({ids[1]: 'hv'});
      final before = await codes();
      for (final act in <Future<Undo> Function()>[
        () => store.undoableAll([ids[1]], () => store.removeLocation(ids[1])),
        () => store.undoableAll([ids[1]], () => store.assignLocation(ids[1], a2)),
        () => store.deleteBook(ids[1]),
        () => store.deleteShelf(a1),
        () => store.deleteBookcase(sala),
      ]) {
        final undo = await act();
        expect(await codes(), isNot(before));
        await undo();
        expect(await codes(), before);
      }
    });

    test('apagar a estante não apaga livro nenhum, nem leitura, nota ou posse', () async {
      await store.addPastRead(ids[0], finishedAt: DateTime(2024, 5, 2));
      await store.setRating(ids[0], 4);
      await store.setSpineColor(ids[0], 0xFF112233);
      await store.reload();
      final before = [for (final b in store.snap.books) b];
      await store.deleteBookcase(sala);
      await store.reload();
      final s = store.snap;
      expect([for (final b in s.books) b], before);
      expect([for (final b in s.books) b.acquisition], everyElement('owned'));
      expect((s.readsOf(ids[0]).length, s.book(ids[0])!.rating, s.book(ids[0])!.spineColor), (1, 4.0, 0xFF112233));
      expect((s.bookcases.length, s.shelves.length, s.locationOf(ids[0])), (0, 0, null));
    });
  });

  test('cor da lombada: a dita pela pessoa vale mais que a da capa', () {
    BookRow c(int id, String t, int color) => book(id, t, color: color);
    final s = Snapshot(books: [c(1, 'Azul', 0xFF162C55), c(2, 'Branco', 0xFFF7F4EC), c(3, 'Amarelo', 0xFFF0C02E), c(4, 'Preto', 0xFF101010)]);
    expect(titles(arrangeShelf(s, s.books, ShelfOrder.light)), ['Branco', 'Amarelo', 'Azul', 'Preto']);
    final repainted = [s.books[0], s.books[1], s.books[2].copyWith(spineColor: const Value(0xFF000000)), s.books[3]];
    expect(titles(arrangeShelf(s, repainted, ShelfOrder.light)), ['Branco', 'Azul', 'Preto', 'Amarelo']);
  });

  test('cores alternadas: não junta duas da mesma família enquanto houver outra', () {
    final s = Snapshot(books: [
      for (var i = 0; i < 4; i++) book(i + 1, 'v$i', color: 0xFFC9302C),
      for (var i = 0; i < 3; i++) book(i + 10, 'a$i', color: 0xFF2C6FBB),
      for (var i = 0; i < 2; i++) book(i + 20, 'm$i', color: 0xFFF0C02E),
    ]);
    final got = titles(arrangeShelf(s, s.books, ShelfOrder.mixed));
    expect(got.toSet().length, 9);
    for (var i = 1; i < got.length; i++) {
      expect(got[i][0], isNot(got[i - 1][0]), reason: '$got');
    }
  });

  testWidgets('segurar e arrastar move; tocar ou rolar depressa não; desfazer devolve', (t) async {
    final s = await Screens.open(t);
    final snap = s.store.snap;
    final sh = snap.shelves.firstWhere((x) => snap.locationsOn(x.id).length > 3).id;
    List<int> order() => [for (final b in s.store.snap.booksOnShelf(sh)) b.id];
    final was = order();
    await s.show(t, ShelfPage(shelfId: sh));
    final first = t.getCenter(find.byType(BookSpine).first), third = t.getCenter(find.byType(BookSpine).at(2));

    final quick = await t.startGesture(first);
    await t.pump(const Duration(milliseconds: 60));
    await quick.moveTo(third);
    await t.pump();
    await quick.up();
    await s.settle(t, 5);
    expect(order(), was, reason: 'um gesto rápido só rola a fileira');

    final at = t.getCenter(find.byType(BookSpine).first);
    final g = await t.startGesture(at);
    await t.pump(const Duration(milliseconds: 600));
    await g.moveBy(const Offset(10, 0));
    await t.pump();
    await g.moveTo(t.getCenter(find.byType(BookSpine).at(2)) + const Offset(8, 0));
    await t.pump();
    await g.up();
    await s.settle(t, 8);
    expect(order().take(3), [was[1], was[2], was[0]]);
    await t.tap(find.text('Desfazer'));
    await s.settle(t, 8);
    expect(order(), was);
    expect(t.takeException(), isNull);
    await s.close(t);
  });

  testWidgets('da estante aberta, um livro passa de uma prateleira a outra; e “Pôr livros aqui” abre a prateleira', (t) async {
    final s = await Screens.open(t);
    final snap = s.store.snap;
    final bc = snap.bookcases.firstWhere((c) => snap.shelvesOf(c.id).any((x) => snap.locationsOn(x.id).isEmpty) && snap.shelvesOf(c.id).any((x) => snap.locationsOn(x.id).isNotEmpty));
    final empty = snap.shelvesOf(bc.id).firstWhere((x) => snap.locationsOn(x.id).isEmpty);
    await s.show(t, BookcasePage(bookcaseId: bc.id));
    final spine = t.widget<BookSpine>(find.byType(BookSpine).first).book;
    final g = await t.startGesture(t.getCenter(find.byType(BookSpine).first));
    await t.pump(const Duration(milliseconds: 600));
    await g.moveBy(const Offset(0, -10));
    await t.pump();
    await g.moveTo(t.getCenter(find.text('Pôr livros aqui').first));
    await t.pump();
    await g.up();
    await s.settle(t, 8);
    expect(s.store.snap.locationOf(spine.id)?.shelfId, empty.id);
    await t.tap(find.byIcon(Icons.add).hitTestable().first);
    await s.settle(t, 6);
    expect(find.byType(ShelfPage), findsOneWidget);
    expect(find.text('Ler com a câmera'), findsOneWidget);
    expect(t.takeException(), isNull);
    await s.close(t);
  });
}
