import 'dart:io';

import 'package:biblioteca/core/theme.dart';
import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/data/book_repository.dart';
import 'package:biblioteca/data/cover_store.dart';
import 'package:biblioteca/data/library_store.dart';
import 'package:biblioteca/domain/snapshot.dart';
import 'package:biblioteca/features/shell/main_shell.dart';
import 'package:biblioteca/features/stats/stats_page.dart';
import 'package:biblioteca/features/shelves/locator_page.dart';
import 'package:biblioteca/features/settings/settings_page.dart';
import 'package:biblioteca/features/books/book_detail_page.dart';
import 'package:biblioteca/features/add_book/add_book_flow.dart';
import 'package:biblioteca/services/backup.dart';
import 'package:biblioteca/services/catch_up.dart';
import 'package:book_lookup/book_lookup.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

void main() {
  late AppDatabase db;
  late LibraryStore store;
  late Directory dir;
  late CatchUp catchUp;

  setUpAll(() async => initializeDateFormatting('pt_BR'));

  Widget app(Widget home) => MultiProvider(
        providers: [
          Provider<AppDatabase>.value(value: db),
          Provider<BookRepository>.value(value: BookRepository(db)),
          Provider<CoverStore>.value(value: CoverStore(dir, http.Client())),
          ChangeNotifierProvider<LibraryStore>.value(value: store),
          ChangeNotifierProvider<CatchUp>.value(value: catchUp),
        ],
        child: MaterialApp(
          theme: buildTheme(),
          locale: const Locale('pt', 'BR'),
          supportedLocales: const [Locale('pt', 'BR')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: home,
        ),
      );

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('bib_smoke');
    db = AppDatabase(NativeDatabase.memory());
    store = LibraryStore(db);
    final repo = BookRepository(db);
    catchUp = CatchUp(
        db,
        CoverStore(dir, http.Client()),
        AddBookFlow(
            repo: repo,
            orchestrator: LookupOrchestrator([GoogleBooksProvider(http.Client())], priority: const ['google_books']),
            covers: CoverStore(dir, http.Client())));
    Future<int> mk(String t, String lang, int pages, String isbn) => repo.insert(BookDraft(
        isbn13: isbn, title: t, authors: const ['Autor Teste'], languageCode: lang, pageCount: pages, status: MetadataStatus.manual));
    final a = await mk('Matilda', 'en', 240, '9780140328721');
    final b = await mk('Dom Casmurro', 'pt', 200, '9788535914849');
    await mk('Sem estado', 'fr', 100, '9782070612758');
    await store.setStatus(a, BookStatus.done, now: DateTime.now().subtract(const Duration(days: 3)));
    await store.setStatus(b, BookStatus.reading);
    await store.addSession(b, startedAt: DateTime.now(), seconds: 1500, startPage: 0, endPage: 40);
    await store.addNote(a, 'Uma frase bonita', page: 12);
    final bc = await store.createBookcase('Sala', 'LF');
    final sh = await store.addShelf(bc, 'B2');
    await store.assignLocation(a, sh);
    await store.start();
  });
  tearDown(() async {
    store.dispose();
    await db.close();
    dir.deleteSync(recursive: true);
  });

  testWidgets('casca: as cinco abas renderizam sem erro e voltar leva ao Início', (t) async {
    await t.pumpWidget(app(const MainShell()));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.byTooltip('Adicionar um livro'), findsOneWidget);
    for (final tab in ['Biblioteca', 'Memorizar', 'Números', 'Perfil', 'Início']) {
      await t.tap(find.bySemanticsLabel(tab).last);
      await t.pump(const Duration(milliseconds: 400));
      expect(t.takeException(), isNull, reason: 'aba $tab');
    }
    await finish(t);
  });

  testWidgets('estatísticas (geral e por idioma), localizador, configurações e detalhe', (t) async {
    for (final w in [const StatsPage(), const LocatorPage(), const SettingsPage(), BookDetailPage(bookId: store.snap.books.first.id)]) {
      await t.pumpWidget(app(w));
      await t.pump(const Duration(milliseconds: 400));
    }
    await t.pumpWidget(app(const StatsPage()));
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.text('Idiomas'));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    expect(find.text('Participação de cada idioma'), findsOneWidget, reason: 'textos: ${t.widgetList<Text>(find.byType(Text)).map((e) => e.data).take(25).toList()}');
    await t.pumpWidget(app(const LocatorPage()));
    await t.enterText(find.byType(TextField), 'matil');
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('LF-B2-01'), findsOneWidget);
    await finish(t);
  });

  test('backup: exporta e restaura tudo (round-trip)', () async {
    final svc = BackupService(db, CoverStore(dir, http.Client()));
    final content = await BackupService.open((await svc.exportToFile(dir)).readAsBytesSync());
    expect(content.books, 3);
    final before = store.snap;
    // restaura em um banco novo
    final db2 = AppDatabase(NativeDatabase.memory());
    await BackupService(db2, CoverStore(dir, http.Client())).restore(content);
    final s2 = LibraryStore(db2);
    await s2.reload();
    expect(s2.snap.books.length, before.books.length);
    expect(s2.snap.notes.length, 1);
    expect(s2.snap.sessions.length, 1);
    expect(s2.snap.locationCode(before.books.last.id), before.locationCode(before.books.last.id));
    s2.dispose();
    await db2.close();
  });
}

Future<void> finish(WidgetTester t) async {
  expect(t.takeException(), isNull);
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 1));
}
