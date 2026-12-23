// Ferramenta local: restaura um backup e desenha telas (não versionar dados).
import 'dart:io';

import 'package:biblioteca/core/theme.dart';
import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/data/book_repository.dart';
import 'package:biblioteca/data/cover_store.dart';
import 'package:biblioteca/data/library_store.dart';
import 'package:biblioteca/features/books/calendar_page.dart';
import 'package:biblioteca/features/shell/main_shell.dart';
import 'package:biblioteca/services/backup.dart';
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
  final json = Platform.environment['BACKUP_JSON'];
  final out = Platform.environment['PREVIEW_OUT'];
  testWidgets('preview', skip: json == null || out == null, (t) async {
    const fonts = '/home/user/sdk/flutter/bin/cache/artifacts/material_fonts';
    late AppDatabase db;
    late LibraryStore store;
    late Directory dir;
    await t.runAsync(() async {
      await initializeDateFormatting('pt_BR');
      await _font('Roboto', ['$fonts/Roboto-Regular.ttf', '$fonts/Roboto-Medium.ttf', '$fonts/Roboto-Bold.ttf']);
      await _font('MaterialIcons', ['$fonts/MaterialIcons-Regular.otf']);
      dir = Directory.systemTemp.createTempSync('prev');
      db = AppDatabase(NativeDatabase.memory());
      await BackupService(db, CoverStore(dir, http.Client())).restore(await BackupService.open(File(json!).readAsBytesSync()));
      store = LibraryStore(db);
      await store.start();
    });
    debugDisableShadows = false;
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.75;
    Widget app(Widget home) => MultiProvider(
          providers: [
            Provider<AppDatabase>.value(value: db),
            Provider<BookRepository>.value(value: BookRepository(db)),
            Provider<CoverStore>.value(value: CoverStore(dir, http.Client())),
            ChangeNotifierProvider<LibraryStore>.value(value: store),
          ],
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildTheme().copyWith(textTheme: buildTheme().textTheme.apply(fontFamily: 'Roboto')),
            locale: const Locale('pt', 'BR'),
            supportedLocales: const [Locale('pt', 'BR')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: home,
          ),
        );
    Future<void> shot(String name) async {
      // imagens de arquivo carregam fora do relógio falso
      await t.runAsync(() async {
        await Future.wait([
          for (final e in find.byType(Image).evaluate()) precacheImage((e.widget as Image).image, e),
        ]).timeout(const Duration(seconds: 20), onTimeout: () => []);
      });
      await t.pump(const Duration(milliseconds: 300));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('$out/$name.png'));
    }

    await t.pumpWidget(app(CalendarPage(initialMonth: DateTime(2026, 2))));
    await t.pump(const Duration(milliseconds: 500));
    await shot('calendario_fev2026');
    await t.pumpWidget(app(const MainShell()));
    await t.pump(const Duration(milliseconds: 800));
    await shot('inicio');
    await t.tap(find.bySemanticsLabel('Conquista').last);
    await t.pump(const Duration(milliseconds: 500));
    await t.pump(const Duration(milliseconds: 500));
    await shot('conquista');
    debugDisableShadows = true;
    t.view.reset();
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
    store.dispose();
    await t.runAsync(() => db.close());
  });
}
