// Capturas de tela (golden) das abas principais, com fontes reais, para conferir
// o visual contra as referências. Só roda com VISUAL=1 (precisa das fontes do SDK):
//   VISUAL=1 flutter test --update-goldens test/visual_golden_test.dart
import 'dart:io';

import 'package:biblioteca/core/theme.dart';
import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/data/book_repository.dart';
import 'package:biblioteca/data/cover_store.dart';
import 'package:biblioteca/data/library_store.dart';
import 'package:biblioteca/domain/snapshot.dart';
import 'package:biblioteca/features/books/calendar_page.dart';
import 'package:biblioteca/features/books/book_detail_page.dart';
import 'package:biblioteca/features/books/book_list_page.dart';
import 'package:biblioteca/features/settings/settings_page.dart';
import 'package:biblioteca/features/shell/main_shell.dart';
import 'package:biblioteca/features/stats/stats_page.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

Future<void> _font(String family, List<String> files) async {
  final l = FontLoader(family);
  for (final f in files) {
    l.addFont(File(f).readAsBytes().then((b) => ByteData.view(b.buffer)));
  }
  await l.load();
}

void main() {
  late AppDatabase db;
  late LibraryStore store;
  late Directory dir;
  const fonts = '/home/user/sdk/flutter/bin/cache/artifacts/material_fonts';

  setUpAll(() async {
    await initializeDateFormatting('pt_BR');
    if (Platform.environment['VISUAL'] != '1') return;
    await _font('Roboto', ['$fonts/Roboto-Regular.ttf', '$fonts/Roboto-Medium.ttf', '$fonts/Roboto-Bold.ttf']);
    await _font('MaterialIcons', ['$fonts/MaterialIcons-Regular.otf']);
  });

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('bib_gold');
    db = AppDatabase(NativeDatabase.memory());
    store = LibraryStore(db);
    final repo = BookRepository(db);
    Future<int> mk(String t, String lang, int pages, String isbn) => repo.insert(BookDraft(
        isbn13: isbn, title: t, authors: const ['Autor Teste'], languageCode: lang, pageCount: pages, status: MetadataStatus.manual));
    final a = await mk('Matilda', 'en', 240, '9780140328721');
    final b = await mk('Dom Casmurro', 'pt', 333, '9788535914849');
    final c = await mk('O Pequeno Príncipe', 'pt', 96, '9782070612758');
    final d = await mk('Quarto livro', 'pt', 120, '9788532530783');
    final e = await mk('Quinto livro', 'pt', 120, '9788520930366');
    await store.setStatus(a, BookStatus.done, now: DateTime.now().subtract(const Duration(days: 3)));
    await store.setStatus(b, BookStatus.reading);
    await store.setStatus(c, BookStatus.reading);
    await store.setCurrentPage(b, 124);
    await store.addSession(b, startedAt: DateTime.now(), seconds: 1500, startPage: 0, endPage: 40);
    final col = await store.createCollection('Favorito');
    await store.setBookCollections(a, {col});
    await store.start();
    await store.setStatus(d, BookStatus.notStarted);
    await store.setStatus(e, BookStatus.notStarted);
  });
  tearDown(() async {
    store.dispose();
    await db.close();
    dir.deleteSync(recursive: true);
  });

  Widget app([Widget? home]) => MultiProvider(
        providers: [
          Provider<AppDatabase>.value(value: db),
          Provider<BookRepository>.value(value: BookRepository(db)),
          Provider<CoverStore>.value(value: CoverStore(dir, http.Client())),
          ChangeNotifierProvider<LibraryStore>.value(value: store),
        ],
        child: MaterialApp(
          theme: buildTheme().copyWith(textTheme: buildTheme().textTheme.apply(fontFamily: 'Roboto')),
          locale: const Locale('pt', 'BR'),
          supportedLocales: const [Locale('pt', 'BR')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          debugShowCheckedModeBanner: false,
          home: home ?? const MainShell(),
        ),
      );

  testWidgets('capturas', skip: Platform.environment['VISUAL'] != '1', (t) async {
    debugDisableShadows = false;
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.pumpWidget(app());
    await t.pump(const Duration(milliseconds: 600));
    await t.pump(const Duration(milliseconds: 600));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/inicio.png'));
    await t.drag(find.byType(ListView).first, const Offset(0, -900));
    await t.pump(const Duration(milliseconds: 400));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/inicio_baixo.png'));
    await t.tap(find.bySemanticsLabel('Conquista').last);
    await t.pump(const Duration(milliseconds: 500));
    await t.pump(const Duration(milliseconds: 500));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/conquista.png'));
    await t.tap(find.bySemanticsLabel('Memorizar').last);
    await t.pump(const Duration(milliseconds: 500));
    await t.pump(const Duration(milliseconds: 500));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/memorizar.png'));
    await t.tap(find.bySemanticsLabel('Perfil').last);
    await t.pump(const Duration(milliseconds: 500));
    await t.pump(const Duration(milliseconds: 500));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/perfil.png'));
    debugDisableShadows = true;
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('calendario', skip: Platform.environment['VISUAL'] != '1', (t) async {
    debugDisableShadows = false;
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    final now = DateTime.now();
    final ids = store.snap.books.map((b) => b.id).toList();
    for (var i = 0; i < ids.length; i++) {
      await store.setStatus(ids[i], BookStatus.done, now: DateTime(now.year, now.month, 2 + i * 2, 20));
      await store.setRating(ids[i], [4.0, 5.0, 3.5, 4.5, 5.0][i]);
    }
    await store.addSession(ids[1], startedAt: DateTime(now.year, now.month, 2, 20), seconds: 2400, startPage: 0, endPage: 30);
    await store.addSession(ids[1], startedAt: DateTime(now.year, now.month, 9, 21), seconds: 900, startPage: 30, endPage: 44);
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await t.pumpWidget(app(const CalendarPage()));
    await t.pump(const Duration(milliseconds: 600));
    await t.pump(const Duration(milliseconds: 600));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/calendario.png'));
    debugDisableShadows = true;
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('internas', skip: Platform.environment['VISUAL'] != '1', (t) async {
    debugDisableShadows = false;
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    final id = store.snap.books.firstWhere((b) => b.title == 'Dom Casmurro').id;
    final pages = <String, Widget>{
      'detalhe': BookDetailPage(bookId: id),
      'lista': const BookListPage(filter: BookFilter(), title: 'Minha biblioteca'),
      'estatisticas': const StatsPage(),
      'configuracoes': const SettingsPage(),
    };
    for (final e in pages.entries) {
      await t.pumpWidget(app(e.value));
      await t.pump(const Duration(milliseconds: 600));
      await t.pump(const Duration(milliseconds: 600));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/${e.key}.png'));
    }
    debugDisableShadows = true;
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });
}
