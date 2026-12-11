import 'dart:io';

import 'package:biblioteca/data/app_database.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' as raw;

/// O APK v1 já está instalado no aparelho do usuário: a migração 1→2 é real.
/// Cria um banco com o esquema EXATO da v1, insere livros e abre com a v2.
void main() {
  test('migração v1→v2 preserva os livros e cria as tabelas novas', () async {
    final dir = Directory.systemTemp.createTempSync('bib_mig');
    final file = File('${dir.path}/v1.sqlite');
    final v1 = raw.sqlite3.open(file.path);
    v1.execute('''
CREATE TABLE books (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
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
