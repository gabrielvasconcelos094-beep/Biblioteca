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

/// Backup de TODAS as tabelas e capas. Formato atual (`.zip` desde a v3; a v4 traz o diário, a v5 as classificações, a v6 a posse à parte da situação e o Gostômetro, a v7 o começo de cada leitura à parte, a v8 os favoritos e a ordem das coleções, a v9 o histórico do Skoob, a v10 a nota e o exemplar de cada leitura, a citação dos comentários, a cor da lombada e o livro deitado): `.zip` com
/// `biblioteca.json` + `covers/…`; os `.json` das versões 1 e 2 (capas em base64)
/// continuam sendo aceitos. A senha de bloqueio e o cronômetro em andamento não
/// entram no arquivo — e restaurar não mexe nos deste aparelho.
class BackupService {
  static const format = 'biblioteca-backup';
  static const version = 10;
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
    'dev_mode',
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
        'skoob': [for (final r in await db.select(db.skoobEntries).get()) r.toJson()],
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
      // Confere o que ficou no disco antes de dar a cópia por feita: é por causa dela
      // que as mais antigas vão ser apagadas.
      final input = InputFileStream(tmp);
      try {
        final z = ZipDecoder().decodeStream(input, verify: true);
        final main = z.findFile('biblioteca.json')?.content;
        final missing = files.keys.where((k) => z.findFile('covers/$k') == null);
        if (main == null || sha1.convert(main) != sha1.convert(json) || missing.isNotEmpty) {
          throw const FileSystemException('A cópia de segurança saiu incompleta.');
        }
      } finally {
        await input.close();
      }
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
    'reads': {'yearOnly': false, 'startKnown': true},
    'pageMarks': {'undated': false},
    'notes': {'reviewLevel': 0},
    'skoob': {'position': 0, 'partial': false},
    'tags': {'hidden': false, 'sortOrder': 0},
    'collections': {'ranked': false},
    'collectionBooks': {'position': 0},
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
    // Dois livros com o mesmo ISBN não cabem no banco: o segundo entra sem ele, em
    // vez de tomar o lugar do primeiro.
    final isbns = <String>{};
    final books = [
      for (final k in l('books').map(BookRow.fromJson))
        k.isbn13 == null || isbns.add(k.isbn13!) ? k : k.copyWith(isbn13: const Value(null)),
    ];
    // Registro solto (de um livro que o arquivo não tem) não impede o resto de voltar.
    final bookIds = {for (final k in books) k.id};
    final reads = l('reads').map(ReadRow.fromJson).where((r) => bookIds.contains(r.bookId)).toList();
    final readIds = {for (final r in reads) r.id};
    final names = {for (final k in books) ?k.coverFile};
    final tags = l('tags').map(TagRow.fromJson).toList(), collections = l('collections').map(CollectionRow.fromJson).toList();
    final shelves = l('shelves').map(ShelfRow.fromJson).toList();
    final tagIds = {for (final t in tags) t.id}, collectionIds = {for (final c in collections) c.id}, shelfIds = {for (final x in shelves) x.id};
    final rows = <TableInfo<Table, dynamic>, List<Insertable<dynamic>>>{
      db.books: books,
      db.reads: reads,
      db.readingSessions: l('sessions').map(SessionRow.fromJson).where((r) => readIds.contains(r.readId) && bookIds.contains(r.bookId)).toList(),
      db.pageMarks: [
        for (final r in l('pageMarks').map(PageMarkRow.fromJson))
          if (bookIds.contains(r.bookId)) r.readId == null || readIds.contains(r.readId) ? r : r.copyWith(readId: const Value(null)),
      ],
      db.loans: l('loans').map(LoanRow.fromJson).where((r) => bookIds.contains(r.bookId)).toList(),
      db.notes: l('notes').map(NoteRow.fromJson).where((r) => bookIds.contains(r.bookId)).toList(),
      db.skoobEntries: l('skoob').map(SkoobRow.fromJson).where((r) => bookIds.contains(r.bookId)).toList(),
      db.tagCategories: l('tagCategories').map(TagCategoryRow.fromJson).toList(),
      db.tags: tags,
      db.bookTags: l('bookTags').map(BookTagRow.fromJson).where((r) => bookIds.contains(r.bookId) && tagIds.contains(r.tagId)).toList(),
      db.collections: collections,
      db.collectionBooks: l('collectionBooks')
          .map(CollectionBookRow.fromJson)
          .where((r) => bookIds.contains(r.bookId) && collectionIds.contains(r.collectionId))
          .toList(),
      db.bookcases: l('bookcases').map(BookcaseRow.fromJson).toList(),
      db.shelves: shelves,
      db.bookLocations: l('locations').map(LocationRow.fromJson).where((r) => bookIds.contains(r.bookId) && shelfIds.contains(r.shelfId)).toList(),
      db.pendingLookups: l('pending').map(PendingRow.fromJson).toList(),
    };
    final settings = [
      for (final r in l('settings').map(SettingRow.fromJson))
        if (!deviceSettings.contains(r.key)) r,
    ];

    final staging = _staging;
    await finishRestore(); // a de uma restauração anterior, se ficou alguma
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
        // Nada pode ter sumido no caminho: se faltar uma linha, volta tudo atrás.
        for (final t in <TableInfo<Table, dynamic>>[db.books, db.reads, db.readingSessions, db.pageMarks, db.loans, db.notes, db.skoobEntries]) {
          final n = (await db.customSelect('SELECT COUNT(*) AS n FROM "${t.actualTableName}"').getSingle()).read<int>('n');
          if (n != rows[t]!.length) throw FormatException('A cópia tem registros repetidos em ${t.actualTableName}.');
        }
        // Antes da v6, "quero ler" dizia também "não tenho".
        if ((m['version'] as int? ?? 0) < 6) await db.splitPossession();
        if ((m['version'] as int? ?? 0) < 7) await db.markUnknownStarts();
        if ((m['version'] as int? ?? 0) < 8) await db.orderCollections();
        if ((m['version'] as int? ?? 0) < 10) await db.rateReads();
        // Cópia de antes das classificações: o vocabulário entra agora.
        if (m['tagCategories'] == null) {
          await seedVocabulary(db);
        } else if ((m['vocabulary'] as int? ?? 1) < 2) {
          await seedVocabulary(db, growing: true);
        }
      });
    } on Object {
      if (await staging.exists()) await staging.delete(recursive: true);
      rethrow;
    }
    // Daqui em diante os dados já voltaram. Se o app for fechado no meio, as capas
    // que faltam entram na próxima abertura ([finishRestore]).
    try {
      await for (final f in staging.list()) {
        final to = covers.resolve(p.basename(f.path));
        await to.parent.create(recursive: true);
        await (f as File).rename(to.path);
      }
      await staging.delete(recursive: true);
    } on FileSystemException {/* fica para a próxima abertura */}
  }

  Directory get _staging => Directory(p.join(covers.root.path, 'covers.restaurando'));

  /// Põe no lugar as capas de uma restauração que o fechamento do app interrompeu.
  /// Só as que algum livro usa e que não estão na pasta.
  Future<void> finishRestore() async {
    final staging = _staging;
    if (!await staging.exists()) return;
    final used = {for (final b in await db.select(db.books).get()) ?b.coverFile};
    await for (final f in staging.list()) {
      final name = p.basename(f.path), to = covers.resolve(name);
      if (f is! File || !used.contains(name) || await to.exists()) continue;
      await to.parent.create(recursive: true);
      await f.rename(to.path);
    }
    await staging.delete(recursive: true);
  }
}
