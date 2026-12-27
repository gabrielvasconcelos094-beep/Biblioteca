import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/domain/snapshot.dart';
import 'package:biblioteca/features/home/home_invites.dart';
import 'package:biblioteca/features/settings/backup_page.dart';
import 'package:biblioteca/features/settings/import_page.dart';
import 'package:biblioteca/services/import/incoming.dart';
import 'package:book_lookup/book_lookup.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isbn_core/isbn_core.dart';

import 'support/sample_incoming.dart';
import 'support/screens.dart';

class _Found implements BookMetadataProvider {
  int asked = 0;
  @override
  String get id => 'fonte';
  @override
  Future<ProviderResult> lookup(Isbn13 isbn) async {
    asked++;
    return ProviderFound('fonte', BookMetadata(isbn13: isbn, title: 'Achado', authors: const ['Autora'], pageCount: 99, languageCode: 'pt'), '{}');
  }

  @override
  ProviderResult parse(Isbn13 isbn, String body) => const ProviderNotFound('fonte');
}

const _otherEdition = IncomingLibrary(IncomingSource.goodreads, [
  IncomingBook(
      title: 'Pride and Prejudice',
      authors: ['Jane Austen'],
      isbn13: '9780141439518',
      publisher: 'Penguin',
      pages: 435,
      rating: 5,
      reads: [IncomingRead('done')],
      notes: [IncomingNote('thought', 'Relido em voz alta.')]),
  IncomingBook(title: 'Dracula', authors: ['Bram Stoker'], isbn13: '9780141439846'),
]);

/// Espera acontecer, e não um tempo fixo: com a máquina cheia, gravar demora mais.
Future<void> _until(WidgetTester t, Screens s, bool Function() done) async {
  for (var i = 0; i < 60 && !done(); i++) {
    await s.settle(t, 10);
  }
}

void main() {
  testWidgets('confere, traz, mostra o resultado e desfaz', (t) async {
    final s = await Screens.open(t);
    final before = s.store.snap.books.length;
    await s.show(t, ImportReviewPage(sampleIncoming()));
    expect(find.text('16 livros vieram do Bookmory'), findsOneWidget);
    expect(find.text('Trazer 9 livros'), findsOneWidget);
    expect(find.text('Completar os 7 que já estão aqui', skipOffstage: false), findsOneWidget);

    await t.tap(find.text('Trazer 9 livros'));
    await _until(t, s, () => find.text('9 livros chegaram').evaluate().isNotEmpty);
    expect(find.text('9 livros chegaram'), findsOneWidget);
    expect(s.store.snap.books, hasLength(before + 9));
    final wished = s.store.snap.books.firstWhere((b) => b.title == 'Memorial do Convento');
    expect(s.store.snap.statusOf(wished), BookStatus.wishlist);

    await t.tap(find.text('Desfazer'));
    await s.settle(t, 3);
    await t.tap(find.text('Desfazer').last); // confirmação
    await _until(t, s, () => s.store.snap.books.length == before);
    await s.settle(t, 10);
    expect(s.store.snap.books, hasLength(before));
    await s.close(t);
  });

  testWidgets('“quero ler” pode virar livro que já se tem; sem completar, os daqui ficam como estão', (t) async {
    final s = await Screens.open(t);
    final had = {for (final b in s.store.snap.books) b.id: b};
    await s.show(t, ImportReviewPage(sampleIncoming()));
    final complete = find.byType(SwitchListTile);
    await t.scrollUntilVisible(complete, 200, scrollable: find.byType(Scrollable).first);
    await t.tap(complete);
    await s.settle(t, 2);
    await t.scrollUntilVisible(find.textContaining('Já tenho: '), 200, scrollable: find.byType(Scrollable).first);
    await t.tap(find.textContaining('Já tenho: '));
    await s.settle(t, 2);
    await t.tap(find.text('Trazer 9 livros'));
    await s.settle(t, 40);
    final snap = s.store.snap;
    final wished = snap.books.firstWhere((b) => b.title == 'Memorial do Convento');
    expect((snap.statusOf(wished), wished.acquisition), (BookStatus.wishlist, 'owned'));
    for (final e in had.entries) {
      expect(snap.book(e.key), e.value);
    }
    await s.close(t);
  });

  testWidgets('livro que já está aqui em outra edição: junta as leituras sem misturar as edições', (t) async {
    final s = await Screens.open(t);
    BookRow own() => s.store.snap.books.firstWhere((b) => b.title == 'Pride and Prejudice');
    final id = own().id, isbn = own().isbn13, n = s.store.snap.books.length;
    expect(isbn, isNot('9780141439518'));
    await t.runAsync(() async {
      await s.db.customStatement('UPDATE books SET publisher = NULL, rating = NULL WHERE id = $id');
      await s.store.reload();
    });

    // juntando (o padrão): nada se repete, e os dados da edição não se misturam
    await s.show(t, const ImportReviewPage(_otherEdition));
    expect(find.text('Trazer 1 livro'), findsOneWidget);
    await t.scrollUntilVisible(find.text('Juntar com a edição daqui'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.textContaining('Pride and Prejudice já está na biblioteca com outro ISBN'), findsOneWidget);
    await t.tap(find.text('Trazer 1 livro'));
    await s.settle(t, 40);
    expect(s.store.snap.books, hasLength(n + 1));
    expect((own().id, own().isbn13, own().publisher, own().rating), (id, isbn, null, 5.0));
    expect(s.store.snap.notesOf(id).map((n) => n.body), contains('Relido em voz alta.'));
    expect(find.textContaining('O app volta a procurar quando houver internet'), findsOneWidget);

    await t.tap(find.text('Desfazer'));
    await s.settle(t, 3);
    await t.tap(find.text('Desfazer').last);
    await s.settle(t, 40);
    expect(s.store.snap.books, hasLength(n));
    expect(own().rating, isNull);

    await s.close(t);
  });

  testWidgets('sem juntar, as duas edições ficam', (t) async {
    final s = await Screens.open(t);
    await s.show(t, const ImportReviewPage(_otherEdition));
    await t.scrollUntilVisible(find.text('Juntar com a edição daqui'), 200, scrollable: find.byType(Scrollable).first);
    await t.tap(find.text('Juntar com a edição daqui'));
    await s.settle(t, 2);
    await t.tap(find.text('Trazer 2 livros'));
    await s.settle(t, 40);
    expect(s.store.snap.books.where((b) => b.title == 'Pride and Prejudice'), hasLength(2));
    await s.close(t);
  });

  testWidgets('nada de novo: o botão não promete o que não vai fazer', (t) async {
    final s = await Screens.open(t);
    final one = s.store.snap.books.first;
    await s.show(t, ImportReviewPage(IncomingLibrary(IncomingSource.sheet, [IncomingBook(title: one.title, isbn13: one.isbn13)])));
    await t.scrollUntilVisible(find.byType(SwitchListTile), 200, scrollable: find.byType(Scrollable).first);
    await t.tap(find.byType(SwitchListTile));
    await s.settle(t, 2);
    expect(t.widget<FilledButton>(find.widgetWithText(FilledButton, 'Nada de novo neste arquivo')).onPressed, isNull);
    await s.close(t);
  });

  testWidgets('capas e dados que faltam são buscados depois, uma vez por livro', (t) async {
    final source = _Found();
    final s = await Screens.open(t, sample: false, sources: [source]);
    await s.show(
        t,
        const ImportReviewPage(IncomingLibrary(IncomingSource.goodreads, [
          IncomingBook(title: 'Um', authors: ['A'], isbn13: '9788535914849', language: 'pt', pages: 10),
          IncomingBook(title: 'Dois', authors: ['B'], isbn13: '9782070360024'),
          IncomingBook(title: 'Sem código', authors: ['C']),
        ])));
    await t.tap(find.text('Trazer 3 livros'));
    await s.settle(t, 40);
    expect(source.asked, 2);
    final two = s.store.snap.books.firstWhere((b) => b.isbn13 == '9782070360024');
    expect((two.title, two.pageCount), ('Dois', 99)); // o título do arquivo fica
    expect(await t.runAsync(() => s.db.select(s.db.pendingLookups).get()), isEmpty);
    await s.close(t);
  });

  testWidgets('início: livro só com o ISBN aparece e some quando uma fonte responde', (t) async {
    final s = await Screens.open(t, sample: false, sources: [_Found()]);
    await t.runAsync(() async {
      await s.db.into(s.db.books).insert(BooksCompanion.insert(
          title: 'ISBN 9788535914849', isbn13: const Value('9788535914849'), metadataStatus: 'pending', createdAt: DateTime(2026), updatedAt: DateTime(2026)));
      await s.db.into(s.db.pendingLookups).insert(PendingLookupsCompanion.insert(isbn13: '9788535914849', nextTryAt: DateTime(2020)));
      await s.store.reload();
    });
    await s.show(t, const Scaffold(body: SingleChildScrollView(child: PendingBanner())));
    expect(find.text('1 livro só com o ISBN'), findsOneWidget);
    await t.tap(find.text('Buscar agora'));
    await s.settle(t, 12);
    expect(s.store.snap.books.single.title, 'Achado');
    expect(find.text('1 livro só com o ISBN'), findsNothing);
    expect(find.text('1 livro completado.'), findsOneWidget);
    await t.pump(const Duration(seconds: 6));
    await s.close(t);
  });

  testWidgets('backup: faz a cópia, lista e volta a ela', (t) async {
    final s = await Screens.open(t);
    final n = s.store.snap.books.length;
    await s.show(t, const BackupPage());
    expect(find.text('Ainda não há nenhuma cópia'), findsOneWidget);
    await t.tap(find.text('Fazer uma cópia agora'));
    await s.settle(t, 30);
    expect(find.textContaining('Última cópia: hoje'), findsOneWidget);
    await t.pump(const Duration(seconds: 6));

    await t.runAsync(() async {
      await s.store.deleteBooks([for (final b in s.store.snap.books.take(5)) b.id]);
      await s.store.reload();
    });
    await s.settle(t, 2);
    final row = find.textContaining('Hoje, às');
    await t.scrollUntilVisible(row, 200, scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(row);
    await s.settle(t, 1);
    await t.tap(row);
    await s.settle(t, 40);
    expect(find.textContaining('Ela tem $n livros; aqui há ${n - 5}.'), findsOneWidget);
    await t.tap(find.text('Restaurar').last);
    await s.settle(t, 40);
    expect(s.store.snap.books, hasLength(n));
    expect(find.textContaining('Antes de restaurar: ', skipOffstage: false), findsOneWidget);
    await t.pump(const Duration(seconds: 6));
    await s.close(t);
  });

  testWidgets('backup em Android antigo: a cópia só vai para Downloads depois da permissão', (t) async {
    const channel = MethodChannel('br.app.biblioteca/device');
    var allowed = false, answer = false;
    final copied = <String>[];
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (c) async {
      if (c.method == 'askStorage') return allowed = answer;
      if (c.method != 'copyToDownloads') return null;
      if (allowed) copied.add((c.arguments as Map)['name'] as String);
      return allowed;
    });
    addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
    final s = await Screens.open(t);
    await s.show(t, const BackupPage());
    expect(find.text('Guardar também em Downloads'), findsNothing); // ainda não há cópia
    await t.tap(find.text('Fazer uma cópia agora'));
    await s.settle(t, 30);
    expect(find.textContaining('Está na pasta do app, que é apagada'), findsOneWidget);
    await t.pump(const Duration(seconds: 6));

    await t.tap(find.text('Guardar também em Downloads')); // a pessoa nega
    await s.settle(t, 3);
    expect(find.text('Sem acesso aos arquivos, a cópia continua só na pasta do app.'), findsOneWidget);
    expect(copied, isEmpty);
    await t.pump(const Duration(seconds: 6));

    answer = true; // agora permite
    await t.tap(find.text('Guardar também em Downloads'));
    await s.settle(t, 30);
    expect(copied, hasLength(1));
    expect(find.textContaining('Está na pasta Downloads/Biblioteca'), findsOneWidget);
    expect(find.text('Guardar também em Downloads'), findsNothing);
    await t.pump(const Duration(seconds: 6));
    await s.close(t);
  });
}
