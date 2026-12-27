// Diário de leitura: página ou %, comentário, e nada do que se escreveu se perde.
import 'dart:io';

import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/data/book_repository.dart';
import 'package:biblioteca/data/cover_store.dart';
import 'package:biblioteca/data/library_store.dart';
import 'package:biblioteca/domain/book_history.dart';
import 'package:biblioteca/domain/reading_events.dart';
import 'package:biblioteca/domain/snapshot.dart';
import 'package:biblioteca/domain/stats.dart';
import 'package:biblioteca/features/books/book_detail_page.dart';
import 'package:biblioteca/features/books/diary.dart';
import 'package:biblioteca/features/books/history_text.dart';
import 'package:biblioteca/features/books/page_sheet.dart';
import 'package:biblioteca/features/books/finish_party.dart';
import 'package:biblioteca/features/books/finish_sheet.dart';
import 'package:biblioteca/features/books/reading_card_page.dart';
import 'package:biblioteca/features/settings/export_page.dart' show notesText;
import 'package:biblioteca/domain/liking.dart';
import 'package:biblioteca/features/timer/mini_timer.dart';
import 'package:biblioteca/features/timer/session_end_sheet.dart';
import 'package:biblioteca/features/timer/timer_state.dart';
import 'package:biblioteca/services/backup.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:intl/date_symbol_data_local.dart';

import 'support/screens.dart';

void main() {
  late AppDatabase db;
  late LibraryStore store;
  setUpAll(() => initializeDateFormatting('pt_BR'));
  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    store = LibraryStore(db);
    await store.reload();
  });
  tearDown(() async {
    store.dispose();
    await db.close();
  });

  Future<int> add(String title, {int? pages}) async {
    final id = await BookRepository(db)
        .insert(BookDraft(isbn13: null, title: title, authors: const ['Autora'], pageCount: pages, status: MetadataStatus.manual));
    await store.reload();
    return id;
  }

  BookRow book(int id) => store.snap.book(id)!;
  List<(String, String?)> diary(int id) => [
        for (final d in bookDiary(store.snap, id))
          for (final e in d.entries)
            if (e is PageMarked || e is SessionDone) (historyText(e).text, e.comment),
      ];

  test('cada registro guarda o seu formato e o seu comentário; o novo não mexe nos antigos', () async {
    final id = await add('Livro', pages: 300);
    await store.setStatus(id, BookStatus.reading, now: DateTime(2027, 3, 20, 9));
    await store.setCurrentPage(id, 85, now: DateTime(2027, 3, 24, 21), comment: '  A casa parece viva.  ');
    await store.setCurrentPage(id, 0, percent: 42, now: DateTime(2027, 3, 27, 21), comment: 'Desconfio do narrador.');
    await store.setCurrentPage(id, 140, now: DateTime(2027, 3, 29, 21));
    await store.setCurrentPage(id, 0, percent: 60, now: DateTime(2027, 4, 2, 21), comment: '');
    await store.reload();
    expect(diary(id), [
      ('Chegou à página 85', 'A casa parece viva.'),
      ('Chegou a 42%', 'Desconfio do narrador.'),
      ('Chegou à página 140', null),
      ('Chegou a 60%', null),
    ]);
    expect([for (final d in bookDiary(store.snap, id)) d.day], [for (final d in [20, 24, 27, 29]) DateTime(2027, 3, d), DateTime(2027, 4, 2)]);
    expect((store.snap.percentOf(book(id)), store.snap.currentPage(book(id)), store.snap.placeOf(book(id))), (60, 180, 'Em 60%'));
    // Terminado o livro, continua tudo lá.
    await store.finishWith(id, now: DateTime(2027, 4, 5, 22), percent: 100, comment: 'Que fim.');
    await store.reload();
    expect(store.snap.statusOf(book(id)), BookStatus.done);
    expect(diary(id).last, ('Chegou a 100%', 'Que fim.'));
    expect(diary(id), hasLength(5));
    expect([for (final d in bookDiary(store.snap, id, onlyComments: true)) d.day], [DateTime(2027, 3, 24), DateTime(2027, 3, 27), DateTime(2027, 4, 5)]);
    // As páginas do livro contam uma vez só, com ou sem %.
    expect(totals(store.snap, DateRange.year(2027)).pages, 300);
  });

  test('comentário na mesma página é um registro, e não conta páginas', () async {
    final id = await add('Livro', pages: 300);
    await store.setCurrentPage(id, 85, now: DateTime(2027, 3, 24, 21));
    await store.setCurrentPage(id, 85, now: DateTime(2027, 3, 24, 22), comment: 'Reli o trecho da carta.');
    await store.reload();
    expect(diary(id), [('Chegou à página 85', null), ('Na página 85', 'Reli o trecho da carta.')]);
    expect(totals(store.snap, DateRange.year(2027)).pages, 85);
  });

  test('Kindle sem número de páginas: o progresso anda em %, o dia conta como leitura', () async {
    final id = await add('No Kindle');
    await store.setCurrentPage(id, 0, percent: 30, now: DateTime(2027, 3, 1, 20));
    await store.setCurrentPage(id, 0, percent: 55, now: DateTime(2027, 3, 2, 20), comment: 'Metade.');
    await store.reload();
    expect((store.snap.progress(book(id)), store.snap.placeOf(book(id)), store.snap.knowsProgress(book(id))), (.55, 'Em 55%', true));
    expect(activeDays(store.snap), {DateTime(2027, 3, 1), DateTime(2027, 3, 2)});
    // Informado o total depois, os registros antigos viram páginas nos dias certos.
    await store.updateBook(id, const BooksCompanion(pageCount: Value(200)));
    await store.reload();
    expect(pagesPerDay(store.snap, DateRange.year(2027)), {DateTime(2027, 3, 1): 60, DateTime(2027, 3, 2): 50});
    expect(diary(id).first, ('Chegou a 30%', null));
    await store.setCurrentPage(id, 0, percent: 100, now: DateTime(2027, 3, 3, 20));
    await store.reload();
    expect(store.snap.statusOf(book(id)), BookStatus.done);
    expect(totals(store.snap, DateRange.year(2027)).pages, 200);
  });

  test('99% de um livro curto não o dá por lido', () async {
    expect((pageAt(99, 40), pageAt(100, 40), pageAt(0, 40)), (39, 40, 0));
    final id = await add('Curto', pages: 40);
    await store.setCurrentPage(id, 0, percent: 99, now: DateTime(2027, 3, 1));
    await store.reload();
    expect(store.snap.statusOf(book(id)), BookStatus.reading);
  });

  test('apagar a leitura ou recomeçar guarda o que foi escrito, fora das contas', () async {
    final id = await add('Livro', pages: 300);
    await store.setCurrentPage(id, 85, now: DateTime(2027, 3, 24, 21), comment: 'Marca com comentário.');
    await store.setCurrentPage(id, 90, now: DateTime(2027, 3, 25, 21));
    await store.addSession(id, startedAt: DateTime(2027, 3, 26, 21), seconds: 1800, startPage: 90, endPage: 110, comment: 'Sessão com comentário.');
    await store.setStatus(id, BookStatus.notStarted);
    await store.reload();
    expect(store.snap.statusOf(book(id)), BookStatus.notStarted);
    expect(diary(id), [('Na página 85', 'Marca com comentário.'), ('Na página 110', 'Sessão com comentário.')]);
    expect(totals(store.snap, DateRange.year(2027)).pages, 0);
    expect(activeDays(store.snap), isEmpty);
    // Uma leitura nova não se confunde com a antiga.
    await store.setCurrentPage(id, 10, now: DateTime(2027, 5, 1));
    await store.reload();
    expect((diary(id).length, store.snap.currentPage(book(id)), totals(store.snap, DateRange.year(2027)).pages), (3, 10, 10));
    // Querer ler não mexe numa leitura que já existe.
    await store.setStatus(id, BookStatus.wishlist);
    await store.reload();
    expect((diary(id).length, store.snap.statusOf(book(id))), (3, BookStatus.reading));
  });

  test('mudar a data do término leva junto o comentário escrito ao terminar', () async {
    final id = await add('Livro', pages: 300);
    await store.setCurrentPage(id, 85, now: DateTime(2027, 3, 24, 21));
    await store.finishWith(id, now: DateTime(2027, 4, 5, 22), comment: 'Que fim.');
    await store.reload();
    final r = store.snap.latestRead(id)!;
    await store.updateReadDates(r.id, r.startedAt, DateTime(2027, 6, 1, 12));
    await store.reload();
    expect([for (final d in bookDiary(store.snap, id, onlyComments: true)) d.day], [DateTime(2027, 6, 1)]);
    expect(totals(store.snap, DateRange.month(2027, 4)).pages, 0);
    expect(totals(store.snap, DateRange.year(2027)).pages, 300);
    // Só o ano: o diário não inventa o dia.
    await store.updateReadDates(r.id, r.startedAt, DateTime(2027, 12, 31, 12), yearOnly: true);
    await store.reload();
    expect([for (final d in bookDiary(store.snap, id, onlyComments: true)) d.day], [null]);
    // Término esquecido: as páginas não caem no dia do comentário.
    await store.updateReadDates(r.id, r.startedAt, null);
    await store.reload();
    expect(pagesPerDay(store.snap, DateRange.year(2027)), {DateTime(2027, 3, 24): 85});
    expect(diary(id).last.$2, 'Que fim.');
  });

  test('corrigir, tirar e pôr comentário depois, com desfazer', () async {
    final id = await add('Livro', pages: 300);
    await store.setCurrentPage(id, 85, now: DateTime(2027, 3, 24, 21), comment: 'Um erro.');
    await store.reload();
    PageMarkRow mark() => store.snap.marksOf(id).single;
    await store.setMarkComment(mark(), 'Corrigido.');
    await store.reload();
    expect(mark().comment, 'Corrigido.');
    final undo = await store.setMarkComment(mark(), ' ');
    await store.reload();
    expect((mark().comment, mark().toPage), (null, 85));
    await undo();
    await store.reload();
    expect(mark().comment, 'Corrigido.');
    expect(notesText(store.snap), allOf(contains('Diário de leitura'), contains('24 de março de 2027, chegou à página 85\nCorrigido.')));
  });

  test('a cópia de segurança leva o diário inteiro, também o de leitura apagada', () async {
    final dir = Directory.systemTemp.createTempSync('diario');
    addTearDown(() => dir.deleteSync(recursive: true));
    final id = await add('Livro', pages: 300);
    await store.setCurrentPage(id, 85, now: DateTime(2027, 3, 24, 21), comment: 'Fica.');
    await store.setStatus(id, BookStatus.notStarted);
    await store.setCurrentPage(id, 0, percent: 42, now: DateTime(2027, 4, 1, 21), comment: 'Fica também.');
    await store.addSession(id, startedAt: DateTime(2027, 4, 2, 21), seconds: 600, startPage: 126, endPage: 150, percent: 50, comment: 'E esta.');
    await store.reload();
    final before = diary(id);
    expect(before, hasLength(3));
    final covers = CoverStore(Directory('${dir.path}/c')..createSync(), http.Client());
    final file = await BackupService(db, covers).exportToFile(dir);
    final db2 = AppDatabase(NativeDatabase.memory());
    addTearDown(db2.close);
    await BackupService(db2, covers).restore(await BackupService.open(await file.readAsBytes()));
    final store2 = LibraryStore(db2);
    addTearDown(store2.dispose);
    await store2.reload();
    expect([for (final d in bookDiary(store2.snap, id)) for (final e in d.entries) if (e.comment != null) (historyText(e).text, e.comment)], before);
  });

  Widget button(void Function(BuildContext) go) =>
      Scaffold(body: Builder(builder: (c) => Center(child: TextButton(onPressed: () => go(c), child: const Text('abrir')))));

  testWidgets('registrar só o progresso não passa pelo comentário; quem quer, abre o campo', (t) async {
    final s = await Screens.open(t);
    final id = s.ids['Der Steppenwolf']!;
    final n = s.store.snap.marksOf(id).length;
    await s.show(t, button((c) => showPageSheet(c, id)));
    await t.tap(find.text('abrir'));
    await s.settle(t, 4);
    expect(find.text('Adicionar comentário'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget, reason: 'só o número');
    await t.tap(find.text('Porcentagem'));
    await t.pump();
    await t.enterText(find.byKey(const ValueKey('page-input')), '42');
    await t.pump();
    await t.tap(find.text('Adicionar comentário'));
    await s.settle(t, 3);
    await t.enterText(find.byType(TextField).last, 'O tratado me lembrou outra coisa.');
    // Fechou sem querer: o que escreveu volta.
    await t.tapAt(const Offset(20, 30));
    await s.settle(t, 4);
    await t.tap(find.text('abrir'));
    await s.settle(t, 4);
    expect(find.text('O tratado me lembrou outra coisa.'), findsOneWidget);
    await t.tap(find.text('Porcentagem'));
    await t.pump();
    await t.enterText(find.byKey(const ValueKey('page-input')), '42');
    await t.pump();
    await t.ensureVisible(find.text('Salvar progresso'));
    await t.pump();
    await t.tap(find.text('Salvar progresso'));
    await s.settle(t, 6);
    final m = s.store.snap.marksOf(id).last;
    expect((s.store.snap.marksOf(id).length, m.percent, m.comment), (n + 1, 42, 'O tratado me lembrou outra coisa.'));
    // Da próxima vez abre em %, sem o comentário antigo.
    await t.pump(const Duration(seconds: 8));
    await t.tap(find.text('abrir'));
    await s.settle(t, 4);
    expect(t.widget<TextField>(find.byKey(const ValueKey('page-input'))).controller!.text, '42');
    expect(find.text('Adicionar comentário'), findsOneWidget);
    await s.close(t);
  });

  testWidgets('cronômetro: a sessão também aceita % e comentário', (t) async {
    final s = await Screens.open(t);
    final id = s.ids['Der Steppenwolf']!;
    await t.runAsync(() async {
      await s.store.startTimer(id);
      await s.store.reload();
    });
    await s.show(t, button(endReadingSession));
    await t.tap(find.text('abrir'));
    await s.settle(t, 5);
    await t.tap(find.text('Porcentagem'));
    await t.pump();
    await t.enterText(find.byKey(const ValueKey('end-page')), '50');
    await t.pump();
    await t.tap(find.text('Adicionar comentário'));
    await s.settle(t, 3);
    await t.enterText(find.byType(TextField).last, 'No trem.');
    await t.ensureVisible(find.text('Guardar sessão'));
    await t.pump();
    await t.tap(find.text('Guardar sessão'));
    await s.settle(t, 7);
    final x = s.store.snap.sessionsOf(id).last;
    expect((x.percent, x.comment, x.endPage), (50, 'No trem.', 144));
    expect(s.store.snap.placeOf(s.store.snap.book(id)!), 'Em 50%');
    await t.pump(const Duration(seconds: 8));
    await s.close(t);
  });

  testWidgets('da ficha de um livro lido ao diário inteiro, na ordem dos dias', (t) async {
    final s = await Screens.open(t);
    final id = s.ids['Der Steppenwolf']!;
    await t.runAsync(() async {
      final now = DateTime.now();
      for (final (ago, page, text) in [(6, 90, 'Primeiro.'), (4, 120, 'Segundo.'), (2, 200, 'Terceiro.')]) {
        await s.store.setCurrentPage(id, page, now: now.subtract(Duration(days: ago)), comment: text);
      }
      await s.store.finishWith(id, comment: 'Último.');
      await s.store.reload();
    });
    await s.show(t, BookDetailPage(bookId: id));
    final open = find.textContaining('Abrir o diário');
    await t.scrollUntilVisible(open, 300, scrollable: find.byType(Scrollable).first);
    await Scrollable.ensureVisible(t.element(open), alignment: .5);
    await t.pump();
    await t.tap(open);
    await s.settle(t, 6);
    expect(find.byType(DiaryPage), findsOneWidget);
    await t.tap(find.byType(ChoiceChip).last);
    await s.settle(t, 3);
    final said = [for (final w in t.widgetList<DiaryComment>(find.descendant(of: find.byType(DiaryPage), matching: find.byType(DiaryComment, skipOffstage: false)))) w.text];
    expect(said, ['Primeiro.', 'Segundo.', 'Terceiro.', 'Último.']);
    await s.close(t);
  });

  testWidgets('terminar pelo Início: o cartão some, e o término e a despedida não dependem dele', (t) async {
    final s = await Screens.open(t);
    final id = s.ids['Der Steppenwolf']!;
    final gone = ValueNotifier(false);
    addTearDown(gone.dispose);
    await s.show(t, ValueListenableBuilder(valueListenable: gone, builder: (_, g, _) => g ? const Scaffold() : button((c) => showPageSheet(c, id))));
    await t.tap(find.text('abrir'));
    await s.settle(t, 5);
    gone.value = true;
    await t.pump();
    await t.ensureVisible(find.text('Terminei o livro'));
    await t.tap(find.text('Terminei o livro'));
    await s.settle(t, 8);
    expect(s.store.snap.statusOf(s.store.snap.book(id)!), BookStatus.done);
    expect(find.byType(FinishParty), findsOneWidget);
    await s.settle(t, 24);
    expect(find.byType(FinishParty), findsNothing);
    expect(find.byType(FinishSheet), findsOneWidget);
    await s.close(t);
  });

  testWidgets('terminar pela barra do cronômetro registra o término', (t) async {
    final s = await Screens.open(t);
    final id = s.ids['Der Steppenwolf']!;
    await t.runAsync(() async {
      await s.store.startTimer(id);
      await s.store.reload();
    });
    await s.show(t, const Scaffold(body: Align(alignment: Alignment.bottomCenter, child: MiniTimer())));
    await t.tap(find.byTooltip('Terminar a sessão'));
    await s.settle(t, 6);
    await t.ensureVisible(find.text('Terminei o livro'));
    await t.tap(find.text('Terminei o livro'));
    await s.settle(t, 8);
    expect(s.store.snap.statusOf(s.store.snap.book(id)!), BookStatus.done);
    // Um toque adianta a festa.
    await t.tap(find.byType(FinishParty));
    await s.settle(t, 6);
    expect(find.byType(FinishSheet), findsOneWidget);
    await s.close(t);
  });

  testWidgets('com o Gostômetro começado, terminar pergunta o último ponto; a nota e a resenha ficam; a imagem vem depois', (t) async {
    final s = await Screens.open(t);
    final id = s.ids['Der Steppenwolf']!;
    await t.runAsync(() async {
      await s.store.setCurrentPage(id, 40, mood: 3, quote: 'Só para loucos.', comment: 'Que começo.');
      await s.store.reload();
    });
    await s.show(t, button((c) => finishBook(c, id)));
    await t.tap(find.text('abrir'));
    await s.settle(t, 5);
    expect(find.text('E o final?'), findsOneWidget);
    expect(s.store.snap.statusOf(s.store.snap.book(id)!), isNot(BookStatus.done));
    await t.tap(find.text('Estou\nadorando'));
    await s.settle(t, 2);
    await t.tap(find.text('Continuar'));
    await s.settle(t, 8);
    final b = s.store.snap.book(id)!, r = s.store.snap.latestRead(id)!;
    expect(s.store.snap.statusOf(b), BookStatus.done);
    expect((likingCurve(s.store.snap, b, r).points.last.x, likingCurve(s.store.snap, b, r).points.last.liking), (1.0, Liking.loving));
    await t.tap(find.byType(FinishParty));
    await s.settle(t, 6);
    await t.enterText(find.byType(TextField), 'Voltaria a ele.');
    await t.runAsync(() => s.store.setReadRating(r.id, 4.5));
    await s.settle(t, 2);
    await t.ensureVisible(find.text('Guardar'));
    await t.tap(find.text('Guardar'));
    await s.settle(t, 8);
    expect(find.byType(ReadingCardPage), findsOneWidget);
    expect(s.store.snap.notesOf(id).last.kind, 'review');
    expect(s.store.snap.book(id)!.rating, 4.5);
    expect(t.takeException(), isNull);
    await s.close(t);
  });

  test('quem já respondeu no fim, ou nunca usou o Gostômetro, não é perguntado', () async {
    final id = await add('Livro', pages: 300);
    await store.setCurrentPage(id, 85, now: DateTime(2027, 3, 24));
    await store.reload();
    expect(needsLastLiking(store, id), isFalse);
    await store.setCurrentPage(id, 90, now: DateTime(2027, 3, 25), mood: 4);
    await store.reload();
    expect(needsLastLiking(store, id), isTrue);
    await store.addSession(id, startedAt: DateTime(2027, 3, 26), seconds: 900, startPage: 90, endPage: 300, mood: 5);
    await store.reload();
    expect(needsLastLiking(store, id), isFalse);
  });

  test('o trecho citado vai para o diário e volta na cópia em texto', () async {
    final id = await add('Livro', pages: 300);
    await store.setCurrentPage(id, 85, now: DateTime(2027, 3, 24, 21), quote: ' Era uma vez. ');
    await store.setCurrentPage(id, 85, now: DateTime(2027, 3, 24, 22), quote: 'Outra frase.', comment: 'Bonita.');
    await store.reload();
    final d = bookDiary(store.snap, id, onlyComments: true).expand((d) => d.entries).toList();
    expect([for (final e in d) (e.quote, e.comment)], [('Era uma vez.', null), ('Outra frase.', 'Bonita.')]);
    expect(notesText(store.snap), allOf(contains('“Era uma vez.”'), contains('“Outra frase.”\nBonita.')));
    // Tirar só o comentário deixa o trecho.
    await store.setMarkComment(store.snap.marksOf(id).last, null, quote: 'Outra frase.');
    await store.reload();
    expect((store.snap.marksOf(id).last.comment, store.snap.marksOf(id).last.quote), (null, 'Outra frase.'));
  });
}
