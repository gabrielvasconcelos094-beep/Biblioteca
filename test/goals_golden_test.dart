// Capturas (golden) da cerimônia da meta do próximo ano, da tela Metas anuais e do
// convite no Início. Só roda com VISUAL=1 (precisa das fontes do SDK):
//   VISUAL=1 flutter test --update-goldens test/goals_golden_test.dart
import 'dart:io';

import 'package:biblioteca/core/prefs.dart';
import 'package:biblioteca/core/theme.dart';
import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/data/book_repository.dart';
import 'package:biblioteca/data/cover_store.dart';
import 'package:biblioteca/data/library_store.dart';
import 'package:biblioteca/domain/goals.dart';
import 'package:biblioteca/domain/snapshot.dart';
import 'package:biblioteca/features/goals/goal_ceremony_page.dart';
import 'package:biblioteca/features/goals/goal_widgets.dart';
import 'package:biblioteca/features/goals/goals_page.dart';
import 'package:biblioteca/features/goals/plan_page.dart';
import 'package:biblioteca/features/home/home_page.dart';
import 'package:drift/native.dart';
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
  final visual = Platform.environment['VISUAL'] == '1';
  late AppDatabase db;
  late LibraryStore store;
  late Directory dir;
  const fonts = '/home/user/sdk/flutter/bin/cache/artifacts/material_fonts';
  final dec19 = DateTime(2026, 12, 19, 10);
  final unreadIds = <String, int>{};

  setUpAll(() async {
    await initializeDateFormatting('pt_BR');
    if (!visual) return;
    await _font('Roboto', ['$fonts/Roboto-Regular.ttf', '$fonts/Roboto-Medium.ttf', '$fonts/Roboto-Bold.ttf']);
    await _font('MaterialIcons', ['$fonts/MaterialIcons-Regular.otf']);
    // No Android, 'monospace' é a fonte mono do sistema; aqui, a DejaVu.
    await _font('monospace', ['/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf', '/usr/share/fonts/truetype/dejavu/DejaVuSansMono-Bold.ttf']);
  });

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('bib_goals_gold');
    db = AppDatabase(NativeDatabase.memory());
    store = LibraryStore(db);
    final repo = BookRepository(db);
    const titles2026 = [
      ('Dom Casmurro', 'pt', 256, 5.0),
      ('Torto Arado', 'pt', 264, 4.5),
      ('O Avesso da Pele', 'pt', 192, 4.0),
      ('Matilda', 'en', 240, 4.5),
      ('Memórias Póstumas', 'pt', 368, 4.0),
      ('Cem Anos de Solidão', 'es', 448, 5.0),
      ('A Hora da Estrela', 'pt', 88, 3.5),
      ('Vidas Secas', 'pt', 176, 4.0),
      ('The Hobbit', 'en', 310, 4.5),
      ('Capitães da Areia', 'pt', 280, 3.5),
      ('Grande Sertão', 'pt', 624, 4.0),
    ];
    for (var i = 0; i < titles2026.length; i++) {
      final (t, lang, pages, rating) = titles2026[i];
      final id = await repo.insert(BookDraft(
          isbn13: null, title: t, authors: const ['Autor'], languageCode: lang, pageCount: pages, status: MetadataStatus.manual));
      final month = const [1, 2, 3, 3, 5, 6, 7, 8, 8, 10, 11][i];
      await store.setStatus(id, BookStatus.done, now: DateTime(2026, month, 4 + i, 21));
      await store.setRating(id, rating);
      await store.addSession(id, startedAt: DateTime(2026, month, 3 + i, 20), seconds: 3600 * 3, startPage: 0, endPage: pages);
    }
    for (var i = 0; i < 9; i++) {
      final id = await repo.insert(BookDraft(
          isbn13: null, title: 'Livro de 2025 $i', authors: const ['A'], languageCode: 'pt', pageCount: 220, status: MetadataStatus.manual));
      await store.setStatus(id, BookStatus.done, now: DateTime(2025, 2 + i, 10, 21));
    }
    // Livros ainda não lidos (candidatos ao plano de 2027).
    const unread = [
      ('O Nome do Vento', 'pt', 656, 'notStarted'),
      ('Ensaio sobre a Cegueira', 'pt', 312, 'wish'),
      ('Persépolis', 'pt', 352, 'wish'),
      ('Middlemarch', 'en', 880, 'notStarted'),
      ('A Revolução dos Bichos', 'pt', 152, 'reading'),
      ('Quarto de Despejo', 'pt', 0, 'notStarted'),
      ('Pedro Páramo', 'es', 128, 'wish'),
    ];
    for (final (t, lang, pages, st) in unread) {
      final id = await repo.insert(BookDraft(
          isbn13: null, title: t, authors: const ['Autor'], languageCode: lang, pageCount: pages == 0 ? null : pages, status: MetadataStatus.manual));
      unreadIds[t] = id;
      if (st == 'wish') await store.setStatus(id, BookStatus.wishlist);
      if (st == 'reading') await store.setCurrentPage(id, 40, now: DateTime(2026, 12, 15, 21));
    }
    await store.saveYearGoal(const YearGoal(year: 2025, books: 10));
    await store.saveYearGoal(const YearGoal(year: 2026, books: 12, pages: 3000));
    await store.reload();
  });
  tearDown(() async {
    store.dispose();
    await db.close();
    dir.deleteSync(recursive: true);
  });

  Widget app(Widget home) => MultiProvider(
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
          home: home,
        ),
      );

  Future<void> settle(WidgetTester t) async {
    await t.pump(const Duration(milliseconds: 600));
    await t.pump(const Duration(milliseconds: 600));
  }

  Future<void> shot(String name) => expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));

  void phone(WidgetTester t) {
    debugDisableShadows = false;
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
  }

  Future<void> finish(WidgetTester t) async {
    debugDisableShadows = true;
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  }

  testWidgets('cerimonia', skip: !visual, (t) async {
    phone(t);
    await t.pumpWidget(app(GoalCeremonyPage(year: 2027, now: dec19)));
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(seconds: 2)); // contador termina
    await shot('meta_1_retro');
    await t.drag(find.byType(Scrollable).first, const Offset(0, -1200));
    await t.pump(const Duration(milliseconds: 500));
    await shot('meta_1_retro_baixo');

    await t.tap(find.text('Planejar 2027'));
    await settle(t);
    await shot('meta_2_numero');
    await t.tap(find.text('Desafio'));
    await t.pump(const Duration(milliseconds: 600));
    await t.drag(find.byType(Scrollable).at(1), const Offset(0, -900));
    await t.pump(const Duration(milliseconds: 500));
    await shot('meta_2_numero_baixo');

    await t.tap(find.text('Continuar'));
    await settle(t);
    await shot('meta_2b_lista_vazia');
    await t.tap(find.text('Escolher da biblioteca'));
    await settle(t);
    for (final b in ['A Revolução dos Bichos', 'Ensaio sobre a Cegueira', 'O Nome do Vento', 'Persépolis', 'Quarto de Despejo']) {
      await t.tap(find.text(b));
      await t.pump(const Duration(milliseconds: 200));
    }
    await settle(t);
    await shot('meta_2c_seletor');
    await t.tap(find.text('Pronto'));
    await settle(t);
    await shot('meta_2d_lista');
    await t.drag(find.byType(Scrollable).at(2), const Offset(0, -700));
    await t.pump(const Duration(milliseconds: 500));
    await shot('meta_2d_lista_baixo');
    await t.tap(find.text('Continuar'));
    await settle(t);
    for (var i = 0; i < 3; i++) {
      await t.tap(find.byType(Switch).at(i));
      await t.pump(const Duration(milliseconds: 300));
    }
    await settle(t);
    await shot('meta_3_extras');

    await t.tap(find.text('Continuar'));
    await settle(t);
    await t.enterText(find.byType(TextField).at(0), 'Gabriel');
    await t.enterText(find.byType(TextField).at(1), 'ler mais clássicos brasileiros');
    FocusManager.instance.primaryFocus?.unfocus();
    await settle(t);
    await shot('meta_4_compromisso');

    final g = await t.startGesture(t.getCenter(find.byType(HoldToConfirm)));
    await t.pump(const Duration(milliseconds: 16));
    await t.pump(const Duration(milliseconds: 550));
    await shot('meta_4_segurando');
    await t.pump(const Duration(milliseconds: 700));
    await t.pump(const Duration(milliseconds: 100));
    await g.up();
    for (var i = 0; i < 4; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
      await t.pump(const Duration(milliseconds: 150));
    }
    await shot('meta_5_selada_confete');
    await t.pump(const Duration(seconds: 4));
    await shot('meta_5_selada');
    await finish(t);
  });

  testWidgets('metas e convite', skip: !visual, (t) async {
    phone(t);
    await t.pumpWidget(app(Scaffold(body: HomePage(now: dec19))));
    await settle(t);
    await shot('meta_convite_inicio');

    await t.runAsync(() async {
      await store.saveYearGoal(YearGoal(year: 2027, books: 15, langCode: 'en', langBooks: 3, motto: 'ler mais clássicos', setAt: dec19));
      await store.setReaderName('Gabriel');
      await store.reload();
    });
    await t.pumpWidget(app(GoalsPage(now: dec19)));
    await settle(t);
    await shot('meta_pagina');
    await t.drag(find.byType(ListView), const Offset(0, -1400));
    await t.pump(const Duration(milliseconds: 500));
    await shot('meta_pagina_baixo');
    await finish(t);
  });

  testWidgets('plano', skip: !visual, (t) async {
    phone(t);
    final jun15 = DateTime(2027, 6, 15, 20);
    await t.runAsync(() async {
      final ids = [for (final b in ['A Revolução dos Bichos', 'Ensaio sobre a Cegueira', 'O Nome do Vento', 'Persépolis', 'Middlemarch', 'Quarto de Despejo']) unreadIds[b]!];
      await store.saveYearGoal(YearGoal(year: 2027, books: 10, bookIds: ids, motto: 'ler mais clássicos', setAt: dec19));
      // Revolução dos Bichos: terminado em janeiro; Ensaio: terminado em março.
      await store.setCurrentPage(ids[0], 152, now: DateTime(2027, 1, 12, 21));
      await store.setCurrentPage(ids[1], 120, now: DateTime(2027, 2, 10, 21));
      await store.setCurrentPage(ids[1], 312, now: DateTime(2027, 3, 20, 21));
      // O Nome do Vento: em andamento.
      for (var d = 0; d < 20; d++) {
        await store.setCurrentPage(ids[2], 20 + d * 14, now: DateTime(2027, 5, 20 + (d ~/ 2), 21));
      }
      await store.addSession(ids[2], startedAt: DateTime(2027, 6, 15, 7), seconds: 1500, startPage: 286, endPage: 300);
      // Um fora da lista preenche uma vaga.
      final extra = await BookRepository(db).insert(BookDraft(
          isbn13: null, title: 'Fora da lista', authors: const ['A'], languageCode: 'pt', pageCount: 200, status: MetadataStatus.manual));
      await store.setStatus(extra, BookStatus.done, now: DateTime(2027, 4, 2, 21));
      await store.reload();
    });
    await t.pumpWidget(app(ReadingPlanPage(key: UniqueKey(), year: 2027, now: jun15)));
    await settle(t);
    await shot('plano_1_topo');
    await t.drag(find.byType(ListView), const Offset(0, -640));
    await t.pump(const Duration(milliseconds: 500));
    await shot('plano_2_meio');
    await t.drag(find.byType(ListView), const Offset(0, -700));
    await t.pump(const Duration(milliseconds: 500));
    await shot('plano_3_roteiro');
    await t.drag(find.byType(ListView), const Offset(0, -1400));
    await t.pump(const Duration(milliseconds: 500));
    await shot('plano_4_meses');
    await t.pumpWidget(app(ReadingPlanPage(key: UniqueKey(), year: 2027, now: dec19)));
    await settle(t);
    await shot('plano_0_antes');
    await t.pumpWidget(app(GoalsPage(now: jun15)));
    await settle(t);
    await shot('plano_metas');
    await finish(t);
  });
}
