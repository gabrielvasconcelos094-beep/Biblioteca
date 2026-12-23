// Importação do backup do Bookmory com um arquivo SINTÉTICO montado aqui
// (nenhum dado real de usuário).
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:biblioteca/domain/goals.dart';
import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/data/cover_store.dart';
import 'package:biblioteca/services/backup.dart';
import 'package:biblioteca/services/bookmory_import.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:sqlite3/sqlite3.dart' as sql;

List<int> fakeBookmoryZip(Directory tmp) {
  final dbFile = File('${tmp.path}/new_bookmory.db');
  final d = sql.sqlite3.open(dbFile.path);
  d.execute('CREATE TABLE entry (id INTEGER PRIMARY KEY AUTOINCREMENT, store TEXT, key BLOB, value TEXT, deleted INTEGER)');
  void put(String store, Object key, Map<String, Object?> v, {bool deleted = false}) =>
      d.execute('INSERT INTO entry(store,key,value,deleted) VALUES (?,?,?,?)', [store, '$key', jsonEncode(v), deleted ? 1 : null]);
  Map<String, Object?> book(String title, String isbn, {String lang = '', List<Map<String, Object?>> reads = const [], String image = '', List<String> cols = const []}) => {
        'title': title, 'author': '', 'authors': ['Autora Exemplo'], 'publisher': 'Editora', 'isbn': isbn,
        'publication_date': '2019-05-01', 'language': lang, 'description': '', 'page_type': 'PAGE', 'total_page': 200.0,
        'real_total_page': 200.0, 'wishlist': false, 'series_key': '', 'series_number': 0, 'collection_keys': cols,
        'reads': reads, 'image': image, 'created_at': 1700000000000, 'updated_at': 1700000000000, 'last_read_done_star': null,
      };
  put('books', 'b1', book('Livro Lido', '9788535914849', lang: 'Português', image: 'bookmory_data/images/books/book_1.jpg', cols: ['c1'], reads: [
    {'nth': 1, 'start': 1704067200000, 'end': 1706745600000, 'star': 4.5, 'status': 'DONE', 'page': 200.0, 'page_type': 'PAGE', 'real_total_page': 200.0,
     'page_log_list': [{'page': 50.0, 'created_at': 1704153600000}, {'page': 200.0, 'created_at': 1706745600000}], 'read_timer_list': [], 'created_at': 1704067200000},
  ]));
  put('books', 'b2', book('Lendo em Inglês', '0140328726', reads: [
    {'nth': 1, 'start': 0, 'end': 0, 'star': 0, 'status': 'READING', 'page': 40.0, 'page_type': 'PERCENT', 'real_total_page': 300.0,
     'page_log_list': [], 'read_timer_list': [], 'created_at': 1710000000000},
  ]));
  put('books', 'b3', book('Sem ISBN', 'B00XYZ', image: 'https://exemplo.invalid/capa.jpg'));
  put('books', 'b4', book('Apagado', ''), deleted: true);
  put('tags', 1, {'name': '#Ficção', 'bids': ['b1', 'b2']});
  put('collections', 'c1', {'name': 'Favorito', 'created_at': 1700000000000});
  put('notes', 'n1', {'bid': 'b1', 'page': 12.0, 'type': 'BOOK_CONTENT', 'like': true, 'created_at': 1705000000000,
    'content_quill': jsonEncode([{'insert': 'Uma frase bonita.\n'}])});
  put('yearly_goal', '${DateTime.now().year}', {'year': DateTime.now().year, 'goal': 24});
  d.dispose();
  final a = Archive()
    ..addFile(ArchiveFile('new_bookmory.db', dbFile.lengthSync(), dbFile.readAsBytesSync()))
    ..addFile(ArchiveFile('images/books/book_1.jpg', 4, [1, 2, 3, 4]));
  return ZipEncoder().encode(a);
}

void main() {
  late Directory tmp;
  late AppDatabase db;
  late CoverStore covers;
  setUp(() {
    tmp = Directory.systemTemp.createTempSync('bkm');
    db = AppDatabase(NativeDatabase.memory());
    covers = CoverStore(tmp, http.Client());
  });
  tearDown(() async {
    await db.close();
    tmp.deleteSync(recursive: true);
  });

  test('converte livros, leituras, páginas, tags, coleção, nota, meta e capa local', () async {
    final arc = BookmoryArchive.fromZip(fakeBookmoryZip(tmp), tmp);
    final rep = await BookmoryImporter(db, covers).run(arc);
    expect(rep.books, 3);
    final books = {for (final b in await db.select(db.books).get()) b.title: b};
    expect(books.keys, containsAll(['Livro Lido', 'Lendo em Inglês', 'Sem ISBN']));
    expect(books['Livro Lido']!.languageCode, 'pt');
    expect(books['Livro Lido']!.rating, 4.5);
    expect(books['Livro Lido']!.coverFile, isNotNull);
    expect(covers.resolve(books['Livro Lido']!.coverFile!).readAsBytesSync(), [1, 2, 3, 4]);
    expect(books['Lendo em Inglês']!.isbn13, '9780140328721'); // ISBN-10 convertido
    expect(books['Lendo em Inglês']!.languageCode, 'en'); // pelo grupo do ISBN
    expect(books['Sem ISBN']!.isbn13, isNull);
    expect(rep.warnings.any((w) => w.contains('B00XYZ')), isTrue);

    final reads = await db.select(db.reads).get();
    final done = reads.firstWhere((r) => r.bookId == books['Livro Lido']!.id);
    expect(done.status, 'done');
    expect(done.finishedAt, DateTime.fromMillisecondsSinceEpoch(1706745600000));
    final reading = reads.firstWhere((r) => r.bookId == books['Lendo em Inglês']!.id);
    expect(reading.status, 'reading');
    expect(reading.currentPage, 120); // 40% de 300
    final ses = await db.select(db.readingSessions).get();
    expect(ses.map((s) => (s.startPage, s.endPage)), [(0, 50), (50, 200)]);

    expect((await db.select(db.tags).get()).single.name, 'Ficção');
    expect((await db.select(db.bookTags).get()).length, 2);
    expect((await db.select(db.collectionBooks).get()).single.bookId, books['Livro Lido']!.id);
    final note = (await db.select(db.notes).get()).single;
    expect(note.body, 'Uma frase bonita.');
    expect(note.liked, isTrue);
    expect((await (db.select(db.appSettings)..where((s) => s.key.equals(goalKey('books', DateTime.now().year)))).getSingle()).value, '24');

    // Segunda importação: nada duplica.
    final again = await BookmoryImporter(db, covers).run(arc);
    expect(again.books, 0);
    expect(again.skippedDuplicates, 3);

    // E o resultado sai num backup que a Biblioteca restaura.
    final file = await BackupService(db, covers).exportToFile(tmp);
    expect((await BackupService.open(file.readAsBytesSync())).books, 3);
  });

  test('zip que não é do Bookmory dá erro claro', () {
    expect(() => BookmoryArchive.fromZip([1, 2, 3], tmp), throwsFormatException);
  });
}
