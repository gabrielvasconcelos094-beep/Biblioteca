import 'dart:io';

import 'package:biblioteca/data/app_database.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' as raw;

/// Bancos antigos existem de verdade no aparelho do usuário: cada migração é
/// testada a partir do esquema EXATO da versão (o da v3 foi extraído do código
/// publicado na 1.7.0 e está em `fixtures/schema_v3.sql`).
/// Tira do banco de hoje o que a versão 9 acrescentou.
const _before9 = 'ALTER TABLE books DROP COLUMN digital; ALTER TABLE books DROP COLUMN digital_bought;'
    'ALTER TABLE books DROP COLUMN digital_price; ALTER TABLE books DROP COLUMN digital_at;'
    'ALTER TABLE reading_sessions DROP COLUMN mood; ALTER TABLE page_marks DROP COLUMN mood;';

/// Tira do banco de hoje o que a versão 7 acrescentou.
const _before7 = 'DELETE FROM book_tags; DELETE FROM tags; DROP TABLE tag_categories;'
    'ALTER TABLE tags DROP COLUMN code; ALTER TABLE tags DROP COLUMN category_id; ALTER TABLE tags DROP COLUMN broader_id;'
    'ALTER TABLE tags DROP COLUMN hint; ALTER TABLE tags DROP COLUMN hidden; ALTER TABLE tags DROP COLUMN sort_order;';

void main() {
  Future<Map<String, Set<String>>> columns(AppDatabase db) async => {
        for (final t in db.allTables)
          t.actualTableName: {
            for (final r in await db.customSelect('PRAGMA table_info("${t.actualTableName}")').get())
              '${r.read<String>('name')} ${r.read<String>('type')} ${r.read<int>('notnull')} ${r.readNullable<String>('dflt_value')}',
          },
      };

  Future<void> expectCurrentSchema(AppDatabase db) async {
    final fresh = AppDatabase(NativeDatabase.memory());
    expect(await columns(db), await columns(fresh), reason: 'atualizar tem de dar no mesmo esquema de instalar do zero');
    final idx = [for (final r in await db.customSelect("SELECT name FROM sqlite_master WHERE type='index' AND sql IS NOT NULL ORDER BY name").get()) r.read<String>('name')];
    expect(idx, containsAll(['idx_books_isbn13', 'idx_location_slot', 'idx_page_marks_book_id', 'idx_reads_book_id']));
    expect(idx, hasLength(12));
    await fresh.close();
  }

  File v3File(Directory dir, {bool asV2 = false}) {
    final file = File('${dir.path}/antigo.sqlite');
    final r = raw.sqlite3.open(file.path);
    r.execute(File('test/fixtures/schema_v3.sql').readAsStringSync());
    r.execute('''
INSERT INTO books (isbn13,title,authors,language_code,page_count,metadata_status,created_at,updated_at,rating)
 VALUES ('9780140328721','Matilda','["Roald Dahl"]','en',240,'complete',1700000000,1700000000,4.5);
INSERT INTO reads (book_id,status,started_at,current_page) VALUES (1,'reading',1700000000,60);
INSERT INTO reading_sessions (read_id,book_id,started_at,seconds,start_page,end_page) VALUES (1,1,1700000000,900,0,30);
INSERT INTO page_marks (read_id,book_id,at,from_page,to_page) VALUES (1,1,1700100000,30,60);
INSERT INTO notes (book_id,kind,body,page,liked,created_at) VALUES (1,'quote','frase',12,1,1700000000);
INSERT INTO bookcases (name,code) VALUES ('Sala','LF');
INSERT INTO shelves (bookcase_id,label) VALUES (1,'B2');
INSERT INTO book_locations (book_id,shelf_id,position) VALUES (1,1,1);
INSERT INTO app_settings VALUES ('goal_books_2027','30');
''');
    if (asV2) r.execute('DROP TABLE page_marks; PRAGMA user_version = 2;');
    r.dispose();
    return file;
  }

  test('migração v4→hoje: o banco da 1.8.0, com os campos novos vazios', () async {
    final dir = Directory.systemTemp.createTempSync('bib_mig5');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = v3File(dir);
    // Sobe até hoje e volta ao que a 1.8.0 deixava no aparelho.
    final up = AppDatabase(NativeDatabase(file));
    await up.select(up.books).get();
    await up.close();
    raw.sqlite3.open(file.path)
      ..execute(_before9)
      ..execute(_before7)
      ..execute('ALTER TABLE books DROP COLUMN origin_country; ALTER TABLE books DROP COLUMN original_year;'
          'ALTER TABLE reads DROP COLUMN year_only;'
          'ALTER TABLE reading_sessions DROP COLUMN percent; ALTER TABLE reading_sessions DROP COLUMN comment;'
          'ALTER TABLE page_marks DROP COLUMN percent; ALTER TABLE page_marks DROP COLUMN comment; PRAGMA user_version = 4;')
      ..dispose();
    final db = AppDatabase(NativeDatabase(file));
    addTearDown(db.close);
    final b = (await db.select(db.books).get()).single;
    expect((b.title, b.rating, b.originCountry, b.originalYear), ('Matilda', 4.5, null, null));
    expect((await db.select(db.reads).get()).single.yearOnly, isFalse);
    await expectCurrentSchema(db);
  });

  test('migração v6→v7: chega o vocabulário, e as tags que já existiam continuam nos seus livros', () async {
    final dir = Directory.systemTemp.createTempSync('bib_mig7');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = v3File(dir);
    final up = AppDatabase(NativeDatabase(file));
    await up.select(up.books).get();
    await up.close();
    raw.sqlite3.open(file.path)
      ..execute(_before9)
      ..execute(_before7)
      ..execute('''
INSERT INTO books (id,title,authors,metadata_status,created_at,updated_at) VALUES (2,'Outro','["B"]','manual',1700000000,1700000000);
INSERT INTO tags (id,name) VALUES (1,'infancia'),(2,'Infância'),(3,'clube'),(4,'Pretendo reler');
INSERT INTO book_tags (book_id,tag_id) VALUES (1,1),(1,3),(2,2),(2,1),(1,4);
PRAGMA user_version = 6;''')
      ..dispose();
    final db = AppDatabase(NativeDatabase(file));
    addTearDown(db.close);
    final tags = await db.select(db.tags).get();
    final kid = tags.singleWhere((t) => t.name == 'Infância');
    expect((kid.code, kid.categoryId != null), ('infancia', true));
    expect(tags.where((t) => t.categoryId == null).map((t) => t.name).toSet(), {'clube', 'Pretendo reler'});
    expect({for (final l in await db.select(db.bookTags).get()) (l.bookId, l.tagId)}, {(1, kid.id), (2, kid.id), (1, 3), (1, 4)});
    await expectCurrentSchema(db);
  });

  test('migração v7→v8: o vocabulário cresce, e o que foi excluído não volta', () async {
    final dir = Directory.systemTemp.createTempSync('bib_mig8');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = v3File(dir);
    final up = AppDatabase(NativeDatabase(file));
    final all = (await up.select(up.tags).get()).length;
    await up.close();
    raw.sqlite3.open(file.path)
      ..execute(_before9)
      ..execute("DELETE FROM tags WHERE code IN ('solarpunk','negritude','soneto'); PRAGMA user_version = 7;")
      ..dispose();
    final db = AppDatabase(NativeDatabase(file));
    addTearDown(db.close);
    final codes = {for (final t in await db.select(db.tags).get()) t.code};
    expect(codes, containsAll(['solarpunk', 'negritude']));
    expect(codes, isNot(contains('soneto')));
    expect(codes.length, all - 1);
    await expectCurrentSchema(db);
  });

  test('migração v8→v9: a posse sai de “quero ler” e o digital ganha o seu lugar; nada mais muda', () async {
    final dir = Directory.systemTemp.createTempSync('bib_mig9');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = v3File(dir);
    final up = AppDatabase(NativeDatabase(file));
    await up.select(up.books).get();
    await up.close();
    String book(int id, String title, {String have = 'owned', int wish = 0, String? format, double? price, int? at}) =>
        "INSERT INTO books (id,title,authors,metadata_status,created_at,updated_at,acquisition,wishlist,format,price,acquired_at) "
        "VALUES ($id,'$title','[]','manual',1700000000,1700000000,'$have',$wish,${format == null ? 'NULL' : "'$format'"},${price ?? 'NULL'},${at ?? 'NULL'});";
    raw.sqlite3.open(file.path)
      ..execute(_before9)
      ..execute([
        book(2, 'Desejado', wish: 1),
        book(3, 'Desejado, com lugar', wish: 1),
        book(4, 'Desejado, emprestado', wish: 1, have: 'borrowed'),
        book(5, 'Digital comprado', have: 'purchased', format: 'ebook', price: 19.9, at: 1700000500),
        book(6, 'Digital com lugar na estante', format: 'ebook'),
        book(7, 'Digital de biblioteca', have: 'borrowed', format: 'ebook'),
        book(8, 'Impresso comprado', have: 'purchased', format: 'print', price: 50),
        book(9, 'Digital só desejado', wish: 1, format: 'ebook'),
        "INSERT INTO book_locations (book_id,shelf_id,position) VALUES (3,1,2),(6,1,3);",
        "INSERT INTO reads (book_id,status,started_at,finished_at,current_page) VALUES (5,'done',1700000000,1700900000,0);",
        "UPDATE reading_sessions SET comment = 'Bom começo.', percent = 12;",
        'PRAGMA user_version = 8;',
      ].join('\n'))
      ..dispose();
    final db = AppDatabase(NativeDatabase(file));
    addTearDown(db.close);
    final l = {for (final b in await db.select(db.books).get()) b.id: b};
    expect({for (final b in l.values) b.id: (b.acquisition, b.digital, b.wishlist)}, {
      1: ('owned', null, false),
      2: ('none', null, true),
      3: ('owned', null, true),
      4: ('borrowed', null, true),
      5: ('none', 'other', false),
      6: ('owned', 'other', false),
      7: ('borrowed', null, false),
      8: ('purchased', null, false),
      9: ('none', null, true),
    });
    expect((l[5]!.price, l[5]!.digitalPrice, l[5]!.digitalBought, l[5]!.acquiredAt, l[5]!.digitalAt),
        (null, 19.9, true, null, DateTime.fromMillisecondsSinceEpoch(1700000500 * 1000)));
    expect((l[8]!.price, l[8]!.digitalPrice, l[1]!.rating), (50, null, 4.5));
    expect(await db.select(db.reads).get(), hasLength(2));
    expect(await db.select(db.bookLocations).get(), hasLength(3));
    final x = (await db.select(db.readingSessions).get()).single;
    expect((x.comment, x.percent, x.mood, x.endPage), ('Bom começo.', 12, null, 30));
    expect((await db.select(db.pageMarks).get()).single.mood, isNull);
    await expectCurrentSchema(db);
  });

  test('migração v9→v10: o começo desconhecido ganha a sua marca; datas, registros e o resto não mudam', () async {
    final dir = Directory.systemTemp.createTempSync('bib_mig10');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = v3File(dir);
    final up = AppDatabase(NativeDatabase(file));
    await up.select(up.books).get();
    await up.close();
    const reads = "INSERT INTO reads (id,book_id,status,started_at,finished_at,current_page,year_only) VALUES "
        "(11,1,'done',1600000000,1600500000,240,0)," // as duas datas
        "(12,1,'done',1610000000,1610000000,240,0)," // só o fim, como a v9 o guardava
        "(13,1,'done',-2208988800,NULL,240,0)," // nenhuma
        "(14,1,'done',1620000000,NULL,240,0);"; // só o começo
    raw.sqlite3.open(file.path)
      ..execute(reads)
      ..execute('ALTER TABLE reads DROP COLUMN start_known; PRAGMA user_version = 9;')
      ..dispose();
    Map<String, List<Map<String, Object?>>> dump() {
      final d = raw.sqlite3.open(file.path);
      final out = {
        for (final t in ['books', 'reads', 'reading_sessions', 'page_marks', 'notes', 'tags', 'book_locations', 'app_settings'])
          t: [for (final r in d.select('SELECT * FROM $t ORDER BY 1, 2')) {...r}..remove('start_known')],
      };
      d.dispose();
      return out;
    }

    final before = dump();
    final db = AppDatabase(NativeDatabase(file));
    addTearDown(db.close);
    expect({for (final r in await db.select(db.reads).get()) r.id: r.startKnown}, {1: true, 11: true, 12: false, 13: false, 14: true});
    await expectCurrentSchema(db);
    expect(dump(), before);
  });

  test('migração v10→v11: os livros guardam a ordem em que entraram, e a coleção Favoritos vira a do coração', () async {
    final dir = Directory.systemTemp.createTempSync('bib_mig11');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = v3File(dir);
    final up = AppDatabase(NativeDatabase(file));
    await up.select(up.books).get();
    await up.close();
    raw.sqlite3.open(file.path)
      ..execute('ALTER TABLE collections DROP COLUMN kind; ALTER TABLE collections DROP COLUMN ranked;'
          'ALTER TABLE collection_books DROP COLUMN position; PRAGMA user_version = 10;')
      ..execute("INSERT INTO books (id,title,metadata_status,created_at,updated_at) VALUES (21,'B','manual',1,1),(22,'C','manual',1,1);"
          "INSERT INTO collections (id,name,created_at) VALUES (31,'Clube',5),(32,'Meus favoritos',6),(33,'Favoritos',7);"
          'INSERT INTO collection_books (collection_id,book_id) VALUES (31,22),(31,1),(32,21),(31,21);')
      ..dispose();
    final db = AppDatabase(NativeDatabase(file));
    addTearDown(db.close);
    final cols = {for (final c in await db.select(db.collections).get()) if (c.id > 30) c.id: (c.name, c.kind, c.ranked)};
    expect(cols, {31: ('Clube', null, false), 32: ('Meus favoritos', 'favorites', false), 33: ('Favoritos', null, false)});
    expect({for (final r in await db.select(db.collectionBooks).get()) if (r.collectionId > 30) (r.collectionId, r.bookId): r.position},
        {(31, 22): 0, (31, 1): 1, (31, 21): 2, (32, 21): 0});
    await expectCurrentSchema(db);
  });

  test('migração v11→v12: nasce a tabela do Skoob, vazia, e nenhuma linha das outras muda', () async {
    final dir = Directory.systemTemp.createTempSync('bib_mig12');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = v3File(dir);
    final up = AppDatabase(NativeDatabase(file));
    await up.select(up.books).get();
    await up.close();
    raw.sqlite3.open(file.path)
      ..execute('DROP TABLE skoob_entries; PRAGMA user_version = 11;')
      ..dispose();
    Map<String, String> dump() {
      final r = raw.sqlite3.open(file.path);
      final out = {
        for (final t in r.select("SELECT name FROM sqlite_master WHERE type='table' AND name NOT IN ('skoob_entries','sqlite_sequence')"))
          t['name'] as String: '${r.select('SELECT * FROM "${t['name']}"').rows}',
      };
      r.dispose();
      return out;
    }

    final before = dump();
    expect(before.length, greaterThan(15));
    final db = AppDatabase(NativeDatabase(file));
    addTearDown(db.close);
    expect(await db.select(db.skoobEntries).get(), isEmpty);
    await expectCurrentSchema(db);
    expect(dump(), before);
  });

  test('migração v12→v13: cada leitura terminada fica com a nota que mostrava, e nada mais muda', () async {
    final dir = Directory.systemTemp.createTempSync('bib_mig');
    final file = File('${dir.path}/v12.sqlite');
    final db0 = AppDatabase(NativeDatabase(file));
    Future<int> put(String title, double? rating) =>
        db0.into(db0.books).insert(BooksCompanion.insert(title: title, metadataStatus: 'manual', createdAt: DateTime(2026), updatedAt: DateTime(2026), rating: Value(rating)));
    final twice = await put('Lido e depois largado', 5), dropped = await put('Só largado', 2), bare = await put('Sem leitura', 4), none = await put('Sem nota', null);
    Future<void> read(int book, String status, int year) => db0.into(db0.reads).insert(ReadsCompanion.insert(
        bookId: book, status: status, startedAt: DateTime(year, 3), finishedAt: Value(status == 'reading' ? null : DateTime(year, 4)), currentPage: const Value(10)));
    await read(twice, 'done', 2020);
    await read(twice, 'gaveUp', 2024);
    await read(dropped, 'gaveUp', 2023);
    await read(none, 'done', 2022);
    final bc = await db0.into(db0.bookcases).insert(BookcasesCompanion.insert(name: 'Sala', code: 'LF'));
    final sh = await db0.into(db0.shelves).insert(ShelvesCompanion.insert(bookcaseId: bc, label: 'B2'));
    await db0.into(db0.bookLocations).insert(BookLocationsCompanion.insert(bookId: Value(twice), shelfId: sh, position: 1));
    await db0.close();
    raw.sqlite3.open(file.path)
      ..execute('ALTER TABLE books DROP COLUMN spine_color; ALTER TABLE reads DROP COLUMN rating; ALTER TABLE reads DROP COLUMN medium;'
          'ALTER TABLE reading_sessions DROP COLUMN quote; ALTER TABLE page_marks DROP COLUMN quote; ALTER TABLE book_locations DROP COLUMN pose;'
          'PRAGMA user_version = 12;')
      ..dispose();

    final db = AppDatabase(NativeDatabase(file));
    await expectCurrentSchema(db);
    final reads = await db.select(db.reads).get();
    expect([for (final r in reads) (r.bookId, r.status, r.rating, r.medium)],
        [(twice, 'done', 5.0, null), (twice, 'gaveUp', null, null), (dropped, 'gaveUp', 2.0, null), (none, 'done', null, null)]);
    final books = {for (final b in await db.select(db.books).get()) b.id: b.rating};
    expect(books, {twice: 5.0, dropped: 2.0, bare: 4.0, none: null});
    final loc = await db.select(db.bookLocations).getSingle();
    expect((loc.bookId, loc.position, loc.pose), (twice, 1, null), reason: 'todos continuam em pé');
    await db.close();
    dir.deleteSync(recursive: true);
  });

  test('migração v13→v14: nasce a edição, em branco, e nenhum livro muda', () async {
    final dir = Directory.systemTemp.createTempSync('bib_mig14');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = v3File(dir);
    final up = AppDatabase(NativeDatabase(file));
    final before = await up.select(up.books).get();
    expect(before, isNotEmpty);
    await up.close();
    raw.sqlite3.open(file.path)
      ..execute('ALTER TABLE books DROP COLUMN edition; PRAGMA user_version = 13;')
      ..dispose();
    final db = AppDatabase(NativeDatabase(file));
    addTearDown(db.close);
    expect(await db.select(db.books).get(), before);
    await expectCurrentSchema(db);
  });

  test('migração v5→v6: marcas e sessões da 1.11 viram o diário, sem perder nada', () async {
    final dir = Directory.systemTemp.createTempSync('bib_mig6');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = v3File(dir);
    final up = AppDatabase(NativeDatabase(file));
    await up.select(up.books).get();
    await up.close();
    // O que a 1.11.1 deixa no aparelho: sem os campos do diário, e a leitura de
    // cada marca obrigatória.
    raw.sqlite3.open(file.path)
      ..execute(_before9)
      ..execute(_before7)
      ..execute('''
ALTER TABLE reading_sessions DROP COLUMN percent; ALTER TABLE reading_sessions DROP COLUMN comment;
DROP TABLE page_marks;
CREATE TABLE page_marks (id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT, read_id INTEGER NOT NULL REFERENCES reads (id) ON DELETE CASCADE,
  book_id INTEGER NOT NULL REFERENCES books (id) ON DELETE CASCADE, "at" INTEGER NOT NULL, from_page INTEGER NOT NULL, to_page INTEGER NOT NULL,
  undated INTEGER NOT NULL DEFAULT 0 CHECK (undated IN (0, 1)));
INSERT INTO page_marks (id,read_id,book_id,"at",from_page,to_page,undated) VALUES (7,1,1,1700100000,30,60,0),(9,1,1,1700200000,60,90,1);
PRAGMA user_version = 5;''')
      ..dispose();
    final db = AppDatabase(NativeDatabase(file));
    addTearDown(db.close);
    final marks = await db.select(db.pageMarks).get();
    expect([for (final m in marks) (m.id, m.readId, m.fromPage, m.toPage, m.undated, m.percent, m.comment)], [
      (7, 1, 30, 60, false, null, null),
      (9, 1, 60, 90, true, null, null),
    ]);
    expect((await db.select(db.readingSessions).get()).single.endPage, 30);
    expect((await db.select(db.books).get()).single.title, 'Matilda');
    await expectCurrentSchema(db);
    // Apagada a leitura, a marca fica (é o diário que decide o que guardar).
    await (db.delete(db.reads)..where((r) => r.id.equals(1))).go();
    expect([for (final m in await db.select(db.pageMarks).get()) m.readId], [null, null]);
  });

  for (final v in [3, 2]) {
    test('migração v$v→hoje mantém tudo e chega ao esquema atual', () async {
      final dir = Directory.systemTemp.createTempSync('bib_mig4');
      addTearDown(() => dir.deleteSync(recursive: true));
      final db = AppDatabase(NativeDatabase(v3File(dir, asV2: v == 2)));
      addTearDown(db.close);
      final b = (await db.select(db.books).get()).single;
      expect((b.title, b.rating, b.pageCount, b.format, b.translators), ('Matilda', 4.5, 240, null, '[]'));
      expect((await db.select(db.reads).get()).single.currentPage, 60);
      expect((await db.select(db.readingSessions).get()).single.endPage, 30);
      final n = (await db.select(db.notes).get()).single;
      expect((n.body, n.liked, n.reviewLevel, n.nextReviewAt), ('frase', true, 0, null));
      expect((await db.select(db.bookLocations).get()).single.position, 1);
      expect((await db.select(db.appSettings).get()).single.value, '30');
      final marks = await db.select(db.pageMarks).get();
      expect(marks, hasLength(v == 3 ? 1 : 0));
      if (v == 3) expect(marks.single.undated, isFalse);
      await db.into(db.loans).insert(LoansCompanion.insert(bookId: 1, person: 'Ana', lentAt: DateTime(2026)));
      await expectCurrentSchema(db);
    });
  }

  test('migração v1→hoje preserva os livros e cria as tabelas novas', () async {
    final dir = Directory.systemTemp.createTempSync('bib_mig');
    final file = File('${dir.path}/v1.sqlite');
    final v1 = raw.sqlite3.open(file.path);
    v1.execute('''
CREATE TABLE books (
  id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
  isbn13 TEXT NULL, title TEXT NOT NULL, subtitle TEXT NULL,
  authors TEXT NOT NULL DEFAULT '[]', publisher TEXT NULL,
  published_year INTEGER NULL, page_count INTEGER NULL,
  language_code TEXT NULL, description TEXT NULL, cover_file TEXT NULL,
  metadata_status TEXT NOT NULL, user_edited_fields TEXT NOT NULL DEFAULT '[]',
  created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL);
CREATE TABLE metadata_cache (isbn13 TEXT NOT NULL, provider_id TEXT NOT NULL,
  payload TEXT NOT NULL, fetched_at INTEGER NOT NULL, PRIMARY KEY (isbn13, provider_id));
CREATE TABLE pending_lookups (isbn13 TEXT NOT NULL PRIMARY KEY,
  attempts INTEGER NOT NULL DEFAULT 0, last_error TEXT NULL, next_try_at INTEGER NOT NULL);
CREATE UNIQUE INDEX idx_books_isbn13 ON books(isbn13) WHERE isbn13 IS NOT NULL;
INSERT INTO books (isbn13,title,authors,language_code,metadata_status,created_at,updated_at)
 VALUES ('9780140328721','Matilda','["Roald Dahl"]','en','complete',1700000000,1700000000),
        (NULL,'Sem ISBN','[]',NULL,'manual',1700000001,1700000001);
INSERT INTO pending_lookups VALUES ('9780743273565',2,'net',1700000000);
PRAGMA user_version = 1;
''');
    v1.dispose();

    final db = AppDatabase(NativeDatabase(file));
    final books = await db.select(db.books).get();
    await expectCurrentSchema(db);
    expect(books.map((b) => b.title), containsAll(['Matilda', 'Sem ISBN']));
    expect(books.first.wishlist, isFalse);
    expect(books.first.acquisition, 'owned');
    expect(books.first.rating, isNull);
    expect(await db.select(db.pendingLookups).get(), hasLength(1));
    // tabelas novas utilizáveis
    final id = books.first.id;
    await db.into(db.reads).insert(ReadsCompanion.insert(
        bookId: id, status: 'reading', startedAt: DateTime(2026, 1, 1)));
    expect(await db.select(db.reads).get(), hasLength(1));
    // desde a v15 cabem dois exemplares com o mesmo ISBN
    await db.customInsert(
      "INSERT INTO books (isbn13,title,authors,metadata_status,created_at,updated_at)"
      " VALUES ('9780140328721','dup','[]','manual',1,1)",
    );
    expect((await db.select(db.books).get()).where((b) => b.isbn13 == '9780140328721'), hasLength(2));
    // índice único de posição
    final bc = await db.into(db.bookcases).insert(BookcasesCompanion.insert(name: 'Sala', code: 'LF'));
    final sh = await db.into(db.shelves).insert(ShelvesCompanion.insert(bookcaseId: bc, label: 'B2'));
    await db.into(db.bookLocations).insert(BookLocationsCompanion.insert(bookId: Value(id), shelfId: sh, position: 7));
    await expectLater(
      db.into(db.bookLocations).insert(BookLocationsCompanion.insert(bookId: Value(books.last.id), shelfId: sh, position: 7)),
      throwsA(anything),
    );
    await db.close();
    dir.deleteSync(recursive: true);
  });
}
