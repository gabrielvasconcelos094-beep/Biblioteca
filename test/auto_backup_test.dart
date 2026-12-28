import 'dart:io';

import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/data/book_repository.dart';
import 'package:biblioteca/data/cover_store.dart';
import 'package:biblioteca/data/library_store.dart';
import 'package:biblioteca/features/add_book/add_book_flow.dart';
import 'package:biblioteca/features/settings/export_page.dart';
import 'package:biblioteca/services/auto_backup.dart';
import 'package:biblioteca/services/backup.dart';
import 'package:biblioteca/services/catch_up.dart';
import 'package:book_lookup/book_lookup.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:isbn_core/isbn_core.dart';
import 'package:path/path.dart' as p;

final png = [0x89, 0x50, 0x4E, 0x47, 13, 10, 26, 10, 0, 0, 0, 13, 0x49, 0x48, 0x44, 0x52, 0, 0, 0, 100, 0, 0, 0, 150, 8, 2, 0, 0, 0];

class _Offline implements BookMetadataProvider {
  int asked = 0;
  @override
  String get id => 'x';
  @override
  Future<ProviderResult> lookup(Isbn13 isbn) async {
    asked++;
    return const ProviderNetworkError('x', 'sem rede');
  }

  @override
  ProviderResult parse(Isbn13 isbn, String body) => const ProviderNotFound('x');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;
  late AppDatabase db;
  late LibraryStore store;
  late CoverStore covers;
  late AutoBackup auto;
  Future<http.Response> Function(http.Request) web = (_) async => http.Response('', 404);

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('auto');
    db = AppDatabase(NativeDatabase.memory());
    covers = CoverStore(tmp, MockClient((r) => web(r)));
    store = LibraryStore(db, covers: covers);
    await store.start();
    auto = AutoBackup(store, BackupService(db, covers), tmp);
  });
  tearDown(() async {
    store.dispose();
    await db.close();
    tmp.deleteSync(recursive: true);
  });

  Future<int> add(String title, {String? isbn, String? cover, String? lang}) async {
    final id = await db.into(db.books).insert(BooksCompanion.insert(
        title: title, isbn13: Value(isbn), coverFile: Value(cover), languageCode: Value(lang), metadataStatus: 'manual', createdAt: DateTime(2026), updatedAt: DateTime(2026)));
    await store.reload();
    return id;
  }

  Future<List<String>> names() async => [for (final b in await auto.list()) p.basename(b.file.path)];

  test('uma cópia por dia em que algo mudou, as três últimas datas e a da semana', () async {
    expect(await auto.runIfDue(now: DateTime(2026, 5, 1, 9)), isNull, reason: 'biblioteca vazia não gera cópia');
    await add('Um');
    expect(await auto.runIfDue(now: DateTime(2026, 5, 1, 10)), isNotNull);
    expect(await auto.runIfDue(now: DateTime(2026, 5, 2, 10)), isNull, reason: 'nada mudou');
    await add('Dois');
    expect(await auto.runIfDue(now: DateTime(2026, 5, 1, 11)), isNull, reason: 'cedo demais no mesmo dia');
    expect(await auto.runIfDue(now: DateTime(2026, 5, 1, 14)), isNotNull);
    expect(await names(), ['biblioteca-2026-05-01-14h00-2-livros.zip']); // a das 10h saiu
    for (var d = 2; d <= 5; d++) {
      await add('Livro $d');
      expect(await auto.runIfDue(now: DateTime(2026, 5, d, 10)), isNotNull);
    }
    expect(await names(), [
      'biblioteca-2026-05-05-10h00-6-livros.zip',
      'biblioteca-2026-05-04-10h00-5-livros.zip',
      'biblioteca-2026-05-03-10h00-4-livros.zip',
      'biblioteca-2026-05-02-10h00-3-livros.zip', // a da semana
    ]);
    await auto.setEnabled(false);
    await add('Mais um');
    expect(await auto.runIfDue(now: DateTime(2026, 5, 6)), isNull);
  });

  test('resto de cópia interrompida sai no dia seguinte; o de agora fica', () async {
    await add('Livro');
    await store.reload();
    await auto.save();
    final now = DateTime.now();
    final old = File('${auto.dir.path}/a.zip.parcial')..writeAsStringSync('x')..setLastModifiedSync(now.subtract(const Duration(days: 2)));
    final fresh = File('${auto.dir.path}/b.zip.parcial')..writeAsStringSync('x');
    await auto.save();
    expect((old.existsSync(), fresh.existsSync()), (false, true));
    expect(await auto.list(), hasLength(1));
  });

  test('restaurar guarda antes o que havia, e a volta funciona', () async {
    await add('Antigo');
    final old = (await auto.save(now: DateTime(2026, 5, 1)))!;
    await add('Novo');
    await auto.restore(await BackupService.open(await old.file.readAsBytes()));
    expect(store.snap.books.single.title, 'Antigo');
    final safety = (await auto.list()).firstWhere((b) => b.before != null);
    expect(safety.books, 2);
    await auto.restore(await BackupService.open(await safety.file.readAsBytes()));
    expect(store.snap.books, hasLength(2));
    expect((await auto.list()).where((b) => b.before != null).map((b) => b.books).toSet(), containsAll([1, 2]),
        reason: 'restaurar duas vezes seguidas não pode levar embora o que havia antes da primeira');
  });

  test('capas da importação: sem internet ficam na fila; com ela, saem', () async {
    final a = await add('A'), b = await add('B'), c = await add('C');
    await db.transaction(() => CatchUp.enqueue(db, {a: 'https://x.test/a.jpg', b: 'https://x.test/b.jpg', c: 'https://x.test/nada.jpg'}));
    final flow = AddBookFlow(
        repo: BookRepository(db), orchestrator: LookupOrchestrator([_Offline()], priority: const ['x']), covers: covers, autoRetry: const []);
    final catchUp = CatchUp(db, covers, flow);
    web = (_) async => throw const SocketException('sem rede');
    await catchUp.run();
    await store.reload();
    expect(store.snap.books.every((x) => x.coverFile == null), isTrue);

    final seen = <int>{};
    catchUp.addListener(() => seen.add(catchUp.progress?.done ?? -1));
    web = (r) async => r.url.path == '/nada.jpg' ? http.Response('', 404) : http.Response.bytes(png, 200, headers: {'content-type': 'image/png'});
    await catchUp.run();
    await store.reload();
    expect([for (final x in [a, b, c]) store.snap.book(x)!.coverFile != null], [true, true, false]);
    expect(store.setting('covers.queue'), isNull); // o 404 também sai: não adianta insistir
    expect(seen, containsAll([0, 3, -1]));
    catchUp.dispose();
    flow.dispose();
  });

  test('livro de clube sem capa: a ficha basta para achá-la, com ou sem ISBN, e só na falta', () async {
    Future<int> book(String title, String author, {String? isbn, String? publisher, int? year, String? cover, String edited = '[]'}) => db.into(db.books).insert(BooksCompanion.insert(
        title: title, authors: Value('["$author"]'), isbn13: Value(isbn), publisher: Value(publisher), publishedYear: Value(year), coverFile: Value(cover), //
        userEditedFields: Value(edited), metadataStatus: 'complete', createdAt: DateTime(2026), updatedAt: DateTime(2026)));
    final noIsbn = await book('Memphis', 'Tara M. Stringfellow');
    final unknown = await book('Mama', 'Terry McMillan', isbn: '9788501926616', publisher: 'TAG');
    final other = await book('Honra', 'Thrity Umrigar', year: 1990);
    final had = await book('Pesado', 'Kiese Laymon', cover: 'minha.jpg');
    final without = await book('Sula', 'Toni Morrison', edited: '["coverUrl"]');
    final asked = <String>[];
    web = (r) async {
      asked.add('${r.url}');
      return http.Response.bytes(png, 200, headers: {'content-type': 'image/png'});
    };
    final flow = AddBookFlow(
        repo: BookRepository(db), orchestrator: LookupOrchestrator([_Offline()], priority: const ['x']), covers: covers, autoRetry: const []);
    final catchUp = CatchUp(db, covers, flow);
    await catchUp.run();
    await store.reload();
    bool has(int id) => store.snap.book(id)!.coverFile != null;
    expect((has(noIsbn), has(unknown), has(other), has(without)), (true, true, false, false));
    expect(store.snap.book(had)!.coverFile, 'minha.jpg');
    expect(asked, everyElement(contains('taglivros.com')));
    expect(asked, hasLength(2));
    // a pergunta é uma vez só por versão
    await catchUp.run();
    expect(asked, hasLength(2));
    catchUp.dispose();
    flow.dispose();
  });

  test('sem internet, uma fila grande de consultas para nas primeiras', () async {
    for (final i in ['9788535914849', '9782070360024', '9783518188279', '9780140328721', '9788573261288', '9788525406958', '9788535902778', '9788532511010']) {
      if (parseManual(i) is IsbnAccepted) {
        await add(i, isbn: i);
        await db.into(db.pendingLookups).insert(PendingLookupsCompanion.insert(isbn13: i, nextTryAt: DateTime(2020)));
      }
    }
    final offline = _Offline();
    final flow =
        AddBookFlow(repo: BookRepository(db), orchestrator: LookupOrchestrator([offline], priority: const ['x']), covers: covers, autoRetry: const []);
    // A abertura do app e a volta da internet chegam juntas: uma rodada só.
    final both = await Future.wait([flow.completePending(), flow.completePending()]);
    expect(both, [0, 0]);
    expect(offline.asked, lessThanOrEqualTo(4));
    flow.dispose();
  });

  test('capa cujo arquivo sumiu volta a ser procurada', () async {
    final id = await add('Com capa', isbn: '9788535914849', cover: 'sumiu.jpg');
    await BookRepository(db).markCoverEdited(id);
    await store.reload();
    expect(await store.forgetMissingCovers(), 1);
    await store.reload();
    expect(store.snap.book(id)!.coverFile, isNull);
    expect(BookRepository.coverEditedByUser(store.snap.book(id)!), isFalse);
    expect((await db.select(db.pendingLookups).get()).single.isbn13, '9788535914849');
    expect(await store.forgetMissingCovers(), 0);
  });

  test('notas em texto: por livro, na ordem das páginas', () async {
    final a = await add('A Zebra', lang: 'pt'), b = await add('Barco');
    await store.addNote(b, 'Depois', page: 90);
    await store.addNote(b, 'Antes', page: 9);
    await store.addNote(a, 'Minha ideia', kind: 'thought');
    await store.reload();
    final t = notesText(store.snap);
    expect(t.indexOf('Barco'), lessThan(t.indexOf('A Zebra'))); // sem o artigo, Zebra vem depois
    expect(t.indexOf('“Antes”'), lessThan(t.indexOf('“Depois”')));
    expect(t, contains('(página 9)'));
    expect(t, contains('Minha ideia\n(ideia)'));
  });
}
