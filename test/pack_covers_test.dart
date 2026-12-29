// As capas de um pacote que veio sem elas: o endereço da IA, o ISBN, o título, e o que
// não se deve mostrar.
import 'dart:convert';
import 'dart:io';

import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/data/book_repository.dart';
import 'package:biblioteca/data/cover_store.dart';
import 'package:biblioteca/features/add_book/add_book_flow.dart';
import 'package:biblioteca/services/catch_up.dart';
import 'package:biblioteca/services/import/book_pack.dart';
import 'package:biblioteca/services/import/pack_covers.dart';
import 'package:book_lookup/book_lookup.dart';
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as img;

import 'support/screens.dart' show FakeSource;

final _jpg = Uint8List.fromList(img.encodeJpg(img.Image(width: 320, height: 470)));

void main() {
  late Directory dir;
  late AppDatabase db;
  late AddBookFlow flow;
  late List<String> images;
  late Set<String> good;

  /// O que a fonte diz de cada ISBN; nulo = sem internet.
  late Map<String, String?> titles;
  late int lookups;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('bib_pack_covers');
    db = AppDatabase(NativeDatabase.memory());
    images = [];
    good = {};
    titles = {};
    lookups = 0;
  });
  tearDown(() async {
    flow.dispose();
    await db.close();
    dir.deleteSync(recursive: true);
  });

  PackCovers covers({bool fromAi = true, List<Map<String, Object?>> found = const []}) {
    final store = CoverStore(dir, MockClient((r) async {
      images.add('${r.url}');
      return good.any('${r.url}'.contains) ? http.Response.bytes(_jpg, 200, headers: {'content-type': 'image/jpeg'}) : http.Response('', 404);
    }));
    flow = AddBookFlow(
        repo: BookRepository(db),
        orchestrator: LookupOrchestrator([
          FakeSource('fonte', (id, isbn) async {
            lookups++;
            if (!titles.containsKey(isbn.value)) return ProviderNotFound(id);
            final t = titles[isbn.value];
            return t == null ? ProviderNetworkError(id, 'sem rede') : ProviderFound(id, BookMetadata.from(id, isbn, title: t, authors: const ['Ana Lima'], coverUrls: ['https://capas.invalid/${isbn.value}.jpg']), '');
          }),
        ], priority: const ['fonte']),
        covers: store,
        autoRetry: const []);
    final client = MockClient((r) async => r.url.host.contains('googleapis')
        ? http.Response.bytes(utf8.encode(jsonEncode({
            'items': [
              for (final (i, f) in found.indexed)
                {
                  'volumeInfo': {...f, 'industryIdentifiers': [{'type': 'ISBN_13', 'identifier': _isbns[i]}], 'imageLinks': {'thumbnail': 'https://books.google.com/${f['publisher']}.jpg'.replaceAll(' ', '')}},
                },
            ],
          })), 200)
        : http.Response('', 404));
    return PackCovers(flow, store, search: BookSearch(client, google: GoogleBooksProvider(client, apiKey: 'K')), checkIsbn: fromAi);
  }

  PackBook book(String title, {String? isbn, String? url, String? publisher}) =>
      PackBook(group: '', title: title, authors: const ['Ana Lima'], isbn13: isbn, coverUrl: url, publisher: publisher, language: 'pt');

  test('o endereço da IA vale se for uma imagem; senão, o ISBN', () async {
    titles = {'9788582850183': 'A Casa Azul', '9788535914849': 'O Rio'};
    good = {'exemplo.com/a.jpg', '9788535914849'};
    final c = covers();
    final a = book('A Casa Azul', isbn: '9788582850183', url: 'https://exemplo.com/a.jpg'), b = book('O Rio', isbn: '9788535914849', url: 'https://exemplo.com/pagina');
    expect((await c.of(a))!.image.source, 'https://exemplo.com/a.jpg');
    expect((await c.of(b))!.image.source, contains('9788535914849'));
    expect([c.wrongIsbn(a), c.wrongIsbn(b), c.found(b)!.otherEdition], [false, false, false]);
    // A segunda pergunta não custa nada.
    final asked = images.length;
    await c.of(b);
    expect((images.length, lookups), (asked, 2));
  });

  test('ISBN de outro livro: não mostra a capa dele', () async {
    titles = {'9788582850183': 'Zoologia fantástica'};
    good = {'9788582850183'};
    final c = covers(), b = book('A Casa Azul', isbn: '9788582850183');
    expect(await c.of(b), isNull);
    expect(c.wrongIsbn(b), isTrue);
    // O pacote dos clubes já foi conferido.
    final club = covers(fromAi: false);
    expect(await club.of(b), isNotNull);
  });

  test('sem ISBN, o título: a capa da mesma editora ou, com aviso, a de outra edição', () async {
    good = {'CasaUm', 'CasaDois'};
    final found = [
      {'title': 'A Casa Azul', 'authors': ['Ana Lima'], 'publisher': 'Casa Dois', 'language': 'pt'},
      {'title': 'A Casa Azul', 'authors': ['Ana Lima'], 'publisher': 'Editora Casa Um', 'language': 'pt'},
      {'title': 'A Casa Azul', 'authors': ['Outra Pessoa'], 'publisher': 'Casa Três', 'language': 'pt'},
    ];
    // O endereço da capa perde os espaços.
    final c = covers(found: found);
    final one = await c.of(book('A Casa Azul', publisher: 'Casa Um')), two = await c.of(book('A Casa Azul', publisher: 'Outra Casa'));
    expect((one!.otherEdition, one.image.source), (false, 'https://books.google.com/EditoraCasaUm.jpg'));
    expect(two!.otherEdition, isTrue);
    expect(await c.of(book('A Casa')), isNull, reason: 'título parecido é outro livro');
    expect(await c.of(book('Outro Livro')), isNull, reason: 'nada parecido');
  });

  test('livro da biblioteca sem capa: uma busca só, e só vale a da mesma editora', () async {
    good = {'CasaUm', 'CasaDois'};
    final found = [
      {'title': 'A Casa Azul', 'authors': ['Ana Lima'], 'publisher': 'Casa Um', 'language': 'pt'},
      {'title': 'O Rio', 'authors': ['Ana Lima'], 'publisher': 'Casa Dois', 'language': 'pt'},
    ];
    final c = covers(found: found), repo = BookRepository(db);
    Future<int> add(String title, String? publisher) =>
        repo.insert(BookDraft(isbn13: null, title: title, authors: const ['Ana Lima'], publisher: publisher, languageCode: 'pt', status: MetadataStatus.manual));
    final a = await add('A Casa Azul', 'Casa Um'), b = await add('O Rio', 'Outra Casa'), none = await add('Sem Editora', null);
    final up = CatchUp(db, c.covers, flow, search: c.search);
    await up.run();
    expect([for (final id in [a, b, none]) (await repo.byId(id))!.coverFile != null], [true, false, false]);
    final asked = images.length;
    await up.run();
    expect(images.length, asked, reason: 'não pergunta duas vezes');
    up.dispose();
  });

  test('sem internet, para de insistir e deixa tentar depois', () async {
    titles = {for (final i in _isbns) i: null};
    final c = covers();
    for (final i in _isbns) {
      expect(await c.of(book('Livro $i', isbn: i)), isNull);
    }
    expect(c.offline, isTrue);
    expect(lookups, 3);
  });
}

const _isbns = ['9788582850183', '9788535914849', '9780140328721', '9780743273565', '9780306406157'];
