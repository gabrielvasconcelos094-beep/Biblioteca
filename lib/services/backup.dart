import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;

import '../data/app_database.dart';
import '../data/cover_store.dart';
import '../domain/snapshot.dart';

/// Backup local em JSON (todas as tabelas + capas em base64). Não inclui a
/// senha de bloqueio nem o cronômetro em andamento.
class BackupService {
  static const format = 'biblioteca-backup';
  static const version = 2;
  final AppDatabase db;
  final CoverStore covers;
  BackupService(this.db, this.covers);

  static const _skipSettings = {'lock_salt', 'lock_hash', 'lock_enabled', 'lock_biometric', 'timer'};

  Future<String> export() async {
    final books = await db.select(db.books).get();
    final cov = <String, String>{};
    for (final b in books) {
      if (b.coverFile == null) continue;
      final f = covers.resolve(b.coverFile!);
      if (await f.exists()) cov[b.coverFile!] = base64.encode(await f.readAsBytes());
    }
    final data = {
      'format': format,
      'version': version,
      'exportedAt': DateTime.now().toIso8601String(),
      'books': [for (final r in books) r.toJson()],
      'reads': [for (final r in await db.select(db.reads).get()) r.toJson()],
      'sessions': [for (final r in await db.select(db.readingSessions).get()) r.toJson()],
      'pageMarks': [for (final r in await db.select(db.pageMarks).get()) r.toJson()],
      'notes': [for (final r in await db.select(db.notes).get()) r.toJson()],
      'tags': [for (final r in await db.select(db.tags).get()) r.toJson()],
      'bookTags': [for (final r in await db.select(db.bookTags).get()) r.toJson()],
      'collections': [for (final r in await db.select(db.collections).get()) r.toJson()],
      'collectionBooks': [for (final r in await db.select(db.collectionBooks).get()) r.toJson()],
      'bookcases': [for (final r in await db.select(db.bookcases).get()) r.toJson()],
      'shelves': [for (final r in await db.select(db.shelves).get()) r.toJson()],
      'locations': [for (final r in await db.select(db.bookLocations).get()) r.toJson()],
      'pending': [for (final r in await db.select(db.pendingLookups).get()) r.toJson()],
      'settings': [
        for (final r in await db.select(db.appSettings).get())
          if (!_skipSettings.contains(r.key)) r.toJson(),
      ],
      'covers': cov,
    };
    return jsonEncode(data);
  }

  Future<File> exportToFile(Directory dir) async {
    final stamp = DateTime.now().toIso8601String().substring(0, 10);
    final f = File(p.join(dir.path, 'biblioteca-backup-$stamp.json'));
    await f.writeAsString(await export(), flush: true);
    return f;
  }

  /// Valida o arquivo ANTES de tocar no banco; devolve contagem de livros.
  static int validate(String json) {
    final m = jsonDecode(json);
    if (m is! Map || m['format'] != format) throw const FormatException('Este arquivo não é um backup da Biblioteca.');
    if ((m['version'] as int? ?? 0) > version) throw const FormatException('Backup de uma versão mais nova do app.');
    return (m['books'] as List).length;
  }

  /// Restaura SUBSTITUINDO todos os dados (transação única: ou tudo, ou nada).
  Future<void> restore(String json) async {
    validate(json);
    final m = jsonDecode(json) as Map<String, dynamic>;
    List<Map<String, dynamic>> l(String k) => (m[k] as List? ?? const []).cast<Map<String, dynamic>>();
    await db.transaction(() async {
      for (final t in <TableInfo<Table, dynamic>>[db.bookLocations, db.shelves, db.bookcases, db.collectionBooks, db.collections, db.bookTags, db.tags, db.notes, db.pageMarks, db.readingSessions, db.reads, db.pendingLookups, db.books]) {
        await db.delete(t).go();
      }
      await db.delete(db.appSettings).go();
      Future<void> ins<T extends Table, D>(TableInfo<T, D> t, List<Map<String, dynamic>> rows, D Function(Map<String, dynamic>) from) async {
        for (final r in rows) {
          await db.into(t).insert(from(r) as Insertable<D>, mode: InsertMode.insertOrReplace);
        }
      }

      await ins(db.books, l('books'), BookRow.fromJson);
      await ins(db.reads, l('reads'), ReadRow.fromJson);
      await ins(db.readingSessions, l('sessions'), SessionRow.fromJson);
      await ins(db.pageMarks, l('pageMarks'), PageMarkRow.fromJson);
      await ins(db.notes, l('notes'), NoteRow.fromJson);
      await ins(db.tags, l('tags'), TagRow.fromJson);
      await ins(db.bookTags, l('bookTags'), BookTagRow.fromJson);
      await ins(db.collections, l('collections'), CollectionRow.fromJson);
      await ins(db.collectionBooks, l('collectionBooks'), CollectionBookRow.fromJson);
      await ins(db.bookcases, l('bookcases'), BookcaseRow.fromJson);
      await ins(db.shelves, l('shelves'), ShelfRow.fromJson);
      await ins(db.bookLocations, l('locations'), LocationRow.fromJson);
      await ins(db.pendingLookups, l('pending'), PendingRow.fromJson);
      await ins(db.appSettings, l('settings'), SettingRow.fromJson);
    });
    final cov = (m['covers'] as Map? ?? const {}).cast<String, String>();
    for (final e in cov.entries) {
      final f = covers.resolve(e.key);
      await f.parent.create(recursive: true);
      await f.writeAsBytes(base64.decode(e.value), flush: true);
    }
  }
}

/// CSV (UTF-8, separador vírgula, campos entre aspas quando preciso).
class CsvService {
  static const header = ['titulo', 'autores', 'isbn13', 'idioma', 'paginas', 'editora', 'ano', 'status', 'nota', 'inicio', 'fim', 'localizacao', 'serie', 'tags'];

  static String _q(String? v) {
    final s = v ?? '';
    return (s.contains(',') || s.contains('"') || s.contains('\n')) ? '"${s.replaceAll('"', '""')}"' : s;
  }

  static String export(Snapshot s) {
    final b = StringBuffer('${header.join(',')}\n');
    String d(DateTime? x) => x == null ? '' : x.toIso8601String().substring(0, 10);
    for (final k in s.books) {
      final r = s.latestRead(k.id);
      final authors = (jsonDecode(k.authors) as List).cast<String>().join('; ');
      b.writeln([
        k.title, authors, k.isbn13, k.languageCode, k.pageCount?.toString(), k.publisher, k.publishedYear?.toString(),
        s.statusOf(k).name, k.rating?.toString(), d(r?.startedAt), d(r?.finishedAt), s.locationCode(k.id),
        k.seriesName, s.tagNamesOf(k.id).join('; '),
      ].map((e) => _q(e?.toString())).join(','));
    }
    return b.toString();
  }

  /// Parser de CSV com aspas (RFC 4180 simplificado).
  static List<List<String>> parse(String text) {
    final rows = <List<String>>[];
    var row = <String>[];
    final cur = StringBuffer();
    var inQ = false;
    for (var i = 0; i < text.length; i++) {
      final c = text[i];
      if (inQ) {
        if (c == '"') {
          if (i + 1 < text.length && text[i + 1] == '"') {
            cur.write('"');
            i++;
          } else {
            inQ = false;
          }
        } else {
          cur.write(c);
        }
      } else if (c == '"') {
        inQ = true;
      } else if (c == ',') {
        row.add(cur.toString());
        cur.clear();
      } else if (c == '\n' || c == '\r') {
        if (c == '\r' && i + 1 < text.length && text[i + 1] == '\n') i++;
        row.add(cur.toString());
        cur.clear();
        if (row.any((e) => e.isNotEmpty)) rows.add(row);
        row = <String>[];
      } else {
        cur.write(c);
      }
    }
    row.add(cur.toString());
    if (row.any((e) => e.isNotEmpty)) rows.add(row);
    return rows;
  }
}
