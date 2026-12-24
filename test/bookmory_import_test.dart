// Importação do backup do Bookmory com um arquivo SINTÉTICO montado aqui
// (nenhum dado real de usuário).
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:biblioteca/domain/goals.dart';
import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/data/cover_store.dart';
import 'package:biblioteca/services/backup.dart';
import 'package:biblioteca/data/library_store.dart';
import 'package:biblioteca/domain/days.dart';
import 'package:biblioteca/domain/snapshot.dart';
import 'package:biblioteca/services/import/bookmory_reader.dart';
import 'package:biblioteca/services/import/importer.dart';
import 'package:biblioteca/services/import/incoming.dart';
import 'package:biblioteca/services/import/open_file.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:sqlite3/sqlite3.dart' as sql;

/// PNG de 100×150 (só o cabeçalho importa para a validação).
final kPng = <int>[0x89, 0x50, 0x4E, 0x47, 13, 10, 26, 10, 0, 0, 0, 13, 0x49, 0x48, 0x44, 0x52, 0, 0, 0, 100, 0, 0, 0, 150, 8, 2, 0, 0, 0];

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
     'total_page': 100.0,
     'page_log_list': [{'page': 40.0, 'created_at': 1710003600000}],
     'read_timer_list': [{'read_started_at': 1710000000000, 'elapsed_sec': 3600, 'created_at': 1710003600000}], 'created_at': 1710000000000},
  ]));
  put('books', 'b5', {
    ...book('Ouvido', '9782070360024', reads: [
      {'nth': 1, 'start': 0, 'end': 1712000000000, 'star': 4.0, 'comment': 'Boa narração.', 'status': 'DONE', 'page': 7200.0, 'page_type': 'TIME',
       'total_page': 7200.0, 'real_total_page': 150.0, 'page_log_list': [{'page': 3600.0, 'created_at': 1711900000000}], 'read_timer_list': [], 'created_at': 1711900000000},
    ]),
    'page_type': 'TIME', 'total_page': 7200.0, 'real_total_page': 150.0, 'book_type': 'audioBook', 'translators': ['Tradutora Exemplo'],
  });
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
    ..addFile(ArchiveFile('images/books/book_1.jpg', kPng.length, kPng));
  return ZipEncoder().encode(a);
}

void main() {
  late Directory tmp;
  late AppDatabase db;
  late CoverStore covers;
  late LibraryStore store;
  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('bkm');
    db = AppDatabase(NativeDatabase.memory());
    covers = CoverStore(tmp, http.Client());
    store = LibraryStore(db);
    await store.start();
  });
  tearDown(() async {
    store.dispose();
    await db.close();
    tmp.deleteSync(recursive: true);
  });

  test('converte livros, leituras, cronômetro, tags, coleção, nota, meta e capa local', () async {
    final lib = openLibraryFileSync(Uint8List.fromList(fakeBookmoryZip(tmp)), tmp) as IncomingLibrary;
    expect(lib.source, IncomingSource.bookmory);
    expect(lib.remarks, contains('Um livro tinha um código que não é ISBN: entra sem ele.'));
    final rep = await LibraryImporter(store, covers).run(lib);
    expect(rep.added, hasLength(4));
    final books = {for (final b in await db.select(db.books).get()) b.title: b};
    expect(books.keys, containsAll(['Livro Lido', 'Lendo em Inglês', 'Sem ISBN', 'Ouvido']));
    expect(books['Livro Lido']!.languageCode, 'pt');
    expect(books['Livro Lido']!.rating, 4.5);
    expect(books['Livro Lido']!.coverFile, isNotNull);
    expect(covers.resolve(books['Livro Lido']!.coverFile!).lengthSync(), kPng.length);
    expect(books['Lendo em Inglês']!.isbn13, '9780140328721'); // ISBN-10 convertido
    expect(books['Lendo em Inglês']!.languageCode, 'en'); // pelo grupo do ISBN
    expect(books['Sem ISBN']!.isbn13, isNull);
    expect(rep.coverUrls, {books['Sem ISBN']!.id: 'https://exemplo.invalid/capa.jpg'});

    final reads = {for (final r in await db.select(db.reads).get()) r.bookId: r};
    final done = reads[books['Livro Lido']!.id]!;
    expect(done.status, 'done');
    expect(done.finishedAt, DateTime.fromMillisecondsSinceEpoch(1706745600000));
    final marks = await (db.select(db.pageMarks)..where((m) => m.readId.equals(done.id))).get();
    expect(marks.map((m) => (m.fromPage, m.toPage)), [(0, 50), (50, 200)]);

    // Porcentagem vira página; a página anotada no fim do cronômetro é da sessão.
    final reading = reads[books['Lendo em Inglês']!.id]!;
    expect((reading.status, reading.currentPage), ('reading', 120));
    final session = await (db.select(db.readingSessions)..where((x) => x.readId.equals(reading.id))).getSingle();
    expect((session.seconds, session.startPage, session.endPage), (3600, 0, 120));

    // Audiolivro: segundos viram páginas; o começo desconhecido não vira data.
    final heard = books['Ouvido']!;
    expect((heard.format, heard.pageCount, heard.translators), ('audio', 150, '["Tradutora Exemplo"]'));
    final h = reads[heard.id]!;
    expect((h.currentPage, h.startedAt), (150, h.finishedAt));
    expect((await (db.select(db.pageMarks)..where((m) => m.readId.equals(h.id))).getSingle()).toPage, 75);

    // "Ficção" já existe no vocabulário: os livros entram nela, sem uma tag repetida.
    final linked = {for (final l in await db.select(db.bookTags).get()) l.tagId};
    final tag = (await db.select(db.tags).get()).singleWhere((t) => t.name == 'Ficção');
    expect((tag.code, linked.single), ('ficcao', tag.id));
    expect((await db.select(db.bookTags).get()).length, 2);
    expect((await db.select(db.collectionBooks).get()).single.bookId, books['Livro Lido']!.id);
    final notes = {for (final n in await db.select(db.notes).get()) n.kind: n};
    expect((notes['quote']!.body, notes['quote']!.liked), ('Uma frase bonita.', true));
    expect(notes['summary']!.body, 'Boa narração.');
    expect(store.setting(goalKey('books', DateTime.now().year)), '24');

    // Segunda importação: nada muda.
    final again = await LibraryImporter(store, covers).run(lib);
    expect(again.added, isEmpty);
    expect(again.completed, isEmpty);
    expect((again.reads, again.notes), (0, 0));

    // E o resultado sai num backup que a Biblioteca restaura.
    final file = await BackupService(db, covers).exportToFile(tmp);
    expect((await BackupService.open(file.readAsBytesSync())).books, 4);
  });

  test('desfazer devolve a biblioteca como estava', () async {
    final own = await db.into(db.books).insert(BooksCompanion.insert(
        title: 'Livro Lido', isbn13: const Value('9788535914849'), metadataStatus: 'manual', createdAt: DateTime(2025), updatedAt: DateTime(2025)));
    await store.addPastRead(own); // "já li", sem data
    await store.reload();
    final lib = openLibraryFileSync(Uint8List.fromList(fakeBookmoryZip(tmp)), tmp) as IncomingLibrary;
    expect(LibraryImporter.plan(store.snap, lib.books).known.values, [own]);
    final rep = await LibraryImporter(store, covers).run(lib);
    expect(rep.added, hasLength(3));
    expect(rep.completed, [own]);
    // o livro que já existia ganhou a leitura com datas, a nota e a anotação
    final s = store.snap;
    expect(s.readsOf(own).single.finishedAt, isNotNull);
    expect((s.book(own)!.rating, s.notesOf(own).length, s.book(own)!.languageCode), (4.5, 1, 'pt'));

    await rep.undo();
    await store.reload();
    expect(store.snap.books.single.id, own);
    expect(store.snap.book(own)!.rating, isNull);
    expect(isKnownDate(store.snap.readsOf(own).single.startedAt), isFalse);
    expect([...store.snap.notes, ...store.snap.freeTags, ...store.snap.collections], isEmpty);
    expect(await db.select(db.bookTags).get(), isEmpty);
    expect(store.setting(goalKey('books', DateTime.now().year)), isNull);
    expect(await db.select(db.pendingLookups).get(), isEmpty);
  });

  test('sem completar, os livros que já existem ficam como estão', () async {
    final own = await db.into(db.books).insert(BooksCompanion.insert(
        title: 'livro lido!', authors: const Value('["Autora Exemplo"]'), metadataStatus: 'manual', createdAt: DateTime(2025), updatedAt: DateTime(2025)));
    await store.reload();
    final lib = openLibraryFileSync(Uint8List.fromList(fakeBookmoryZip(tmp)), tmp) as IncomingLibrary;
    final rep = await LibraryImporter(store, covers).run(lib, complete: false);
    expect(rep.added, hasLength(3));
    expect(rep.completed, isEmpty);
    expect(store.snap.statusOf(store.snap.book(own)!), BookStatus.notStarted);
  });

  test('arquivos de outro tipo dão erro claro', () {
    Object? error(List<int> b) {
      try {
        openLibraryFileSync(Uint8List.fromList(b), tmp);
      } on FormatException catch (e) {
        return e.message;
      }
      return null;
    }

    expect(error([]), 'O arquivo está vazio.');
    expect(error([0x50, 0x4B, 1, 2, 3]), isNotNull);
    expect(error(utf8.encode('%PDF-1.7 …')), contains('CSV'));
    expect(error(utf8.encode('coluna;outra\n1;2')), contains('coluna do título'));
    expect(() => BookmoryArchive.fromZip([1, 2, 3], tmp), throwsFormatException);
  });
}
