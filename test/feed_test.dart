// O Feed conta o que está registrado, uma vez e no dia certo; e cada leitura diz em que
// exemplar aconteceu, sem perguntar a quem só tem um.
import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/domain/feed.dart';
import 'package:biblioteca/domain/possession.dart';
import 'package:biblioteca/domain/snapshot.dart';
import 'package:biblioteca/features/books/book_detail_page.dart';
import 'package:biblioteca/features/books/diary.dart';
import 'package:biblioteca/features/feed/feed_card.dart';
import 'package:biblioteca/features/feed/feed_page.dart';
import 'package:biblioteca/features/home/home_books.dart' show ShortLists;
import 'package:biblioteca/features/home/home_numbers.dart' show MonthCard;
import 'package:biblioteca/features/shell/main_shell.dart';
import 'package:biblioteca/features/shelves/locator_page.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'domain_rules_test.dart' show book, read, session, note;
import 'support/screens.dart';

void main() {
  final now = DateTime(2026, 6, 20, 21);

  test('um cartão por livro e por dia, do mais novo ao mais antigo, com o mês fechado', () {
    final s = Snapshot(
      books: [book(1, 'A', pages: 100), book(2, 'B', pages: 200)],
      reads: [
        read(1, 1, 'done', DateTime(2026, 5, 10), to: DateTime(2026, 5, 12, 20), page: 100),
        read(2, 2, 'reading', DateTime(2026, 6, 19), page: 50),
      ],
      sessions: [
        session(1, 1, 1, DateTime(2026, 5, 10, 20), 1800, 0, 40),
        session(2, 1, 1, DateTime(2026, 5, 12, 19), 1800, 40, 100),
        session(3, 2, 2, DateTime(2026, 6, 19, 20), 1200, 0, 20),
        session(4, 2, 2, DateTime(2026, 6, 19, 22), 1200, 20, 50),
      ],
      notes: [note(1, 2, 'uma ideia', DateTime(2026, 6, 19, 23))],
    );
    final all = feed(s, now);
    final books = all.whereType<FeedBook>().toList();
    expect([for (final x in books) (x.book.title, x.day.day, x.pages, x.finished)], [('B', 19, 50, false), ('A', 12, 60, true), ('A', 10, 40, false)]);
    expect((books.first.seconds, books.first.notes.length), (2400, 1));
    final month = all.whereType<FeedMonth>().single;
    expect((month.day.month, month.total.books, month.total.pages, month.days), (5, 1, 100, 2), reason: 'junho ainda não acabou');
    expect(all.indexOf(month), lessThan(all.indexOf(books[1])));
    expect(feed(s, now, only: FeedFilter.finished).map((x) => x.day.day), [12]);
    expect(feed(s, now, only: FeedFilter.written).whereType<FeedBook>().single.book.title, 'B');
    expect(feed(s, now, only: FeedFilter.medals), everyElement(isA<FeedMedals>()));
  });

  test('de quem só se sabe o ano, ou nada, não se inventa um dia', () {
    final s = Snapshot(books: [
      book(1, 'A', pages: 100),
      book(2, 'B', pages: 100),
    ], reads: [
      read(1, 1, 'done', DateTime(2020), to: DateTime(2020), page: 100, known: false).copyWith(yearOnly: true),
      read(2, 2, 'done', DateTime(2020), page: 100, known: false),
    ]);
    expect(feed(s, now, only: FeedFilter.finished), isEmpty);
    expect(feed(s, now).whereType<FeedBook>(), isEmpty);
  });

  test('ritmo: sete dias contra os sete de antes, e o costume só com registro que baste', () {
    final few = Snapshot(books: [book(1, 'A', pages: 900)], reads: [read(1, 1, 'reading', DateTime(2026, 6, 1), page: 90)], sessions: [
      session(1, 1, 1, DateTime(2026, 6, 10, 21), 600, 0, 60),
      session(2, 1, 1, DateTime(2026, 6, 20, 21), 600, 60, 90),
    ]);
    final r = rhythm(few, now);
    expect((r.week, r.before, r.days.length, r.days.last, r.inPages, r.habit), (30, 60, 28, 30, true, null));
    final many = Snapshot(books: [book(1, 'A', pages: 900)], reads: [read(1, 1, 'reading', DateTime(2026, 4, 1), page: 140)], sessions: [
      for (var i = 0; i < 14; i++) session(i + 1, 1, 1, DateTime(2026, 6, 20 - i, 21), 600, i * 10, i * 10 + 10),
    ]);
    expect(readingHabit(many, now), 'Você costuma ler à noite.');
    expect(rhythm(Snapshot(), now).empty, isTrue);
  });

  test('o exemplar da leitura: o único que há, o que se disse, ou não se sabe', () {
    final r = read(1, 1, 'reading', now);
    BookRow has(String acquisition, String? digital) => book(1, 'A').copyWith(acquisition: acquisition, digital: Value(digital));
    expect(mediumOf(has('owned', null), r), 'print');
    expect(mediumOf(has('none', 'kindle'), r), 'digital');
    expect(mediumOf(has('owned', 'kindle'), r), isNull);
    expect(mediumOf(has('owned', 'kindle'), r.copyWith(medium: const Value('both'))), 'both');
    expect([asksMedium(has('owned', null), r), asksMedium(has('none', 'kindle'), r), asksMedium(has('owned', 'kindle'), r)], [false, false, true]);
  });

  testWidgets('no papel e no Kindle ao mesmo tempo: a ficha pergunta em qual se lê e guarda', (t) async {
    final s = await Screens.open(t);
    final id = s.ids['Der Steppenwolf']!;
    await t.runAsync(() => (s.store.db.update(s.store.db.books)..where((b) => b.id.equals(id)))
        .write(const BooksCompanion(acquisition: Value('owned'), digital: Value('kindle'))));
    await t.runAsync(s.store.reload);
    await s.show(t, BookDetailPage(bookId: id));
    final both = find.text('Nos dois');
    await t.scrollUntilVisible(both, 200, scrollable: find.byType(Scrollable).first);
    await Scrollable.ensureVisible(t.element(both), alignment: .5);
    await s.settle(t, 2);
    await t.tap(both);
    await s.settle(t, 12);
    expect(s.store.snap.latestRead(id)!.medium, 'both');
    expect(possessionText(s.store.snap.book(id)!), 'Na estante e no Kindle');
    expect(t.takeException(), isNull);
    await s.close(t);
  });

  testWidgets('comprado no papel e lido no Kindle: diz-se durante a leitura e muda-se depois, pelo diário', (t) async {
    final s = await Screens.open(t);
    final id = s.ids['Der Steppenwolf']!;
    await t.runAsync(() => (s.store.db.update(s.store.db.books)..where((b) => b.id.equals(id)))
        .write(const BooksCompanion(acquisition: Value('owned'), digital: Value(null))));
    await t.runAsync(s.store.reload);
    await s.show(t, BookDetailPage(bookId: id));
    Future<void> tap(Finder f) async {
      await t.scrollUntilVisible(f, 200, scrollable: find.byType(Scrollable).first);
      await Scrollable.ensureVisible(t.element(f), alignment: .5);
      await s.settle(t, 2);
      await t.tap(f);
      await s.settle(t, 8);
    }

    expect(s.store.snap.latestRead(id)!.medium, isNull, reason: 'supõe, mas nada se grava sozinho');
    expect(find.semantics.byLabel('Lendo no impresso'), findsOne, reason: 'um botão à parte para o leitor de tela');
    await tap(find.text('Lendo no impresso'));
    expect(find.text('Onde você está lendo?'), findsOneWidget);
    await t.tap(find.text('No Kindle ou em outra tela'));
    await s.settle(t, 12);
    var r = s.store.snap.latestRead(id)!;
    expect(r.medium, 'digital');
    expect(onScreen(s.store.snap.book(id)!, r), isTrue, reason: 'na tela, o progresso começa em porcentagem');
    expect(possessionText(s.store.snap.book(id)!), 'Na estante', reason: 'o acervo não muda');
    expect(find.text('Lendo no digital'), findsOneWidget);

    // A confirmação sai da frente.
    await t.pump(const Duration(seconds: 8));
    await s.settle(t, 4);
    // Terminado, a mesma linha segue na ficha e o menu do diário também muda.
    await t.runAsync(() => s.store.setStatus(id, BookStatus.done));
    await t.runAsync(s.store.reload);
    await s.show(t, DiaryPage(bookId: id));
    expect(find.textContaining('Lido no digital'), findsOneWidget);
    final ended = find.ancestor(of: find.textContaining('Terminou o livro'), matching: find.byType(DiaryEntry));
    await tap(find.descendant(of: ended, matching: find.byTooltip('Opções do registro')));
    await t.tap(find.text('Onde você leu'));
    await s.settle(t, 8);
    await t.tap(find.text('Nos dois'));
    await s.settle(t, 12);
    r = s.store.snap.latestRead(id)!;
    expect(r.medium, 'both');
    expect(find.textContaining('Lido nos dois'), findsWidgets);
    expect(t.takeException(), isNull);
    await s.close(t);
  });

  testWidgets('o Localizador só procura entre os livros de papel, e diz quando não há', (t) async {
    final s = await Screens.open(t);
    final id = s.ids['Der Steppenwolf']!;
    Future<void> own(String print, String? digital) async {
      await t.runAsync(() async {
        await s.store.removeLocation(id);
        await (s.store.db.update(s.store.db.books)..where((b) => b.id.equals(id))).write(BooksCompanion(acquisition: Value(print), digital: Value(digital)));
        await s.store.reload();
      });
    }

    await own('none', 'kindle');
    await s.show(t, const LocatorPage());
    await t.enterText(find.byType(TextField), 'steppenwolf');
    await s.settle(t, 3);
    expect(find.textContaining('não está no seu acervo físico'), findsOneWidget);
    expect(find.text('No Kindle'), findsOneWidget);
    expect(find.text('Escolher o lugar'), findsNothing);
    await own('owned', 'kindle');
    await s.settle(t, 3);
    expect(find.text('Escolher o lugar'), findsOneWidget);
    await s.close(t);
  });

  testWidgets('o Feed é um botão no Início, logo abaixo do mês, e abre numa página dele', (t) async {
    final s = await Screens.open(t);
    await s.show(t, const MainShell());
    final card = find.byType(FeedCard, skipOffstage: false);
    await t.scrollUntilVisible(card, 300, scrollable: find.byType(Scrollable).first);
    await s.settle(t, 2);
    expect(t.getTopLeft(card).dy, greaterThan(t.getTopLeft(find.byType(MonthCard, skipOffstage: false)).dy));
    expect(t.getTopLeft(card).dy, lessThan(t.getTopLeft(find.byType(ShortLists, skipOffstage: false)).dy));
    expect(t.getSize(card).height, lessThan(100));
    await Scrollable.ensureVisible(t.element(find.text('Feed')), alignment: .5);
    await s.settle(t, 2);
    final at = t.getRect(card);
    await t.tap(find.text('Feed'));
    await s.settle(t, 6);
    expect(find.byType(FeedPage), findsOneWidget);
    expect(find.byType(RhythmCard), findsOneWidget);
    await t.tap(find.text('Terminados'));
    await s.settle(t, 3);
    expect(find.textContaining('Você terminou'), findsWidgets);
    await t.tap(find.byTooltip('Notas'));
    await s.settle(t, 6);
    expect(find.byType(FeedPage), findsNothing);
    await t.tap(find.byType(BackButton));
    await s.settle(t, 6);
    await t.tap(find.byType(BackButton));
    await s.settle(t, 6);
    expect(find.byType(FeedPage), findsNothing);
    expect(t.getRect(card), at, reason: 'o Início fica do tamanho e no lugar em que estava');
    expect(t.takeException(), isNull);
    await s.close(t);
  });
}
