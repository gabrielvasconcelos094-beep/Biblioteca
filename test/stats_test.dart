import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/domain/snapshot.dart';
import 'package:biblioteca/domain/stats.dart';
import 'package:flutter_test/flutter_test.dart';

BookRow book(int id, String lang, int? pages) => BookRow(
      id: id, isbn13: null, title: 'L$id', authors: '[]', languageCode: lang,
      pageCount: pages, metadataStatus: 'manual', userEditedFields: '[]', translators: '[]',
      createdAt: DateTime(2026), updatedAt: DateTime(2026), wishlist: false,
      acquisition: 'owned');

void main() {
  final books = [book(1, 'en', 300), book(2, 'pt', 200), book(3, 'pt', 100)];
  final reads = [
    ReadRow(id: 1, bookId: 1, status: 'done', startedAt: DateTime(2026, 1, 2), finishedAt: DateTime(2026, 1, 20), currentPage: 300, yearOnly: false, startKnown: true),
    ReadRow(id: 2, bookId: 2, status: 'done', startedAt: DateTime(2026, 2, 1), finishedAt: DateTime(2026, 2, 10), currentPage: 200, yearOnly: false, startKnown: true),
    ReadRow(id: 3, bookId: 3, status: 'reading', startedAt: DateTime(2026, 2, 11), currentPage: 30, yearOnly: false, startKnown: true),
  ];
  final sessions = [
    SessionRow(id: 1, readId: 1, bookId: 1, startedAt: DateTime(2026, 1, 5), seconds: 3600, startPage: 0, endPage: 100),
    SessionRow(id: 2, readId: 1, bookId: 1, startedAt: DateTime(2026, 1, 6), seconds: 1800, startPage: 100, endPage: 150),
    SessionRow(id: 3, readId: 3, bookId: 3, startedAt: DateTime(2026, 2, 12), seconds: 600, startPage: 0, endPage: 30),
  ];
  final s = Snapshot(books: books, reads: reads, sessions: sessions);

  test('estatísticas por idioma: livros, páginas e horas', () {
    final l = languageStats(s, DateRange.year(2026));
    final en = l.firstWhere((e) => e.code == 'en').m;
    final pt = l.firstWhere((e) => e.code == 'pt').m;
    expect(en.books, 1);
    expect(en.pages, 300); // 150 nas sessões + o que faltava registrar na conclusão
    expect(en.hours, closeTo(1.5, 1e-9));
    expect(pt.books, 1);
    expect(pt.pages, 200 + 30); // livro 2 sem sessão: pageCount; livro 3: sessão
    expect(pt.seconds, 600);
  });

  test('filtro de período e distribuição mensal', () {
    final jan = languageStats(s, DateRange.month(2026, 1));
    expect(jan.map((e) => e.code), ['en']);
    final m = monthlyByLanguage(s, 2026);
    expect(m[2]![ 'pt']!.books, 1);
    expect(m[1]!['en']!.books, 1);
    expect(m[3], isEmpty);
    expect(yearlyByLanguage(s).keys, [2026]);
    expect(totals(s, const DateRange.all()).books, 2);
  });

  test('streak: atual e melhor', () {
    // dias ativos: 5/1, 6/1, 20/1, 10/2, 12/2
    final st = streak(s, DateTime(2026, 2, 13));
    expect(st.best, 2);
    expect(st.current, 1); // 12/2 foi ontem
    expect(streak(s, DateTime(2026, 2, 20)).current, 0);
  });
}
