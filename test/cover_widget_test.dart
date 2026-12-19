// Capa na folha de cadastro e na tela "Capa do livro": a capa achada aparece
// no quadro, dá para trocar por outra edição e o que se vê é o que é gravado.
// Capturas só com VISUAL=1:
//   VISUAL=1 flutter test --update-goldens test/cover_widget_test.dart
import 'dart:convert';
import 'dart:io';

import 'package:biblioteca/core/theme.dart';
import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/data/book_repository.dart';
import 'package:biblioteca/data/cover_store.dart';
import 'package:biblioteca/data/library_store.dart';
import 'package:biblioteca/features/add_book/add_book_flow.dart';
import 'package:biblioteca/features/add_book/add_book_sheet.dart';
import 'package:biblioteca/features/books/book_detail_page.dart';
import 'package:book_lookup/book_lookup.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as img;
import 'package:isbn_core/isbn_core.dart';
import 'package:provider/provider.dart';

final isbn = (parseManual('9788535914849') as IsbnAccepted).isbn;
const amzUrl = 'https://m.media-amazon.com/images/P/8535914846.01.L.jpg';

/// Capa sintética: fundo, faixa e título (fonte bitmap do pacote image).
Uint8List fakeCover(String title, img.Color bg, img.Color band, {int w = 320, int h = 480}) {
  final im = img.Image(width: w, height: h)..clear(bg);
  img.fillRect(im, x1: 0, y1: (h * .62).round(), x2: w, y2: (h * .78).round(), color: band);
  img.drawString(im, title, font: img.arial24, x: 18, y: (h * .66).round(), color: img.ColorRgb8(255, 255, 255));
  img.fillRect(im, x1: 18, y1: 40, x2: w - 18, y2: 44, color: band);
  return Uint8List.fromList(img.encodeJpg(im, quality: 90));
}

Future<void> _font(String family, List<String> files) async {
  final l = FontLoader(family);
  for (final f in files) {
    l.addFont(File(f).readAsBytes().then((b) => ByteData.view(b.buffer)));
  }
  await l.load();
}

extension on String {
  List<int> toUtf8() => utf8.encode(this);
}

void main() {
  final visual = Platform.environment['VISUAL'] == '1';
  const fonts = '/home/user/sdk/flutter/bin/cache/artifacts/material_fonts';
  final amazon = fakeCover('O CORTICO', img.ColorRgb8(196, 84, 52), img.ColorRgb8(40, 30, 28));
  final other1 = fakeCover('O Cortico', img.ColorRgb8(30, 92, 110), img.ColorRgb8(230, 180, 60), w: 300, h: 460);
  final other2 = fakeCover('CORTICO', img.ColorRgb8(236, 226, 205), img.ColorRgb8(120, 30, 40), w: 128, h: 196);

  late AppDatabase db;
  late BookRepository repo;
  late LibraryStore store;
  late Directory dir;
  late CoverStore covers;
  late AddBookFlow flow;

  setUpAll(() async {
    if (!visual) return;
    await _font('Roboto', ['$fonts/Roboto-Regular.ttf', '$fonts/Roboto-Medium.ttf', '$fonts/Roboto-Bold.ttf']);
    await _font('MaterialIcons', ['$fonts/MaterialIcons-Regular.otf']);
  });

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('bib_cover');
    db = AppDatabase(NativeDatabase.memory());
    repo = BookRepository(db);
    store = LibraryStore(db, covers: null); // trocado abaixo, igual ao main.dart
    final client = MockClient((req) async {
      final u = req.url.toString();
      http.Response jpg(Uint8List b) => http.Response.bytes(b, 200, headers: {'content-type': 'image/jpeg'});
      if (u == amzUrl) return jpg(amazon);
      if (u.startsWith('https://books.google.com/books/content?id=G1')) return jpg(other1);
      if (u.startsWith('https://books.google.com/books/content?id=G2')) return jpg(other2);
      if (req.url.host == 'www.googleapis.com') {
        final q = req.url.queryParameters['q'] ?? '';
        if (q.startsWith('isbn:')) {
          return http.Response.bytes(
              '{"items":[{"volumeInfo":{"title":"O Cortiço","authors":["Aluísio Azevedo"],"pageCount":304,"language":"pt","industryIdentifiers":[{"type":"ISBN_13","identifier":"9788535914849"}]}}]}'
                  .toUtf8(),
              200,
              headers: {'content-type': 'application/json'});
        }
        return http.Response(
            '{"items":[{"volumeInfo":{"imageLinks":{"thumbnail":"http://books.google.com/books/content?id=G1&zoom=1"}}},'
            '{"volumeInfo":{"imageLinks":{"thumbnail":"http://books.google.com/books/content?id=G2&zoom=1"}}}]}',
            200,
            headers: {'content-type': 'application/json'});
      }
      return http.Response('', 404);
    });
    covers = CoverStore(dir, client);
    store.dispose();
    store = LibraryStore(db, covers: covers);
    flow = AddBookFlow(
      repo: repo,
      orchestrator: LookupOrchestrator([GoogleBooksProvider(client)], priority: const ['google_books']),
      covers: covers,
    );
  });

  tearDown(() async {
    flow.dispose();
    store.dispose();
    await db.close();
    dir.deleteSync(recursive: true);
  });

  Widget app({Widget? home}) => MultiProvider(
        providers: [
          Provider<AppDatabase>.value(value: db),
          Provider<BookRepository>.value(value: repo),
          Provider<CoverStore>.value(value: covers),
          ChangeNotifierProvider<LibraryStore>.value(value: store),
          ChangeNotifierProvider<AddBookFlow>.value(value: flow),
        ],
        child: MaterialApp(
          theme: visual ? buildTheme().copyWith(textTheme: buildTheme().textTheme.apply(fontFamily: 'Roboto')) : buildTheme(),
          locale: const Locale('pt', 'BR'),
          supportedLocales: const [Locale('pt', 'BR')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          debugShowCheckedModeBanner: false,
          home: home ?? Scaffold(
            body: Builder(
              builder: (c) => Center(
                child: FilledButton(onPressed: () => showAddBookSheet(c, isbn), child: const Text('Adicionar')),
              ),
            ),
          ),
        ),
      );

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 300));
    }
  }

  Future<void> decodeCovers(WidgetTester t) async {
    final ctx = t.element(find.byType(Scaffold).first);
    // decodifica as MESMAS instâncias que a tela usa (MemoryImage compara por identidade)
    final providers = [
      for (final w in t.widgetList<Image>(find.byType(Image)))
        if (w.image is MemoryImage) w.image,
    ];
    await t.runAsync(() async {
      for (final p in providers) {
        await precacheImage(p, ctx);
      }
    });
  }

  void phone(WidgetTester t) {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
  }

  testWidgets('capa achada aparece, troca por outra edição e grava a escolhida', (t) async {
    phone(t);
    if (visual) debugDisableShadows = false;
    await t.pumpWidget(app());
    await t.tap(find.text('Adicionar'));
    await settle(t);
    expect(find.text('Livro encontrado'), findsOneWidget);
    expect(find.text('Capa: Amazon · toque para trocar'), findsOneWidget);
    expect(flow.autoCover?.bytes, amazon);
    if (visual) {
      await decodeCovers(t);
      await t.pump(const Duration(milliseconds: 100));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/capa_1_cadastro.png'));
    }

    await t.tap(find.bySemanticsLabel('Trocar capa'));
    await settle(t);
    expect(find.text('Capa do livro'), findsOneWidget);
    expect(find.text('Desta edição'), findsOneWidget);
    expect(find.text('Outras edições'), findsOneWidget);
    expect(find.text('Fotografar a capa'), findsOneWidget);
    expect(find.text('Escolher da galeria'), findsOneWidget);
    expect(find.text('Colar link de imagem'), findsOneWidget);
    expect(find.text('Tirar a capa'), findsOneWidget);
    expect(find.text('128×196 · pequena'), findsOneWidget);
    if (visual) {
      await decodeCovers(t);
      await t.pump(const Duration(milliseconds: 100));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/capa_2_escolha.png'));
    }

    await t.tap(find.text('300×460'));
    await settle(t);
    expect(find.text('Capa do livro'), findsNothing);
    expect(find.text('Capa escolhida por você · toque para trocar'), findsOneWidget);

    await t.ensureVisible(find.text('Confirmar'));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.text('Confirmar'));
    await settle(t);
    // gravação do arquivo é E/S real (fora do relógio falso do teste)
    for (var i = 0; i < 8; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await t.pump(const Duration(milliseconds: 50));
    }
    final row = (await db.select(db.books).get()).single;
    expect(row.title, 'O Cortiço');
    expect(row.coverFile, isNotNull);
    expect(await t.runAsync(() => covers.resolve(row.coverFile!).readAsBytes()), other1);
    expect(BookRepository.coverEditedByUser(row), isFalse, reason: 'capa da internet não trava buscas futuras');

    if (visual) debugDisableShadows = true;
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('tirar a capa no cadastro: salva sem capa e marca como escolha', (t) async {
    phone(t);
    await t.pumpWidget(app());
    await t.tap(find.text('Adicionar'));
    await settle(t);
    await t.tap(find.bySemanticsLabel('Trocar capa'));
    await settle(t);
    await t.ensureVisible(find.text('Tirar a capa'));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.text('Tirar a capa'));
    await settle(t);
    expect(find.text('Sem capa nas fontes — toque no quadro para adicionar a sua'), findsOneWidget);
    await t.ensureVisible(find.text('Confirmar'));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.text('Confirmar'));
    await settle(t);
    // gravação do arquivo é E/S real (fora do relógio falso do teste)
    for (var i = 0; i < 8; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await t.pump(const Duration(milliseconds: 50));
    }
    final row = (await db.select(db.books).get()).single;
    expect(row.coverFile, isNull);
    expect(BookRepository.coverEditedByUser(row), isTrue);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('livro já cadastrado: tocar na capa do detalhe e escolher grava a capa', (t) async {
    phone(t);
    final id = await repo.insert(BookDraft(isbn13: isbn.value, title: 'O Cortiço', authors: const ['Aluísio Azevedo'], status: MetadataStatus.complete));
    await store.start(); // como no main.dart: escuta mudanças do banco
    await t.pumpWidget(app(home: BookDetailPage(bookId: id)));
    await settle(t);
    Finder coverButton(String label) =>
        find.byWidgetPredicate((w) => w is Semantics && w.properties.label == label);
    await t.tap(coverButton('Adicionar capa'));
    await settle(t);
    expect(find.text('Capa do livro'), findsOneWidget);
    expect(find.text('Tirar a capa'), findsNothing);
    await t.tap(find.text('320×480'));
    for (var i = 0; i < 8; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await t.pump(const Duration(milliseconds: 50));
    }
    final row = (await repo.byId(id))!;
    expect(row.coverFile, isNotNull);
    expect(await t.runAsync(() => covers.resolve(row.coverFile!).readAsBytes()), amazon);
    expect(find.text('Capa atualizada'), findsOneWidget);
    await settle(t);
    expect(coverButton('Trocar capa'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });
}
