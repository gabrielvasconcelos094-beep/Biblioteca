// O Feed conta o que está registrado, uma vez e no dia certo; e cada leitura diz em que
// exemplar aconteceu, sem perguntar a quem só tem um.
import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/domain/feed.dart';
import 'package:biblioteca/domain/possession.dart';
import 'package:biblioteca/domain/snapshot.dart';
import 'package:biblioteca/features/books/book_detail_page.dart';
import 'package:biblioteca/features/feed/feed_card.dart';
import 'package:biblioteca/features/home/home_books.dart' show ShortLists;
import 'package:biblioteca/features/home/home_numbers.dart' show MonthCard;
import 'package:biblioteca/features/shell/main_shell.dart';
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

  testWidgets('o Feed vem recolhido no Início, logo abaixo do mês, e abre com tudo', (t) async {
    final s = await Screens.open(t);
    await s.show(t, const MainShell());
    final card = find.byType(FeedCard, skipOffstage: false);
    await t.scrollUntilVisible(card, 300, scrollable: find.byType(Scrollable).first);
    await s.settle(t, 2);
    expect(t.getTopLeft(card).dy, greaterThan(t.getTopLeft(find.byType(MonthCard, skipOffstage: false)).dy));
    expect(t.getTopLeft(card).dy, lessThan(t.getTopLeft(find.byType(ShortLists, skipOffstage: false)).dy));
    expect(find.byType(RhythmCard, skipOffstage: false), findsNothing, reason: 'recolhido');
    final shut = t.getSize(card).height;
    expect(shut, lessThan(100));
    await Scrollable.ensureVisible(t.element(find.text('Feed')), alignment: .5);
    await s.settle(t, 2);
    await t.tap(find.text('Feed'));
    await s.settle(t, 4);
    expect(find.byType(RhythmCard, skipOffstage: false), findsOneWidget);
    final before = t.getSize(card).height;
    await Scrollable.ensureVisible(t.element(find.text('Ver mais dias')), alignment: .5);
    await s.settle(t, 2);
    await t.tap(find.text('Ver mais dias'));
    await s.settle(t, 4);
    expect(t.getSize(card).height, greaterThan(before));
    await Scrollable.ensureVisible(t.element(find.text('Terminados')), alignment: .5);
    await s.settle(t, 2);
    await t.tap(find.text('Terminados'));
    await s.settle(t, 3);
    expect(find.textContaining('Você terminou'), findsWidgets);
    await Scrollable.ensureVisible(t.element(find.text('Notas')), alignment: .5);
    await s.settle(t, 2);
    await t.tap(find.text('Notas'));
    await s.settle(t, 6);
    expect(find.byType(BackButton), findsOneWidget);
    expect(find.byTooltip('Escrever uma nota'), findsWidgets);
    await t.tap(find.byType(BackButton));
    await s.settle(t, 6);
    await Scrollable.ensureVisible(t.element(find.text('Recolher')), alignment: .5);
    await s.settle(t, 2);
    await t.tap(find.text('Recolher'));
    await s.settle(t, 6);
    expect(t.getSize(card).height, shut);
    expect(t.getRect(card).top, inInclusiveRange(0, 800), reason: 'fica à vista ao recolher');
    expect(t.takeException(), isNull);
    await s.close(t);
  });
}
