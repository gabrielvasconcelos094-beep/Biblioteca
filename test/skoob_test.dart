// O histórico do Skoob: ler o arquivo, reconhecer os livros, não repetir e guardar sem
// tocar no que já existe. Todos os dados são inventados.
import 'dart:convert';
import 'dart:io';

import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/data/library_store.dart';
import 'package:biblioteca/domain/book_history.dart';
import 'package:biblioteca/domain/skoob_file.dart';
import 'package:biblioteca/domain/skoob_prompt.dart';
import 'package:biblioteca/domain/snapshot.dart';
import 'package:biblioteca/features/settings/export_page.dart' show notesText;
import 'package:biblioteca/services/backup.dart';
import 'package:biblioteca/data/cover_store.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:intl/date_symbol_data_local.dart';

typedef J = Map<String, Object?>;
J rec({String? day, String? time, Object? page, Object? percent, String? comment, String? reaction, String? status, String? said, bool? partial, String? note}) => {
      'data': ?day, 'hora': ?time, 'data_original': ?said, 'pagina': ?page, 'percentual': ?percent, 'situacao': ?status, 'reacao': ?reaction, //
      'comentario': ?comment, 'incompleto': ?partial, 'observacao': ?note,
    };
J bk(String title, String author, List<J> records, {int? total}) => {'titulo': title, 'autor': author, 'total_de_registros': total ?? records.length, 'registros': records};
String doc(List<J> books, {int? total, Object version = 1, J more = const {}}) =>
    jsonEncode({'formato': 'biblio-skoob', 'versao': version, 'total_de_livros': total ?? books.length, 'livros': books, ...more});

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));
  final now = DateTime(2030, 6, 1);
  SkoobFile read(String t) => readSkoobFile(t, now: now);
  String refused(String t) {
    try {
      read(t);
    } on FormatException catch (e) {
      return e.message;
    }
    fail('aceitou');
  }

  group('o arquivo', () {
    test('as instruções e o exemplo dizem o que o leitor lê, e são os dos documentos', () {
      final x = read(kSkoobExample);
      expect([for (final b in x.books) (b.title, b.records.length, b.mismatch)], [('Dom Casmurro', 3, false), ('A Hora da Estrela', 1, false)]);
      expect(x.unknown, isEmpty);
      expect(x.declaredBooks, isNull);
      final dom = x.books.first.records;
      expect(dom[1].comment, 'Os olhos de ressaca!!!\nReli o capítulo duas vezes, acho q o Bentinho já tinha decidido tudo.');
      expect((dom[2].day, dom[2].partial, dom[2].note), ('2019-02', true, 'O fim do comentário está fora da captura, e o dia não aparece.'));
      expect(x.books.last.records.single.whenText, 'há 4 anos');
      final shape = read(kSkoobPrompt.substring(kSkoobPrompt.indexOf('{\n')));
      expect(shape.unknown, isEmpty);
      expect((shape.books.single.records.single.page, shape.books.single.mismatch), (57, false));
      expect(File('docs/skoob/instrucoes-para-a-ia.txt').readAsStringSync(), kSkoobPrompt);
      expect(File('docs/skoob/exemplo.json').readAsStringSync(), kSkoobExample);
    });

    test('a resposta colada com conversa em volta, em mais de um bloco e com quebras soltas no texto', () {
      final a = doc([bk('A', 'X', [rec(day: '2020-01-02', comment: 'um\ndois')])]).replaceAll(r'\n', '\n');
      final x = read('Aqui está {o arquivo}:\n```json\n$a\n```\nE a segunda parte:\n```json\n${doc([bk('B', 'Y', [rec(page: 3)])])}\n```\nPronto!');
      expect([for (final b in x.books) b.title], ['A', 'B']);
      expect(x.books.first.records.single.comment, 'um\ndois');
      expect(x.declaredBooks, isNull);
      expect(read('Segue:\n$kSkoobExample').hash, read(kSkoobExample).hash, reason: 'colado ou anexado, é o mesmo arquivo');
      expect(read(kSkoobExample.replaceFirst('84', '85')).hash, isNot(read(kSkoobExample).hash));
    });

    test('recusa por inteiro o que está cortado, estragado, de outra versão ou de outro formato, e diz o motivo', () {
      final whole = doc([bk('A', 'X', [rec(day: '2020-01-02', comment: 'texto comprido'), rec(page: 8)])]);
      for (final n in [40, whole.length ~/ 2, whole.length - 1]) {
        expect(refused(whole.substring(0, n)), contains('cortado'), reason: '$n');
      }
      expect(refused(whole.replaceFirst('"registros":[', '"registros":[,')), contains('JSON'));
      expect(refused(doc([], version: 2)), contains('versão mais nova'));
      expect(refused(doc([], version: 'x')), contains('não diz a versão'));
      expect(refused(doc([])), contains('nenhum livro'));
      expect(refused(doc([{'autor': 'X', 'registros': <Object>[]}])), contains('sem título'));
      expect(refused(doc([{'titulo': 'X'}])), contains('sem a lista'));
      for (final t in ['', 'oi', '{}', '[1]', '{"livros": []}', 'título,autor\na,b']) {
        expect(refused(t), contains('não é um histórico'));
      }
    });

    test('nada é inventado: a data impossível, futura ou relativa não vira dia, e continua à vista', () {
      final l = read(doc([
        bk('A', 'X', [
          rec(day: '2021-02-31', comment: 'a'),
          rec(day: '2031-01-01', comment: 'b'),
          rec(said: 'há 3 dias', comment: 'c'),
          rec(day: '14/03/2021', comment: 'd'),
          rec(day: '2021-03-14T21:40:00', comment: 'e'),
          rec(day: '2021', comment: 'f'),
          rec(day: '2021-13', comment: 'g'),
          rec(time: '25:00', comment: 'h'),
          rec(page: 'doze', percent: 140, comment: 'i'),
          rec(page: '57', percent: '18,5%', comment: 'j'),
          rec(comment: 'k'),
          rec(comment: 'um [ilegível] dois'),
        ])
      ])).books.single.records;
      expect([for (final r in l) r.day], [null, null, null, '2021-03-14', '2021-03-14', '2021', null, null, null, null, null, null]);
      expect((l[0].whenText, l[0].partial, l[0].note), ('2021-02-31', true, 'A data “2021-02-31” não pôde ser lida como um dia.'));
      expect((l[1].whenText, l[1].partial), ('2031-01-01', true));
      expect((l[2].whenText, l[2].partial), ('há 3 dias', false));
      expect(l[4].time, '21:40');
      expect((l[7].time, l[7].note), (null, 'A hora “25:00” não pôde ser lida.'));
      expect((l[8].page, l[8].percent, l[8].partial), (null, null, true));
      expect(l[8].note, 'A página “doze” não pôde ser usada.\nO percentual “140” não pôde ser usado.');
      expect((l[9].page, l[9].percent, l[9].partial), (57, 18.5, false));
      expect((l[10].day, l[10].page, l[10].percent, l[10].partial), (null, null, null, false));
      expect(l[11].partial, isTrue);
    });

    test('percebe registros e livros a menos, vazios e campos desconhecidos; o mesmo livro repetido vira um', () {
      final x = read(doc([
        bk('A Peste', 'Camus', [rec(page: 1), {}], total: 5),
        bk('a peste', 'CAMUS', [rec(page: 2)]),
      ], total: 3, more: {'autor_da_extracao': 'eu'}));
      expect(x.books.length, 1);
      expect((x.books.single.declared, x.books.single.blank, x.books.single.mismatch), (6, 1, true));
      expect(x.declaredBooks, 3);
      expect(x.unknown, {'autor_da_extracao'});
    });

    test('um comentário longo, com emoji, aspas e espaços, chega igual', () {
      final long = '  Início 😍👩‍👩‍👧 "aspas" \\ barra\n\n${List.generate(4000, (i) => 'palavra$i').join(' ')}\t fim…  ';
      expect(read(doc([bk('A', 'X', [rec(comment: long)])])).books.single.records.single.comment, long);
    });
  });

  group('os livros', () {
    var id = 0;
    BookRow b(String title, List<String> authors, {String? subtitle, String? publisher}) => BookRow(
        id: ++id, title: title, subtitle: subtitle, authors: jsonEncode(authors), translators: '[]', publisher: publisher, metadataStatus: 'manual', userEditedFields: '[]',
        wishlist: false, acquisition: 'owned', digitalBought: false, createdAt: now, updatedAt: now);
    SkoobMatch match(List<BookRow> books, String title, String author) =>
        matchSkoobBook(Snapshot(books: books), SkoobBook(title: title, author: author, records: const []));

    test('certeza só com título e autor, e um livro só', () {
      final dom = b('Dom Casmurro', ['Machado de Assis']), grande = b('Grande Sertão', ['João Guimarães Rosa'], subtitle: 'Veredas');
      final all = [dom, grande, b('Casa Velha', ['Machado de Assis'])];
      expect(match(all, 'DOM CASMURRO', 'machado de assis').sure, dom);
      expect(match(all, 'Grande Sertão: Veredas', 'Guimarães Rosa').sure, grande);
      expect(match(all, 'Dom Casmurro', 'J. Machado de Assis').sure, dom, reason: 'o nome mais completo é o mesmo autor');
      expect(match(all, 'Dom Casmurro', '').sure, isNull, reason: 'sem autor, pergunta');
      expect(match(all, 'Dom Casmurro', '').near.first, dom);
      expect(match(all, 'Dom Casmurro', 'Fulano de Tal').sure, isNull, reason: 'outro autor, pergunta');
      expect(match(all, 'Ulysses', 'James Joyce').sure, isNull);
      expect(match(all, 'Ulysses', 'James Joyce').near, isEmpty);
    });

    test('duas edições do mesmo livro, ou volumes parecidos: não escolhe sozinho', () {
      final a = b('A Peste', ['Albert Camus'], publisher: 'Record'), c = b('A Peste', ['Albert Camus'], publisher: 'Livros do Brasil');
      final r = match([a, c], 'A Peste', 'Albert Camus');
      expect(r.sure, isNull);
      expect(r.near, [a, c]);
      final um = b('Em Busca do Tempo Perdido 1', ['Marcel Proust']), dois = b('Em Busca do Tempo Perdido 2', ['Marcel Proust']);
      final t = match([um, dois], 'Em Busca do Tempo Perdido', 'Marcel Proust');
      expect(t.sure, isNull);
      expect(t.near.toSet(), {um, dois});
    });
  });

  group('repetidos', () {
    List<SkoobRecord> of(List<J> l) => read(doc([bk('A', 'X', l)])).books.single.records;
    List<(SkoobState, bool)> check(List<J> stored, List<J> incoming) =>
        [for (final c in checkSkoob(stored.isEmpty ? const [] : of(stored), of(incoming))) (c.state, c.take)];
    const fresh = (SkoobState.fresh, true), same = (SkoobState.same, false);

    test('igual não entra de novo, nem do arquivo nem do que já está guardado', () {
      final a = rec(day: '2020-01-01', page: 10, comment: 'Muito bom'), c = rec(day: '2020-01-02', page: 20);
      expect(check([a], [a, c, c]), [same, fresh, same]);
      expect(check([], [a, rec(day: '2020-01-01', page: 10, comment: 'Muito  bom ')]), [fresh, same], reason: 'espaço não conta');
    });

    test('capturas sobrepostas: o cortado dá lugar ao inteiro, em qualquer ordem', () {
      final cut = rec(day: '2020-01-01', page: 10, comment: 'O capítulo da ponte é…', partial: true);
      final whole = rec(day: '2020-01-01', page: 10, comment: 'O capítulo da ponte é o melhor do livro');
      expect(check([], [cut, whole]), [(SkoobState.maybe, false), fresh]);
      expect(check([], [whole, cut]), [fresh, (SkoobState.maybe, false)]);
      expect(check([whole], [cut]), [(SkoobState.maybe, false)]);
      expect(check([cut], [whole]), [(SkoobState.maybe, true)], reason: 'o que chega é mais completo do que o guardado');
    });

    test('registros diferentes do mesmo dia são todos novos; sem data, só o texto pode dizer', () {
      expect(check([], [
        rec(day: '2020-01-01', page: 10, comment: 'De manhã'),
        rec(day: '2020-01-01', page: 40, comment: 'De noite'),
        rec(day: '2020-01-01', page: 60),
        rec(comment: 'Solto'),
        rec(comment: 'Outro solto'),
        rec(page: 90),
        rec(page: 95),
      ]), List.filled(7, fresh));
      expect(check([rec(day: '2020-01-01', page: 10, comment: 'Uma frase bem comprida')], [rec(comment: 'Uma frase bem comprida')]), [(SkoobState.maybe, false)]);
      expect(check([rec(day: '2020-01-01', status: 'Começou a ler')], [rec(day: '2020-01-01', status: 'Terminou de ler')]), [fresh]);
    });
  });

  group('no banco', () {
    late Directory dir;
    late File file;
    late AppDatabase db;
    late LibraryStore store;
    late int dom, hora;
    Future<void> open() async {
      db = AppDatabase(NativeDatabase(file));
      store = LibraryStore(db);
      await store.reload();
    }

    /// Tudo o que havia antes, tabela por tabela, menos a do Skoob.
    Future<Map<String, String>> rest() async => {
          for (final t in db.allTables)
            if (t.actualTableName != 'skoob_entries')
              t.actualTableName: '${[for (final r in await db.customSelect('SELECT * FROM "${t.actualTableName}" ORDER BY 1, 2').get()) r.data]}',
        };

    setUp(() async {
      dir = Directory.systemTemp.createTempSync('bib_skoob');
      file = File('${dir.path}/b.sqlite');
      await open();
      Future<int> add(String t, String a) => db.into(db.books).insert(BooksCompanion.insert(
          title: t, authors: Value(jsonEncode([a])), pageCount: const Value(200), metadataStatus: 'manual', createdAt: now, updatedAt: now));
      dom = await add('Dom Casmurro', 'Machado de Assis');
      hora = await add('A Hora da Estrela', 'Clarice Lispector');
      await store.addPastRead(dom, finishedAt: DateTime(2029, 5, 9, 12));
      await store.reload();
      await store.setCurrentPage(hora, 50, comment: 'No Biblio', mood: 4);
      await store.reload();
    });
    tearDown(() async {
      await db.close();
      dir.deleteSync(recursive: true);
    });

    test('guarda, fecha e reabre: os registros estão lá, em ordem, e nada do que havia mudou', () async {
      final before = await rest();
      final history = [bookHistory(store.snap, dom).length, bookHistory(store.snap, hora).length];
      final status = [store.snap.statusOf(store.snap.book(dom)!), store.snap.statusOf(store.snap.book(hora)!), store.snap.currentPage(store.snap.book(hora)!)];
      final x = read(kSkoobExample);
      final many = [for (var i = 0; i < 300; i++) SkoobRecord(day: '2018-${(i ~/ 28 + 1).toString().padLeft(2, '0')}-${(i % 28 + 1).toString().padLeft(2, '0')}', page: i, comment: 'Dia $i 😍')];
      expect(await store.importSkoob({dom: [...many, ...x.books.first.records], hora: x.books.last.records}, hash: x.hash, at: now), 304);
      await db.close();
      await open();
      expect(await rest(), before);
      final l = store.snap.skoobOf(dom);
      expect(l.length, 303);
      expect([for (final r in l.skip(300)) r.day], ['2019-02-03', '2019-02-10', '2019-02'], reason: 'só o mês: fica onde estava');
      expect(l.firstWhere((r) => r.day == '2019-02-10').comment, x.books.first.records[1].comment);
      final h = store.snap.skoobOf(hora).single;
      expect((h.day, h.whenText, h.reaction, h.comment), (null, 'há 4 anos', '🥲', 'Macabéa merecia um cachorro-quente "com tudo".'));
      expect([bookHistory(store.snap, dom).length, bookHistory(store.snap, hora).length], history, reason: 'não entra no diário');
      expect([store.snap.statusOf(store.snap.book(dom)!), store.snap.statusOf(store.snap.book(hora)!), store.snap.currentPage(store.snap.book(hora)!)], status);
      expect(store.snap.readsOf(dom).length, 1);

      // O mesmo arquivo outra vez: tudo é reconhecido.
      expect([for (final c in checkSkoob(l.map(SkoobRecord.of), x.books.first.records)) c.state], List.filled(3, SkoobState.same));
      final imports = skoobImports(store.snap.skoob);
      expect((imports.single.hash, imports.single.at, imports.single.rows.length), (x.hash, now, 304));
    });

    test('se um registro não puder ser guardado, nenhum é', () async {
      final before = await rest();
      await expectLater(store.importSkoob({dom: [const SkoobRecord(page: 1)], 9999: [const SkoobRecord(page: 2)]}, hash: 'h'), throwsA(anything));
      expect(await db.select(db.skoobEntries).get(), isEmpty);
      expect(await rest(), before);
    });

    test('desfazer a importação e desfazer o desfazer; excluir o livro e trazê-lo de volta', () async {
      final x = read(kSkoobExample);
      await store.importSkoob({dom: x.books.first.records, hora: x.books.last.records}, hash: x.hash);
      await store.reload();
      final all = '${store.snap.skoob}';
      final before = await rest();
      final back = await store.deleteSkoob(store.snap.skoob);
      await store.reload();
      expect(store.snap.skoob, isEmpty);
      expect(await rest(), before);
      await back();
      await store.reload();
      expect('${store.snap.skoob}', all);

      final undo = await store.deleteBook(dom);
      await store.reload();
      expect(store.snap.skoob.length, 1);
      await undo();
      await store.reload();
      expect('${store.snap.skoob..sort((a, b) => a.id.compareTo(b.id))}', all);
    });

    test('a cópia de segurança leva e traz; uma cópia antiga, sem Skoob, continua valendo; o texto exportado diz de onde veio', () async {
      final x = read(kSkoobExample);
      await store.importSkoob({dom: x.books.first.records}, hash: x.hash);
      await store.reload();
      final all = '${store.snap.skoob}';
      final service = BackupService(db, CoverStore(dir, http.Client()));
      final z = await BackupService.open(await (await service.exportToFile(dir)).readAsBytes());
      await store.deleteSkoob(store.snap.skoob);
      await service.restore(z);
      await store.reload();
      expect('${store.snap.skoob}', all);

      final text = notesText(store.snap);
      expect(text, contains('Histórico do Skoob\n\n'));
      expect(text, contains('10/02/2019, Página 84 de 256, 33%\n😍 Os olhos de ressaca!!!'));
      expect(text, contains('(Registro incompleto. O fim do comentário'));

      final old = {...z.data, 'version': 8}..remove('skoob');
      await service.restore(BackupContent(old, z.covers));
      await store.reload();
      expect(store.snap.skoob, isEmpty);
      expect(store.snap.books.length, 2);
    });

    test('um arquivo do mais novo ao mais velho é lido ao contrário; o sem data fica junto do vizinho', () async {
      SkoobRow r(int i, String? day, [DateTime? at]) => SkoobRow(id: i, bookId: 1, fileHash: 'h', importedAt: at ?? now, position: i, day: day, partial: false);
      expect([for (final x in orderSkoob([r(0, '2020-03-01'), r(1, null), r(2, '2020-01-01')])) x.id], [2, 1, 0], reason: 'o sem data continua entre os mesmos vizinhos');
      expect([for (final x in orderSkoob([r(0, '2020-03'), r(1, '2020-02-09'), r(2, '2020')])) x.id], [2, 1, 0]);
      expect([for (final x in orderSkoob([r(0, '2020-01-01'), r(1, null), r(2, '2020-03-01'), r(3, '2020-02-01', now.add(const Duration(days: 1)))])) x.id], [0, 1, 3, 2]);
    });
  });
}
