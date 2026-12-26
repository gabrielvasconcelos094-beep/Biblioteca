// Ter o livro é uma coisa, a leitura é outra; e as datas guardam só o que se sabe.
import 'dart:io';

import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/data/book_repository.dart';
import 'package:biblioteca/data/cover_store.dart';
import 'package:biblioteca/data/library_store.dart';
import 'package:biblioteca/domain/insights.dart';
import 'package:biblioteca/domain/library_query.dart';
import 'package:biblioteca/domain/possession.dart';
import 'package:biblioteca/domain/shelf_stats.dart';
import 'package:biblioteca/domain/snapshot.dart';
import 'package:biblioteca/domain/stats.dart';
import 'package:biblioteca/features/add_book/entry_fields.dart';
import 'package:biblioteca/features/books/book_detail_page.dart';
import 'package:biblioteca/features/books/book_edit_page.dart';
import 'package:biblioteca/features/books/finish_date.dart';
import 'package:biblioteca/features/stats/stats_page.dart';
import 'package:biblioteca/services/backup.dart';
import 'package:biblioteca/services/csv_service.dart';
import 'package:biblioteca/services/import/list_reader.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:intl/date_symbol_data_local.dart';

import 'support/screens.dart';

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  group('regras', () {
    late AppDatabase db;
    late LibraryStore store;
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
      final id = await BookRepository(db).insert(BookDraft(isbn13: null, title: title, authors: const ['A'], pageCount: pages, status: MetadataStatus.manual));
      await store.reload();
      return id;
    }

    BookRow book(int id) => store.snap.book(id)!;
    Future<void> set(int id, BookStatus s) async {
      await store.setStatus(id, s, now: DateTime(2026, 5, 5, 12));
      await store.reload();
    }

    test('toda situação combina com toda posse, e mudar uma não mexe na outra', () async {
      for (final (print, digital) in [(true, null), (false, 'kindle'), (true, 'kindle'), (false, null)]) {
        for (final st in [BookStatus.wishlist, BookStatus.reading, BookStatus.done]) {
          final id = await add('$print $digital $st', pages: 100);
          await store.setPossession([id], print: print, digital: Value(digital));
          await set(id, st);
          final have = (print ? 'owned' : 'none', digital);
          expect((book(id).acquisition, book(id).digital), have);
          expect(store.snap.statusOf(book(id)), st);
          // E ao contrário: a posse muda, a situação fica.
          await store.setPossession([id], print: !print, digital: Value(digital == null ? 'kindle' : null));
          await store.reload();
          expect(store.snap.statusOf(book(id)), st);
        }
      }
    });

    test('na fila para ler, só o que se tem; na biblioteca, tudo menos o que é só desejo', () async {
      final shelf = await add('Na estante, quero ler', pages: 200), kindle = await add('No Kindle, quero ler', pages: 100);
      final wish = await add('Só quero ler', pages: 900), quiet = await add('Na estante', pages: 50), read = await add('Lido de biblioteca', pages: 300);
      await store.setPossession([kindle], print: false, digital: const Value('kindle'));
      await store.setPossession([wish, read], print: false);
      for (final id in [shelf, kindle, wish]) {
        await set(id, BookStatus.wishlist);
      }
      await set(read, BookStatus.done);
      final s = store.snap;
      expect({for (final b in s.waiting) b.id}, {shelf, kindle, quiet});
      expect(s.waiting.last.id, quiet, reason: 'os que se quer ler vêm antes');
      expect((unreadPile(s, fallback: 40).books, unreadPile(s, fallback: 40).pages), (3, 350));
      expect({for (final b in s.library) b.id}, {shelf, kindle, quiet, read});
      expect({for (final b in s.withStatus(BookStatus.wishlist)) b.id}, {shelf, kindle, wish});
      expect([for (final h in Holdings.values) s.books.where(h.has).length], [3, 2, 1]);
      // Filtrar por posse encontra cada um, qualquer que seja a situação.
      Set<int> by(String v) => {for (final b in LibraryQuery(picked: {Facet.acquisition: {v}}).run(s, s.books)) b.id};
      expect(by('kindle'), {kindle});
      expect(by('owned'), {shelf, quiet});
    });

    test('nos dois formatos conta em cada acervo, uma vez só em tudo o mais', () async {
      final id = await add('Nos dois', pages: 200);
      await store.updateBook(id, BooksCompanion(
          acquisition: const Value('purchased'), price: const Value(50), acquiredAt: Value(DateTime(2025, 3)),
          digital: const Value('kindle'), digitalBought: const Value(true), digitalPrice: const Value(20), digitalAt: Value(DateTime(2026, 2))));
      await set(id, BookStatus.done);
      expect(Holdings.values.every((h) => h.has(book(id))), isTrue);
      expect([for (final h in Holdings.values) h.buys(book(id)).toList()], [
        [(50.0, DateTime(2025, 3)), (20.0, DateTime(2026, 2))],
        [(50.0, DateTime(2025, 3))],
        [(20.0, DateTime(2026, 2))],
      ]);
      expect(totals(store.snap, DateRange.year(2026)).books, 1);
    });

    test('tirar da estante libera o lugar e desfaz; pôr no lugar é dizer que se tem', () async {
      await store.createBookcase('Sala', 'S');
      await store.reload();
      final shelf = await store.addShelf(store.snap.bookcases.first.id, 'A');
      final id = await add('Livro');
      await store.assignLocation(id, shelf);
      final undo = await store.setPossession([id], print: false, digital: const Value('kindle'));
      await store.reload();
      expect((store.snap.locationOf(id), book(id).acquisition, book(id).digital), (null, 'none', 'kindle'));
      await undo();
      await store.reload();
      expect((store.snap.locationOf(id) != null, book(id).acquisition, book(id).digital), (true, 'owned', null));
      await store.setPossession([id], print: false);
      await store.assignLocation(id, shelf);
      await store.reload();
      expect(book(id).acquisition, 'owned');
    });

    test('datas: cada uma por si, e o que não se sabe não vira mês nem dia', () async {
      final a = await add('Só começo', pages: 100), b = await add('Só término', pages: 100), c = await add('Os dois', pages: 100), d = await add('Só o ano', pages: 100), e = await add('Nada', pages: 100);
      await store.addPastRead(a, startedAt: DateTime(2025, 3, 2));
      await store.addPastRead(b, finishedAt: DateTime(2025, 4, 10, 12));
      await store.addPastRead(c, startedAt: DateTime(2025, 5, 1), finishedAt: DateTime(2025, 5, 10, 12));
      await store.addPastRead(d, finishedAt: DateTime(2025, 12, 31, 12), yearOnly: true);
      await store.addPastRead(e);
      await store.reload();
      final s = store.snap;
      ReadRow r(int id) => s.latestRead(id)!;
      expect([for (final id in [a, b, c, d, e]) (startKnown(r(id)), r(id).finishedAt != null, r(id).yearOnly)],
          [(true, false, false), (false, true, false), (true, true, false), (false, true, true), (false, false, false)]);
      expect([for (final id in [a, b, c, d, e]) s.statusOf(book(id))], everyElement(BookStatus.done));
      expect(totals(s, DateRange.year(2025)).books, 3);
      expect([for (final m in [3, 4, 5, 12]) totals(s, DateRange.month(2025, m)).books], [0, 1, 1, 0]);
      expect(totals(s, const DateRange.all()).books, 5, reason: 'sem data de término, só na conta de todos os tempos');
      expect([for (final x in finishTimes(s, DateRange.year(2025))) (x.book.id, x.days)], [(c, 10)]);
      expect(s.eventsOf(r(a)).every((x) => !x.dated), isTrue, reason: 'começar em março não é ter lido as páginas em março');
      expect((FinishDate.of(r(a)).start, FinishDate.of(r(a)).date, FinishDate.of(r(b)).start), (DateTime(2025, 3, 2), null, null));
    });

    test('concluir a leitura em andamento: o começo informado vale, sem ele fica o que já havia', () async {
      final a = await add('A', pages: 100), b = await add('B', pages: 100);
      for (final id in [a, b]) {
        await store.setStatus(id, BookStatus.reading, now: DateTime(2026, 2, 10));
        await store.setCurrentPage(id, 40, now: DateTime(2026, 2, 12), comment: 'No caminho.');
      }
      await store.finishRead(a, at: DateTime(2026, 3, 1, 12), start: DateTime(2026, 1, 20));
      await store.finishRead(b, start: DateTime(2026, 1, 20));
      await store.reload();
      final x = store.snap.latestRead(a)!, y = store.snap.latestRead(b)!;
      expect((x.status, x.startedAt, x.finishedAt), ('done', DateTime(2026, 1, 20), DateTime(2026, 3, 1, 12)));
      expect((y.status, y.startedAt, y.finishedAt), ('done', DateTime(2026, 1, 20), null));
      expect(store.snap.marksOf(b).where((m) => m.comment == 'No caminho.'), hasLength(1));
      expect(store.snap.readsOf(b), hasLength(1));
    });
  });

  test('cópia feita antes desta versão: a posse sai do lugar antigo ao restaurar; a de hoje volta igual', () async {
    final dir = Directory.systemTemp.createTempSync('bib_posse');
    final db = AppDatabase(NativeDatabase.memory()), store = LibraryStore(db);
    addTearDown(() async {
      store.dispose();
      await db.close();
      dir.deleteSync(recursive: true);
    });
    final svc = BackupService(db, CoverStore(dir, http.Client()));
    Future<int> add(String t, BooksCompanion c) async {
      final id = await BookRepository(db).insert(BookDraft(isbn13: null, title: t, authors: const ['A'], status: MetadataStatus.manual));
      await store.updateBook(id, c);
      return id;
    }

    final wish = await add('Desejado', const BooksCompanion(wishlist: Value(true)));
    final ebook = await add('Digital', const BooksCompanion(format: Value('ebook'), acquisition: Value('purchased'), price: Value(10)));
    await store.setCurrentPage(ebook, 0, percent: 40, now: DateTime(2026, 3, 3), mood: 5);
    final now = await BackupService.open((await svc.exportToFile(dir)).readAsBytesSync());
    // Hoje, "quero ler" e "tenho" convivem: restaurar não desfaz.
    await svc.restore(now);
    await store.reload();
    expect((store.snap.book(wish)!.acquisition, store.snap.book(ebook)!.acquisition, store.snap.marksOf(ebook).single.mood), ('owned', 'purchased', 5));
    // A mesma biblioteca numa cópia da 1.14.
    await svc.restore(BackupContent({
      ...now.data,
      'version': 5,
      'books': [for (final b in now.data['books'] as List) {...(b as Map)}..removeWhere((k, _) => '$k'.startsWith('digital'))].map((m) => m.cast<String, dynamic>()).toList(),
      'pageMarks': [for (final m in now.data['pageMarks'] as List) {...(m as Map)}..remove('mood')].map((m) => m.cast<String, dynamic>()).toList(),
    }, const {}));
    await store.reload();
    final w = store.snap.book(wish)!, e = store.snap.book(ebook)!;
    expect((w.wishlist, w.acquisition, w.digital), (true, 'none', null));
    expect((e.acquisition, e.digital, e.digitalPrice, e.price), ('none', 'other', 10, null));
    expect((store.snap.marksOf(ebook).single.percent, store.snap.marksOf(ebook).single.mood), (40, null));
  });

  testWidgets('a planilha leva as duas posses e as lê de volta', (t) async {
    final s = await Screens.open(t);
    final ids = [for (final n in ['Crime e Castigo', 'Dom Casmurro', 'Siddhartha', 'Candide']) s.ids[n]!];
    await t.runAsync(() async {
      await s.store.setPossession([ids[0]], print: true, digital: const Value('kindle'));
      await s.store.setPossession([ids[1]], print: false, digital: const Value('other'));
      await s.store.setPossession([ids[2]], print: false);
      await s.store.updateBook(ids[3], const BooksCompanion(acquisition: Value('borrowed')));
      await s.store.reload();
    });
    final snap = s.store.snap, back = readList(CsvService.export(snap));
    for (final (i, b) in snap.books.indexed) {
      final h = back.books[i].possession();
      expect((h.print, h.digital), (b.acquisition == 'purchased' ? 'owned' : b.acquisition, b.digital), reason: b.title);
    }
    await s.close(t);
  });

  testWidgets('na ficha: Kindle e estante se marcam com um toque, qualquer que seja a situação', (t) async {
    final s = await Screens.open(t);
    final id = s.ids['Crime e Castigo']!;
    final before = s.store.snap.statusOf(s.store.snap.book(id)!);
    await s.show(t, BookDetailPage(bookId: id));
    final kindle = find.widgetWithText(FilterChip, 'Kindle');
    await t.scrollUntilVisible(kindle, 200, scrollable: find.byType(Scrollable).first);
    await Scrollable.ensureVisible(t.element(kindle), alignment: .5);
    await s.settle(t, 2);
    await t.tap(kindle);
    await s.settle(t, 8);
    BookRow b() => s.store.snap.book(id)!;
    expect((b().digital, hasPrint(b()), s.store.snap.statusOf(b())), ('kindle', true, before));
    await t.tap(find.widgetWithText(FilterChip, 'Na estante'));
    await s.settle(t, 8);
    expect((b().digital, hasPrint(b()), s.store.snap.statusOf(b())), ('kindle', false, before));
    await s.close(t);
  });

  test('no cadastro, o palpite sobre a posse cede ao que a pessoa disse', () {
    (String, String?) after(void Function(EntryChoice c) f) {
      final c = EntryChoice(AddAs.none);
      f(c);
      return (c.acquisition, c.digital);
    }

    expect(after((c) {}), ('owned', null));
    expect(after((c) => c.pick(AddAs.wishlist)), ('none', null));
    expect(after((c) => c..pick(AddAs.wishlist)..pick(AddAs.reading)), ('owned', null));
    expect(after((c) => c.toggleDigital('kindle')), ('none', 'kindle'));
    expect(after((c) => c..toggleDigital('kindle')..togglePrint()), ('owned', 'kindle'));
    expect(after((c) => c..toggleDigital('kindle')..pick(AddAs.wishlist)), ('none', 'kindle'));
    expect(after((c) => c..acquire('purchased')..pick(AddAs.wishlist)), ('purchased', null));
    expect(after((c) => c..togglePrint()..pick(AddAs.reading)), ('none', null), reason: 'lendo um livro que não se tem');
  });

  testWidgets('na edição: impresso comprado e Kindle comprado, cada um com o seu preço', (t) async {
    final s = await Screens.open(t);
    final id = s.ids['Dom Casmurro']!;
    await s.show(t, BookEditPage(bookId: id));
    Future<void> tap(Finder f) async {
      await t.scrollUntilVisible(f, 200, scrollable: find.byType(Scrollable).first);
      await Scrollable.ensureVisible(t.element(f), alignment: .5);
      await s.settle(t, 2);
      await t.tap(f);
      await s.settle(t, 3);
    }

    await tap(find.widgetWithText(ChoiceChip, 'Comprei'));
    await tap(find.widgetWithText(ChoiceChip, 'Kindle'));
    await tap(find.widgetWithText(FilterChip, 'Comprei'));
    await t.enterText(find.widgetWithText(TextFormField, 'Preço do digital'), '19,90');
    await t.tap(find.text('Salvar').hitTestable().first);
    await s.settle(t, 10);
    final b = s.store.snap.book(id)!;
    expect((b.acquisition, b.digital, b.digitalBought, b.digitalPrice), ('purchased', 'kindle', true, 19.9));
    expect(s.store.snap.statusOf(b), BookStatus.done);
    await s.close(t);
  });

  testWidgets('Acervo: duas abas, cada uma com os seus livros', (t) async {
    final s = await Screens.open(t);
    final a = s.ids['Crime e Castigo']!, b = s.ids['Dom Casmurro']!;
    await t.runAsync(() async {
      await s.store.setPossession([a, b], digital: const Value('kindle'));
      await s.store.setPossession([b], print: false);
      await s.store.reload();
    });
    final print = s.store.snap.books.where(hasPrint).length;
    await s.show(t, const StatsPage());
    await t.tap(find.text('Acervo'));
    await s.settle(t, 4);
    expect(find.textContaining('impressos', findRichText: true), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Acervo físico, $print livros')), findsOneWidget);
    await t.tap(find.bySemanticsLabel(RegExp('Acervo digital, 2 livros')));
    await s.settle(t, 4);
    expect(find.textContaining('digitais', findRichText: true), findsWidgets);
    expect(find.textContaining('Um está também no acervo físico.'), findsOneWidget);
    expect(find.textContaining('prateleira'), findsNothing);
    await s.close(t);
  });
}
