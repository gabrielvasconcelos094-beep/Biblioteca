// A folha de cadastro: situação com que o livro entra, livro que já é da
// biblioteca, falhas das fontes (com o que dá para fazer em cada uma) e cadastro
// em sequência.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:biblioteca/core/theme.dart';
import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/data/book_repository.dart';
import 'package:biblioteca/data/cover_store.dart';
import 'package:biblioteca/data/library_store.dart';
import 'package:biblioteca/core/prefs.dart';
import 'package:biblioteca/domain/goals.dart';
import 'package:biblioteca/domain/reading_calendar.dart';
import 'package:biblioteca/domain/snapshot.dart';
import 'package:biblioteca/domain/stats.dart';
import 'package:biblioteca/features/add_book/add_book_flow.dart';
import 'package:biblioteca/features/add_book/add_book_sheet.dart';
import 'package:book_lookup/book_lookup.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:isbn_core/isbn_core.dart';
import 'package:provider/provider.dart';

final isbn = (parseManual('9788508040063') as IsbnAccepted).isbn;

class _Source implements BookMetadataProvider {
  @override
  final String id;
  Future<ProviderResult> Function(Isbn13) answer;
  int calls = 0;
  _Source(this.id, this.answer);
  @override
  Future<ProviderResult> lookup(Isbn13 i) {
    calls++;
    return answer(i);
  }

  @override
  ProviderResult parse(Isbn13 i, String body) => const ProviderNotFound('x');
}

void main() {
  late AppDatabase db;
  late BookRepository repo;
  late LibraryStore store;
  late Directory dir;
  late CoverStore covers;
  late AddBookFlow flow;
  late _Source google, open;
  AddOutcome? out;
  int another = 0;

  final found = ProviderFound(
    'google_books',
    BookMetadata(
      isbn13: isbn,
      title: 'O Cortiço',
      authors: const ['Aluísio Azevedo'],
      publisher: 'Ática',
      publishedYear: 1997,
      pageCount: 304,
      languageCode: 'pt',
    ),
    jsonEncode({}),
  );

  setUp(() async {
    out = null;
    another = 0;
    dir = Directory.systemTemp.createTempSync('bib_add');
    db = AppDatabase(NativeDatabase.memory());
    repo = BookRepository(db);
    final client = MockClient((_) async => http.Response('', 404));
    covers = CoverStore(dir, client);
    store = LibraryStore(db, covers: covers);
    google = _Source('google_books', (_) async => found);
    open = _Source('open_library', (_) async => const ProviderNotFound('open_library'));
    flow = AddBookFlow(
      repo: repo,
      orchestrator: LookupOrchestrator([google, open], priority: const ['google_books', 'open_library']),
      covers: covers,
    );
  });

  tearDown(() async {
    flow.dispose();
    store.dispose();
    await db.close();
    dir.deleteSync(recursive: true);
  });

  Future<void> idle(WidgetTester t, [int n = 6]) async {
    for (var i = 0; i < n; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 15)));
      await t.pump(const Duration(milliseconds: 120));
    }
  }

  Future<void> open_(WidgetTester t, {bool sequence = false, AddAs addAs = AddAs.none, bool passing = false}) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.runAsync(store.start);
    await t.pumpWidget(MultiProvider(
      providers: [
        Provider<BookRepository>.value(value: repo),
        Provider<CoverStore>.value(value: covers),
        ChangeNotifierProvider<LibraryStore>.value(value: store),
        ChangeNotifierProvider<AddBookFlow>.value(value: flow),
      ],
      child: MaterialApp(
        theme: buildTheme(),
        locale: const Locale('pt', 'BR'),
        supportedLocales: const [Locale('pt', 'BR')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Scaffold(
          body: Builder(
            builder: (c) => Center(
              child: FilledButton(
                onPressed: () async =>
                    out = await showAddBookSheet(c, isbn, addAs: addAs, onAnother: sequence ? (_) => another++ : null, passing: passing),
                child: const Text('Ler'),
              ),
            ),
          ),
        ),
      ),
    ));
    await t.tap(find.text('Ler'));
    await idle(t);
  }

  Future<void> tapText(WidgetTester t, String s) async {
    FocusManager.instance.primaryFocus?.unfocus(); // o campo com foco rola a folha de volta
    await t.pump(const Duration(milliseconds: 300));
    await t.ensureVisible(find.text(s).last);
    await t.pump(const Duration(milliseconds: 200));
    await t.tap(find.text(s).last);
    await idle(t);
  }

  Future<Snapshot> snap(WidgetTester t) async => (await t.runAsync(() async {
        await store.reload();
        return store.snap;
      }))!;

  testWidgets('"Já li" sem lembrar a data: conta como lido e não entra em ano nenhum', (t) async {
    await open_(t);
    await tapText(t, 'Já li');
    await tapText(t, 'Adicionar à biblioteca');
    final s = await snap(t);
    final b = s.books.single;
    expect(s.statusOf(b), BookStatus.done);
    expect(s.latestRead(b.id)!.finishedAt, isNull);
    expect(s.currentPage(b), 304);
    await tapText(t, 'Abrir a ficha');
    expect(out?.bookId, b.id);
    expect(out?.added, isTrue);
  });

  /// O fim do cadastro: diz que terminou, com nada girando.
  void expectFinished(WidgetTester t) {
    expect(find.text('Livro adicionado'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing, reason: 'o círculo que girava para sempre');
  }

  for (final (label, more) in [
    ('Na estante', <String>[]),
    ('Estou lendo', <String>[]),
    ('Já li', <String>['Hoje']),
    ('Quero ler', <String>[]),
  ]) {
    testWidgets('depois de salvar como "$label", a folha diz que terminou', (t) async {
      await open_(t);
      await tapText(t, label);
      for (final x in more) {
        await tapText(t, x);
      }
      // Quadro a quadro, sem dar tempo de gravar tudo antes do primeiro: era assim
      // que o formulário saía da tela no meio e ninguém fechava a folha.
      await t.ensureVisible(find.text('Adicionar à biblioteca'));
      await t.pump(const Duration(milliseconds: 200));
      await t.tap(find.text('Adicionar à biblioteca'));
      for (var i = 0; i < 40; i++) {
        await t.runAsync(() => Future<void>.delayed(Duration.zero));
        await t.pump(const Duration(milliseconds: 16));
      }
      await idle(t);
      expectFinished(t);
      expect((await snap(t)).books, hasLength(1));
    });
  }

  testWidgets('depois de salvar: abrir, fechar, emendar em outro ou arrastar a folha', (t) async {
    for (final (tap, next) in [('Abrir a ficha', AfterAdd.open), ('Fechar', AfterAdd.stay), ('Adicionar outro livro', AfterAdd.another), ('', AfterAdd.stay)]) {
      await open_(t);
      await tapText(t, 'Adicionar à biblioteca');
      expectFinished(t);
      if (tap.isEmpty) {
        await t.tapAt(const Offset(20, 20));
        await idle(t);
      } else {
        await tapText(t, tap);
      }
      expect(out?.next, next, reason: tap);
      expect(out?.added, isTrue);
      final s = await snap(t);
      expect(out?.bookId, s.books.single.id);
      await t.runAsync(() => store.deleteBook(s.books.single.id));
    }
  });

  testWidgets('cadastro que é passo de outra tarefa: mostra o visto e volta sozinho, sem falar de meta', (t) async {
    await open_(t, passing: true);
    expect(find.text('Entra na meta de leitura?'), findsNothing);
    await tapText(t, 'Adicionar à biblioteca');
    expect(find.text('Livro adicionado'), findsOneWidget);
    expect(find.text('Abrir a ficha'), findsNothing);
    await t.pump(const Duration(seconds: 2));
    await idle(t);
    expect(find.text('Livro adicionado'), findsNothing);
    expect((out?.next, out?.added), (AfterAdd.open, true));
  });

  testWidgets('"Já li" em um ano: conta no ano, em nenhum mês', (t) async {
    await open_(t);
    final y = DateTime.now().year - 1;
    await tapText(t, 'Já li');
    await tapText(t, 'Outro ano');
    await tapText(t, '$y');
    expect(find.text('Em $y'), findsOneWidget);
    await tapText(t, 'Adicionar à biblioteca');
    expect(find.text('Lido em $y.'), findsOneWidget);
    final s = await snap(t);
    expect(s.latestRead(s.books.single.id)!.yearOnly, isTrue);
    expect(booksDoneInYear(s, y), 1);
    expect(totals(s, DateRange.year(y)).pages, 304);
    for (var m = 1; m <= 12; m++) {
      expect((totals(s, DateRange.month(y, m)).books, totals(s, DateRange.month(y, m)).pages), (0, 0));
    }
    expect(activeDays(s), isEmpty);
    expect(bookTrails(s, const DateRange.all()), isEmpty);
  });

  testWidgets('entrar já na meta: na lista de quem tem meta, guardado para quem não tem', (t) async {
    final y = DateTime.now().year;
    await t.runAsync(() => store.saveYearGoal(YearGoal(year: y, books: 1)));
    await open_(t);
    await tapText(t, 'Meta de $y');
    expect(find.text('Será o 1º livro da lista, que vai até 1.'), findsOneWidget);
    await tapText(t, 'Adicionar à biblioteca');
    expect(find.text('É o 1º livro da lista de $y.'), findsOneWidget);
    var s = await snap(t);
    expect(store.yearGoal(y)!.bookIds, [s.books.single.id]);
    await tapText(t, 'Fechar');
    await t.runAsync(() => store.deleteBook(s.books.single.id));

    await open_(t);
    await tapText(t, 'Meta de ${y + 1}');
    expect(find.textContaining('ainda não tem meta'), findsOneWidget);
    await tapText(t, 'Adicionar à biblioteca');
    expect(find.text('Guardado para a meta de ${y + 1}.'), findsOneWidget);
    s = await snap(t);
    expect(store.yearGoal(y + 1), isNull);
    expect(parseIdList(s.settings[goalKey('list', y + 1)]), [s.books.single.id]);
  });

  testWidgets('país e ano da obra: opcionais, à mão, com o país de outro livro como sugestão', (t) async {
    await t.runAsync(() async {
      await repo.insert(const BookDraft(
          isbn13: null, title: 'O Mulato', authors: ['Aluísio Azevedo'], originCountry: 'BR', status: MetadataStatus.manual));
      await store.reload();
    });
    await open_(t);
    await tapText(t, 'Brasil, como outro livro de Aluísio Azevedo');
    await t.enterText(find.widgetWithText(TextField, 'Escrito em'), '9999');
    await t.pump();
    expect(find.text('Ano que ainda não chegou'), findsOneWidget);
    await t.enterText(find.widgetWithText(TextField, 'Escrito em'), '1890');
    await tapText(t, 'Adicionar à biblioteca');
    final s = await snap(t);
    final b = s.books.singleWhere((b) => b.title == 'O Cortiço');
    expect((b.originCountry, b.originalYear, b.publishedYear), ('BR', 1890, 1997));
    expect(BookRepository.decodeList(b.userEditedFields), containsAll(['originCountry', 'originalYear']));
  });

  testWidgets('"Estou lendo" na página 120: progresso sem inventar páginas de hoje', (t) async {
    await open_(t);
    await tapText(t, 'Estou lendo');
    await t.enterText(find.widgetWithText(TextField, 'Já está em que página?'), '120');
    await tapText(t, 'Adicionar à biblioteca');
    final s = await snap(t);
    final b = s.books.single;
    expect(s.statusOf(b), BookStatus.reading);
    expect(s.currentPage(b), 120);
    expect(s.eventsOf(s.latestRead(b.id)!).every((e) => !e.dated), isTrue);
  });

  testWidgets('"Quero ler" entra como lista de desejos e não pede lugar na estante', (t) async {
    await open_(t);
    expect(find.text('Lugar na estante'), findsOneWidget);
    await tapText(t, 'Quero ler');
    expect(find.text('Lugar na estante'), findsNothing);
    await tapText(t, 'Adicionar à biblioteca');
    final s = await snap(t);
    expect(s.statusOf(s.books.single), BookStatus.wishlist);
  });

  testWidgets('criar a primeira estante sem sair do cadastro já põe o livro nela', (t) async {
    await open_(t);
    await tapText(t, 'Escolher');
    await tapText(t, 'Criar minha primeira estante');
    await t.enterText(find.widgetWithText(TextField, 'Nome da estante'), 'Quarto do Léo');
    await t.pump();
    expect(find.text('QL'), findsOneWidget, reason: 'a sigla é sugerida pelo nome');
    await tapText(t, 'Criar com 4 prateleiras');
    // Com mais de uma, falta dizer em qual: elas já estão na folha.
    await tapText(t, 'A2');
    expect(find.textContaining('Quarto do Léo, prateleira A2'), findsOneWidget);
    await tapText(t, 'Adicionar à biblioteca');
    final s = await snap(t);
    expect(s.locationCode(s.books.single.id), 'QL-A2-01');
    expect(store.setting('last_shelf'), '${s.shelves.singleWhere((x) => x.label == 'A2').id}');
  });

  testWidgets('livro que já é da biblioteca: oferece o que dá para fazer com ele agora', (t) async {
    await t.runAsync(() async {
      final id = await repo.insert(BookDraft(
          isbn13: isbn.value, title: 'O Cortiço', authors: const ['Aluísio Azevedo'], pageCount: 304, status: MetadataStatus.complete));
      await store.setStatus(id, BookStatus.reading);
      await store.setCurrentPage(id, 42);
    });
    await open_(t);
    expect(google.calls, 0, reason: 'não consulta a rede à toa');
    expect(find.text('Você já tem este livro'), findsOneWidget);
    await tapText(t, 'Atualizar o progresso (página 42)');
    expect(out?.added, isFalse);
    expect(out?.next, AfterAdd.updatePage);
  });

  testWidgets('o mesmo ISBN de novo: mostra o que já está aqui e deixa cadastrar outro, com outra tradução', (t) async {
    late int first;
    await t.runAsync(() async {
      first = await repo.insert(BookDraft(
          isbn13: isbn.value, title: 'O Cortiço', authors: const ['Aluísio Azevedo'], publisher: 'Casa Velha', publishedYear: 1980, pageCount: 304, status: MetadataStatus.complete));
      await store.reload();
    });
    await open_(t);
    expect(find.text('Você já tem este livro'), findsOneWidget);
    expect(find.text('Casa Velha, 1980'), findsOneWidget, reason: 'dá para ver que edição é');
    await tapText(t, 'Cadastrar outro exemplar');
    await t.enterText(find.widgetWithText(TextField, 'Tradução deste exemplar'), 'Beltrano de Tal');
    await t.pump();
    await tapText(t, 'Adicionar à biblioteca');
    final s = await snap(t);
    expect(s.books, hasLength(2));
    final copy = s.books.firstWhere((b) => b.id != first);
    expect((copy.isbn13, copy.title), (isbn.value, 'O Cortiço'));
    expect(BookRepository.decodeList(copy.translators), ['Beltrano de Tal']);
    expect(BookRepository.decodeList(copy.userEditedFields), contains('translators'), reason: 'as fontes não trocam o que se escreveu');
    expect(s.book(first)!.publisher, 'Casa Velha');
  });

  testWidgets('livro que entrou só com o ISBN: ler o código de novo busca o que falta', (t) async {
    await t.runAsync(() async {
      await repo.insert(BookDraft(isbn13: isbn.value, title: 'ISBN ${isbn.value}', status: MetadataStatus.pending));
      await repo.addPending(isbn);
      await store.reload();
    });
    await open_(t);
    expect(find.text('Você já tem este livro'), findsOneWidget);
    expect(find.text('O Cortiço'), findsWidgets, reason: 'os dados entram na própria folha');
    expect(find.text('Aluísio Azevedo'), findsOneWidget);
    final s = await snap(t);
    expect((s.books.single.title, s.books.single.pageCount), ('O Cortiço', 304));
    expect(await t.runAsync(() => db.select(db.pendingLookups).get()), isEmpty);
  });

  testWidgets('só o ISBN e nenhuma resposta: diz que os dados entram depois', (t) async {
    google.answer = (_) async => const ProviderNetworkError('google_books', 'sem rede');
    open.answer = (_) async => const ProviderNetworkError('open_library', 'sem rede');
    await t.runAsync(() async {
      await repo.insert(BookDraft(isbn13: isbn.value, title: 'ISBN ${isbn.value}', status: MetadataStatus.pending));
      await repo.addPending(isbn);
      await store.reload();
    });
    await open_(t);
    expect(find.text('Título, autor e capa entram sozinhos quando uma fonte responder.'), findsOneWidget);
    expect((await snap(t)).books.single.metadataStatus, MetadataStatus.pending.name);
  });

  testWidgets('nenhuma fonte conhece o ISBN: diz isso e oferece procurar pelo título', (t) async {
    google.answer = (_) async => const ProviderNotFound('google_books');
    await open_(t);
    expect(find.text('Nenhuma fonte conhece este ISBN'), findsOneWidget);
    expect(find.text('Procurar pelo título'), findsOneWidget);
    expect(find.textContaining('Nova tentativa'), findsNothing);
    await tapText(t, 'Preencher à mão');
    await t.enterText(find.widgetWithText(TextField, 'Título'), 'Livro raro');
    await tapText(t, 'Adicionar à biblioteca');
    final b = (await snap(t)).books.single;
    expect((b.title, b.isbn13), ('Livro raro', isbn.value));
  });

  testWidgets('limite de consultas: tenta de novo sozinho e o livro aparece', (t) async {
    google.answer = (_) async => const ProviderRateLimited('google_books');
    open.answer = (_) async => const ProviderRateLimited('open_library');
    await open_(t);
    expect(find.text('As fontes pediram para esperar'), findsOneWidget);
    expect(find.textContaining('Nova tentativa automática'), findsOneWidget);
    google.answer = (_) async => found;
    await t.pump(const Duration(seconds: 9));
    await idle(t);
    expect(find.text('O Cortiço'), findsWidgets);
    expect(find.text('Você tem este livro?'), findsOneWidget);
    await tapText(t, 'Cancelar');
    expect((await snap(t)).books, isEmpty, reason: 'nada é gravado sem confirmar');
  });

  testWidgets('"Adicionar e ler outro" grava, avisa quem chamou e fecha a folha', (t) async {
    await open_(t, sequence: true);
    await tapText(t, 'Adicionar e ler outro');
    expect(another, 1);
    expect(out, isNull);
    expect((await snap(t)).books, hasLength(1));
  });

  testWidgets('quem traduziu aparece à parte, com os nomes ligados por "e"', (t) async {
    google.answer = (i) async => ProviderFound(
        'google_books',
        BookMetadata.from('google_books', i,
            title: '1984', authors: const ['George Orwell'], translators: const ['Alexandre Hubner', 'Heloisa Jahn'], pageCount: 416, languageCode: 'pt'),
        '{}');
    await open_(t);
    expect(find.text('Tradução e colaboração de Alexandre Hubner e Heloisa Jahn'), findsOneWidget);
    expect(find.text('George Orwell'), findsOneWidget);
  });

  testWidgets('a fonte que erra responde primeiro: a certa corrige, e o campo não vira "escrito à mão"', (t) async {
    final right = Completer<ProviderResult>();
    google.answer = (_) => right.future;
    open.answer = (_) async => ProviderFound('open_library', BookMetadata.from('open_library', isbn, title: 'O Cortiço', authors: const ['Outra Pessoa']), '');
    await open_(t);
    expect(find.textContaining('Outra Pessoa'), findsOneWidget);
    right.complete(found);
    await idle(t);
    expect(find.textContaining('Outra Pessoa'), findsNothing);
    expect(find.textContaining('Aluísio Azevedo'), findsOneWidget);
    await t.ensureVisible(find.text('Adicionar à biblioteca'));
    await t.tap(find.text('Adicionar à biblioteca'));
    await idle(t, 10);
    final b = (await t.runAsync(() => repo.findByIsbn(isbn)))!;
    expect((b.authors, b.userEditedFields), ('["Aluísio Azevedo"]', '[]'));
  });

  testWidgets('salvar sem esperar a fonte lenta: o que faltava chega depois', (t) async {
    open.answer = (_) => Future.delayed(
        const Duration(seconds: 4),
        () => ProviderFound('open_library',
            BookMetadata(isbn13: isbn, title: 'O cortiço', authors: const ['Aluísio Azevedo'], publisher: 'Ática'), '{}'));
    google.answer = (_) async => ProviderFound('google_books',
        BookMetadata(isbn13: isbn, title: 'O Cortiço', authors: const ['Aluísio Azevedo'], languageCode: 'pt'), '{}');
    await open_(t);
    await tapText(t, 'Adicionar à biblioteca');
    expect((await snap(t)).books.single.publisher, isNull);
    await t.pump(const Duration(seconds: 5));
    await idle(t);
    expect((await snap(t)).books.single.publisher, 'Ática');
  });
}
