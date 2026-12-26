// O acervo: o que é da pessoa, o que já foi lido e o que espera, por classificação.
import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/data/book_repository.dart';
import 'package:biblioteca/data/library_store.dart';
import 'package:biblioteca/domain/library_query.dart';
import 'package:biblioteca/domain/possession.dart';
import 'package:biblioteca/domain/shelf_stats.dart';
import 'package:biblioteca/domain/snapshot.dart';
import 'package:biblioteca/domain/vocabulary.dart';
import 'package:biblioteca/features/stats/charts.dart';
import 'package:biblioteca/features/stats/stats_page.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/screens.dart';

void main() {
  group('contas', () {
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

    Set<int> ids(String codes) => {for (final c in codes.split(' ')) if (c.isNotEmpty) store.snap.allTags.singleWhere((t) => t.code == c).id};
    Future<int> add(String title, {String author = 'Autora', String classes = '', double? rating, bool read = false, String have = 'owned', BookStatus? status}) async {
      final b = await BookRepository(db).insert(BookDraft(isbn13: null, title: title, authors: [author], status: MetadataStatus.manual));
      if (read) await store.setStatus(b, BookStatus.done, now: DateTime(2025, 5, 5));
      if (status != null) await store.setStatus(b, status);
      await store.updateBook(b, BooksCompanion(rating: Value(rating), acquisition: Value(have)));
      await store.changeTags({b: (add: ids(classes), remove: const <int>{})});
      await store.reload();
      return b;
    }

    List<BookRow> owned() => [for (final b in store.snap.books) if (hasPrint(b)) b];
    ShelfAxis axis(String code) => ShelfAxis.all(store.snap).singleWhere((a) => a.dimension?.code == code);

    test('só conta o que é da pessoa: emprestado, alugado e o que ela não tem ficam fora; querer ler não muda nada', () async {
      final a = await add('Tenho'), b = await add('Comprei', have: 'purchased');
      final c = await add('Tenho e quero ler', status: BookStatus.wishlist);
      await add('Só quero', have: 'none', status: BookStatus.wishlist);
      for (final x in ['borrowed', 'rented', 'none']) {
        await add(x, have: x, read: true);
      }
      expect(owned().map((x) => x.id).toSet(), {a, b, c});
    });

    test('tirar do acervo não mexe nas leituras, tira de "sem lugar", e desfaz cada um como era', () async {
      final a = await add('A', read: true, rating: 4), b = await add('B', have: 'purchased');
      await store.updateBook(b, const BooksCompanion(price: Value(30)));
      await store.reload();
      final undo = await store.setPossession([a, b], print: false);
      await store.reload();
      expect(owned(), isEmpty);
      expect((store.snap.readsOf(a).single.status, store.snap.book(a)!.rating, store.snap.book(b)!.price), ('done', 4, 30));
      expect(const BookFilter(unplaced: true).apply(store.snap), isEmpty);
      await undo();
      await store.reload();
      expect((store.snap.book(a)!.acquisition, store.snap.book(b)!.acquisition), ('owned', 'purchased'));
    });

    test('cada parte diz quantos há e quantos já foram lidos, contando a mais ampla', () async {
      await add('A', classes: 'soneto morte', read: true);
      await add('B', classes: 'poesia morte');
      await add('C', classes: 'conto');
      final l = shelfSlices(store.snap, owned(), axis(kDimForm));
      expect([for (final x in l) (x.name, x.books.length, x.read)], [('Poesia', 2, 1), ('Conto', 1, 0), ('Poesia lírica', 1, 1), ('Soneto', 1, 1)]);
      // Um autor com um livro só não vira lista.
      await add('D', author: 'Outra');
      expect(shelfSlices(store.snap, owned(), ShelfAxis.author).single.name, 'Autora');
    });

    test('de ponta a ponta: tudo lido, com três ou mais; nada aberto, com dois ou mais', () async {
      for (var i = 0; i < 3; i++) {
        await add('L$i', classes: 'cordel', read: true);
      }
      await add('X', classes: 'manga guerra');
      await add('Y', classes: 'manga guerra');
      await add('Z', classes: 'guerra', status: BookStatus.reading);
      final e = shelfEnds(store.snap, owned());
      // Cordel faz parte de Poesia: são os mesmos livros, e um nome basta.
      expect(e.done, hasLength(1));
      expect(e.closed.map((x) => x.books.length), [2]);
      expect(['Mangá', 'Quadrinhos'], contains(e.closed.single.name), reason: 'Guerra já foi aberta');
    });

    test('o que espera na estante se parece com o que agradou: duas coisas em comum, e o motivo', () async {
      final loved = await add('Amado', author: 'X', classes: 'ficcao solidao memoria modernismo', rating: 5, read: true);
      await add('Morno', author: 'Y', classes: 'ficcao guerra poder', rating: 2, read: true);
      final yes = await add('Parecido', author: 'Z', classes: 'ficcao solidao memoria');
      await add('Uma coisa só', author: 'W', classes: 'ficcao solidao');
      await add('Como o morno', author: 'V', classes: 'ficcao guerra poder');
      await add('De outra pessoa', author: 'U', classes: 'ficcao solidao memoria modernismo', have: 'borrowed');
      // Outra edição de um livro já lido não espera: só se pareceria consigo mesma.
      await add('Amado: edição de bolso', author: 'X', classes: 'ficcao solidao memoria modernismo');
      final m = shelfMatches(store.snap, owned()).single;
      expect((m.book.id, m.like.id), (yes, loved));
      expect({for (final t in m.shared) t.name}, {'Solidão', 'Memória'});
    });
  });

  testWidgets('na aba: escolher por onde olhar, e marcar o que não está com a pessoa', (t) async {
    final s = await Screens.open(t);
    await s.show(t, const StatsPage());
    await t.tap(find.text('Acervo'));
    await s.settle(t, 4);
    expect(find.textContaining('Você já leu 19 deles', findRichText: true), findsOneWidget);
    expect(find.text('32'), findsWidgets, reason: 'o total do acervo');
    await t.scrollUntilVisible(find.widgetWithText(ChoiceChip, 'Idioma'), 300, scrollable: find.byType(Scrollable).first);
    await s.settle(t, 2);
    await t.tap(find.widgetWithText(ChoiceChip, 'Idioma'));
    await s.settle(t, 2);
    expect(find.descendant(of: find.byType(BarRow), matching: find.text('Português')), findsOneWidget);
    expect(find.text('7 de 12'), findsOneWidget);
    await t.scrollUntilVisible(find.text('Marcar livros que não estão com você'), 400, scrollable: find.byType(Scrollable).first);
    await s.settle(t, 2);
    await t.tap(find.text('Marcar livros que não estão com você'));
    await s.settle(t, 8);
    await t.enterText(find.byType(TextField), 'vidas');
    await s.settle(t, 2);
    await t.tap(find.text('Vidas Secas').last);
    await s.settle(t, 2);
    await t.tap(find.text('Tirar 1 livro do acervo'));
    await s.settle(t, 8);
    await t.runAsync(s.store.reload);
    expect(s.store.snap.book(s.ids['Vidas Secas']!)!.acquisition, 'none');
    await s.settle(t, 2);
    expect(find.text('Desfazer'), findsOneWidget);
    await s.close(t);
  });
}
