import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/data/book_repository.dart';
import 'package:biblioteca/data/library_store.dart';
import 'package:biblioteca/domain/shelf_grid.dart';
import 'package:biblioteca/domain/shelf_label.dart';
import 'package:biblioteca/features/shelves/shelves_page.dart';
import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/screens.dart';

/// Letra é coluna, número é fileira: B3 é a segunda coluna, terceira fileira.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late AppDatabase db;
  late LibraryStore store;
  late int sala;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    store = LibraryStore(db);
    await store.reload();
    sala = await store.createBookcase('Sala', 'SA');
    await store.reload();
  });
  tearDown(() async {
    store.dispose();
    await db.close();
  });

  Future<List<String>> labels() async {
    await store.reload();
    return [for (final x in store.snap.shelvesOf(sala)) x.label];
  }

  int id(String label) => store.snap.shelvesOf(sala).firstWhere((x) => x.label == label).id;

  test('o rótulo diz a coluna e a fileira', () {
    expect(ShelfSpot.of('B3'), const ShelfSpot('B', 3));
    expect(ShelfSpot.of('12'), const ShelfSpot('', 12));
    for (final x in ['TOPO', 'A', 'A0', 'AB1', 'A100']) {
      expect(ShelfSpot.of(x), isNull, reason: x);
    }
    expect((spotText('B3'), spotText('2'), spotText('TOPO')), ('coluna B, fileira 3', 'fileira 2', null));
  });

  test('estante de antes, uma pilha só: a B vai para o lado, e a 1 continua embaixo', () async {
    // Como a versão anterior guardava: de cima para baixo, na ordem da criação.
    for (final (i, l) in ['A3', 'A2', 'A1', 'B1'].indexed) {
      await db.into(db.shelves).insert(ShelvesCompanion.insert(bookcaseId: sala, label: l, sortOrder: Value(i)));
    }
    await store.reload();
    final g = gridOf(store.snap, sala);
    expect([g.columns, g.rows, g.up], [['A', 'B'], [3, 2, 1], true]);
    expect((g.shelf('B', 1)?.label, g.shelf('B', 2)), ('B1', null));

    // O que se cria depois entra no lugar certo, sem virar a estante.
    await store.addShelf(sala, 'B2');
    await store.addShelf(sala, 'A4');
    expect(await labels(), ['A4', 'A3', 'A2', 'A1', 'B2', 'B1']);
    await store.addShelf(sala, 'topo');
    expect(gridOf(store.snap, sala).others, isEmpty);
    expect((await labels()).last, 'TOPO');
    expect([for (final x in gridOf(store.snap, sala).others) x.label], ['TOPO']);
  });

  test('uma estante que conta de cima para baixo continua assim; a nova segue o jeito da casa', () async {
    await store.shapeBookcase(sala, add: ['A1', 'A2', 'B1', 'B2'], up: false);
    expect(await labels(), ['A1', 'A2', 'B1', 'B2']);
    await store.addShelf(sala, 'A3');
    expect(await labels(), ['A1', 'A2', 'A3', 'B1', 'B2']);
    expect(countsUp(store.snap), isFalse);
    final other = await store.createBookcase('Quarto', 'QU');
    await store.shapeBookcase(other, add: ['A1', 'A2'], up: true);
    await store.reload();
    expect(countsUp(store.snap), isTrue);
    expect(gridOf(store.snap, sala).up, isFalse, reason: 'cada estante diz o seu');
  });

  test('mudar a forma não mexe em livro nenhum, e desfaz', () async {
    await store.shapeBookcase(sala, add: ['1', '2', '3'], up: true);
    await store.reload();
    final b = await BookRepository(db).insert(const BookDraft(isbn13: null, title: 'Livro', authors: ['A'], status: MetadataStatus.manual));
    await store.reload();
    final two = id('2'), three = id('3');
    await store.assignLocation(b, two);
    await store.reload();

    final undo = await store.shapeBookcase(sala, rename: {id('1'): 'A1', two: 'A2'}, add: ['B1', 'B2'], remove: {two, three}, up: true);
    expect(await labels(), ['A2', 'A1', 'B2', 'B1'], reason: 'a 2 tem um livro: não sai');
    expect(store.snap.locationCode(b), 'SA-A2-01');
    // A etiqueta impressa antes de haver letra ainda leva à prateleira.
    expect(shelfByCode(store.snap, 'SA-2')?.id, two);

    await undo();
    expect(await labels(), ['3', '2', '1']);
    expect(id('3'), three);
    expect(store.snap.locationCode(b), 'SA-2-01');
  });

  testWidgets('montar pela tela: duas colunas, um vão a menos, e B2 ao lado de A2', (t) async {
    final s = await Screens.open(t);
    await s.show(t, const ShelvesPage());
    await t.tap(find.text('Nova estante'));
    await s.settle(t, 6);
    await t.enterText(find.widgetWithText(TextField, 'Nome da estante'), 'Escritório');
    await t.tap(find.byTooltip('Mais uma coluna'));
    await t.tap(find.byTooltip('Menos uma fileira'));
    await s.settle(t, 2);
    await t.ensureVisible(find.byKey(const ValueKey('vao-B3')));
    await t.tap(find.byKey(const ValueKey('vao-B3')));
    await s.settle(t, 2);
    await t.ensureVisible(find.text('Criar com 5 prateleiras'));
    await t.tap(find.text('Criar com 5 prateleiras'));
    await s.settle(t, 8);
    // Abre a estante nova, com as letras no alto e o vão que falta à mão.
    expect(find.text('Escritório'), findsWidgets);
    final a2 = t.getCenter(find.text('A2')), b2 = t.getCenter(find.text('B2'));
    expect(a2.dy, b2.dy);
    expect(b2.dx, greaterThan(a2.dx + 100));
    await t.tap(find.bySemanticsLabel('Criar a prateleira B3'));
    await s.settle(t, 6);
    await t.runAsync(s.store.reload);
    final bc = s.store.snap.bookcases.last;
    expect({for (final x in s.store.snap.shelvesOf(bc.id)) x.label}, {'A1', 'A2', 'A3', 'B1', 'B2', 'B3'});
    await s.close(t);
  });
}
