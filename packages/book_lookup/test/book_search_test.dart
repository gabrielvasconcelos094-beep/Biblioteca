import 'dart:convert';

import 'package:book_lookup/book_lookup.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

http.Response _json(Object o) =>
    http.Response.bytes(utf8.encode(jsonEncode(o)), 200, headers: {'content-type': 'application/json'});

void main() {
  final googleBody = {
    'items': [
      {
        'volumeInfo': {
          'title': 'Dom Casmurro',
          'authors': ['Machado de Assis'],
          'publishedDate': '2016-05-01',
          'pageCount': 256,
          'language': 'pt-BR',
          'industryIdentifiers': [
            {'type': 'ISBN_10', 'identifier': '8535910700'},
          ],
          'imageLinks': {'thumbnail': 'http://books.google.com/books/content?id=abc&zoom=1'},
        },
      },
      {
        'volumeInfo': {'title': 'Memórias Póstumas de Brás Cubas', 'authors': ['Machado de Assis']},
      },
      {'volumeInfo': {'authors': ['Sem título']}},
    ],
  };
  final olBody = {
    'docs': [
      {
        // Mesma edição do Google (ISBN-13 do 8535910700): funde e completa.
        'title': 'Dom Casmurro',
        'author_name': ['Machado de Assis'],
        'isbn': ['9780195103069', '9788535910704'],
        'publisher': ['Companhia das Letras'],
        'cover_i': 42,
      },
      {
        // Sem ISBN e com o mesmo título de um resultado do Google sem ISBN: funde.
        'title': 'Memórias Póstumas de Brás Cubas',
        'author_name': ['Machado de Assis'],
        'number_of_pages_median': 300,
      },
      {
        'title': 'Quincas Borba',
        'author_name': ['Machado de Assis'],
        'first_publish_year': 1891,
        'language': ['por'],
      },
    ],
  };

  BookSearch searchWith(MockClient c) =>
      BookSearch(c, google: GoogleBooksProvider(c, apiKey: 'K', baseUrl: 'https://g.test/volumes'), openLibraryUrl: 'https://ol.test/search.json');

  test('funde Google e Open Library pela edição e converte ISBN-10', () async {
    final seen = <String>[];
    final c = MockClient((req) async {
      seen.add(req.url.host);
      return req.url.host == 'g.test' ? _json(googleBody) : _json(olBody);
    });
    final r = await searchWith(c).search('machado de assis');
    expect(seen, containsAll(['g.test', 'ol.test']));
    expect(r.map((e) => e.title), ['Dom Casmurro', 'Memórias Póstumas de Brás Cubas', 'Quincas Borba']);
    final dom = r.first;
    expect(dom.isbn!.value, '9788535910704');
    expect(dom.sources, {'google_books', 'open_library'});
    expect(dom.publisher, 'Companhia das Letras');
    expect(dom.pageCount, 256);
    expect(dom.year, 2016);
    expect(dom.coverUrls.any((u) => u.contains('books.google')), isTrue);
    expect(dom.coverUrls.any((u) => u.contains('/b/id/42-L')), isTrue);
    expect(r[1].isbn, isNull);
    expect(r[1].pageCount, 300);
    expect(r[2].year, 1891);
    final m = dom.toMetadata()!;
    expect(m.title, 'Dom Casmurro');
    expect(m.isbn13.value, '9788535910704');
    expect(r[1].toMetadata(), isNull);
  });

  test('Open Library: prefere a edição brasileira entre os ISBNs da obra', () async {
    final c = MockClient((req) async => req.url.host == 'g.test'
        ? http.Response('{}', 200)
        : _json({
            'docs': [
              {
                'title': 'O Hobbit',
                'isbn': ['9780261103344', '0261103342', '9788595084742'],
              },
            ],
          }));
    final r = await searchWith(c).search('hobbit');
    expect(r.single.isbn!.value, '9788595084742');
  });

  test('falhas de rede ou respostas ruins viram lista vazia', () async {
    final c = MockClient((req) async {
      if (req.url.host == 'g.test') throw http.ClientException('offline');
      return http.Response('não é json', 500);
    });
    expect(await searchWith(c).search('qualquer coisa'), isEmpty);
  });

  test('consulta curta não vai à rede', () async {
    var calls = 0;
    final c = MockClient((req) async {
      calls++;
      return _json({});
    });
    expect(await searchWith(c).search(' a '), isEmpty);
    expect(calls, 0);
  });
}
