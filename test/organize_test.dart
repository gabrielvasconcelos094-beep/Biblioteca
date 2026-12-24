// Séries, tags, coleções, medalhas e o sorteio.
import 'dart:math';

import 'package:biblioteca/core/cloth.dart';
import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/data/book_repository.dart';
import 'package:biblioteca/data/library_store.dart';
import 'package:biblioteca/domain/medals.dart';
import 'package:biblioteca/domain/series.dart';
import 'package:biblioteca/domain/snapshot.dart';
import 'package:biblioteca/features/achievements/medals_page.dart';
import 'package:biblioteca/features/books/book_detail_page.dart';
import 'package:biblioteca/features/books/random_draw_page.dart';
import 'package:biblioteca/features/organize/organize_pages.dart';
import 'package:biblioteca/features/organize/series_page.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/screens.dart';

void main() {
  late AppDatabase db;
  late LibraryStore store;

  Future<int> book(String title, {String? series, double? n, int pages = 300, String? lang}) => BookRepository(db).insert(
      BookDraft(isbn13: null, title: title, pageCount: pages, seriesName: series, seriesIndex: n, languageCode: lang, status: MetadataStatus.manual));

  group('no banco', () {
    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      store = LibraryStore(db);
    });
    tearDown(() async {
      store.dispose();
      await db.close();
    });

    test('série: o que falta e o que vem depois do último lido', () async {
      final one = await book('Um', series: 'S', n: 1);
      await book('Quatro', series: 'S', n: 4);
      await book('Conto', series: 'S', n: 4.5);
      await store.addPastRead(one, finishedAt: DateTime(2026, 3, 2, 12));
      await store.reload();
      var v = seriesViews(store.snap).single;
      expect([for (final x in v.slots) x.book?.title ?? '${x.from}-${x.to}'], ['Um', '2-3', 'Quatro', 'Conto']);
      expect((v.read, v.missing, v.next, v.nextMissing, v.complete), (1, 2, null, 2, false));
      expect(seriesSummary(v), '3 volumes, 1 lido. Faltam 2 e 3.');

      final two = await book('Dois', series: 'S', n: 2);
      final three = await book('Três', series: 'S', n: 3);
      await store.reload();
      v = seriesViews(store.snap).single;
      expect((v.missing, v.next?.id), (0, two));
      await store.setStatus(two, BookStatus.reading);
      await store.reload();
      expect(seriesViews(store.snap).single.reading?.id, two);

      // Um volume sem número pode ser o que falta: não se acusa a falta de nada.
      await store.saveSeries('S', {three: null});
      await store.reload();
      v = seriesViews(store.snap).single;
      expect((v.missing, v.books.last.title), (0, 'Três'));
    });

    test('guardar uma série põe, tira e numera; desfazer volta tudo', () async {
      final a = await book('A', series: 'Velha', n: 1), b = await book('B', series: 'Velha', n: 2), c = await book('C');
      final undo = await store.saveSeries('Nova', {c: 1, b: 2.5}, was: 'Velha');
      await store.reload();
      expect([for (final x in store.snap.series['Nova']!) (x.title, x.seriesIndex)], [('C', 1.0), ('B', 2.5)]);
      expect(store.snap.book(a)!.seriesName, isNull);
      expect(BookRepository.decodeList(store.snap.book(a)!.userEditedFields), contains('seriesName'), reason: 'a internet não repõe a série tirada');
      await undo();
      await store.reload();
      expect([for (final x in store.snap.series['Velha']!) x.title], ['A', 'B']);
      expect(store.snap.series['Nova'], isNull);
    });

    test('número do volume lido no título', () {
      expect(volumeInTitle('Duna, vol. 3'), 3);
      expect(volumeInTitle('Os Miseráveis (Tomo II)'), 2);
      expect(volumeInTitle('One Piece #12'), 12);
      expect(volumeInTitle('Mein Kampfsport Band 4'), 4);
      expect(volumeInTitle('O livro IX: fim'), 9);
      expect(volumeInTitle('1984'), isNull);
      expect(volumeInTitle('Livro do desassossego'), isNull);
    });

    test('tags: renomear, juntar com outra e excluir, com desfazer', () async {
      final a = await book('A'), b = await book('B');
      await store.setBookTags(a, ['coração', 'russos']);
      await store.setBookTags(b, ['coracao']);
      await store.reload();
      int tag(String n) => store.snap.tags.firstWhere((t) => t.name == n).id;
      String names(int id) => store.snap.tagNamesOf(id).join(' ');
      final undo = await store.renameTag(tag('coracao'), 'coração');
      await store.reload();
      expect((names(a), names(b)), ('coração russos', 'coração'));
      expect(store.snap.freeTags, hasLength(2));
      await undo();
      await store.reload();
      expect((names(a), names(b)), ('coração russos', 'coracao'));
      final back = await store.deleteTag(tag('russos'));
      await store.reload();
      expect(names(a), 'coração');
      await back();
      await store.reload();
      expect(names(a), 'coração russos');
    });

    test('medalhas: a data e o livro vêm do histórico', () async {
      for (var i = 1; i <= 5; i++) {
        final id = await book('L$i', lang: i == 4 ? 'fr' : 'pt', pages: i == 3 ? 640 : 200);
        await store.addPastRead(id, finishedAt: i == 5 ? null : DateTime(2026, i, 10, 12));
      }
      await store.reload();
      final all = {for (final m in medalStates(store.snap)) m.medal.title: m};
      BookRow by(String t) => store.snap.book(all[t]!.won!.bookId!)!;
      // O livro sem data conta, e vem antes dos outros: o primeiro não tem data.
      expect((all['Primeiro livro']!.done, all['Primeiro livro']!.won!.at), (true, null));
      expect((by('Leitura frequente').title, all['Leitura frequente']!.won!.at), ('L4', DateTime(2026, 4, 10, 12)));
      expect((by('Duas línguas').title, by('Calhamaço').title), ('L4', 'L3'));
      final ten = all['Dez livros']!;
      expect((ten.done, ten.value, medalRemaining(ten)), (false, 5, 'Faltam 5 livros'));
      expect(medalRemaining(all['Tijolo']!), 'O maior que você terminou tem 640 páginas');
      expect(kMedals.map((m) => m.id).toSet(), hasLength(kMedals.length));
    });

    test('medalha de sequência: o dia em que a corrida chegou lá', () async {
      final a = await book('A');
      await store.setStatus(a, BookStatus.reading, now: DateTime(2026, 5));
      await store.reload();
      for (final (i, d) in const [1, 2, 4, 5, 6, 7].indexed) {
        await store.addSession(a, startedAt: DateTime(2026, 5, d, 20), seconds: 900, startPage: i * 10, endPage: i * 10 + 10);
      }
      await store.reload();
      final three = medalStates(store.snap).firstWhere((m) => m.medal.title == 'Três dias seguidos');
      expect(three.won!.at, DateTime(2026, 5, 6));
      expect(newMedals(const [], medalStates(store.snap)).map((m) => m.medal.title), ['Três dias seguidos']);
    });
  });

  testWidgets('sorteio: ninguém sai duas vezes antes de todos, e dá para começar o sorteado', (t) async {
    final s = await Screens.open(t);
    await s.show(t, RandomDrawPage(random: Random(3)));
    final pool = s.store.snap.withStatus(BookStatus.notStarted);
    final out = <String>[];
    for (var i = 0; i < pool.length; i++) {
      await t.tap(find.text(i == 0 ? 'Sortear um livro' : 'Sortear outro'));
      for (var k = 0; k < 8; k++) {
        await t.pump(const Duration(milliseconds: 500));
      }
      out.add(pool.map((b) => b.title).firstWhere((x) => find.text(x).evaluate().any((e) => (e.widget as Text).style?.fontSize == 21)));
    }
    expect(out.toSet(), hasLength(pool.length));
    await t.ensureVisible(find.text('Começar a ler'));
    await t.tap(find.text('Começar a ler'));
    await s.settle(t, 6);
    expect(find.byType(BookDetailPage), findsOneWidget);
    expect(s.store.snap.statusOf(s.store.snap.book(s.ids[out.last]!)!), BookStatus.reading);
    await s.close(t);
  });

  testWidgets('série: o vão recebe um livro que já estava na biblioteca', (t) async {
    final s = await Screens.open(t);
    await s.show(t, const SeriesPage());
    expect(find.text('3 volumes, 2 lidos. Faltam 3 e 4.'), findsOneWidget);
    await t.tap(find.text('Procurar o volume 3'));
    await s.settle(t, 4);
    await t.tap(find.text('Já está na biblioteca'));
    await s.settle(t, 5);
    await t.enterText(find.widgetWithText(TextField, 'Título ou autor'), 'frankenstein');
    await s.settle(t, 2);
    await t.tap(find.text('Frankenstein').last);
    await s.settle(t, 6);
    expect(find.text('4 volumes, 3 lidos. Falta o 4.'), findsOneWidget);
    await t.tap(find.text('Desfazer'));
    await s.settle(t, 5);
    expect(find.text('3 volumes, 2 lidos. Faltam 3 e 4.'), findsOneWidget);
    await t.pump(const Duration(seconds: 8));
    await s.close(t);
  });

  testWidgets('nova coleção já abre a escolha de livros; excluir tem volta', (t) async {
    final s = await Screens.open(t);
    await s.show(t, const CollectionsPage());
    await t.tap(find.text('Nova coleção'));
    await s.settle(t, 3);
    await t.enterText(find.byType(TextField).last, 'Clube');
    await t.tap(find.text('Criar'));
    await s.settle(t, 6);
    await t.enterText(find.byType(TextField).last, 'casmurro');
    await s.settle(t, 2);
    await t.tap(find.text('Dom Casmurro').last);
    await t.pump();
    await t.tap(find.text('Pôr 1 livro'));
    await s.settle(t, 6);
    final c = s.store.snap.collections.firstWhere((c) => c.name == 'Clube');
    expect(s.store.snap.booksInCollection(c.id).single.title, 'Dom Casmurro');
    await t.tap(find.byTooltip('Opções de Clube'));
    await s.settle(t, 3);
    await t.tap(find.text('Excluir coleção'));
    await s.settle(t, 4);
    expect(find.text('Clube'), findsNothing);
    await t.tap(find.text('Desfazer'));
    await s.settle(t, 5);
    expect(find.text('Clube'), findsOneWidget);
    await t.pump(const Duration(seconds: 8));
    await s.close(t);
  });

  testWidgets('ficha: marca, cria tag e coleção na mesma folha, e dá para desfazer', (t) async {
    final s = await Screens.open(t);
    final id = s.ids['Dom Casmurro']!;
    final before = s.store.snap.tagNamesOf(id).toSet(), cols = s.store.snap.collectionIdsOf(id).toSet();
    await s.show(t, BookDetailPage(bookId: id));
    final open = find.byWidgetPredicate((w) => w is ActionChip && w.avatar is Icon && (w.avatar! as Icon).icon == Icons.add);
    await t.scrollUntilVisible(open, 300, scrollable: find.byType(Scrollable).first);
    await s.settle(t, 6);
    await t.ensureVisible(open);
    await t.pump();
    await t.tap(open);
    await s.settle(t, 4);
    await t.enterText(find.widgetWithText(TextField, 'Nova tag'), ' #Relido ');
    await t.tap(find.byTooltip('Pôr esta tag'));
    await t.pump();
    expect(t.widget<FilterChip>(find.widgetWithText(FilterChip, 'Relido')).selected, isTrue);
    // a mesma tag escrita de outro jeito marca a que existe, sem criar outra
    await t.enterText(find.widgetWithText(TextField, 'Nova tag'), 'RELIDO');
    await t.tap(find.byTooltip('Pôr esta tag'));
    await t.pump();
    expect(find.widgetWithText(FilterChip, 'RELIDO'), findsNothing);
    await t.ensureVisible(find.text('Nova coleção'));
    await t.pump();
    await t.tap(find.text('Nova coleção'));
    await s.settle(t, 3);
    await t.enterText(find.byType(TextField).last, 'Clube de março');
    await t.tap(find.text('Criar'));
    await s.settle(t, 3);
    expect(s.store.snap.collections.any((c) => c.name == 'Clube de março'), isFalse, reason: 'só passa a existir ao salvar');
    await t.tap(find.widgetWithText(FilledButton, 'Salvar'));
    await s.settle(t, 6);
    expect(s.store.snap.tagNamesOf(id).toSet(), {...before, 'Relido'});
    final club = s.store.snap.collections.firstWhere((c) => c.name == 'Clube de março');
    expect(s.store.snap.booksInCollection(club.id).single.id, id);

    await t.tap(find.text('Desfazer'));
    await s.settle(t, 5);
    expect(s.store.snap.tagNamesOf(id).toSet(), before);
    expect(s.store.snap.collectionIdsOf(id).toSet(), cols);
    expect(s.store.snap.collections.any((c) => c.name == 'Clube de março'), isFalse);
    await t.pump(const Duration(seconds: 8));

    // a etiqueta na ficha leva aos livros dela
    await t.runAsync(() => s.store.setBookTags(id, ['Relido']));
    await s.settle(t, 4);
    final tag = find.text('#Relido');
    await Scrollable.ensureVisible(t.element(tag), alignment: .4);
    await t.pump();
    await t.tap(tag);
    await s.settle(t, 5);
    expect(find.descendant(of: find.byType(ClothBar), matching: find.text('#Relido')), findsWidgets);
    expect(find.text('Dom Casmurro'), findsWidgets);
    await s.close(t);
  });

  testWidgets('medalhas: a mais recente primeiro, com a história dela', (t) async {
    final s = await Screens.open(t);
    await s.show(t, const MedalsPage());
    final won = medalStates(s.store.snap).where((m) => m.done).length;
    expect(find.textContaining('$won de ${kMedals.length}', findRichText: true), findsOneWidget);
    await t.ensureVisible(find.byType(MedalOnCover).first);
    await t.tap(find.byType(MedalOnCover).first);
    await s.settle(t, 4);
    expect(find.textContaining('Conquistada em'), findsOneWidget);
    await t.tap(find.text('Abrir o livro'));
    await s.settle(t, 5);
    expect(find.byType(BookDetailPage), findsOneWidget);
    await s.close(t);
  });
}
