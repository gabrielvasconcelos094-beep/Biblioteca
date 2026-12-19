// Busca por título/autor: digitar o nome, escolher o resultado e cadastrar
// (com ISBN pela folha normal; sem ISBN pela confirmação própria). Também a
// seleção de livros da meta sem leitor de código.
// Capturas só com VISUAL=1:
//   VISUAL=1 flutter test --update-goldens test/book_search_widget_test.dart
import 'dart:convert';
import 'dart:io';

import 'package:biblioteca/core/theme.dart';
import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/data/book_repository.dart';
import 'package:biblioteca/data/cover_store.dart';
import 'package:biblioteca/data/library_store.dart';
import 'package:biblioteca/features/add_book/add_book_flow.dart';
import 'package:biblioteca/features/add_book/book_search_page.dart';
import 'package:biblioteca/features/goals/plan_widgets.dart';
import 'package:book_lookup/book_lookup.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:isbn_core/isbn_core.dart';
import 'package:provider/provider.dart';

Future<void> _font(String family, List<String> files) async {
  final l = FontLoader(family);
  for (final f in files) {
    l.addFont(File(f).readAsBytes().then((b) => ByteData.view(b.buffer)));
  }
  await l.load();
}

http.Response _json(Object o) =>
    http.Response.bytes(utf8.encode(jsonEncode(o)), 200, headers: {'content-type': 'application/json'});

void main() {
  final visual = Platform.environment['VISUAL'] == '1';
  const fonts = '/home/user/sdk/flutter/bin/cache/artifacts/material_fonts';

  late AppDatabase db;
  late BookRepository repo;
  late LibraryStore store;
  late Directory dir;
  late CoverStore covers;
  late AddBookFlow flow;
  late BookSearch search;
  final queries = <String>[];

  setUpAll(() async {
    if (!visual) return;
    await _font('Roboto', ['$fonts/Roboto-Regular.ttf', '$fonts/Roboto-Medium.ttf', '$fonts/Roboto-Bold.ttf']);
    await _font('MaterialIcons', ['$fonts/MaterialIcons-Regular.otf']);
    await _font(kSerifFamily, [
      'assets/fonts/Literata-Regular.ttf',
      'assets/fonts/Literata-SemiBold.ttf',
      'assets/fonts/Literata-Bold.ttf',
      'assets/fonts/Literata-Italic.ttf',
    ]);
  });

  setUp(() async {
    queries.clear();
    dir = Directory.systemTemp.createTempSync('bib_search');
    db = AppDatabase(NativeDatabase.memory());
    repo = BookRepository(db);
    final client = MockClient((req) async {
      if (req.url.host == 'www.googleapis.com') {
        final q = req.url.queryParameters['q'] ?? '';
        if (q.startsWith('isbn:')) return _json({'totalItems': 0}); // a busca por ISBN não acha: vale o que veio da busca
        queries.add(q);
        return _json({
          'items': [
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
      orchestrator: LookupOrchestrator([GoogleBooksProvider(client)], priority: const ['google_books']),
      covers: covers,
    );
    search = BookSearch(client, google: GoogleBooksProvider(client), openLibraryUrl: 'https://ol.invalid/search.json');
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

  int? added;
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
    if (visual) debugDisableShadows = false;
    await t.pumpWidget(app(launcher()));
    await t.tap(find.text('Buscar'));
    await settle(t, 2);
    expect(find.text('Encontre pelo nome'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'aluisio azevedo');
    await settle(t, 3);
    expect(queries, ['aluisio azevedo']);
    expect(find.text('O Cortiço'), findsOneWidget);
    expect(find.text('Casa de Pensão'), findsOneWidget);
    expect(find.text('Sem ISBN nesta fonte'), findsOneWidget);
    if (visual) {
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/busca_1_resultados.png'));
    }

    await t.tap(find.text('O Cortiço'));
    await settle(t);
    await idle(t);
    await settle(t);
    expect(find.text('Livro encontrado'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'O Cortiço'), findsWidgets);
    await t.ensureVisible(find.text('Confirmar'));
    await t.tap(find.text('Confirmar'));
    await idle(t);
    await settle(t);
    await idle(t);
    final b = await t.runAsync(() => repo.findByIsbn((parseManual('9788508040063') as IsbnAccepted).isbn));
    expect(b, isNotNull);
    expect(b!.title, 'O Cortiço');
    expect(b.pageCount, 304);
    expect(added, b.id);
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
    final all = await t.runAsync(() => repo.allBooks());
    expect(all!.single.title, 'Casa de Pensão');
    expect(all.single.pageCount, 220);
    expect(all.single.isbn13, isNull);
    expect(added, all.single.id);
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
    if (visual) {
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/busca_2_meta_vazia.png'));
    }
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
    await t.tap(find.text('Pronto'));
    await settle(t, 2);
    expect(picked, [id]);
  });
}
