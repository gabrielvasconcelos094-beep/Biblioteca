import 'dart:io';

import 'package:biblioteca/core/prefs.dart';
import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/data/book_repository.dart';
import 'package:biblioteca/domain/goals.dart';
import 'package:biblioteca/domain/reading_pace.dart';
import 'package:biblioteca/domain/reading_plan.dart';
import 'package:biblioteca/features/books/book_detail_page.dart';
import 'package:biblioteca/features/books/pace_sheet.dart';
import 'package:biblioteca/features/settings/settings_page.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' as raw;

import 'support/screens.dart';

void main() {
  Future<int> add(Screens s, String title, {int? pages, String? lang}) => BookRepository(s.db)
      .insert(BookDraft(isbn13: null, title: title, authors: const ['Alguém'], pageCount: pages, languageCode: lang, status: MetadataStatus.manual));

  test('o tempo em palavras', () {
    expect([for (final x in [90.0, 60.0, 45.0, 130.4]) Fmt.perPage(x)], ['1 min 30 s', '1 min', '45 s', '2 min 10 s']);
    expect([for (final m in [0, 7, 43, 58, 206, 1300]) Fmt.near(m * 60)], ['1 min', '7 min', '45 min', '1 h', '3 h 25 min', '22 h']);
    expect(wholeFromLeft(3 * 3600, 40), 5 * 3600);
    expect(wholeFromLeft(3600, 0), 3600);
  });

  testWidgets('de onde sai o tempo, e a meta livro a livro', (t) async {
    final s = await Screens.open(t, sample: false);
    await t.runAsync(() async {
      final a = await add(s, 'A', pages: 100, lang: 'fr'), b = await add(s, 'B', pages: 300, lang: 'fr'), c = await add(s, 'C', pages: 200, lang: 'pt'), d = await add(s, 'D', lang: 'de');
      Paces p() => Paces(s.store.snap);
      ReadingSpeed of(int id) => p().of(s.store.snap.book(id)!);
      YearPlan plan() => buildPlan(s.store.snap, YearGoal(year: 2030, books: 2, bookIds: [a, c]), DateTime(2029, 12, 1));
      await s.store.reload();
      expect((of(a).pagesPerHour, of(a).basis, plan().pagesPerHour), (40, SpeedBasis.setting, 40));

      // 3 min por página em A: vale para o francês, e a média vale para o resto.
      await s.store.updateBook(a, const BooksCompanion(pageSeconds: Value(180)));
      await s.store.reload();
      expect((of(a).pagesPerHour, of(a).basis), (20, SpeedBasis.book));
      expect((of(b).pagesPerHour, of(b).basis), (20, SpeedBasis.language));
      expect(of(c).basis, SpeedBasis.overall);

      // O que a pessoa diz ser o seu tempo vale mais, menos em A.
      await s.store.setPageSeconds(60);
      await s.store.reload();
      expect((of(a).pagesPerHour, of(b).pagesPerHour, of(b).basis), (20, 60, SpeedBasis.stated));
      // 100 páginas a 20 e 200 a 60: 8 h 20 para 300 páginas.
      expect(plan().pagesPerHour, closeTo(300 / (100 / 20 + 200 / 60), .001));

      // O Kindle: em 25% faltam 6 h. São 8 h ao todo, também sem número de páginas.
      final whole = wholeFromLeft(6 * 3600, 25);
      for (final id in [c, d]) {
        await s.store.updateBook(id, BooksCompanion(wholeSeconds: Value(whole)));
        await s.store.setCurrentPage(id, 0, percent: 50);
      }
      await s.store.reload();
      expect(of(c).pagesPerHour, 25);
      expect([for (final id in [c, d]) p().left(s.store.snap.book(id)!)], [4 * 3600, 4 * 3600]);
      expect(p().whole(s.store.snap.book(d)!), 8 * 3600);
    });
    await s.close(t);
  });

  testWidgets('pelo Kindle: guarda o tempo, registra a porcentagem e desfaz', (t) async {
    final s = await Screens.open(t, sample: false);
    late int id;
    await t.runAsync(() async {
      id = await add(s, 'No Kindle');
      await s.store.updateBook(id, const BooksCompanion(digital: Value('kindle'), acquisition: Value('none')));
      await s.store.setCurrentPage(id, 0, percent: 20);
      await s.store.reload();
    });
    await s.show(t, BookDetailPage(bookId: id));
    final open = find.text('Meu ritmo');
    await Scrollable.ensureVisible(t.element(open), alignment: .5);
    await t.pump();
    await t.tap(open);
    await s.settle(t, 4);
    await t.enterText(find.widgetWithText(TextField, 'Estou em %'), '40');
    await t.enterText(find.widgetWithText(TextField, 'Faltam horas'), '3');
    await t.enterText(find.widgetWithText(TextField, 'e minutos'), '0');
    await t.pump();
    expect(find.text('5 h para o livro todo, faltam 3 h'), findsOneWidget);
    expect(find.text('Registrar também que estou em 40%'), findsOneWidget);
    await t.tap(find.text('Guardar'));
    await s.settle(t, 8);
    BookRow b() => s.store.snap.book(id)!;
    expect((b().wholeSeconds, b().pageSeconds, s.store.snap.percentOf(b())), (18000, null, 40));
    expect(find.textContaining('Falta cerca de 3 h'), findsWidgets);
    await t.tap(find.text('Desfazer'));
    await s.settle(t, 8);
    expect((b().wholeSeconds, s.store.snap.percentOf(b())), (null, 20));
    await s.close(t);
  });

  testWidgets('cronometrar páginas: a média, e o mesmo tempo para os outros livros', (t) async {
    final s = await Screens.open(t, sample: false);
    var now = DateTime(2026, 12, 29, 20);
    late int id;
    await t.runAsync(() async {
      id = await add(s, 'Papel', pages: 200);
      await s.store.reload();
    });
    PaceChoice? got;
    await s.show(t, Builder(builder: (c) => Scaffold(body: TextButton(onPressed: () async {
      got = await showModalBottomSheet<PaceChoice>(context: c, isScrollControlled: true, builder: (_) => PaceSheet(bookId: id, clock: () => now));
    }, child: const Text('abrir')))));
    await t.tap(find.text('abrir'));
    await s.settle(t, 4);
    await t.tap(find.text('Começar a página'));
    await t.pump();
    now = now.add(const Duration(seconds: 100));
    await t.tap(find.text('Virei a página'));
    await t.pump();
    now = now.add(const Duration(seconds: 140));
    await t.tap(find.text('Virei a página'));
    await t.pump();
    now = now.add(const Duration(seconds: 500)); // a que ficou no meio não conta
    await t.tap(find.text('Parar por aqui'));
    await t.pump();
    expect(find.textContaining('2 min por página, 6 h 40 min para o livro todo'), findsOneWidget);
    await t.ensureVisible(find.text('Usar também nos outros livros'));
    await t.tap(find.text('Usar também nos outros livros'));
    await t.pump();
    await t.tap(find.text('Guardar'));
    await s.settle(t, 4);
    expect((got!.pageSeconds, got!.everywhere, got!.wholeSeconds, got!.percent), (120, 120, null, null));
    await s.close(t);
  });

  testWidgets('o tempo geral, nas configurações: diz, desfaz e volta à conta do app', (t) async {
    final s = await Screens.open(t, sample: false);
    await t.runAsync(() => s.store.putSetting(kPagesPerHourKey, '30'));
    await s.show(t, const TimerSettings());
    expect(find.textContaining('2 min por página'), findsOneWidget, reason: 'o que se tinha dito antes continua valendo');
    await t.tap(find.text('Meu ritmo de leitura'));
    await s.settle(t, 4);
    expect(find.text('Pelo Kindle'), findsNothing);
    await t.enterText(find.widgetWithText(TextField, 'Minutos'), '1');
    await t.enterText(find.widgetWithText(TextField, 'Segundos'), '40');
    await t.pump();
    await t.tap(find.text('Guardar'));
    await s.settle(t, 8);
    expect(find.textContaining('1 min 40 s por página'), findsOneWidget);
    await t.tap(find.text('Desfazer'));
    await s.settle(t, 8);
    expect(find.textContaining('2 min por página'), findsOneWidget);
    await t.tap(find.text('Meu ritmo de leitura'));
    await s.settle(t, 4);
    await t.tap(find.text('Deixar o app calcular'));
    await s.settle(t, 8);
    expect(find.textContaining('1 min 30 s por página'), findsOneWidget);
    await s.close(t);
  });

  test('atualizar da v15: nada se perde, e os campos novos chegam vazios', () async {
    final dir = Directory.systemTemp.createTempSync('bib_mig16');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/b.sqlite');
    final old = AppDatabase(NativeDatabase(file));
    await old.into(old.books).insert(BooksCompanion.insert(title: 'Fica', metadataStatus: 'manual', createdAt: DateTime(2026), updatedAt: DateTime(2026), pageCount: const Value(90)));
    await old.close();
    raw.sqlite3.open(file.path)
      ..execute('ALTER TABLE books DROP COLUMN page_seconds; ALTER TABLE books DROP COLUMN whole_seconds; PRAGMA user_version = 15;')
      ..dispose();
    final db = AppDatabase(NativeDatabase(file));
    final b = await db.select(db.books).getSingle();
    expect((b.title, b.pageCount, b.pageSeconds, b.wholeSeconds), ('Fica', 90, null, null));
    await db.close();
  });
}
