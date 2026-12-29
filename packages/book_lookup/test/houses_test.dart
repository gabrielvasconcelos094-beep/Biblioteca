// A busca calibrada para as editoras daqui: tabela da Editora 34, a casa pelo número do
// ISBN, uma edição de cada casa no alto da lista.
import 'dart:convert';

import 'package:book_lookup/book_lookup.dart';
import 'package:book_lookup/src/house_table.dart';
import 'package:book_lookup/src/house_table_others.dart';
import 'package:book_lookup/src/search_query.dart';
import 'package:book_lookup/src/search_ranking.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:isbn_core/isbn_core.dart';
import 'package:test/test.dart';

Isbn13 isbn(String s) => (parseManual(s) as IsbnAccepted).isbn;

BookSearchResult book(String title, String by, {String? house, String? id, String? lang = 'pt', int year = 2020}) =>
    BookSearchResult(title: title, authors: [by], publisher: house, isbn: id == null ? null : isbn(id), languageCode: lang, year: year, pageCount: 300, sources: const {'google_feed'});

void main() {
  final offline = BookSearch(MockClient((_) async => http.Response('', 500)));

  test('as tabelas só têm ISBN válido, título e nenhuma repetição', () {
    final all = [...editora34, for (final (_, l) in otherEditions) ...l];
    expect(all.length, greaterThan(800));
    expect({for (final e in all) e.$1}.length, all.length);
    for (final (i, title, authors, pages) in all) {
      expect(parseManual(i), isA<IsbnAccepted>(), reason: i);
      expect(title.trim(), isNotEmpty);
      expect(authors, isNot(matches(RegExp(r'\(|\borgs?\b', caseSensitive: false))), reason: '$title: $authors');
      expect(pages, inInclusiveRange(0, 9000), reason: title);
    }
  });

  test('mesmo sem internet: a Ilíada e a Odisseia da Nova Fronteira e da Editora 34', () async {
    for (final t in ['iliada', 'Odisseia', 'ilíada homero']) {
      final l = await offline.search(t, clubs: true);
      expect({for (final r in l) r.publisher}, containsAll(['Nova Fronteira', 'Editora 34']), reason: t);
    }
    // Quem só quer saber de quem é a obra não vê as tabelas.
    expect(await offline.search('iliada'), isEmpty);
    expect(await offline.search('ilíada', clubs: true, only: 'en'), isEmpty);
    final e = (await offline.search('eneida editora 34', clubs: true)).map((r) => (r.title, r.subtitle, r.authors.single)).toList();
    expect(e, containsAll([('Eneida', 'edição bilíngue', 'Virgílio'), ('Eneida', 'edição de bolso', 'Virgílio')]));
  });

  test('a casa se reconhece pelo começo do ISBN', () {
    const cases = {
      '9788573264791': 'Editora 34', '9788520931905': 'Nova Fronteira', '9788574480077': 'Estação Liberdade', '9786586490084': 'Antofágica', //
      '9786586497182': 'Ubu', '9788572328050': 'Martin Claret', '9788528618372': 'Bertrand Brasil', '9788571421028': null, '9788598349688': 'Jandaíra', //
    };
    for (final MapEntry(key: i, value: house) in cases.entries) {
      expect(houseOf(i), house, reason: i);
    }
    final l = SearchRanking(SearchQuery('capitães'), const ['pt']).order([
      book('Capitães', 'A', id: '9788528618372'),
      book('Capitães', 'A', id: '9788595086333', house: 'HARLEQUIN'),
      book('Capitães', 'A', id: '9780141023922', house: 'Penguin', lang: 'en'),
    ]);
    expect({for (final r in l) r.publisher}, {'Bertrand Brasil', 'HarperCollins Brasil', 'Penguin'}, reason: 'e a de fora continua na lista');
  });

  test('cada editora mostra uma edição antes das repetidas', () {
    final l = SearchRanking(SearchQuery('ilíada'), const ['pt']).order([
      for (var i = 0; i < 5; i++) book('Ilíada', 'Homero', house: i.isEven ? 'Principis' : 'Principis Editora', year: 2015 + i),
      book('Ilíada', 'Homero', house: 'Casa Pequena'),
    ]);
    expect(l.indexWhere((r) => r.publisher == 'Casa Pequena'), 1);
  });

  test('a editora escrita junto do título', () {
    for (final (q, rest, words) in [
      ('kindred morro branco', 'kindred', 'morro branco'),
      ('frankenstein darkseid', 'frankenstein', 'darkseid'),
      ('os sertões ateliê editorial', 'os sertões', 'atelie editorial'),
      ('on the road lpm pocket', 'on the road', 'lpm pocket'),
      ('o velho e o mar bertrand brasil', 'o velho e o mar', 'bertrand brasil'),
    ]) {
      final s = SearchQuery(q);
      expect((s.rest, s.publisherWords.join(' ')), (rest, words), reason: q);
      expect(s.publisher, isNotNull);
    }
    // Também são palavras: só com "editora" antes.
    expect(SearchQuery('a trama').publisher, isNull);
    expect(SearchQuery('todos nós').publisher, isNull);
    expect(SearchQuery('o conto da aia perspectiva').publisher, isNull);
    expect(SearchQuery('se deus me chamar não vou editora nós').publisher, 'nós');
  });

  test('o fim que é palavra e editora: pergunta dos dois jeitos', () {
    final q = SearchQuery('o lugar fósforo');
    expect((q.publisher, q.perhaps), (null, ('o lugar', 'fósforo')));
    expect(q.feedQueries('pt'), contains('intitle:"o lugar" inpublisher:"fósforo"'));
    final l = SearchRanking(q, const ['pt']).order([book('Fósforos: uma história', 'A'), book('O lugar', 'B', house: 'Fósforo')]);
    expect(l.first.title, 'O lugar');
    expect(SearchQuery('o lugar').perhaps, isNull);
  });

  test('pergunta à Open Library pelas edições do Brasil e busca as fichas pelo ISBN', () async {
    final asked = <Uri>[];
    final c = MockClient((r) async {
      asked.add(r.url);
      http.Response ok(String s) => http.Response.bytes(utf8.encode(s), 200);
      if (r.url.host == 'openlibrary.org') {
        return ok(jsonEncode({
          'docs': [
            if (r.url.queryParameters['q']!.contains('97885*')) {'title': 'Другое', 'isbn': ['9785170000000', '9788573262087']},
          ],
        }));
      }
      if (r.url.path == '/books') return ok('var _GBSBookInfo = {"ISBN:9788573262087":{"info_url":"https://books.google.com/books?id=abc"}};');
      if (r.url.path.endsWith('/abc')) {
        return ok('<entry xmlns="http://www.w3.org/2005/Atom" xmlns:dc="http://purl.org/dc/terms"><id>x/abc</id><dc:creator>Autora</dc:creator>'
            '<dc:identifier>ISBN:9788573262087</dc:identifier><dc:language>pt-BR</dc:language><dc:title>Título Inventado</dc:title></entry>');
      }
      return ok('<feed xmlns="http://www.w3.org/2005/Atom"></feed>');
    });
    final l = await BookSearch(c, google: GoogleBooksProvider(MockClient((_) async => http.Response('', 500)))).search('título inventado');
    expect((l.single.title, l.single.publisher), ('Título Inventado', 'Editora 34'));
    expect(asked.map((u) => u.queryParameters['q']).nonNulls, containsAll(['intitle:"título inventado" uma', 'intitle:"título inventado" subject:fiction uma']));
  });
}
