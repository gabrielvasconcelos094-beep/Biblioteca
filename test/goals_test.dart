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
import 'package:biblioteca/services/backup.dart';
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
  late BookRepository repo;
  late Directory dir;
  final dec19 = DateTime(2026, 12, 19, 10);

  setUpAll(() async => initializeDateFormatting('pt_BR'));

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('bib_goals');
    db = AppDatabase(NativeDatabase.memory());
    store = LibraryStore(db);
    repo = BookRepository(db);
    await store.reload();
  });
  tearDown(() async {
    store.dispose();
    await db.close();
    dir.deleteSync(recursive: true);
  });

  Future<int> book(String t, {int pages = 200, String lang = 'pt'}) => repo.insert(BookDraft(
      isbn13: null, title: t, authors: const ['A'], languageCode: lang, pageCount: pages, status: MetadataStatus.manual));

  Future<void> finished(int n, int year, {int month = 3, String lang = 'pt'}) async {
    for (var i = 0; i < n; i++) {
      final id = await book('L$year-$i', lang: lang);
      await store.setStatus(id, BookStatus.done, now: DateTime(year, month, 1 + i % 27));
    }
    await store.reload();
  }

  group('metas por ano', () {
    test('definir 2027 não muda a meta de 2026', () async {
      await store.saveYearGoal(const YearGoal(year: 2026, books: 20));
      await store.saveYearGoal(YearGoal(year: 2027, books: 30, pages: 9000, langCode: 'en', langBooks: 5, motto: 'mais clássicos', setAt: dec19));
      await store.reload();
      expect(store.yearGoal(2026, now: dec19)!.books, 20);
      final g = store.yearGoal(2027, now: dec19)!;
      expect([g.books, g.pages, g.langCode, g.langBooks, g.motto, g.setAt], [30, 9000, 'en', 5, 'mais clássicos', dec19]);
      expect(goalYears(store.snap.settings, now: dec19), [2027, 2026]);
    });

    test('meta antiga (sem ano) vale só para o ano corrente e migra para a chave do ano', () async {
      await store.putSetting(kLegacyGoalKey, '15');
      await store.reload();
      expect(readGoal(store.snap.settings, 2026, now: dec19)!.books, 15);
      expect(readGoal(store.snap.settings, 2027, now: dec19), isNull);
      expect(readGoal(store.snap.settings, 2025, now: dec19), isNull);
      await store.migrateLegacyGoal(dec19);
      await store.reload();
      expect(store.setting(kLegacyGoalKey), isNull);
      expect(store.setting(goalKey('books', 2026)), '15');
    });

    test('remover apaga todas as chaves do ano; setYearGoalBooks preserva os extras', () async {
      await store.saveYearGoal(const YearGoal(year: 2027, books: 30, hours: 100));
      await store.reload();
      await store.setYearGoalBooks(2027, 32);
      await store.reload();
      expect(store.yearGoal(2027)!.hours, 100);
      expect(store.yearGoal(2027)!.books, 32);
      await store.removeYearGoal(2027);
      await store.reload();
      expect(store.snap.settings.keys.where((k) => k.contains('2027')), isEmpty);
    });

    test('backup leva e traz as metas de cada ano', () async {
      await store.saveYearGoal(const YearGoal(year: 2026, books: 20));
      await store.saveYearGoal(YearGoal(year: 2027, books: 30, motto: 'ler mais', setAt: dec19));
      final file = await BackupService(db, CoverStore(dir, http.Client())).exportToFile(dir);
      final db2 = AppDatabase(NativeDatabase.memory());
      await BackupService(db2, CoverStore(dir, http.Client())).restore(await BackupService.open(file.readAsBytesSync()));
      final s2 = LibraryStore(db2);
      await s2.reload();
      expect(s2.yearGoal(2026, now: dec19)!.books, 20);
      expect(s2.yearGoal(2027, now: dec19)!.motto, 'ler mais');
      s2.dispose();
      await db2.close();
    });
  });

  group('sugestões, ritmo e convite', () {
    test('com histórico: repetir, ritmo e desafio', () async {
      await store.saveYearGoal(const YearGoal(year: 2026, books: 12));
      await finished(10, 2026);
      final sug = suggestGoals(store.snap, store.snap.settings, 2027, dec19);
      final byTitle = {for (final g in sug) g.title: g.value};
      expect(byTitle['Repetir a meta'], 12);
      expect(byTitle['No seu ritmo'], 10); // 10 livros até 19/12 ≈ 10 no ano
      expect(byTitle['Desafio'], 15); // 20% acima de 12
      expect(sug.map((e) => e.value).toList(), [10, 12, 15]); // do tranquilo ao ousado
      expect(defaultGoal(sug), 10);
    });

    test('sem histórico: começa em 12 (um por mês)', () {
      final sug = suggestGoals(store.snap, store.snap.settings, 2027, dec19);
      expect(sug.map((e) => e.value), [12, 24]);
      expect(defaultGoal(sug), 12);
    });

    test('ritmo: à frente / atrás / batida', () async {
      await finished(6, 2026, month: 1);
      final mid = DateTime(2026, 7, 2);
      expect(goalPace(store.snap, 2026, 12, mid).label, 'No ritmo certo');
      expect(goalPace(store.snap, 2026, 20, mid).ahead, lessThan(0));
      expect(goalPace(store.snap, 2026, 4, mid).reached, isTrue);
      expect(goalPace(store.snap, 2026, 4, mid).label, 'Meta batida, 2 além!');
    });

    test('plano: tradução da meta em ritmo', () {
      final p = PacePlan(24, 300, 365, 40);
      expect(p.everyText, '1 livro a cada 2 semanas');
      expect(p.perMonthText, '2 livros por mês');
      expect(p.pagesPerDay, 20);
      expect(p.minutesPerDay, 30);
      expect(PacePlan(52, 200, 365, 40).everyText, '1 livro a cada 7 dias');
      expect(PacePlan(6, 200, 365, 40).everyText, '1 livro a cada 2 meses');
    });

    test('convite: dezembro → ano seguinte; janeiro → ano corrente; some depois de definir', () async {
      expect(goalPromptYear(store.snap.settings, dec19), 2027);
      expect(goalPromptYear(store.snap.settings, DateTime(2027, 1, 5)), 2027);
      expect(goalPromptYear(store.snap.settings, DateTime(2026, 7, 1)), isNull);
      await store.saveYearGoal(const YearGoal(year: 2027, books: 20));
      await store.reload();
      expect(goalPromptYear(store.snap.settings, dec19), isNull);
      expect(goalPromptYear(store.snap.settings, DateTime(2027, 1, 5)), isNull);
    });

    test('comemoração da meta anual só uma vez', () async {
      final now = DateTime.now();
      await store.saveYearGoal(YearGoal(year: now.year, books: 2));
      await finished(1, now.year, month: now.month);
      expect(shouldCelebrateYearGoal(store.snap, store.snap.settings, now), isFalse);
      await finished(1, now.year, month: now.month);
      expect(shouldCelebrateYearGoal(store.snap, store.snap.settings, now), isTrue);
      await store.markYearGoalCelebrated(now.year);
      await store.reload();
      expect(shouldCelebrateYearGoal(store.snap, store.snap.settings, now), isFalse);
    });

    test('meta extra por idioma conta só livros daquele idioma', () async {
      await finished(2, 2026, lang: 'en');
      await finished(3, 2026, lang: 'pt', month: 5);
      expect(booksInLanguage(store.snap, 2026, 'en'), 2);
    });
  });

  group('cerimônia (widget)', () {
    Widget app(Widget home) => MultiProvider(
          providers: [
            Provider<AppDatabase>.value(value: db),
            Provider<CoverStore>.value(value: CoverStore(dir, http.Client())),
            ChangeNotifierProvider<LibraryStore>.value(value: store),
          ],
          child: MaterialApp(
            theme: buildTheme(),
            locale: const Locale('pt', 'BR'),
            supportedLocales: const [Locale('pt', 'BR')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: home,
          ),
        );

    testWidgets('do começo ao selo: grava a meta de 2027 com extras, nome e frase', (t) async {
      t.view.physicalSize = const Size(1080, 2400);
      t.view.devicePixelRatio = 2.75;
      addTearDown(t.view.reset);
      late int torto, hobbit;
      await t.runAsync(() async {
        await store.saveYearGoal(const YearGoal(year: 2026, books: 12));
        await finished(10, 2026);
        torto = await book('Torto Arado', pages: 264);
        hobbit = await book('The Hobbit', pages: 310, lang: 'en');
        await store.reload();
      });
      await t.pumpWidget(app(GoalCeremonyPage(year: 2027, now: dec19)));
      await t.pump(const Duration(milliseconds: 500));
      expect(find.text('Faltaram 2 para a meta de 12.'), findsOneWidget);

      await t.tap(find.text('Planejar 2027'));
      await t.pump(const Duration(milliseconds: 600));
      await t.pump(const Duration(milliseconds: 600));
      expect(find.text('Quantos livros você quer ler em 2027?'), findsOneWidget);
      await t.tap(find.text('Desafio')); // 15
      await t.pump(const Duration(milliseconds: 300));
      await t.tap(find.byTooltip('Mais um')); // 16
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('16'), findsWidgets);
      await t.tap(find.text('Continuar'));
      await t.pump(const Duration(milliseconds: 600));
      await t.pump(const Duration(milliseconds: 600));

      // passo da lista: escolhe The Hobbit e depois Torto Arado (ordem do toque)
      expect(find.text('Quais livros vão fazer parte de 2027?'), findsOneWidget);
      await t.tap(find.text('Escolher da biblioteca'));
      await t.pump(const Duration(milliseconds: 600));
      await t.pump(const Duration(milliseconds: 600));
      await t.tap(find.text('The Hobbit'));
      await t.pump(const Duration(milliseconds: 200));
      await t.tap(find.text('Torto Arado'));
      await t.pump(const Duration(milliseconds: 200));
      expect(find.text('2 livros'), findsOneWidget);
      await t.tap(find.text('Usar estes livros'));
      await t.pump(const Duration(milliseconds: 600));
      await t.pump(const Duration(milliseconds: 600));
      expect(find.text('livros escolhidos de 16'), findsOneWidget);
      expect(find.textContaining('14 vagas livres'), findsOneWidget);
      await t.tap(find.text('Continuar'));
      await t.pump(const Duration(milliseconds: 600));
      await t.pump(const Duration(milliseconds: 600));

      await t.tap(find.byType(Switch).at(2)); // livros em outro idioma
      await t.pump(const Duration(milliseconds: 300));
      await t.tap(find.text('Continuar'));
      await t.pump(const Duration(milliseconds: 600));
      await t.pump(const Duration(milliseconds: 600));

      await t.enterText(find.byType(TextField).at(0), 'Gabriel');
      await t.enterText(find.byType(TextField).at(1), 'ler mais clássicos');
      await t.pump(const Duration(milliseconds: 200));
      expect(find.text('Gabriel'), findsWidgets);

      // tocar não sela; segurar sela
      await t.tap(find.byType(HoldToConfirm));
      await t.pump(const Duration(milliseconds: 600));
      await t.pump(const Duration(milliseconds: 600));
      await t.runAsync(() => store.reload());
      expect(store.yearGoal(2027, now: dec19), isNull);
      expect(find.text('Segure o botão por um segundo para selar.'), findsOneWidget);

      final g = await t.startGesture(t.getCenter(find.byType(HoldToConfirm)));
      await t.pump(const Duration(milliseconds: 600));
      await t.pump(const Duration(milliseconds: 600));
      await t.pump(const Duration(milliseconds: 700));
      await g.up();
      for (var i = 0; i < 6; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
        await t.pump(const Duration(milliseconds: 200));
      }
      await t.runAsync(() => store.reload());
      final goal = store.yearGoal(2027, now: dec19)!;
      expect(goal.books, 16);
      expect(goal.langBooks, 4);
      expect(goal.motto, 'ler mais clássicos');
      expect(goal.setAt, dec19);
      expect(goal.bookIds, [hobbit, torto]);
      expect(store.readerName, 'Gabriel');
      expect(store.yearGoal(2026, now: dec19)!.books, 12, reason: '2026 intacta');
      expect(find.text('Meta de 2027 selada!'), findsOneWidget);
      await t.pump(const Duration(seconds: 4)); // confete termina
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 1));
    });

    testWidgets('ajustar uma meta selada preserva extras, frase e nome', (t) async {
      t.view.physicalSize = const Size(1080, 2400);
      t.view.devicePixelRatio = 2.75;
      addTearDown(t.view.reset);
      await t.runAsync(() async {
        await finished(10, 2026);
        await store.saveYearGoal(
          YearGoal(
            year: 2027,
            books: 16,
            pages: 4000,
            hours: 90,
            langCode: 'en',
            langBooks: 3,
            motto: 'clássicos',
            setAt: dec19,
            bookIds: [await book('Primeiro'), await book('Segundo')],
          ),
        );
        await store.setReaderName('Gabriel');
        await store.reload();
      });
      await t.pumpWidget(app(GoalCeremonyPage(year: 2027, editing: true, now: dec19)));
      await t.pump(const Duration(milliseconds: 500));
      expect(find.text('Quantos livros você quer ler em 2027?'), findsOneWidget, reason: 'edição começa no número');
      expect(find.text('16'), findsWidgets);
      final listBefore = store.yearGoal(2027, now: dec19)!.bookIds;
      for (var i = 0; i < 3; i++) {
        await t.tap(find.text('Continuar'));
        await t.pump(const Duration(milliseconds: 600));
        await t.pump(const Duration(milliseconds: 600));
      }
      final g = await t.startGesture(t.getCenter(find.byType(HoldToConfirm)));
      await t.pump(const Duration(milliseconds: 600));
      await t.pump(const Duration(milliseconds: 600));
      await t.pump(const Duration(milliseconds: 700));
      await g.up();
      for (var i = 0; i < 6; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
        await t.pump(const Duration(milliseconds: 200));
      }
      await t.runAsync(() => store.reload());
      final goal = store.yearGoal(2027, now: dec19)!;
      expect(goal.books, 16);
      expect(goal.pages, 4000);
      expect(goal.hours, 90);
      expect(goal.langCode, 'en');
      expect(goal.langBooks, 3);
      expect(goal.motto, 'clássicos');
      expect(goal.bookIds, listBefore, reason: 'a lista sobrevive à edição');
      expect(store.readerName, 'Gabriel');
      await t.pump(const Duration(seconds: 4));
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 1));
    });

    testWidgets('painel do plano: hoje, adiantado, previsão e roteiro', (t) async {
      t.view.physicalSize = const Size(1080, 2400);
      t.view.devicePixelRatio = 2.75;
      addTearDown(t.view.reset);
      final mar1 = DateTime(2027, 3, 1, 10);
      await t.runAsync(() async {
        final a = await book('Alfa', pages: 365), b = await book('Beta', pages: 365);
        await store.setCurrentPage(a, 100, now: DateTime(2027, 1, 10));
        await store.setCurrentPage(a, 120, now: DateTime(2027, 2, 28));
        await store.saveYearGoal(YearGoal(year: 2027, books: 2, bookIds: [a, b], setAt: DateTime(2026, 12, 19)));
        await store.reload();
      });
      await t.pumpWidget(app(ReadingPlanPage(year: 2027, now: mar1)));
      await t.pump(const Duration(milliseconds: 500));
      // 730 págs, 120 lidas, linha reta 118 → 2 págs à frente (1 dia)
      expect(find.text('1 dia de vantagem'), findsOneWidget);
      expect(find.text('+2 páginas em relação à linha do plano'), findsOneWidget);
      expect(find.text('Em Alfa, chegue à página 122.'), findsOneWidget);
      expect(find.text('120 / 730'), findsOneWidget);
      expect(find.text('2 págs/dia'), findsOneWidget);
      await t.drag(find.byType(ListView), const Offset(0, -900));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('Pág. 120 de 365 · prazo 02/07'), findsOneWidget);
      expect(find.text('365 págs · começar até 03/07'), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 1));
    });

    testWidgets('painel do plano atrasado não promete "ritmo"', (t) async {
      t.view.physicalSize = const Size(1080, 2400);
      t.view.devicePixelRatio = 2.75;
      addTearDown(t.view.reset);
      final mar1 = DateTime(2027, 3, 1, 10);
      await t.runAsync(() async {
        final x = await book('Xis', pages: 730);
        await store.saveYearGoal(YearGoal(year: 2027, books: 1, bookIds: [x], setAt: DateTime(2026, 12, 19)));
        await store.reload();
      });
      await t.pumpWidget(app(ReadingPlanPage(year: 2027, now: mar1)));
      await t.pump(const Duration(milliseconds: 500));
      expect(find.text('59 dias de atraso'), findsOneWidget);
      expect(find.text('páginas para fechar o ano em 31/12'), findsOneWidget);
      expect(find.textContaining('ficar no ritmo'), findsNothing);
      expect(find.text('Para sair do atraso: 11 págs/dia por 2 semanas.'), findsOneWidget);
      expect(find.text('Em Xis, chegue à página 3.'), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(app(GoalsPage(key: UniqueKey(), now: mar1)));
      await t.pump(const Duration(milliseconds: 500));
      expect(find.textContaining('Hoje: 3 págs para fechar o ano em 31/12'), findsOneWidget);
      expect(find.textContaining('ficar no ritmo'), findsNothing);
      expect(find.text('59 dias de atraso'), findsOneWidget, reason: 'cartão da meta usa o plano');
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 1));
    });

    testWidgets('Metas anuais mostra ritmo, ficha do próximo ano e histórico', (t) async {
      t.view.physicalSize = const Size(1080, 2400);
      t.view.devicePixelRatio = 2.75;
      addTearDown(t.view.reset);
      await t.runAsync(() async {
        await store.saveYearGoal(const YearGoal(year: 2025, books: 10));
        await finished(11, 2025);
        await store.saveYearGoal(const YearGoal(year: 2026, books: 12, pages: 3000));
        await finished(10, 2026);
        await store.saveYearGoal(YearGoal(year: 2027, books: 16, setAt: dec19));
        await store.reload();
      });
      await t.pumpWidget(app(GoalsPage(now: dec19)));
      await t.pump(const Duration(milliseconds: 500));
      expect(find.text('Meta de 2026'), findsOneWidget);
      expect(find.text('Sua ficha de 2027'), findsOneWidget);
      await t.scrollUntilVisible(find.text('11 de 10 — meta batida'), 400, scrollable: find.byType(Scrollable).first);
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('11 de 10 — meta batida'), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 1));
    });
  });
}
