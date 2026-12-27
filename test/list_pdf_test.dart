// A lista em PDF: pódio e lugares no ranking, parede de capas sem ordem.
import 'dart:convert';
import 'dart:io';

import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/features/organize/collection_page.dart';
import 'package:biblioteca/services/report_pdf.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/screens.dart';

int _pages(List<int> pdf) => RegExp(r'/Type /Page ').allMatches(latin1.decode(pdf)).length;

void main() {
  testWidgets('ranking, lista sem ordem, lista pequena e vazia de dados', (t) async {
    final s = await Screens.open(t);
    await t.runAsync(() async {
      final store = s.store, db = store.db;
      final c = await store.createCollection('Os melhores que li');
      await store.addBooksToCollection(c, [for (final b in store.snap.books.take(17)) b.id]);
      // Autor e título longos, sem capa nem país.
      final id = await db.into(db.books).insert(BooksCompanion.insert(
          title: 'Um título muito comprido que não cabe de jeito nenhum em uma linha só da lista, e talvez nem em duas',
          authors: const Value('["Uma Pessoa de Nome Enorme e Vários Sobrenomes", "Outra Pessoa"]'),
          metadataStatus: 'manual', createdAt: DateTime(2030), updatedAt: DateTime(2030)));
      await store.addBooksToCollection(c, [id]);
      await store.setCollectionRanked(c, true);
      await store.reload();
      Future<List<int>> make(String name) async {
        final l = collectionList(store, store.snap.collection(c)!);
        final pdf = await listPdf(l);
        if (visual) File('${Platform.environment['VISUAL_DIR'] ?? 'build/telas'}/$name.pdf').writeAsBytesSync(pdf);
        return pdf;
      }

      final list = collectionList(store, store.snap.collection(c)!);
      expect((list.file, list.ranked, list.books.length), ('biblio-os-melhores-que-li.pdf', true, 18));
      final ranking = await make('lista-ranking');
      expect(_pages(ranking), inInclusiveRange(2, 3));
      expect(ranking.length, lessThan(3000000));
      await store.setCollectionRanked(c, false);
      await store.reload();
      expect(_pages(await make('lista-parede')), inInclusiveRange(2, 3));
      // Um ou dois livros num ranking: sem pódio.
      expect(_pages(await listPdf(BookList(title: 'Só dois', ranked: true, books: list.books.take(2).toList()))), 1);
      expect(_pages(await listPdf(const BookList(title: 'Um', ranked: false, books: [ListedBook(title: 'Sem nada')]))), 1);
    });
    await s.close(t);
  });

  testWidgets('compartilhar oferece o PDF e o texto', (t) async {
    final s = await Screens.open(t);
    late CollectionRow c;
    await t.runAsync(() async {
      final id = await s.store.createCollection('Lista');
      await s.store.addBooksToCollection(id, [s.ids['Dom Casmurro']!]);
      await s.store.reload();
      c = s.store.snap.collection(id)!;
    });
    await s.show(t, Builder(builder: (x) => TextButton(onPressed: () => shareCollection(x, c), child: const Text('abrir'))));
    await t.tap(find.text('abrir'));
    await s.settle(t, 4);
    for (final x in ['Enviar em PDF', 'Guardar o PDF em Downloads', 'Enviar como texto']) {
      expect(find.text(x), findsOneWidget);
    }
    await s.close(t);
  });
}
