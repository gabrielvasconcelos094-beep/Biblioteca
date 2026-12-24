import 'dart:io';

import 'package:biblioteca/data/app_database.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' as raw;

/// Bancos antigos existem de verdade no aparelho do usuário: cada migração é
/// testada a partir do esquema EXATO da versão (o da v3 foi extraído do código
/// publicado na 1.7.0 e está em `fixtures/schema_v3.sql`).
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
    expect(idx, ['idx_books_isbn13', 'idx_location_slot']);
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
    // índice parcial único do ISBN continua valendo
    await expectLater(
      db.customInsert(
        "INSERT INTO books (isbn13,title,authors,metadata_status,created_at,updated_at)"
        " VALUES ('9780140328721','dup','[]','manual',1,1)",
      ),
      throwsA(anything),
    );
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
