import 'dart:convert';
import 'dart:io';

import 'package:biblioteca/domain/skoob_file.dart' show SkoobRecord;
import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/data/book_repository.dart';
import 'package:biblioteca/data/cover_store.dart';
import 'package:biblioteca/data/library_store.dart';
import 'package:biblioteca/domain/days.dart';
import 'package:biblioteca/domain/reread.dart';
import 'package:biblioteca/domain/snapshot.dart';
import 'package:biblioteca/services/auto_backup.dart';
import 'package:biblioteca/services/backup.dart';
import 'package:biblioteca/services/csv_service.dart';
import 'package:biblioteca/services/import/importer.dart';
import 'package:biblioteca/services/import/incoming.dart';
import 'package:biblioteca/services/import/list_reader.dart';
import 'package:biblioteca/services/recovery.dart';
import 'package:book_lookup/book_lookup.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:isbn_core/isbn_core.dart';
import 'package:sqlite3/sqlite3.dart' as raw;

/// Nada do que se cadastra pode se perder. Cada teste daqui reproduz um jeito de
/// perder ou trocar dados, encontrado na revisão da 1.16.0, sempre num banco
/// temporário e com livros inventados.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late File file;
  late AppDatabase db;
  late CoverStore covers;
  late LibraryStore store;

  Future<void> open() async {
    db = AppDatabase(NativeDatabase(file));
    covers = CoverStore(dir, http.Client());
    store = LibraryStore(db, covers: covers);
    await store.reload();
  }

  Future<void> close() async {
    store.dispose();
    await db.close();
  }

  /// Fecha o app e abre de novo: o que vale é o que ficou no arquivo.
  Future<void> reopen() async {
    await close();
    await open();
  }

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('bib_safe');
    file = File('${dir.path}/biblioteca.sqlite');
    await open();
  });
  tearDown(() async {
    await close();
    dir.deleteSync(recursive: true);
  });

  Future<int> book(String title, {List<String> authors = const ['Autora Um'], int? pages = 200, String? isbn}) =>
      BookRepository(db).insert(BookDraft(isbn13: isbn, title: title, authors: authors, pageCount: pages, status: MetadataStatus.manual));

  ReadRow read(int bookId, [int i = 0]) => store.snap.readsOf(bookId)[i];

  group('datas da leitura', () {
    test('início no mesmo dia do término é guardado, e continua lá ao reabrir', () async {
      final a = await book('Um dia só');
      // Como vem de um arquivo importado: o término à meia-noite.
      final end = DateTime(2023, 1, 22);
      await store.addPastRead(a, finishedAt: end);
      await store.reload();
      expect(startKnown(read(a)), isFalse);
      await store.updateReadDates(read(a).id, DateTime(2023, 1, 22), end);
      await reopen();
      expect((startKnown(read(a)), read(a).startedAt, read(a).finishedAt), (true, DateTime(2023, 1, 22), end));
    });

    test('a leitura passada guarda o início dito, mesmo com outra em andamento', () async {
      final a = await book('Relido');
      await store.setStatus(a, BookStatus.reading, now: DateTime(2024, 3, 1));
      await store.addPastRead(a, startedAt: DateTime(2024, 5, 1), finishedAt: DateTime(2024, 5, 20));
      await reopen();
      final past = store.snap.readsOf(a).firstWhere((r) => r.status == 'done');
      expect((startKnown(past), past.startedAt), (true, DateTime(2024, 5, 1)));
      expect(store.snap.statusOf(store.snap.book(a)!), BookStatus.reading, reason: 'a que está aberta é a de agora');
    });
  });

  test('mudança feita entre a ação e o desfazer não se perde', () async {
    final a = await book('Desfeito');
    final undo = await store.undoable(a, () => store.setRating(a, 4));
    await store.addNote(a, 'escrita depois', now: DateTime(2026, 1, 2));
    await store.updateBook(a, const BooksCompanion(originCountry: Value('BR')));
    await undo();
    await reopen();
    final b = store.snap.book(a)!;
    expect((b.rating, b.originCountry, store.snap.notesOf(a).map((n) => n.body).join()), (null, 'BR', 'escrita depois'));
  });

  test('o preenchimento sozinho não repete no subtítulo o que o título já diz', () async {
    final repo = BookRepository(db);
    final id = await repo.insert(BookDraft(isbn13: null, title: 'Grande sertão: veredas', authors: const ['João Guimarães Rosa'], status: MetadataStatus.partial));
    final isbn = (parseManual('9788535931983') as IsbnAccepted).isbn;
    await repo.applyLateMetadata((await repo.byId(id))!, BookMetadata(isbn13: isbn, title: 'Grande sertão', subtitle: 'veredas: o diabo na rua', pageCount: 559));
    final b = (await repo.byId(id))!;
    expect((b.title, b.subtitle, b.pageCount), ('Grande sertão: veredas', null, 559));
  });

  test('os dados da internet não passam por cima do que se digitou enquanto eles vinham', () async {
    final repo = BookRepository(db);
    final a = await book('Lento', pages: null);
    final before = (await repo.byId(a))!;
    await store.updateBook(a, const BooksCompanion(pageCount: Value(321)), edited: {'pageCount'});
    await repo.applyLateMetadata(before, BookMetadata(isbn13: (parseManual('9780140328721') as IsbnAccepted).isbn, title: 'Lento', pageCount: 999));
    expect((await repo.byId(a))!.pageCount, 321);
  });

  test('marcar "Pretendo reler" logo depois de pôr uma tag não tira a tag', () async {
    final a = await book('Etiquetado');
    await store.reload();
    await store.setBookTags(a, ['presente']);
    await store.setReread(a, Reread.values.first);
    await reopen();
    expect(store.snap.tagNamesOf(a), contains('presente'));
  });

  test('importar por cima de "já li, sem data" não leva o diário junto', () async {
    final a = await book('Com diário', isbn: '9780140328721');
    await store.addPastRead(a);
    await store.reload();
    await db.into(db.readingSessions).insert(ReadingSessionsCompanion.insert(
        readId: read(a).id, bookId: a, startedAt: DateTime(2020), seconds: 600, comment: const Value('gostei')));
    await store.reload();
    await LibraryImporter(store, covers).run(IncomingLibrary(IncomingSource.biblioteca, [
      IncomingBook(title: 'Com diário', isbn13: '9780140328721', reads: [IncomingRead('done', end: DateTime(2020, 5, 5))]),
    ]));
    expect(store.snap.sessionsOf(a).single.comment, 'gostei');
  });

  test('uma atualização do banco interrompida no meio não o inutiliza', () async {
    final a = await book('Sobrevivente');
    await close();
    // Como ficaria se o app fosse fechado depois da primeira coluna da versão 9.
    raw.sqlite3.open(file.path)
      ..execute('ALTER TABLE books DROP COLUMN digital_bought; ALTER TABLE books DROP COLUMN digital_price; ALTER TABLE books DROP COLUMN digital_at;'
          'ALTER TABLE reading_sessions DROP COLUMN mood; ALTER TABLE page_marks DROP COLUMN mood; PRAGMA user_version = 8;')
      ..dispose();
    await open();
    expect(store.snap.book(a)!.title, 'Sobrevivente');
  });

  test('a cópia de antes de "só o ano" (formato 3) volta inteira', () async {
    final a = await book('Antigo');
    await store.addPastRead(a, startedAt: DateTime(2020, 1, 2), finishedAt: DateTime(2020, 2, 3));
    final svc = BackupService(db, covers);
    final now = await BackupService.open((await svc.exportToFile(dir)).readAsBytesSync());
    final old = {
      ...now.data,
      'version': 3,
      'reads': [for (final r in now.data['reads'] as List) {...(r as Map)}..removeWhere((k, _) => k == 'yearOnly' || k == 'startKnown')],
    };
    await svc.restore(BackupContent(jsonDecode(jsonEncode(old)) as Map<String, dynamic>, const {}));
    await reopen();
    expect((read(a).startedAt, read(a).finishedAt, startKnown(read(a))), (DateTime(2020, 1, 2), DateTime(2020, 2, 3), true));
  });

  group('cópia de segurança', () {
    /// Uma biblioteca em que toda tabela tem linhas e toda coluna tem valor.
    Future<void> fill() async {
      final a = await book('Tudo preenchido', isbn: '9780140328721');
      final covered = covers.resolve('book_${a}_1.jpg')..parent.createSync(recursive: true);
      covered.writeAsBytesSync(List.generate(900, (i) => i % 251));
      await store.updateBook(
          a,
          BooksCompanion(
            subtitle: const Value('sub; com "aspas"\ne linha'), publisher: const Value('Editora'), edition: const Value('2ª, "revista"'), publishedYear: const Value(1999), languageCode: const Value('fr'),
            description: const Value('🙂 descrição'), coverFile: Value('book_${a}_1.jpg'), coverColor: const Value(0xFF112233), spineColor: const Value(0xFF445566), originalLanguage: const Value('de'),
            translators: const Value('["Trad"]'), format: const Value('hardcover'), seriesName: const Value('Série'), seriesIndex: const Value(1.5),
            originCountry: const Value('AT'), originalYear: const Value(-300), rating: const Value(4.5), acquisition: const Value('purchased'), price: const Value(39.9),
            acquiredAt: Value(DateTime(2020, 2, 3)), dueAt: Value(DateTime(2020, 3, 3)), digital: const Value('kindle'), digitalBought: const Value(true),
            digitalPrice: const Value(9.9), digitalAt: Value(DateTime(2021)), pageSeconds: const Value(95.5), wholeSeconds: const Value(18000), //
          ),
          edited: {'title', 'price'});
      await store.addPastRead(a, startedAt: DateTime(2020, 5, 1), finishedAt: DateTime(2020, 5, 1, 12));
      await store.addPastRead(a, finishedAt: DateTime(2021, 12, 31, 12), yearOnly: true);
      await store.addPastRead(a);
      await store.startReread(a, startedAt: DateTime(2026, 1, 2));
      await store.setCurrentPage(a, 40, now: DateTime(2026, 1, 3), comment: 'comentário', mood: 4, quote: 'citação');
      await store.addSession(a, startedAt: DateTime(2026, 1, 4, 20), seconds: 1200, startPage: 40, endPage: 60, comment: 'na sessão', mood: 5, quote: 'outra');
      final again = store.snap.readsOf(a).isEmpty ? (await db.select(db.reads).get()).last : store.snap.readsOf(a).first;
      await (db.update(db.reads)..where((r) => r.id.equals(again.id))).write(const ReadsCompanion(rating: Value(3.5), medium: Value('both')));
      await store.lend(a, 'Ana', at: DateTime(2026, 1, 5));
      await store.addNote(a, 'frase', kind: 'quote', page: 3);
      await store.setBookTags(a, ['minha tag']);
      final c = await store.createCollection('Coleção');
      await db.into(db.collectionBooks).insert(CollectionBooksCompanion.insert(collectionId: c, bookId: a));
      final k = await store.createBookcase('Sala', 'SA');
      final sh = await db.into(db.shelves).insert(ShelvesCompanion.insert(bookcaseId: k, label: 'A1'));
      await store.assignLocation(a, sh, pose: 'hv');
      await BookRepository(db).addPending((parseManual('9788535914849') as IsbnAccepted).isbn, now: DateTime(2026));
      await store.importSkoob({
        a: [
          const SkoobRecord(
              day: '2020-01-02', time: '21:15', whenText: 'ontem', page: 3, pages: 90, percent: 3.5, status: 'Lendo', reaction: '😍', comment: 'do  Skoob\n', partial: true, note: 'cortado'),
        ],
      }, hash: 'arquivo');
      await store.putSetting('goal_books_2026', '30');
    }

    /// Todas as linhas de todas as tabelas que vão na cópia, como o SQLite as tem.
    Future<Map<String, List<Map<String, Object?>>>> dump(AppDatabase d) async => {
          for (final t in d.allTables)
            if (t.actualTableName != 'metadata_cache')
              t.actualTableName: [
                for (final r in await d.customSelect('SELECT * FROM "${t.actualTableName}" ORDER BY 1, 2').get()) r.data,
              ],
        };

    test('ida e volta devolve cada linha e cada coluna, também depois de reabrir', () async {
      await fill();
      final before = await dump(db);
      for (final e in before.entries) {
        expect(e.value, isNotEmpty, reason: '${e.key} precisa ter linhas para o teste valer');
      }
      for (final col in before['books']!.single.entries) {
        if (const {'reading_goal', 'wishlist'}.contains(col.key)) continue;
        expect(col.value, isNotNull, reason: 'books.${col.key} precisa ter valor para o teste valer');
      }
      for (final (table, col) in [('reads', 'rating'), ('reads', 'medium'), ('reading_sessions', 'quote'), ('page_marks', 'quote'), ('book_locations', 'pose')]) {
        expect(before[table]!.any((r) => r[col] != null), isTrue, reason: '$table.$col precisa ter valor para o teste valer');
      }
      final f = await BackupService(db, covers).exportToFile(dir);
      final bytes = f.readAsBytesSync();
      // Noutro aparelho, por cima de outra biblioteca.
      final dir2 = Directory.systemTemp.createTempSync('bib_safe2');
      addTearDown(() => dir2.deleteSync(recursive: true));
      final file2 = File('${dir2.path}/b.sqlite');
      var db2 = AppDatabase(NativeDatabase(file2));
      await BookRepository(db2).insert(BookDraft(isbn13: null, title: 'Outro', status: MetadataStatus.manual));
      final covers2 = CoverStore(dir2, http.Client());
      for (var i = 0; i < 2; i++) {
        await BackupService(db2, covers2).restore(await BackupService.open(bytes)); // a segunda vez não duplica nada
        await db2.close();
        db2 = AppDatabase(NativeDatabase(file2));
        expect(await dump(db2), before);
      }
      await db2.close();
      expect(covers2.resolve(before['books']!.single['cover_file']! as String).readAsBytesSync(), List.generate(900, (i) => i % 251));
    });

    test('registro solto ou ISBN repetido no arquivo não impede o resto de voltar', () async {
      await fill();
      final svc = BackupService(db, covers);
      final c = await BackupService.open((await svc.exportToFile(dir)).readAsBytesSync());
      final data = jsonDecode(jsonEncode(c.data)) as Map<String, dynamic>;
      final b = data['books'] as List;
      b.add(<String, dynamic>{...(b.first as Map<String, dynamic>), 'id': 77, 'title': 'Mesmo ISBN'});
      final notes = data['notes'] as List;
      notes.add(<String, dynamic>{...(notes.first as Map<String, dynamic>), 'id': 78, 'bookId': 999});
      await svc.restore(BackupContent(data, c.covers));
      await store.reload();
      expect({for (final x in store.snap.books) x.title: x.isbn13}, {'Tudo preenchido': '9780140328721', 'Mesmo ISBN': '9780140328721'});
      expect((await db.select(db.notes).get()), hasLength(1));
    });

    test('restauração interrompida nas capas se completa na próxima abertura', () async {
      await fill();
      final name = (await db.select(db.books).getSingle()).coverFile!;
      final staging = Directory('${dir.path}/covers.restaurando')..createSync();
      covers.resolve(name).renameSync('${staging.path}/$name');
      File('${staging.path}/de_ninguem.jpg').writeAsBytesSync([1]);
      await BackupService(db, covers).finishRestore();
      expect((covers.resolve(name).existsSync(), staging.existsSync(), covers.resolve('de_ninguem.jpg').existsSync()), (true, false, false));
    });

    test('as cópias que ficam: três dias, duas semanas, dois meses, e a que tem mais livros', () {
      final t = DateTime(2026, 6, 30, 10);
      var kept = <SavedBackup>[];
      for (var i = 200; i > 0; i--) {
        final at = t.subtract(Duration(days: i));
        final gone = AutoBackup.expired(kept, at, 100);
        kept = [SavedBackup(File('$i'), at, 100, 0), ...kept.where((b) => !gone.contains(b))];
      }
      final ages = [for (final b in kept) t.difference(b.at).inDays];
      expect(ages.take(3), [1, 2, 3]);
      expect(ages.length, inInclusiveRange(5, 7));
      expect(ages.last, greaterThan(28), reason: 'há uma de mais de um mês');
      // A biblioteca encolheu de 100 para 2: a última com 100 não sai mais.
      for (var i = 0; i < 200; i++) {
        final at = t.add(Duration(days: i));
        final gone = AutoBackup.expired(kept, at, 2);
        kept = [SavedBackup(File('n$i'), at, 2, 0), ...kept.where((b) => !gone.contains(b))];
      }
      expect(kept.where((b) => b.books == 100), hasLength(1));
    });
  });

  test('antes de atualizar o banco fica uma cópia dele como estava', () async {
    await book('De antes');
    await close();
    raw.sqlite3.open(file.path)
      ..execute('ALTER TABLE reads DROP COLUMN start_known; PRAGMA user_version = 9;')
      ..dispose();
    final folder = '${dir.path}/backups';
    db = AppDatabase(NativeDatabase(file, setup: AppDatabase.keepBeforeUpgrade(folder)));
    covers = CoverStore(dir, http.Client());
    store = LibraryStore(db, covers: covers);
    await store.reload();
    final copy = raw.sqlite3.open('$folder/antes-da-versao-${AppDatabase.currentVersion}.sqlite');
    expect((copy.userVersion, copy.select('SELECT title FROM books').single['title']), (9, 'De antes'));
    copy.dispose();
    await reopen();
    expect(Directory(folder).listSync(), hasLength(1), reason: 'sem versão nova, sem cópia nova');
  });

  test('banco danificado: nada é apagado, e a última cópia volta', () async {
    await book('Guardado');
    await store.reload();
    final auto = AutoBackup(store, BackupService(db, covers), dir);
    await auto.save(now: DateTime(2026, 5, 1));
    auto.dispose();
    await close();
    file.writeAsBytesSync(List.filled(5000, 42));
    db = AppDatabase(NativeDatabase(file));
    await expectLater(db.select(db.books).get(), throwsA(anything));
    try {
      await db.close();
    } on Object {/* nem abriu */}
    final recovery = Recovery(dir);
    final content = await BackupService.open(recovery.copies().first.file.readAsBytesSync());
    final aside = recovery.setAside();
    expect((aside.lengthSync(), file.existsSync()), (5000, false));
    await open();
    await BackupService(db, covers).restore(content);
    await reopen();
    expect(store.snap.books.single.title, 'Guardado');
  });

  test('a planilha leva todas as leituras, e reimportar não repete nem perde nenhuma', () async {
    final a = await book('Três vezes', isbn: '9780140328721');
    await store.addPastRead(a, startedAt: DateTime(2020, 1, 2), finishedAt: DateTime(2020, 2, 3, 12));
    await store.addPastRead(a, finishedAt: DateTime(2021, 12, 31, 12), yearOnly: true);
    await store.startReread(a, startedAt: DateTime(2024, 5, 1));
    await store.reload();
    List<Object?> reads() => [
          for (final r in store.snap.readsOf(a)) '${r.status} ${startKnown(r) ? dayOf(r.startedAt) : '?'} ${r.finishedAt == null ? '?' : dayOf(r.finishedAt!)} ${r.yearOnly}',
        ];
    final before = reads();
    final csv = CsvService.export(store.snap);
    expect(csv, contains('2020-01-02 a 2020-02-03; ? a 2021; 2024-05-01 a ? (lendo)'));
    final lib = readList(csv);
    await LibraryImporter(store, covers).run(lib);
    expect(store.snap.books, hasLength(1));
    expect(reads(), before, reason: 'importar por cima não duplica');
    await store.deleteBook(a);
    await store.reload();
    await LibraryImporter(store, covers).run(lib);
    final b = store.snap.books.single.id;
    expect([for (final r in store.snap.readsOf(b)) '${r.status} ${startKnown(r) ? dayOf(r.startedAt) : '?'} ${r.finishedAt == null ? '?' : dayOf(r.finishedAt!)} ${r.yearOnly}'], before);
  });

  test('a edição da ficha não apaga o que entrou no livro enquanto ela estava aberta', () async {
    final a = await book('Aberto', pages: null);
    await store.reload();
    final opened = store.snap.book(a)!;
    await store.updateBook(a, const BooksCompanion(pageCount: Value(250), description: Value('veio da internet')));
    // O formulário grava todos os campos; só o título mudou nele.
    await store.updateBook(a, BooksCompanion(title: const Value('Título novo'), pageCount: Value(opened.pageCount), description: Value(opened.description)),
        edited: {'title'}, from: opened);
    await reopen();
    final b = store.snap.book(a)!;
    expect((b.title, b.pageCount, b.description), ('Título novo', 250, 'veio da internet'));
  });
}
