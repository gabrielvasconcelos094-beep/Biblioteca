// Notas por grupo, continentes e vontade de reler: as contas.
import 'package:biblioteca/core/countries.dart';
import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/data/book_repository.dart';
import 'package:biblioteca/data/library_store.dart';
import 'package:biblioteca/domain/origins.dart';
import 'package:biblioteca/domain/ratings.dart';
import 'package:biblioteca/domain/reread.dart';
import 'package:biblioteca/domain/snapshot.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

BookRow _b(int id, {double? rating, String? country, int? year, String author = 'A'}) => BookRow(
    id: id, title: 'L$id', authors: '["$author"]', metadataStatus: 'manual', userEditedFields: '[]', acquisition: 'owned', translators: '[]', wishlist: false, //
    createdAt: DateTime(2026), updatedAt: DateTime(2026), rating: rating, originCountry: country, originalYear: year);

void main() {
  test('todo país do seletor tem um continente, e só um', () {
    expect([for (final c in kCountryNames.keys) if (continentOf(c) == null) c], isEmpty);
    expect(kContinents, ['África', 'América', 'Ásia', 'Europa', 'Oceania']);
    expect([for (final c in ['BR', 'EG', 'TR', 'RU', 'XK', 'NZ']) continentOf(c)], ['América', 'África', 'Ásia', 'Europa', 'Europa', 'Oceania']);
    expect(continentOf(null), isNull);
  });

  test('livro sem nota não entra na média, mas é contado', () {
    final books = [_b(1, rating: 5, country: 'BR'), _b(2, rating: 4, country: 'BR'), _b(3, country: 'BR'), _b(4, rating: 3, country: 'AR'), _b(5, rating: 1)];
    final s = Snapshot(books: books);
    expect(meanRating(books), 3.25);
    expect(meanRating([_b(9)]), isNull);
    final by = ratingGroups(s, books, RatingBy.country);
    expect([for (final g in by) (g.key, g.mean, g.rated.length, g.books.length, g.solid)], [('BR', 4.5, 2, 3, false), ('AR', 3.0, 1, 1, false)]);
    final c = ratingGroups(s, books, RatingBy.continent).single;
    expect((c.name, c.mean, c.solid), ('América', 4.0, true));
    final o = originsOfBooks(books).continents.single;
    expect((o.name, o.books.length, o.countries), ('América', 4, 2));
    expect([for (final b in ratingEnds(books).best) b.id], [1]);
    expect([for (final b in ratingEnds(books).worst) b.id], [5]);
    expect(ratingEnds([_b(1, rating: 4), _b(2, rating: 4)]).worst, isEmpty, reason: 'todos iguais: não há pior');
  });

  test('a vontade de reler reconhece as etiquetas e as coleções que já existem', () {
    final books = [for (var i = 1; i <= 5; i++) _b(i, rating: i.toDouble(), country: 'BR', author: i < 4 ? 'X' : 'Y')];
    final s = Snapshot(books: books, tags: const [
      TagRow(id: 1, name: '#pretendo reler', hidden: false, sortOrder: 0),
      TagRow(id: 2, name: 'Nunca Mais', hidden: false, sortOrder: 0),
      TagRow(id: 3, name: 'poesia', hidden: false, sortOrder: 0),
    ], bookTags: const [
      BookTagRow(bookId: 1, tagId: 1), BookTagRow(bookId: 2, tagId: 1), BookTagRow(bookId: 5, tagId: 2), BookTagRow(bookId: 3, tagId: 3), //
      BookTagRow(bookId: 4, tagId: 1), BookTagRow(bookId: 4, tagId: 2),
    ]);
    expect([for (final b in books) rereadOf(s, b)], [Reread.again, Reread.again, null, null, Reread.never]);
    final x = rereadPicture(s, books);
    expect([for (final b in x.again) b.id], [2, 1]);
    expect(x.authors, [('X', 2)]);
    expect(x.countries, [('BR', 2)]);
    expect((x.againRating, x.neverRating), (1.5, 5.0));
    expect([for (final b in x.lovedOnce) b.id], [5]);
    expect([for (final b in x.secondChance) b.id], [2, 1]);
  });

  test('marcar usa a etiqueta que já existe, troca e desmarca', () async {
    final db = AppDatabase(NativeDatabase.memory());
    final store = LibraryStore(db);
    addTearDown(db.close);
    final id = await BookRepository(db).insert(BookDraft(isbn13: null, title: 'Um', authors: const [], status: MetadataStatus.manual));
    final other = await BookRepository(db).insert(BookDraft(isbn13: null, title: 'Dois', authors: const [], status: MetadataStatus.manual));
    await store.setBookTags(other, ['quero reler']);
    await store.setBookTags(id, ['poesia']);
    await store.reload();
    Set<String> tags() => store.snap.tagNamesOf(id).toSet();
    await store.setReread(id, Reread.again);
    expect(tags(), {'Poesia', 'quero reler'});
    await store.setReread(id, Reread.never);
    expect(tags(), {'Poesia', 'Nunca mais'});
    await store.setReread(id, null);
    expect(tags(), {'Poesia'});
    // quem usa coleção: sai da que deixou de valer
    final c = await store.createCollection('Pretendo reler');
    await db.into(db.collectionBooks).insert(CollectionBooksCompanion.insert(collectionId: c, bookId: id));
    await store.reload();
    await store.setReread(id, Reread.again);
    expect(tags(), {'Poesia'});
    expect(store.snap.collectionIdsOf(id), [c]);
    await store.setReread(id, Reread.never);
    expect(tags(), {'Poesia', 'Nunca mais'});
    expect(store.snap.collectionIdsOf(id), isEmpty);
  });
}
