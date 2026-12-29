// Organizar as fichas com uma IA: o pedido, a leitura da resposta e a conferência.
import 'dart:convert';

import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/data/book_repository.dart';
import 'package:biblioteca/data/library_store.dart';
import 'package:biblioteca/domain/record_answer.dart';
import 'package:biblioteca/features/organize/ai_hub_page.dart';
import 'package:biblioteca/features/organize/ai_records_page.dart';
import 'package:biblioteca/features/organize/record_books_page.dart';
import 'package:biblioteca/features/profile/profile_page.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/screens.dart';

void main() {
  late AppDatabase db;
  late LibraryStore store;
  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    store = LibraryStore(db);
  });
  tearDown(() async {
    store.dispose();
    await db.close();
  });

  Future<int> add(String title, String author,
      {String? series, double? volume, int? pages, String? publisher, int? edition, String? language = 'pt', String? original, List<String> translators = const [], String? country, Set<String> edited = const {}}) async {
    final id = await BookRepository(db).insert(BookDraft(
        isbn13: null, title: title, authors: [author], seriesName: series, seriesIndex: volume, pageCount: pages, publisher: publisher, publishedYear: edition,
        languageCode: language, originalLanguage: original, translators: translators, originCountry: country, userEditedFields: edited, status: MetadataStatus.manual));
    await store.reload();
    return id;
  }

  RecordAnswers read(Object rows, {bool review = false}) => readRecordAnswer(store.snap, rows is String ? rows : jsonEncode(rows), now: DateTime(2027), review: review);
  Map<String, String> told(RecordAnswer a) => {for (final c in a.changes) c.key: c.field.found};

  test('o que falta: série sem volume, tradução só do que é traduzido, em branco de propósito não falta', () async {
    final a = await add('Um', 'A', original: 'fr');
    await add('Dois', 'A', original: 'pt', series: 'S', volume: 1);
    await add('Três', 'A', country: 'BR', series: 'S');
    await add('Quatro', 'A', original: 'en', translators: ['T'], edited: {'seriesName', 'pageCount'});
    List<String> missing(RecordTopic t) => [for (final b in booksToOrganize(store.snap, {t})) b.title];
    expect(missing(RecordTopic.series), ['Três', 'Um']);
    expect(missing(RecordTopic.translators), ['Um']);
    expect(missing(RecordTopic.pages), ['Dois', 'Três', 'Um']);
    await store.putSetting(kNoneKey, writeNone({RecordTopic.series: {a}}));
    await store.reload();
    expect(missing(RecordTopic.series), ['Três'], reason: 'uma IA já disse que não tem série');
  });

  test('títulos por arrumar', () async {
    Future<bool> untidy(String t, {String? series}) async {
      final id = await add(t, 'A', series: series);
      return untidyTitle(store.snap.book(id)!);
    }

    for (final t in ['Em busca do tempo perdido: No caminho', 'Duna (Crônicas de Duna)', 'O Ciclo, Vol. 3', 'O NOME TODO GRITADO', 'Ciclo - Livro II']) {
      expect(await untidy(t), isTrue, reason: t);
    }
    expect(await untidy('Fundação e Império', series: 'Fundação'), isTrue);
    for (final t in ['Dom Casmurro', '1984', 'Vidas Secas', 'Rayuela', 'Guerra e paz']) {
      expect(await untidy(t), isFalse, reason: t);
    }
    expect(await untidy('Fundação', series: 'Fundação'), isFalse);
  });

  test('o pedido só pergunta o que se escolheu e leva as séries que já existem', () async {
    final a = await add('No Caminho', 'Proust', series: 'Em Busca do Tempo Perdido', volume: 1);
    final b = await add('Outro', 'Proust');
    Map<int, Map<String, dynamic>> rows(String text) =>
        {for (final x in (jsonDecode(text.substring(text.indexOf('{"fichas"'))) as Map)['fichas'] as List) (x as Map<String, dynamic>)['id'] as int: x};
    final text = recordRequest(store.snap, store.snap.books, {RecordTopic.series});
    expect(text, contains('escreva o nome igual: Em Busca do Tempo Perdido.'));
    expect(text, isNot(contains('"traducao"')));
    expect((rows(text)[a]!['serie'], rows(text)[a]!['volume'], rows(text)[b]!['serie']), ('Em Busca do Tempo Perdido', 1, null));
    expect(rows(text)[b]!.containsKey('paginas'), isFalse);
    // Do zero: a IA não vê o que está preenchido.
    expect(rows(recordRequest(store.snap, store.snap.books, {RecordTopic.series}, fresh: true))[a]!['serie'], isNull);
    // O pedido devolvido sem resposta não preenche nada.
    final back = read(text);
    expect((back.total, back.found.length, back.none.length), (2, 0, 0));
  });

  test('série e volume: um nome só para todos, na ordem, e "nenhuma" não volta a ser perguntada', () async {
    final a = await add('À Sombra', 'Proust'), b = await add('No Caminho', 'Proust'), c = await add('Avulso', 'Outro');
    final r = read([
      {'id': a, 'titulo': 'À Sombra', 'serie': 'Em busca do tempo perdido', 'volume': 2, 'confianca': 'alta'},
      {'id': b, 'titulo': 'No Caminho', 'serie': 'Em Busca do Tempo Perdido', 'volume': 'vol. 1', 'confianca': 'alta'},
      {'id': c, 'titulo': 'Avulso', 'serie': 'nenhuma', 'volume': null, 'confianca': 'alta'},
    ]);
    expect([for (final x in r.found) (x.book.id, told(x)['seriesName'], x.ready)], [
      (b, 'Em busca do tempo perdido, volume 1', true),
      (a, 'Em busca do tempo perdido, volume 2', true),
    ]);
    expect(r.none, {RecordTopic.series: {c}});
  });

  test('o que convém estranhar vem desmarcado: volume repetido, título que não combina, IA sem certeza', () async {
    final a = await add('Um', 'A'), b = await add('Dois', 'A'), c = await add('Saga: Três', 'A', pages: 10);
    await add('Já aqui', 'A', series: 'Saga', volume: 1);
    final r = read([
      {'id': a, 'titulo': 'Um', 'serie': 'Saga', 'volume': 1, 'confianca': 'alta'},
      {'id': b, 'titulo': 'Dois', 'paginas': 300, 'confianca': 'baixa'},
      {'id': c, 'titulo': 'Saga: Três', 'titulo_certo': 'Três', 'serie': 'Saga', 'volume': 3, 'paginas': 99, 'confianca': 'alta'},
    ]);
    final by = {for (final x in r.found) x.book.id: x};
    expect(by[a]!.changes.single.doubts, ['Outro livro também está neste volume']);
    expect(by[b]!.doubts, ['A IA não tem certeza']);
    expect(told(by[c]!), {'title': 'Três', 'seriesName': 'Saga, volume 3'}, reason: 'as páginas já estavam preenchidas e não mudam');
    expect({for (final x in by[c]!.changes) x.key: x.ready}, {'title': false, 'seriesName': true});
    expect(read([{'id': a, 'titulo': 'Um', 'titulo_certo': 'Outra coisa'}]).found.single.changes.single.doubts, isNotEmpty);
  });

  test('dados impossíveis ficam de fora; quem escreveu não é quem traduziu', () async {
    final a = await add('Um', 'Autora Tal', original: 'fr', edition: 1990);
    final r = read([
      {'id': a, 'titulo': 'Um', 'traducao': ['Autora Tal', 'Fulana'], 'paginas': 99999, 'ano_da_edicao': 1200, 'pais': 'Narnia', 'ano': 1995, 'idioma_original': 'francês', 'confianca': 'alta'},
    ]).found.single;
    expect(told(r), {'translators': 'Fulana', 'originalYear': '1995'});
    expect(r.doubts, ['Uma parte da resposta não deu para usar']);
    expect(r.changes.last.doubts, isEmpty);
    expect({for (final c in r.changes) c.key: c.doubts.length}['originalYear'], 1);
  });

  test('do zero: o diferente aparece ao lado do que se tem', () async {
    final a = await add('Um', 'A', pages: 100, series: 'S', volume: 2);
    final r = read([{'id': a, 'titulo': 'Um', 'serie': 's', 'volume': null, 'paginas': 120, 'confianca': 'alta'}], review: true).found.single;
    expect([for (final c in r.changes) (c.key, c.field.now, c.field.found, c.fills)], [('pageCount', '100', '120', false)]);
  });

  test('o que se corrige à mão', () {
    expect(typedValue('seriesName', ' Duna ', volume: '2,5'), {'seriesName': 'Duna', 'seriesIndex': 2.5});
    expect(typedValue('seriesName', 'Duna', volume: 'xx'), isNull);
    expect(typedValue('originCountry', 'França'), {'originCountry': 'FR'});
    expect(typedValue('originalYear', '430 a.C.'), {'originalYear': -430});
    expect((typedValue('pageCount', 'muitas'), typedValue('title', ' ')), (null, null));
  });

  test('o que a IA deixou em branco foi perguntado, e a editora que só situa a edição não', () async {
    final a = await add('Um', 'A'), b = await add('Dois', 'A', series: 'S', volume: 1);
    final r = read([
      {'id': a, 'titulo': 'Um', 'editora': 'X', 'serie': null, 'volume': null, 'paginas': 100},
      {'id': b, 'titulo': 'Dois', 'serie': 'S', 'volume': 1, 'paginas': null},
    ]);
    expect(r.asked, {RecordTopic.series: {a, b}, RecordTopic.pages: {a, b}});
  });

  test('conferidos: não voltam ao pedido, e dá para devolvê-los', () async {
    final a = await add('Um', 'A'), b = await add('Dois', 'A');
    const topics = {RecordTopic.series, RecordTopic.pages};
    final before = await settleRecords(store, {RecordTopic.series: [a], RecordTopic.pages: [a]});
    expect([for (final x in booksToOrganize(store.snap, topics)) x.id], [b]);
    expect([for (final x in settledBooks(store.snap, topics)) x.id], [a]);
    expect(countLacking(store.snap, RecordTopic.series), 1);
    expect(booksToOrganize(store.snap, topics, all: true).length, 2, reason: 'em “Todos” ele continua');
    await unsettleRecords(store, before);
    expect(settledBooks(store.snap, topics), isEmpty);
    // Só entre os livros da meta.
    expect([for (final x in booksToOrganize(store.snap, topics, only: {b})) x.id], [b]);
    expect(countLacking(store.snap, RecordTopic.series, only: {b}), 1);
  });

  test('autores: o nome gritado ou invertido é arrumado, e o de outra pessoa vem com aviso', () async {
    final a = await add('Um', 'DOSTOIEVSKI, Fiodor'), b = await add('Dois', 'Machado de Assis'), c = await add('Três', 'josé de alencar');
    expect([for (final x in booksToOrganize(store.snap, {RecordTopic.authors})) x.id], unorderedEquals([a, c]));
    final r = read([
      {'id': a, 'titulo': 'Um', 'autores_certos': ['Fiódor Dostoiévski'], 'confianca': 'alta'},
      {'id': b, 'titulo': 'Dois', 'autores_certos': ['Machado de Assis'], 'confianca': 'alta'},
      {'id': c, 'titulo': 'Três', 'autores_certos': ['Outra Pessoa'], 'confianca': 'alta'},
    ]);
    final by = {for (final x in r.found) x.book.id: x};
    expect(told(by[a]!), {'authors': 'Fiódor Dostoiévski'});
    expect(by[a]!.changes.single.doubts, isEmpty);
    expect(by.containsKey(b), isFalse);
    expect(by[c]!.changes.single.doubts, ['Não se parece com o autor de hoje']);
  });

  testWidgets('só conferir, sem gravar nada, já tira os livros do pedido', (t) async {
    final s = await Screens.open(t);
    final ids = [for (final b in booksToOrganize(s.store.snap, {RecordTopic.pages}).take(2)) b.id];
    late int extra;
    await t.runAsync(() async {
      extra = await BookRepository(s.db).insert(const BookDraft(isbn13: null, title: 'Zz Avulso', authors: ['Zz Autora'], languageCode: 'pt', status: MetadataStatus.manual));
      await s.store.reload();
    });
    final answer = jsonEncode([
      {'id': extra, 'titulo': 'Zz Avulso', 'serie': null, 'volume': null, 'paginas': 120, 'traducao': null, 'confianca': 'alta'},
    ]);
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async => c.method == 'Clipboard.getData' ? {'text': answer} : null);
    await s.show(t, AiRecordsPage(scope: (ids: {extra, ...ids}, title: 'Arrumar a meta')));
    expect(find.text('Arrumar a meta'), findsOneWidget);
    final paste = find.text('Colar a resposta copiada');
    await t.scrollUntilVisible(paste, 200, scrollable: find.byType(Scrollable).last);
    await t.ensureVisible(paste);
    await t.pump();
    await t.tap(paste);
    await s.settle(t, 5);
    expect(find.text('Dar o livro por conferido'), findsOneWidget);
    await t.tap(find.text('120'));
    await t.pump();
    await t.tap(find.text('Só marcar como conferidos'));
    await s.settle(t, 20);
    expect(s.store.snap.book(extra)!.pageCount, isNull);
    final none = saidNone(s.store.snap);
    for (final x in [RecordTopic.series, RecordTopic.pages]) {
      expect(lacks(s.store.snap.book(extra)!, x, none: none), isFalse);
    }
    expect(none[RecordTopic.publisher], isNull, reason: 'a editora não foi perguntada');
    await t.pump(const Duration(seconds: 8));

    // Na lista, dá para voltar atrás.
    await s.show(t, RecordBooksPage(topics: const {RecordTopic.series, RecordTopic.pages}, only: {extra}));
    await t.tap(find.textContaining('Conferidos'));
    await s.settle(t, 3);
    expect(find.text('Zz Avulso'), findsOneWidget);
    await t.tap(find.text('Pedir de novo'));
    await s.settle(t, 20);
    expect(booksToOrganize(s.store.snap, {RecordTopic.series}, only: {extra}).length, 1);
    await t.pump(const Duration(seconds: 8));
    await s.close(t);
  });

  testWidgets('do Perfil à ficha: escolher, colar, conferir, corrigir, gravar e desfazer', (t) async {
    final s = await Screens.open(t);
    late int a, b;
    await t.runAsync(() async {
      final repo = BookRepository(s.db);
      a = await repo.insert(const BookDraft(isbn13: null, title: 'Ciclo Inventado - Vol. 1: O Começo', authors: ['Zz Autora'], languageCode: 'pt', status: MetadataStatus.manual));
      b = await repo.insert(const BookDraft(isbn13: null, title: 'O Meio', authors: ['Zz Autora'], languageCode: 'pt', pageCount: 50, status: MetadataStatus.manual));
      await s.store.updateBook(b, const BooksCompanion(publisher: Value('Minha')), edited: {'publisher'});
      await s.store.reload();
    });
    await s.show(t, const Scaffold(body: ProfilePage()));
    final line = find.text('Organizar com IA');
    await t.scrollUntilVisible(line, 300, scrollable: find.byType(Scrollable).last);
    await t.ensureVisible(line);
    await t.pump();
    await t.tap(line);
    await s.settle(t, 4);
    expect(find.byType(AiHubPage), findsOneWidget);
    for (final x in ['Países e anos', 'Temas e gêneros', 'Trazer livros e coleções']) {
      await t.scrollUntilVisible(find.text(x), 200, scrollable: find.byType(Scrollable).last);
    }
    await t.drag(find.byType(Scrollable).last, const Offset(0, 2000));
    await s.settle(t, 2);
    await t.tap(find.text('Completar as fichas'));
    await s.settle(t, 4);

    final answer = jsonEncode({
      'fichas': [
        {'id': a, 'titulo': 'Ciclo Inventado - Vol. 1: O Começo', 'titulo_certo': 'O Começo', 'serie': 'Ciclo Inventado', 'volume': 1, 'paginas': 321, 'confianca': 'alta'},
        {'id': b, 'titulo': 'O Meio', 'serie': 'Ciclo Inventado', 'volume': 3, 'paginas': 999, 'editora': 'Outra', 'confianca': 'alta'},
      ],
    });
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async => c.method == 'Clipboard.getData' ? {'text': answer} : null);
    final paste = find.text('Colar a resposta copiada');
    await t.scrollUntilVisible(paste, 200, scrollable: find.byType(Scrollable).last);
    await t.ensureVisible(paste);
    await t.pump();
    await t.tap(paste);
    await s.settle(t, 5);
    expect(find.byType(CheckRecordsPage), findsOneWidget);
    expect(find.text('Gravar em 2 livros'), findsOneWidget);
    // O título troca o que está na ficha: só entra se a pessoa marcar.
    await t.tap(find.text('O Começo'));
    await t.pump();
    // Corrige o volume do segundo.
    final wrong = find.text('Ciclo Inventado, volume 3');
    await t.scrollUntilVisible(wrong, 150, scrollable: find.byType(Scrollable).last);
    await t.ensureVisible(wrong);
    await t.pump();
    await t.tap(find.byTooltip('Corrigir').last);
    await s.settle(t, 3);
    await t.enterText(find.widgetWithText(TextField, 'Volume'), '2');
    await t.tap(find.text('Usar'));
    await s.settle(t, 3);
    expect(find.text('Ciclo Inventado, volume 2'), findsOneWidget);
    await t.tap(find.text('Gravar em 2 livros'));
    await s.settle(t, 40);

    BookRow row(int id) => s.store.snap.book(id)!;
    expect((row(a).title, row(a).seriesName, row(a).seriesIndex, row(a).pageCount), ('O Começo', 'Ciclo Inventado', 1.0, 321));
    expect((row(b).seriesName, row(b).seriesIndex, row(b).pageCount, row(b).publisher), ('Ciclo Inventado', 2.0, 50, 'Minha'), reason: 'o que já estava na ficha fica');
    expect(BookRepository.decodeList(row(b).userEditedFields), containsAll(['publisher', 'seriesIndex', 'seriesName']));
    expect(find.byType(AiRecordsPage), findsOneWidget, reason: 'fica aberta para a parte seguinte');
    await t.tap(find.text('Desfazer'));
    await s.settle(t, 10);
    expect((row(a).title, row(a).seriesName, row(a).pageCount, row(b).seriesName), ('Ciclo Inventado - Vol. 1: O Começo', null, null, null));
    expect(t.takeException(), isNull);
    await t.pump(const Duration(seconds: 8));
    await s.close(t);
  });
}
