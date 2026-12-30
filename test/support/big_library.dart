// Dez anos de uso, inventados: por cima da biblioteca de exemplo, livros, leituras,
// registros, notas, estantes e metas em quantidade.
import 'dart:math' as math;

import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/data/library_store.dart';
import 'package:biblioteca/domain/days.dart';
import 'package:drift/drift.dart' show Value, InsertMode;

/// [books] livros a mais, [perYear] lidos em cada um dos [years] últimos anos, cada um
/// com uns doze registros de página, metade deles com comentário.
Future<void> growLibrary(AppDatabase db, LibraryStore store, {int books = 2300, int years = 10, int perYear = 50, DateTime? now}) async {
  final n = now ?? DateTime.now(), rnd = math.Random(3);
  final from = await db.select(db.books).get(), tags = await db.select(db.bookTags).get();
  final byBook = <int, List<int>>{};
  for (final t in tags) {
    (byBook[t.bookId] ??= []).add(t.tagId);
  }
  const base = 10000;
  await db.batch((b) {
    for (var i = 0; i < books; i++) {
      final m = from[i % from.length], id = base + i, at = addDays(n, -(i * years * 365 ~/ books));
      b.insert(
          db.books,
          m.copyWith(
            id: id,
            title: '${m.title} ${i + 1}',
            isbn13: const Value(null),
            authors: i % 3 == 0 ? '["Autoria Inventada ${i % 700}"]' : m.authors,
            seriesName: Value(i % 9 == 0 ? 'Série ${i ~/ 45}' : null),
            seriesIndex: Value(i % 9 == 0 ? (i % 45) / 9 + 1 : null),
            description: Value('Um resumo de tamanho comum, como os que as fontes trazem. ' * 9),
            rating: const Value(null),
            createdAt: at,
            updatedAt: at,
          ));
      for (final t in byBook[m.id] ?? const <int>[]) {
        b.insert(db.bookTags, BookTagsCompanion.insert(bookId: id, tagId: t));
      }
    }
    var read = base, mark = base;
    for (var y = 0; y < years; y++) {
      for (var k = 0; k < perYear; k++) {
        final id = base + (y * perYear + k) * 4 % books, pages = from[(id - base) % from.length].pageCount ?? 200;
        final end = addDays(n, -(y * 365 + 10 + k * 340 ~/ perYear)).add(const Duration(hours: 21)), start = addDays(end, -12);
        b.insert(
            db.reads,
            ReadsCompanion.insert(
                id: Value(++read), bookId: id, status: 'done', startedAt: start, finishedAt: Value(end), currentPage: Value(pages), rating: Value(1 + rnd.nextInt(9) / 2)));
        for (var d = 0; d < 12; d++) {
          b.insert(
              db.pageMarks,
              PageMarksCompanion.insert(
                  id: Value(++mark),
                  readId: Value(read),
                  bookId: id,
                  at: addDays(start, d + 1),
                  fromPage: pages * d ~/ 12,
                  toPage: pages * (d + 1) ~/ 12,
                  mood: Value(1 + rnd.nextInt(5)),
                  comment: Value(d.isEven ? 'Um comentário inventado sobre o trecho $d, com algumas palavras a mais.' : null)));
        }
        for (var c = 0; c < 3; c++) {
          b.insert(db.notes, NotesCompanion.insert(bookId: id, body: 'Uma nota inventada, a de número $c deste livro, para dar volume.', page: Value(10 * c), createdAt: addDays(start, c * 4)));
        }
      }
    }
    for (var c = 0; c < 12; c++) {
      b.insert(db.bookcases, BookcasesCompanion.insert(id: Value(base + c), name: 'Estante $c', code: 'E$c'));
      for (var h = 0; h < 6; h++) {
        final shelf = base + c * 6 + h;
        b.insert(db.shelves, ShelvesCompanion.insert(id: Value(shelf), bookcaseId: base + c, label: 'A${h + 1}', sortOrder: Value(h)));
        for (var p = 0; p < 25; p++) {
          final id = base + (c * 6 + h) * 25 + p;
          if (id < base + books) b.insert(db.bookLocations, BookLocationsCompanion.insert(bookId: Value(id), shelfId: shelf, position: p + 1));
        }
      }
    }
    for (var y = 0; y < years; y++) {
      final year = n.year - y;
      for (final (k, v) in [('books', '$perYear'), ('list', [for (var i = 0; i < perYear; i++) base + (y * perYear + i) * 4 % books].join(','))]) {
        if (y > 0) b.insert(db.appSettings, AppSettingsCompanion.insert(key: 'goal_yearly_${k}_$year', value: v), mode: InsertMode.insertOrReplace);
      }
    }
  });
  await store.reload();
}
