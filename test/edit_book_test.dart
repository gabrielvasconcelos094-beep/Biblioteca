// Edição da ficha e busca do que falta num livro que já está na biblioteca.
import 'package:biblioteca/core/cloth.dart';
import 'package:biblioteca/core/language_field.dart';
import 'package:biblioteca/core/languages.dart';
import 'package:biblioteca/core/suggest_field.dart';
import 'package:biblioteca/core/text.dart';
import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/data/book_repository.dart';
import 'package:biblioteca/domain/found_data.dart';
import 'package:biblioteca/domain/snapshot.dart';
import 'package:biblioteca/features/books/book_detail_page.dart';
import 'package:biblioteca/features/books/book_edit_page.dart';
import 'package:biblioteca/features/books/complete_sheet.dart';
import 'package:biblioteca/features/library/bulk_actions.dart';
import 'package:book_lookup/book_lookup.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isbn_core/isbn_core.dart';

import 'support/screens.dart';

Future<void> _tap(WidgetTester t, Finder f) async {
  await Scrollable.ensureVisible(t.element(f), alignment: .5);
  await t.pump();
  await t.tap(f);
  await t.pump();
}

final _save = find.descendant(of: find.byType(ClothBar), matching: find.text('Salvar'));

FakeSource _source() => FakeSource('brasil_api', (id, i) async => ProviderFound(id,
    BookMetadata.from(id, i,
        title: 'Grande Sertão: Veredas', authors: const ['João Guimarães Rosa'], publisher: 'Companhia das Letras',
        publishedYear: 2019, pageCount: 560, languageCode: 'pt', format: 'print'), ''));

void main() {
  test('dinheiro como as pessoas escrevem', () {
    expect([for (final x in ['39,90', '39.90', '1.250,00', '1.250', ' 12 ', '', 'abc']) parseMoney(x)], [39.9, 39.9, 1250, 1250, 12, null, null]);
    expect([for (final n in [0, 999, 1000, 4159, 1234567, -4159]) thousands(n)], ['0', '999', '1.000', '4.159', '1.234.567', '-4.159']);
    expect(plural(1, 'página', 'páginas'), '1 página');
    expect(plural(1216, 'página', 'páginas'), '1.216 páginas');
    expect(joinWords(['a']), 'a');
    expect(joinWords(['a', 'b', 'c']), 'a, b e c');
    expect(missingText(['as páginas']), 'Faltam as páginas.');
    expect(missingText(['a capa']), 'Falta a capa.');
    expect(missingText(['a capa', 'o autor']), 'Faltam a capa e o autor.');
  });

  test('o que a fonte traz: preenche o vazio, mostra o diferente, ignora maiúscula e pontuação', () {
    final b = BookRow(
        id: 1, title: 'Dom casmurro', authors: '["Machado de Assis"]', publisher: 'Penguin', metadataStatus: 'manual', userEditedFields: '[]',
        translators: '[]', createdAt: DateTime(2026), updatedAt: DateTime(2026), wishlist: false, acquisition: 'owned');
    const d = BookDraft(
        isbn13: '9788535914849', title: 'Dom Casmurro.', authors: ['Machado de Assis'], publisher: 'Companhia das Letras', pageCount: 256,
        languageCode: 'pt', seriesName: 'Clássicos', seriesIndex: 2, status: MetadataStatus.complete);
    expect([for (final f in foundFields(b, d)) (f.key, f.now, f.found)], [
      ('pageCount', null, '256'), ('languageCode', null, 'Português'), ('publisher', 'Penguin', 'Companhia das Letras'),
      ('seriesName', null, 'Clássicos, volume 2'), ('isbn13', null, '9788535914849'), //
    ]);
    expect(foundFields(b, d, isbnTaken: true).any((f) => f.key == 'isbn13'), isFalse);
    expect(missingData(b), ['a capa', 'o idioma', 'as páginas', 'o ano']);
  });

  test('nenhum código de idioma conhecido pelas fontes fica sem nome', () {
    for (final marc in ['por', 'slv', 'est', 'lav', 'gle', 'ben', 'urd', 'swa', 'afr', 'alb', 'mac', 'geo', 'arm', 'tib', 'may', 'wel', 'grn', 'yor', 'ltz', 'mya']) {
      final c = normalizeLanguageCode(marc);
      expect(kLanguageNames.containsKey(c), isTrue, reason: '$marc → $c');
    }
  });

  testWidgets('edita formato, idioma original e tradução; o que mudou fica marcado', (t) async {
    final s = await Screens.open(t);
    final id = s.ids['Crime e Castigo']!;
    await s.show(t, BookEditPage(bookId: id));
    await _tap(t, find.widgetWithText(ChoiceChip, 'Digital'));
    await _tap(t, find.text('Idioma original'));
    await s.settle(t, 3);
    await t.enterText(find.widgetWithText(TextField, 'Procurar idioma'), 'geor');
    await t.pump();
    await t.tap(find.text('Georgiano'));
    await s.settle(t, 3);
    await t.enterText(find.widgetWithText(TextFormField, 'Quem traduziu ou colaborou'), 'Paulo Bezerra, Outra Pessoa');
    await t.enterText(find.widgetWithText(TextFormField, 'Edição', skipOffstage: false), '2ª edição');
    await t.tap(_save);
    await s.settle(t, 6);
    final b = s.store.snap.book(id)!;
    expect((b.format, b.originalLanguage, s.store.snap.translatorsOf(b).join('|')), ('ebook', 'ka', 'Paulo Bezerra|Outra Pessoa'));
    expect(b.edition, '2ª edição');
    expect(BookRepository.decodeList(b.userEditedFields), containsAll(['format', 'originalLanguage', 'translators', 'edition']));
    expect(BookRepository.decodeList(b.userEditedFields), isNot(contains('title')));
    await s.close(t);
  });

  testWidgets('sair com mudanças pergunta antes; sem mudanças, não', (t) async {
    final s = await Screens.open(t);
    final id = s.ids['Crime e Castigo']!;
    await s.show(t, BookDetailPage(bookId: id));
    Future<void> open() async {
      Navigator.of(t.element(find.byType(BookDetailPage))).push(MaterialPageRoute<void>(builder: (_) => BookEditPage(bookId: id)));
      await s.settle(t, 4);
    }

    await open();
    await t.binding.handlePopRoute();
    await s.settle(t, 8);
    expect(find.byType(BookEditPage), findsNothing);
    await open();
    await t.enterText(find.widgetWithText(TextFormField, 'Título'), 'Outro');
    await t.pump();
    await t.binding.handlePopRoute();
    await s.settle(t, 3);
    expect(find.text('Sair sem salvar?'), findsOneWidget);
    await t.tap(find.text('Cancelar'));
    await s.settle(t, 3);
    expect(find.byType(BookEditPage), findsOneWidget);
    await t.binding.handlePopRoute();
    await s.settle(t, 3);
    await t.tap(find.text('Sair sem salvar'));
    await s.settle(t, 8);
    expect(find.byType(BookEditPage), findsNothing);
    expect(s.store.snap.book(id)!.title, 'Crime e Castigo');
    await s.close(t);
  });

  testWidgets('livro novo à mão: sugere quem já está na biblioteca e entra como lido', (t) async {
    final s = await Screens.open(t);
    await s.show(t, const BookEditPage());
    await t.tap(_save);
    await t.pump();
    expect(find.text('Falta o título'), findsOneWidget);
    await t.enterText(find.widgetWithText(TextFormField, 'Título'), 'Esaú e Jacó');
    await t.tap(find.widgetWithText(TextFormField, 'Autores'));
    await t.enterText(find.widgetWithText(TextFormField, 'Autores'), 'Outro Nome, mach');
    await t.pump();
    await t.tap(find.descendant(of: find.byType(SuggestField), matching: find.text('Machado de Assis')));
    await t.pump();
    expect(find.text('Outro Nome, Machado de Assis'), findsOneWidget);
    await _tap(t, find.text('Já li').last);
    await _tap(t, find.text('Adicionar à biblioteca'));
    await s.settle(t, 8);
    final b = s.store.snap.books.firstWhere((b) => b.title == 'Esaú e Jacó');
    expect(s.store.snap.authorsOf(b), ['Outro Nome', 'Machado de Assis']);
    expect(s.store.snap.statusOf(b), BookStatus.done);
    expect(b.languageCode, isNull, reason: 'idioma não visto não é inventado');
    expect(find.byType(BookDetailPage), findsOneWidget);
    await s.close(t);
  });

  testWidgets('ISBN errado não salva; o repetido pergunta se é outro exemplar', (t) async {
    final s = await Screens.open(t);
    final id = s.ids['Crime e Castigo']!;
    final other = s.store.snap.books.firstWhere((b) => b.isbn13 != null && b.id != id);
    await s.show(t, BookEditPage(bookId: id));
    final field = find.widgetWithText(TextFormField, 'ISBN');
    await Scrollable.ensureVisible(t.element(field), alignment: .5);
    await t.enterText(field, other.isbn13!);
    await t.tap(_save);
    await s.settle(t, 3);
    expect(find.text('Este ISBN já está cadastrado'), findsOneWidget);
    expect(find.textContaining('Ele está em ${other.title}'), findsOneWidget);
    await t.tap(find.text('Cancelar'));
    await s.settle(t, 3);
    expect(s.store.snap.book(id)!.isbn13, isNot(other.isbn13), reason: 'nada mudou');
    await t.enterText(field, '9788535914848');
    await t.tap(_save);
    await t.pump();
    expect(find.textContaining('O número não confere'), findsOneWidget);
    expect(find.byType(BookEditPage), findsOneWidget);
    await t.enterText(field, other.isbn13!);
    await t.tap(_save);
    await s.settle(t, 3);
    await t.tap(find.text('É outro exemplar'));
    await s.settle(t, 6);
    await t.runAsync(s.store.reload);
    expect(s.store.snap.book(id)!.isbn13, other.isbn13);
    await s.close(t);
  });

  testWidgets('livro só com o ISBN: a ficha convida a buscar, preenche e dá para desfazer', (t) async {
    final s = await Screens.open(t, sources: [_source()]);
    final id = (await t.runAsync(() async {
      final id = await s.flow.saveWithIsbnOnly((parseManual('9788535914849') as IsbnAccepted).isbn);
      await s.store.reload();
      return id;
    }))!;
    await s.show(t, BookDetailPage(bookId: id));
    expect(find.text('Só o ISBN é conhecido'), findsOneWidget);
    await t.tap(find.text('Buscar agora'));
    await s.settle(t, 6);
    expect(find.text('Completar a ficha'), findsOneWidget);
    expect(find.text('Grande Sertão: Veredas'), findsOneWidget);
    // a pessoa não quer a editora
    await t.tap(find.text('Companhia das Letras'));
    await t.pump();
    await t.tap(find.textContaining('na ficha').last);
    await s.settle(t, 6);
    var b = s.store.snap.book(id)!;
    expect((b.title, b.pageCount, b.languageCode, b.publisher, b.metadataStatus), ('Grande Sertão: Veredas', 560, 'pt', null, 'partial'));
    expect(find.text('Só o ISBN é conhecido'), findsNothing);
    final waiting = await t.runAsync(() => s.db.select(s.db.pendingLookups).get());
    expect(waiting, isEmpty);
    await t.tap(find.text('Desfazer'));
    await s.settle(t, 6);
    b = s.store.snap.book(id)!;
    expect((b.title, b.metadataStatus), ('ISBN 9788535914849', 'pending'));
    await t.pump(const Duration(seconds: 8));
    await s.close(t);
  });

  testWidgets('dar o título à mão tira o livro da espera', (t) async {
    final s = await Screens.open(t);
    final id = (await t.runAsync(() async {
      final id = await s.flow.saveWithIsbnOnly((parseManual('9788535914849') as IsbnAccepted).isbn);
      await s.store.reload();
      return id;
    }))!;
    await s.show(t, BookEditPage(bookId: id));
    expect(find.text('ISBN 9788535914849'), findsNothing, reason: 'o título provisório não vai para o campo');
    await t.enterText(find.widgetWithText(TextFormField, 'Título'), 'Um título meu');
    await t.tap(_save);
    await s.settle(t, 6);
    final b = s.store.snap.book(id)!;
    expect((b.title, b.metadataStatus), ('Um título meu', 'manual'));
    await s.close(t);
  });

  testWidgets('sem resposta das fontes: diz por quê e oferece saídas', (t) async {
    final s = await Screens.open(t);
    final id = (await t.runAsync(() async {
      final id = await s.flow.saveWithIsbnOnly((parseManual('9788535914849') as IsbnAccepted).isbn);
      await s.store.reload();
      return id;
    }))!;
    await s.show(t, BookDetailPage(bookId: id));
    await t.tap(find.text('Buscar agora'));
    await s.settle(t, 6);
    expect(find.text('Nenhuma fonte respondeu'), findsOneWidget);
    expect(find.text('Tentar de novo'), findsOneWidget);
    await t.tap(find.text('Preencher à mão').last);
    await s.settle(t, 5);
    expect(find.byType(BookEditPage), findsOneWidget);
    await s.close(t);
  });

  testWidgets('escolher idioma: os da biblioteca primeiro, busca, e sem "não informado" quando é obrigatório', (t) async {
    final s = await Screens.open(t);
    (String?,)? got;
    await s.show(t, Builder(builder: (c) => Column(children: [
          TextButton(onPressed: () async => got = await pickLanguage(c, current: 'pt', none: null), child: const Text('obrigatório')),
          TextButton(onPressed: () async => got = await pickLanguage(c), child: const Text('livre')),
        ])));
    await t.tap(find.text('obrigatório'));
    await s.settle(t, 4);
    expect(find.text('Não informado'), findsNothing);
    expect(find.text('Na sua biblioteca'), findsOneWidget);
    expect(t.getTopLeft(find.text('Português')).dy, lessThan(t.getTopLeft(find.text('Outros')).dy));
    await t.enterText(find.byType(TextField), 'xyz');
    await t.pump();
    expect(find.text('Nenhum idioma com esse nome.'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'iorub');
    await t.pump();
    await t.testTextInput.receiveAction(TextInputAction.done);
    await s.settle(t, 4);
    expect(got, ('yo',));
    await t.tap(find.text('livre'));
    await s.settle(t, 4);
    await t.tap(find.text('Não informado'));
    await s.settle(t, 4);
    expect(got, (null,));
    await s.close(t);
  });

  testWidgets('vários livros de uma vez: só pergunta pelos que têm ISBN e falta', (t) async {
    final s = await Screens.open(t, sources: [
      FakeSource('fonte', (id, i) async => ProviderFound(
          id,
          i.value == '9788535914849'
              ? BookMetadata.from(id, i, title: 'Zoologia fantástica', authors: const ['Outra Pessoa'], pageCount: 77)
              : BookMetadata.from(id, i, title: 'Crime e castigo', authors: const ['F. Dostoievski'], pageCount: 560),
          '')),
    ]);
    final id = s.ids['Crime e Castigo']!, wrong = s.ids['Dom Casmurro']!;
    await t.runAsync(() async {
      await s.store.updateBook(id, const BooksCompanion(pageCount: Value(null), description: Value(null)));
      // Código de outro livro na ficha.
      await s.store.updateBook(wrong, const BooksCompanion(pageCount: Value(null), isbn13: Value('9788535914849')));
      await s.store.reload();
      await s.flow.completeNow((parseManual('9788535914849') as IsbnAccepted).isbn);
      await s.store.reload();
    });
    expect(s.store.snap.book(wrong)!.pageCount, isNull, reason: 'as páginas são de outro livro');
    await s.show(t, Scaffold(bottomNavigationBar: BulkBar(ids: [id], total: 1, onAll: () {}, onClear: () {})));
    await t.ensureVisible(find.text('Buscar dados'));
    await t.pump();
    await t.tap(find.text('Buscar dados'));
    await s.settle(t, 8);
    expect(find.textContaining('Buscando o que falta em 1 livro'), findsOneWidget);
    expect(s.store.snap.book(id)!.pageCount, 560, reason: 'entrou só o que estava em branco');
    expect(s.store.snap.book(id)!.title, 'Crime e Castigo');
    await t.pump(const Duration(seconds: 8));
    await s.close(t);
  });
}
