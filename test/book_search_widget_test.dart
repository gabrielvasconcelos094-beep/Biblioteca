// Busca por título/autor: digitar o nome, escolher o resultado e cadastrar
// (com ISBN pela folha normal; sem ISBN pela confirmação própria). Também a
// seleção de livros da meta sem leitor de código.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:biblioteca/core/theme.dart';
import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/data/book_repository.dart';
import 'package:biblioteca/data/cover_store.dart';
import 'package:biblioteca/data/library_store.dart';
import 'package:biblioteca/features/add_book/add_book_flow.dart';
import 'package:biblioteca/features/add_book/add_outcome.dart';
import 'package:biblioteca/features/add_book/book_search_page.dart';
import 'package:biblioteca/features/goals/plan_widgets.dart';
import 'package:book_lookup/book_lookup.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:isbn_core/isbn_core.dart';
import 'package:provider/provider.dart';

http.Response _json(Object o) =>
    http.Response.bytes(utf8.encode(jsonEncode(o)), 200, headers: {'content-type': 'application/json'});

void main() {
  late AppDatabase db;
  late BookRepository repo;
  late LibraryStore store;
  late Directory dir;
  late CoverStore covers;
  late AddBookFlow flow;
  late BookSearch search;
  final queries = <String>[];

  setUp(() async {
    queries.clear();
    dir = Directory.systemTemp.createTempSync('bib_search');
    db = AppDatabase(NativeDatabase.memory());
    repo = BookRepository(db);
    final client = MockClient((req) async {
      if (req.url.host == 'www.googleapis.com') {
        final q = req.url.queryParameters['q'] ?? '', lang = req.url.queryParameters['langRestrict'];
        if (q.startsWith('isbn:')) return _json({'totalItems': 0}); // a busca por ISBN não acha: vale o que veio da busca
        queries.add(q);
        if (lang == 'de') return _json({'totalItems': 0});
        return _json({
          'items': [
            if (lang == 'fr' || q == 'azevedo')
              {
                'volumeInfo': {'title': 'Le Mulâtre', 'authors': ['Aluísio Azevedo'], 'language': 'fr', 'pageCount': 280},
              },
            {
              'volumeInfo': {
                'title': 'O Cortiço',
                'authors': ['Aluísio Azevedo'],
                'publisher': 'Ática',
                'publishedDate': '1997',
                'pageCount': 304,
                'language': 'pt',
                'industryIdentifiers': [
                  {'type': 'ISBN_13', 'identifier': '9788508040063'},
                ],
              },
            },
            {
              'volumeInfo': {
                'title': 'Casa de Pensão',
                'authors': ['Aluísio Azevedo'],
                'pageCount': 220,
              },
            },
          ],
        });
      }
      return http.Response('', 404);
    });
    covers = CoverStore(dir, client);
    store = LibraryStore(db, covers: covers);
    store.start();
    flow = AddBookFlow(
      repo: repo,
      orchestrator: LookupOrchestrator([GoogleBooksProvider(client, apiKey: 'K')], priority: const ['google_books']),
      covers: covers,
    );
    search = BookSearch(client, google: GoogleBooksProvider(client, apiKey: 'K'), openLibraryUrl: 'https://ol.invalid/search.json');
  });

  tearDown(() async {
    flow.dispose();
    store.dispose();
    await db.close();
    dir.deleteSync(recursive: true);
  });

  Widget app(Widget home, {AppPalette? palette}) => MultiProvider(
        providers: [
          Provider<AppDatabase>.value(value: db),
          Provider<BookRepository>.value(value: repo),
          Provider<CoverStore>.value(value: covers),
          Provider<BookSearch>.value(value: search),
          ChangeNotifierProvider<LibraryStore>.value(value: store),
          ChangeNotifierProvider<AddBookFlow>.value(value: flow),
        ],
        child: MaterialApp(
          theme: buildTheme(palette ?? kPalettes.first),
          locale: const Locale('pt', 'BR'),
          supportedLocales: const [Locale('pt', 'BR')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          debugShowCheckedModeBanner: false,
          home: home,
        ),
      );

  Future<void> settle(WidgetTester t, [int n = 6]) async {
    for (var i = 0; i < n; i++) {
      await t.pump(const Duration(milliseconds: 300));
    }
  }

  Future<void> idle(WidgetTester t) async {
    for (var i = 0; i < 4; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await t.pump(const Duration(milliseconds: 50));
    }
  }

  void phone(WidgetTester t) {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
  }

  AddOutcome? added;
  Widget launcher() => Scaffold(
        body: Builder(
          builder: (c) => Center(
            child: FilledButton(
              onPressed: () async => added = await searchAndAddBook(c),
              child: const Text('Buscar'),
            ),
          ),
        ),
      );

  testWidgets('busca pelo nome e cadastra pela folha com os dados da busca', (t) async {
    phone(t);
    added = null;
    await t.pumpWidget(app(launcher()));
    await t.tap(find.text('Buscar'));
    await settle(t, 2);
    expect(find.text('Encontre pelo nome'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'aluisio azevedo');
    await settle(t, 3);
    // A consulta como foi escrita e a do idioma de quem lê.
    expect(queries, ['aluisio azevedo', 'aluisio azevedo']);
    expect(find.text('O Cortiço'), findsOneWidget);
    expect(find.text('Casa de Pensão'), findsOneWidget);
    expect(find.text('Sem ISBN nesta fonte'), findsOneWidget);

    await t.tap(find.text('O Cortiço'));
    await settle(t);
    await idle(t);
    await settle(t);
    expect(find.text('Você tem este livro?'), findsOneWidget);
    expect(find.text('O Cortiço'), findsWidgets);
    expect(find.text('304 páginas, Ática, 1997'), findsOneWidget);
    await t.ensureVisible(find.text('Adicionar à biblioteca'));
    await t.tap(find.text('Adicionar à biblioteca'));
    await idle(t);
    await settle(t);
    await idle(t);
    expect(find.text('Livro adicionado'), findsOneWidget);
    await t.tap(find.text('Abrir a ficha'));
    await idle(t);
    await settle(t);
    final b = await t.runAsync(() => repo.findByIsbn((parseManual('9788508040063') as IsbnAccepted).isbn));
    expect(b, isNotNull);
    expect(b!.title, 'O Cortiço');
    expect(b.pageCount, 304);
    expect(added?.bookId, b.id);
  });

  testWidgets('escolhe o idioma: os da biblioteca primeiro, depois os que apareceram', (t) async {
    phone(t);
    await t.runAsync(() async {
      await repo.insert(const BookDraft(isbn13: null, title: 'Der Process', authors: ['Franz Kafka'], languageCode: 'de', status: MetadataStatus.manual));
      await store.reload();
    });
    await t.pumpWidget(app(const BookSearchPage()));
    await settle(t, 2);
    expect(find.byType(ChoiceChip), findsNothing, reason: 'só depois de procurar');
    await t.enterText(find.byType(TextField), 'azevedo');
    await settle(t, 3);
    List<String> chips() => [for (final c in t.widgetList<ChoiceChip>(find.byType(ChoiceChip))) (c.label as Text).data!];
    expect(chips(), ['Todos', 'Alemão', 'Português', 'Francês']);
    expect(find.text('Francês, 280 páginas'), findsOneWidget);

    await t.ensureVisible(find.text('Francês'));
    await settle(t, 2);
    await t.tap(find.text('Francês'));
    await settle(t, 3);
    expect(find.text('Le Mulâtre'), findsOneWidget);
    expect(find.text('O Cortiço'), findsNothing);
    expect(find.text('280 páginas'), findsOneWidget, reason: 'o idioma já está dito no filtro');

    await t.ensureVisible(find.text('Alemão'));
    await settle(t, 2);
    await t.tap(find.text('Alemão'));
    await settle(t, 3);
    expect(find.text('Nada encontrado para “azevedo” em alemão'), findsOneWidget);
    expect(chips(), ['Todos', 'Alemão', 'Português', 'Francês'], reason: 'a fila não muda enquanto se escolhe');
    await t.tap(find.text('Ver em todos os idiomas'));
    await settle(t, 3);
    expect(find.text('O Cortiço'), findsOneWidget);
    expect(find.text('Le Mulâtre'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await settle(t, 2);
  });

  testWidgets('a lista não pula debaixo do dedo: o que chega depois entra no fim', (t) async {
    phone(t);
    final slow = Completer<http.Response>();
    String entry(String title, String isbn, {String? house}) => '<entry><id>http://www.google.com/books/feeds/volumes/$isbn</id><dc:creator>Goethe</dc:creator>'
        '<dc:format>300 pages</dc:format><dc:identifier>ISBN:$isbn</dc:identifier><dc:language>pt</dc:language>'
        '${house == null ? '' : '<dc:publisher>$house</dc:publisher>'}<dc:title>$title</dc:title></entry>';
    http.Response feed(List<String> l) => http.Response.bytes(
        utf8.encode('<feed xmlns="http://www.w3.org/2005/Atom" xmlns:dc="http://purl.org/dc/terms">${l.join()}</feed>'), 200);
    search = BookSearch(MockClient((r) async {
      if (r.url.host != 'books.google.com') return http.Response('{"docs":[]}', 200);
      final q = r.url.queryParameters['q'];
      if (q == 'werther') return feed([entry('Werther e outros', '9788535914849', house: 'Editora X')]);
      if (q == 'werther inpublisher:editora') return slow.future;
      return feed(const []);
    }), google: GoogleBooksProvider(MockClient((_) async => http.Response('', 429))));
    List<String> shown() => [
          for (final w in t.widgetList<Text>(find.textContaining(RegExp('^Werther'))))
            if (w.maxLines == 2) w.data!,
        ];
    await t.pumpWidget(app(const BookSearchPage(initial: 'werther')));
    await settle(t, 4);
    expect(shown(), ['Werther e outros']);
    await t.drag(find.text('Werther e outros'), const Offset(0, -20));
    slow.complete(feed([entry('Werther', '9788551306673', house: 'Autêntica')]));
    await settle(t, 4);
    expect(shown(), ['Werther e outros', 'Werther']);
    // Quem ainda não tocou na lista a vê na melhor ordem.
    await t.pumpWidget(app(BookSearchPage(key: UniqueKey(), initial: 'werther')));
    await settle(t, 6);
    expect(shown(), ['Werther', 'Werther e outros']);
    await t.pumpWidget(const SizedBox());
    await settle(t, 2);
  });

  testWidgets('resultado sem ISBN: confirmação própria grava título, autor e páginas', (t) async {
    phone(t);
    added = null;
    await t.pumpWidget(app(launcher()));
    await t.tap(find.text('Buscar'));
    await settle(t, 2);
    await t.enterText(find.byType(TextField), 'casa de pensao');
    await settle(t, 3);
    await t.tap(find.text('Casa de Pensão'));
    await settle(t);
    await idle(t);
    expect(find.text('Adicionar à biblioteca'), findsOneWidget);
    await t.tap(find.text('Adicionar à biblioteca'));
    await idle(t);
    await settle(t);
    await idle(t);
    expect(find.text('Livro adicionado'), findsOneWidget);
    await t.tap(find.text('Abrir a ficha'));
    await idle(t);
    await settle(t);
    final all = await t.runAsync(() => repo.allBooks());
    expect(all!.single.title, 'Casa de Pensão');
    expect(all.single.pageCount, 220);
    expect(all.single.isbn13, isNull);
    expect(added?.bookId, all.single.id);
  });

  testWidgets('meta: com a biblioteca vazia, busca pelo nome e o livro entra selecionado', (t) async {
    phone(t);
    List<int>? picked;
    await t.pumpWidget(app(Scaffold(
      body: Builder(
        builder: (c) => Center(
          child: FilledButton(
            onPressed: () async => picked = await Navigator.of(c).push<List<int>>(
              MaterialPageRoute(builder: (_) => const PlanPickerPage(year: 2027, initial: [])),
            ),
            child: const Text('Meta'),
          ),
        ),
      ),
    )));
    await t.tap(find.text('Meta'));
    await settle(t, 2);
    expect(find.textContaining('Busque o livro pelo nome'), findsOneWidget);
    await t.tap(find.text('Buscar na internet').last);
    await settle(t, 2);
    await t.enterText(find.byType(TextField).last, 'casa de pensao');
    await settle(t, 3);
    await t.tap(find.text('Casa de Pensão'));
    await settle(t);
    await idle(t);
    await t.tap(find.text('Adicionar à biblioteca'));
    await idle(t);
    await settle(t);
    await idle(t);
    await settle(t);
    expect(find.text('Casa de Pensão'), findsOneWidget);
    expect(find.text('1 livro'), findsOneWidget);
    final id = (await t.runAsync(() => repo.allBooks()))!.single.id;
    await t.tap(find.text('Usar estes livros'));
    await settle(t, 2);
    expect(picked, [id]);
  });
}
