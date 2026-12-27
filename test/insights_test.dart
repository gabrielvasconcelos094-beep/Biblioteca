import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/domain/insights.dart';
import 'package:biblioteca/domain/snapshot.dart';
import 'package:biblioteca/domain/stats.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';

BookRow book(int id, {String? lang = 'pt', int? pages, String authors = '["A"]', double? rating, String? original, String translators = '[]'}) =>
    BookRow(
        id: id, title: 'L$id', authors: authors, languageCode: lang, pageCount: pages, metadataStatus: 'manual', userEditedFields: '[]',
        translators: translators, originalLanguage: original, rating: rating, createdAt: DateTime(2026), updatedAt: DateTime(2026), wishlist: false,
        acquisition: 'owned');

ReadRow done(int id, int bookId, DateTime from, DateTime to, int pages, {bool known = true}) =>
    ReadRow(id: id, bookId: bookId, status: 'done', startedAt: from, finishedAt: to, currentPage: pages, yearOnly: false, startKnown: known);

SessionRow session(int id, int readId, int bookId, DateTime at, int seconds, [int from = 0, int to = 0]) =>
    SessionRow(id: id, readId: readId, bookId: bookId, startedAt: at, seconds: seconds, startPage: from, endPage: to);

void main() {
  test('sessão que atravessa horas e a meia-noite é repartida entre elas', () {
    final s = Snapshot(books: [book(1)], reads: [ReadRow(id: 1, bookId: 1, status: 'reading', startedAt: DateTime(2026, 3, 1), currentPage: 0, yearOnly: false, startKnown: true)], sessions: [
      session(1, 1, 1, DateTime(2026, 3, 1, 22, 30), 2 * 3600),
      session(2, 1, 1, DateTime(2026, 3, 2, 8, 15), 600),
      session(3, 1, 1, DateTime(2026, 3, 3, 2), 9 * 3600), // cronômetro esquecido
    ]);
    final h = secondsByHour(s, DateRange.year(2026));
    expect((h[22], h[23], h[0]), (1800, 3600, 1800));
    expect(h[8], 600);
    expect(h[2], 0);
  });

  test('mapa do ano: dia só com tempo entra, e a intensidade é relativa ao ano', () {
    final s = Snapshot(books: [book(1, pages: 1000)], reads: [
      ReadRow(id: 1, bookId: 1, status: 'reading', startedAt: DateTime(2026, 1, 1), currentPage: 110, yearOnly: false, startKnown: true),
    ], sessions: [
      session(1, 1, 1, DateTime(2026, 1, 1, 20), 600, 0, 10),
      session(2, 1, 1, DateTime(2026, 1, 2, 20), 600, 10, 30),
      session(3, 1, 1, DateTime(2026, 1, 3, 20), 600, 30, 60),
      session(4, 1, 1, DateTime(2026, 1, 4, 20), 600, 60, 110),
      session(5, 1, 1, DateTime(2026, 1, 5, 20), 900), // sem página
    ]);
    final h = YearHeat.of(s, 2026);
    expect(h.activeDays, 5);
    expect(h.best, (DateTime(2026, 1, 4), 50));
    expect(h.level(DateTime(2026, 1, 4)), 4);
    expect(h.level(DateTime(2026, 1, 5)), greaterThan(0));
    expect(h.level(DateTime(2026, 1, 6)), 0);
    expect(h.level(DateTime(2026, 1, 1)), lessThan(h.level(DateTime(2026, 1, 3))));
    expect(YearHeat.of(s, 2020).best, isNull);
  });

  test('autores: contam livros sem repetir na releitura, desempatam por páginas', () {
    final s = Snapshot(books: [
      book(1, pages: 100, authors: '["Ana", "Bia"]', rating: 4),
      book(2, pages: 400, authors: '["Bia"]', rating: 5),
      book(3, pages: 900, authors: '["Caio"]'),
    ], reads: [
      done(1, 1, DateTime(2026, 1, 1), DateTime(2026, 1, 5), 100),
      done(2, 1, DateTime(2026, 2, 1), DateTime(2026, 2, 5), 100).copyWith(rating: const Value(4)),
      done(3, 2, DateTime(2026, 3, 1), DateTime(2026, 3, 5), 400).copyWith(rating: const Value(5)),
      done(4, 3, DateTime(2025, 3, 1), DateTime(2025, 3, 5), 900),
    ]);
    final a = authorStats(s, DateRange.year(2026));
    expect([for (final x in a) (x.name, x.books.length, x.pages)], [('Bia', 2, 600), ('Ana', 1, 200)]);
    expect(a.first.rating, 4.5);
    expect(a.last.rating, 4);
  });

  test('original, tradução e sem informação', () {
    final s = Snapshot(books: [
      book(1, lang: 'fr', original: 'fr'),
      book(2, original: 'ru'),
      book(3, translators: '["T"]'),
      book(4),
    ], reads: [for (var i = 1; i <= 4; i++) done(i, i, DateTime(2026, 1, i), DateTime(2026, 2, i), 0)]);
    expect(originalShare(s, DateRange.year(2026)), (original: 1, translated: 2, unknown: 1));
    expect(originalShare(s, DateRange.year(2026), language: 'fr'), (original: 1, translated: 0, unknown: 0));
  });

  test('velocidade por idioma só com amostra suficiente', () {
    final reads = [for (var i = 1; i <= 3; i++) ReadRow(id: i, bookId: i, status: 'reading', startedAt: DateTime(2026), currentPage: 0, yearOnly: false, startKnown: true)];
    final s = Snapshot(books: [book(1), book(2, lang: 'de'), book(3, lang: 'en')], reads: reads, sessions: [
      session(1, 1, 1, DateTime(2026, 1, 2), 3600, 0, 45),
      session(2, 2, 2, DateTime(2026, 1, 3), 7200, 0, 50),
      session(3, 3, 3, DateTime(2026, 1, 4), 600, 0, 10), // pouco
    ]);
    final v = speedByLanguage(s, DateRange.year(2026));
    expect([for (final x in v) (x.code, x.pagesPerHour, x.pages)], [('de', 25.0, 50), ('pt', 45.0, 45)]);
  });

  test('dias até terminar ignoram leitura de início desconhecido', () {
    final s = Snapshot(books: [book(1), book(2), book(3), book(4)], reads: [
      done(1, 1, DateTime(2026, 1, 1), DateTime(2026, 1, 10), 0),
      done(2, 2, DateTime(2026, 1, 5, 9), DateTime(2026, 1, 5, 22), 0),
      done(3, 3, DateTime(1900), DateTime(2026, 1, 5), 0),
      done(4, 4, DateTime(2026, 1, 7, 12), DateTime(2026, 1, 7, 12), 0, known: false), // “já li”: só se sabe o fim
    ]);
    expect([for (final x in finishTimes(s, DateRange.year(2026))) (x.book.id, x.days)], [(2, 1), (1, 10)]);
    expect(median([1, 10]), 5.5);
    expect(median([1, 3, 10]), 3);
    expect(median([]), 0);
  });

  test('pilha para ler: só o que se tem e não começou, com o ritmo de cada idioma', () {
    final s = Snapshot(books: [
      book(1, pages: 300),
      book(2, lang: 'de', pages: 100),
      book(3).copyWith(wishlist: true, acquisition: 'none', digital: const Value('kindle')),
      book(4, pages: 999).copyWith(wishlist: true, acquisition: 'none'),
      book(6, pages: 999).copyWith(acquisition: 'none'),
      book(5, lang: 'de', pages: 500),
    ], reads: [
      ReadRow(id: 1, bookId: 5, status: 'reading', startedAt: DateTime(2026), currentPage: 100, yearOnly: false, startKnown: true),
    ], sessions: [
      session(1, 1, 5, DateTime(2026, 1, 2), 4 * 3600, 0, 100),
    ]);
    final p = unreadPile(s, fallback: 40);
    expect((p.books, p.pages, p.unsized), (3, 400, 1));
    expect(p.byLanguage, {'pt': 2, 'de': 1});
    // alemão a 25 págs/h (medido); português cai na média geral medida
    expect(p.seconds, 100 * 3600 ~/ 25 + 300 * 3600 ~/ 25);
  });

  test('período anterior: mesmo trecho no ano em curso, inteiro no encerrado', () {
    final now = DateTime(2026, 12, 23, 15);
    final y = previousRange(DateRange.year(2026), now);
    expect((y.start, y.end), (DateTime(2025), DateTime(2025, 12, 24)));
    final old = previousRange(DateRange.year(2024), now);
    expect((old.start, old.end), (DateTime(2023), DateTime(2024)));
    final m = previousRange(DateRange.month(2026, 3), DateTime(2026, 3, 31, 10));
    expect((m.start, m.end), (DateTime(2026, 2), DateTime(2026, 3)));
    final jan = previousRange(DateRange.month(2026, 1), DateTime(2026, 1, 10));
    expect((jan.start, jan.end), (DateTime(2025, 12), DateTime(2025, 12, 11)));
  });
}
