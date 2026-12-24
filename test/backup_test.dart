import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/data/book_repository.dart';
import 'package:biblioteca/data/cover_store.dart';
import 'package:biblioteca/data/library_store.dart';
import 'package:biblioteca/services/backup.dart';
import 'package:biblioteca/services/csv_service.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

void main() {
  late Directory dir;
  late AppDatabase db;
  late CoverStore covers;
  late BackupService svc;
  late LibraryStore store;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('bib_bkp');
    db = AppDatabase(NativeDatabase.memory());
    covers = CoverStore(dir, http.Client());
    svc = BackupService(db, covers);
    store = LibraryStore(db, covers: covers);
    await store.reload();
  });
  tearDown(() async {
    store.dispose();
    await db.close();
    dir.deleteSync(recursive: true);
  });

  Future<int> book(String t) => BookRepository(db)
      .insert(BookDraft(isbn13: null, title: t, authors: const ['A, B'], pageCount: 100, status: MetadataStatus.manual));

  Future<String> cover(int id, List<int> bytes) async {
    final name = 'book_${id}_1.jpg';
    final f = covers.resolve(name);
    f.parent.createSync(recursive: true);
    f.writeAsBytesSync(bytes);
    await BookRepository(db).setCover(id, name);
    return name;
  }

  test('zip leva tudo, inclusive capas e as tabelas novas', () async {
    final a = await book('Um');
    final c = await cover(a, List.filled(500, 7));
    await store.setCurrentPage(a, 40, now: DateTime(2026, 12, 1), undated: true);
    await store.lend(a, 'Ana', at: DateTime(2026, 12, 2));
    final n = await store.addNote(a, 'frase', kind: 'summary');
    await store.saveReview(n, level: 2, reviewedAt: DateTime(2026, 12, 3), nextAt: DateTime(2026, 12, 10));
    final f = await svc.exportToFile(dir, now: DateTime(2026, 12, 23));
    expect(f.path, endsWith('biblioteca-backup-2026-12-23.zip'));
    expect(dir.listSync().whereType<File>().map((x) => x.path), [f.path], reason: 'sem arquivo parcial para trás');

    final dir2 = Directory.systemTemp.createTempSync('bib_bkp2');
    addTearDown(() => dir2.deleteSync(recursive: true));
    final db2 = AppDatabase(NativeDatabase.memory());
    addTearDown(db2.close);
    final covers2 = CoverStore(dir2, http.Client());
    await BackupService(db2, covers2).restore(await BackupService.open(f.readAsBytesSync()));
    expect(covers2.resolve(c).readAsBytesSync(), List.filled(500, 7));
    expect(Directory('${dir2.path}/covers.restaurando').existsSync(), isFalse);
    expect((await db2.select(db2.pageMarks).get()).single.undated, isTrue);
    expect((await db2.select(db2.loans).get()).single.person, 'Ana');
    final note = (await db2.select(db2.notes).get()).single;
    expect((note.kind, note.reviewLevel, note.nextReviewAt), ('summary', 2, DateTime(2026, 12, 10)));
  });

  test('restaurar não desliga o bloqueio deste aparelho', () async {
    await store.putSetting('lock_hash', 'segredo');
    await store.putSetting('lock_enabled', '1');
    await store.putSetting('theme', 'antigo');
    await book('Um');
    final f = await svc.exportToFile(dir);
    final open = await BackupService.open(f.readAsBytesSync());
    expect(jsonEncode(open.data), isNot(contains('segredo')));
    await store.putSetting('theme', 'novo');
    await svc.restore(open);
    await store.reload();
    expect(store.setting('lock_enabled'), '1');
    expect(store.setting('lock_hash'), 'segredo');
    expect(store.setting('theme'), 'antigo');
  });

  test('aceita o .json das versões anteriores (sem as colunas novas)', () async {
    final a = await book('Velho');
    await cover(a, List.filled(300, 3));
    await store.setCurrentPage(a, 10, now: DateTime(2026, 5, 5));
    await store.addNote(a, 'nota');
    final z = await BackupService.open((await svc.exportToFile(dir)).readAsBytesSync());
    // Volta ao formato antigo: json com capas em base64 e sem as colunas da v4.
    final old = {
      ...z.data,
      'version': 2,
      'books': [
        for (final b in z.data['books'] as List)
          {...(b as Map)}..removeWhere((k, _) => {'format', 'originalLanguage', 'translators', 'coverColor'}.contains(k)),
      ],
      'pageMarks': [for (final b in z.data['pageMarks'] as List) {...(b as Map)}..remove('undated')],
      'notes': [
        for (final b in z.data['notes'] as List)
          {...(b as Map)}..removeWhere((k, _) => (k as String).startsWith('review') || k == 'nextReviewAt'),
      ],
      'covers': {for (final e in z.covers.entries) e.key: base64.encode(e.value)},
    }..remove('loans');
    await store.deleteBook(a);
    await svc.restore(await BackupService.open(Uint8List.fromList(utf8.encode(jsonEncode(old)))));
    await store.reload();
    expect(store.snap.books.single.title, 'Velho');
    expect(store.snap.marksOf(a).single.toPage, 10);
    expect(covers.resolve(store.snap.books.single.coverFile!).existsSync(), isTrue);
  });

  test('a cópia da 1.13 recebe as classificações novas, sem as que a pessoa tinha excluído', () async {
    Future<Set<String?>> codes() async => {for (final t in await db.select(db.tags).get()) t.code};
    await (db.delete(db.tags)..where((t) => t.code.isIn(['solarpunk', 'soneto']))).go();
    final now = await BackupService.open((await svc.exportToFile(dir)).readAsBytesSync());
    await svc.restore(BackupContent({...now.data}..remove('vocabulary'), const {}));
    expect(await codes(), contains('solarpunk'));
    expect(await codes(), isNot(contains('soneto')));
    // A de hoje já diz tudo: o que falta nela foi escolha.
    await svc.restore(now);
    expect(await codes(), isNot(contains('solarpunk')));
  });

  test('arquivo adulterado não escreve fora da pasta de capas', () {
    final z = Archive()
      ..addFile(ArchiveFile.string('biblioteca.json', '{"format":"biblioteca-backup","version":3,"books":[]}'))
      ..addFile(ArchiveFile.bytes('covers/../../fora.txt', [1]))
      ..addFile(ArchiveFile.bytes('covers/sub/x.jpg', [1]))
      ..addFile(ArchiveFile.bytes('covers/ok_1.jpg', [1]));
    final c = BackupService.openSync(ZipEncoder().encodeBytes(z));
    expect(c.covers.keys, ['ok_1.jpg']);
  });

  test('arquivo errado dá mensagem clara e registro inválido não apaga nada', () async {
    for (final bad in ['{"format":"x"}', 'lixo', '{"format":"biblioteca-backup","version":99,"books":[]}']) {
      await expectLater(BackupService.open(Uint8List.fromList(utf8.encode(bad))), throwsFormatException);
    }
    await book('Fica');
    final broken = BackupContent({
      'format': 'biblioteca-backup',
      'version': 3,
      'books': [
        {'id': 1, 'title': null},
      ],
    }, const {});
    await expectLater(svc.restore(broken), throwsA(anything));
    await store.reload();
    expect(store.snap.books.single.title, 'Fica');
  });

  test('CSV: ponto e vírgula, aspas e fórmulas de planilha', () async {
    final a = await book('=SOMA(1)');
    await store.updateBook(a, const BooksCompanion(subtitle: Value('com "aspas", e vírgula')));
    await store.reload();
    final csv = CsvService.export(store.snap);
    final rows = CsvService.parse(csv);
    expect(rows.first, CsvService.header);
    expect(rows[1][0], "'=SOMA(1)", reason: 'a planilha não executa');
    expect(rows[1][1], 'com "aspas", e vírgula');
    expect(CsvService.parse('titulo;autores\n"A;B";C\r\n').last, ['A;B', 'C']);
  });
}
