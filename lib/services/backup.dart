import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive_io.dart';
import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;

import '../data/app_database.dart';
import '../data/cover_store.dart';
import '../data/vocabulary_seed.dart';

/// Conteúdo de um arquivo de backup já aberto e conferido.
class BackupContent {
  final Map<String, dynamic> data;

  /// Nome do arquivo da capa → bytes.
  final Map<String, Uint8List> covers;
  const BackupContent(this.data, this.covers);

  int get books => (data['books'] as List).length;
  DateTime? get exportedAt => DateTime.tryParse(data['exportedAt'] as String? ?? '');
}

/// Backup de TODAS as tabelas e capas. Formato atual (`.zip` desde a v3; a v4 traz o diário, a v5 as classificações, a v6 a posse à parte da situação e o Gostômetro): `.zip` com
/// `biblioteca.json` + `covers/…`; os `.json` das versões 1 e 2 (capas em base64)
/// continuam sendo aceitos. A senha de bloqueio e o cronômetro em andamento não
/// entram no arquivo — e restaurar não mexe nos deste aparelho.
class BackupService {
  static const format = 'biblioteca-backup';
  static const version = 6;
  final AppDatabase db;
  final CoverStore covers;
  BackupService(this.db, this.covers);

  /// Configurações do APARELHO: não são exportadas nem alteradas ao restaurar.
  static const deviceSettings = {
    'lock_salt',
    'lock_hash',
    'lock_enabled',
    'lock_biometric',
    'lock_grace',
    'timer',
    'note_draft',
    'auto_backup',
    'auto_backup_last',
    'auto_backup_print',
    'auto_backup_downloads',
    'backup_sent_last',
  };

  Future<Map<String, Object?>> _data() => db.transaction(() async => {
        'format': format,
        'version': version,
        'exportedAt': DateTime.now().toIso8601String(),
        'books': [for (final r in await db.select(db.books).get()) r.toJson()],
        'reads': [for (final r in await db.select(db.reads).get()) r.toJson()],
        'sessions': [for (final r in await db.select(db.readingSessions).get()) r.toJson()],
        'pageMarks': [for (final r in await db.select(db.pageMarks).get()) r.toJson()],
        'loans': [for (final r in await db.select(db.loans).get()) r.toJson()],
        'notes': [for (final r in await db.select(db.notes).get()) r.toJson()],
        'tags': [for (final r in await db.select(db.tags).get()) r.toJson()],
        // Até onde o vocabulário tinha crescido quando a cópia foi feita.
        'vocabulary': 2,
        'tagCategories': [for (final r in await db.select(db.tagCategories).get()) r.toJson()],
        'bookTags': [for (final r in await db.select(db.bookTags).get()) r.toJson()],
        'collections': [for (final r in await db.select(db.collections).get()) r.toJson()],
        'collectionBooks': [for (final r in await db.select(db.collectionBooks).get()) r.toJson()],
        'bookcases': [for (final r in await db.select(db.bookcases).get()) r.toJson()],
        'shelves': [for (final r in await db.select(db.shelves).get()) r.toJson()],
        'locations': [for (final r in await db.select(db.bookLocations).get()) r.toJson()],
        'pending': [for (final r in await db.select(db.pendingLookups).get()) r.toJson()],
        'settings': [
          for (final r in await db.select(db.appSettings).get())
            if (!deviceSettings.contains(r.key)) r.toJson(),
        ],
      });

  /// Muda quando qualquer dado muda (para saber se vale fazer outra cópia).
  Future<String> fingerprint() async {
    final data = (await _data())..remove('exportedAt');
    return Isolate.run(() => sha1.convert(utf8.encode(jsonEncode(data))).toString());
  }

  /// Gera o `.zip` em [dir]. O trabalho pesado sai da thread da interface.
  Future<File> exportToFile(Directory dir, {String? name, DateTime? now}) async {
    final data = await _data();
    final files = <String, String>{};
    for (final b in data['books']! as List) {
      final c = (b as Map)['coverFile'] as String?;
      if (c == null) continue;
      final f = covers.resolve(c);
      if (await f.exists()) files[c] = f.path;
    }
    await dir.create(recursive: true);
    final stamp = (now ?? DateTime.now()).toIso8601String().substring(0, 10);
    final out = p.join(dir.path, name ?? 'biblioteca-backup-$stamp.zip');
    final tmp = '$out.parcial';
    await Isolate.run(() async {
      final json = utf8.encode(jsonEncode(data));
      final zip = ZipFileEncoder()..create(tmp);
      zip.addArchiveFile(ArchiveFile.bytes('biblioteca.json', json));
      for (final e in files.entries) {
        // imagens já são comprimidas: só guardar
        await zip.addFile(File(e.value), 'covers/${e.key}', ZipFileEncoder.store);
      }
      await zip.close();
    });
    return File(tmp).rename(out); // nunca deixa um arquivo pela metade com o nome final
  }

  /// Abre e confere o arquivo ANTES de tocar em qualquer dado. Lança
  /// [FormatException] com mensagem para o usuário.
  static Future<BackupContent> open(Uint8List bytes) => Isolate.run(() => openSync(bytes));

  static BackupContent openSync(Uint8List bytes) {
    final isZip = bytes.length > 4 && bytes[0] == 0x50 && bytes[1] == 0x4B;
    Map<String, dynamic> data;
    final cov = <String, Uint8List>{};
    try {
      if (isZip) {
        final z = ZipDecoder().decodeBytes(bytes);
        final main = z.findFile('biblioteca.json');
        if (main == null) throw const FormatException('Este arquivo não é uma cópia de segurança do Biblio.');
        data = jsonDecode(utf8.decode(main.content)) as Map<String, dynamic>;
        for (final f in z.files) {
          if (!f.isFile || !f.name.startsWith('covers/')) continue;
          final n = _safeName(f.name.substring('covers/'.length));
          if (n != null) cov[n] = f.content;
        }
      } else {
        data = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
        for (final e in ((data.remove('covers') as Map?) ?? const {}).entries) {
          final n = _safeName(e.key as String);
          if (n != null) cov[n] = base64.decode(e.value as String);
        }
      }
    } on FormatException catch (e) {
      throw FormatException(e.message.startsWith('Este arquivo') ? e.message : 'Arquivo danificado ou de outro tipo.');
    } on Object {
      throw const FormatException('Arquivo danificado ou de outro tipo.');
    }
    if (data['format'] != format || data['books'] is! List) {
      throw const FormatException('Este arquivo não é uma cópia de segurança do Biblio.');
    }
    if ((data['version'] as int? ?? 0) > version) {
      throw const FormatException('Esta cópia é de uma versão mais nova do app. Atualize o Biblio antes.');
    }
    return BackupContent(data, cov);
  }

  /// Só nomes simples: um arquivo adulterado não pode escrever fora de `covers/`.
  static String? _safeName(String n) => RegExp(r'^[A-Za-z0-9_][A-Za-z0-9_.\-]*$').hasMatch(n) ? n : null;

  /// Colunas criadas depois da v2 que não aceitam nulo.
  static const _defaults = <String, Map<String, Object?>>{
    'books': {'translators': '[]'},
    'pageMarks': {'undated': false},
    'notes': {'reviewLevel': 0},
    'tags': {'hidden': false, 'sortOrder': 0},
  };

  /// Restaura SUBSTITUINDO todos os dados (ou tudo, ou nada). As capas novas só
  /// tomam o lugar das atuais depois que o banco foi gravado.
  Future<void> restore(BackupContent b) async {
    final m = b.data;
    List<Map<String, dynamic>> l(String k) => [
          for (final r in (m[k] as List? ?? const []))
            {...?_defaults[k], ...(r as Map<String, dynamic>)},
        ];
    // Converte tudo antes: um registro inválido falha aqui, sem ter apagado nada.
    final books = l('books').map(BookRow.fromJson).toList();
    final names = {for (final k in books) ?k.coverFile};
    final rows = <TableInfo<Table, dynamic>, List<Insertable<dynamic>>>{
      db.books: books,
      db.reads: l('reads').map(ReadRow.fromJson).toList(),
      db.readingSessions: l('sessions').map(SessionRow.fromJson).toList(),
      db.pageMarks: l('pageMarks').map(PageMarkRow.fromJson).toList(),
      db.loans: l('loans').map(LoanRow.fromJson).toList(),
      db.notes: l('notes').map(NoteRow.fromJson).toList(),
      db.tagCategories: l('tagCategories').map(TagCategoryRow.fromJson).toList(),
      db.tags: l('tags').map(TagRow.fromJson).toList(),
      db.bookTags: l('bookTags').map(BookTagRow.fromJson).toList(),
      db.collections: l('collections').map(CollectionRow.fromJson).toList(),
      db.collectionBooks: l('collectionBooks').map(CollectionBookRow.fromJson).toList(),
      db.bookcases: l('bookcases').map(BookcaseRow.fromJson).toList(),
      db.shelves: l('shelves').map(ShelfRow.fromJson).toList(),
      db.bookLocations: l('locations').map(LocationRow.fromJson).toList(),
      db.pendingLookups: l('pending').map(PendingRow.fromJson).toList(),
    };
    final settings = [
      for (final r in l('settings').map(SettingRow.fromJson))
        if (!deviceSettings.contains(r.key)) r,
    ];

    final staging = Directory(p.join(covers.root.path, 'covers.restaurando'));
    if (await staging.exists()) await staging.delete(recursive: true);
    await staging.create(recursive: true);
    try {
      for (final e in b.covers.entries) {
        if (names.contains(e.key)) await File(p.join(staging.path, e.key)).writeAsBytes(e.value, flush: true);
      }
      await db.transaction(() async {
        for (final t in rows.keys.toList().reversed) {
          await db.delete(t).go();
        }
        await (db.delete(db.appSettings)..where((s) => s.key.isNotIn(deviceSettings))).go();
        await db.batch((batch) {
          for (final e in rows.entries) {
            batch.insertAll(e.key, e.value, mode: InsertMode.insertOrReplace);
          }
          batch.insertAll(db.appSettings, settings, mode: InsertMode.insertOrReplace);
        });
        // Antes da v6, "quero ler" dizia também "não tenho".
        if ((m['version'] as int? ?? 0) < 6) await db.splitPossession();
        // Cópia de antes das classificações: o vocabulário entra agora.
        if (m['tagCategories'] == null) {
          await seedVocabulary(db);
        } else if ((m['vocabulary'] as int? ?? 1) < 2) {
          await seedVocabulary(db, growing: true);
        }
      });
      await for (final f in staging.list()) {
        final to = covers.resolve(p.basename(f.path));
        await to.parent.create(recursive: true);
        await (f as File).rename(to.path);
      }
    } finally {
      if (await staging.exists()) await staging.delete(recursive: true);
    }
  }
}
