// O que saía errado no app da pessoa em dezembro de 2026: autor trocado, edição
// brasileira difícil de achar, livro sem páginas. Respostas com a forma das que as
// bases devolveram ao vivo, encurtadas.
import 'dart:async';
import 'dart:convert';

import 'package:book_lookup/book_lookup.dart';
import 'package:book_lookup/src/search_query.dart';
import 'package:book_lookup/src/search_ranking.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:isbn_core/isbn_core.dart';
import 'package:test/test.dart';

Isbn13 isbn(String s) => (parseManual(s) as IsbnAccepted).isbn;
BookMetadata found(ProviderResult r) => (r as ProviderFound).metadata;
http.Response utf(String body, [int code = 200]) => http.Response.bytes(utf8.encode(body), code);
final _none = MockClient((_) async => utf('', 500));

String entry(String gid, String title, {List<String> by = const [], String? id, String? house, int? pages, String? year, String lang = 'pt-BR'}) =>
    '<entry xmlns="http://www.w3.org/2005/Atom" xmlns:dc="http://purl.org/dc/terms"><id>http://www.google.com/books/feeds/volumes/$gid</id>'
    '${by.map((a) => '<dc:creator>$a</dc:creator>').join()}${year == null ? '' : '<dc:date>$year</dc:date>'}'
    '${pages == null ? '' : '<dc:format>$pages pages</dc:format>'}<dc:format>book</dc:format>'
    '<dc:identifier>$gid</dc:identifier>${id == null ? '' : '<dc:identifier>ISBN:$id</dc:identifier>'}<dc:language>$lang</dc:language>'
    '${house == null ? '' : '<dc:publisher>$house</dc:publisher>'}<dc:title>$title</dc:title></entry>';
String feed(List<String> entries) => '<feed xmlns="http://www.w3.org/2005/Atom">${entries.join()}</feed>';
String links(Map<String, String> ids) => 'var _GBSBookInfo = ${jsonEncode({
      for (final e in ids.entries) 'ISBN:${e.key}': {'bib_key': 'ISBN:${e.key}', 'info_url': 'https://books.google.com/books?id=${e.value}&source=gbs_ViewAPI'},
    })};';

/// O Google e a Open Library de mentira: perguntas ao feed, volumes e códigos.
class Fake {
  final Map<String, List<String>> queries;
  final Map<String, String> volumes, byIsbn;
  final Future<http.Response> Function()? open;
  final asked = <Uri>[];
  Fake({this.queries = const {}, this.volumes = const {}, this.byIsbn = const {}, this.open});
  late final client = MockClient((r) async {
    asked.add(r.url);
    final u = r.url;
    if (u.host == 'openlibrary.org') return open == null ? utf('{"docs":[]}') : open!();
    if (u.host != 'books.google.com') return utf('', 500);
    if (u.path == '/books') return utf(links({for (final e in byIsbn.entries) if (u.queryParameters['bibkeys']!.contains(e.key)) e.key: e.value}));
    if (u.queryParameters['q'] case final q?) return utf(feed(queries[q] ?? const []));
    final v = volumes[u.pathSegments.last];
    return v == null ? utf('', 404) : utf(v);
  });
  BookSearch get search => BookSearch(client, google: GoogleBooksProvider(_none));
  Iterable<String> get asks => asked.map((u) => u.queryParameters['q']).nonNulls;
}

void main() {
  group('quem escreveu', () {
    String openLibrary(String code, List<Map<String, String>> authors) => jsonEncode({
          'ISBN:$code': {
            'bib_key': 'ISBN:$code',
            'details': {'title': 'Um título', 'authors': authors, 'isbn_13': [code], 'number_of_pages': 560},
          },
        });
    const code = '9788535931983';

    test('Open Library: o registro "sem autor" que virou Raphael Montes não conta; o verdadeiro, sim', () {
      final p = OpenLibraryProvider(_none);
      final wrong = found(p.parse(isbn(code), openLibrary(code, [{'key': '/authors/OL2965820A', 'name': 'Raphael Montes'}])));
      expect((wrong.authors.length, wrong.pageCount), (0, 560));
      final right = found(p.parse(isbn(code), openLibrary(code, [{'key': '/authors/OL7489687A', 'name': 'Raphael Montes'}])));
      expect(right.authors, ['Raphael Montes']);
      // O nome do registro pode mudar outra vez.
      expect(found(p.parse(isbn(code), openLibrary(code, [{'key': '/authors/OL2965820A', 'name': 'Outra Pessoa'}]))).authors, isEmpty);
    });

    test('"sem autor" escrito por extenso também não é um nome', () {
      for (final n in ['[author not identified]', 'No name', 'Unknown', '_', 'invalid author', 'Unknown Author']) {
        expect(isAuthor(n), isFalse, reason: n);
      }
      for (final n in ['Anônimo', 'Фёдор Достоевский', 'Raphael Montes', 'Homero', '川端康成']) {
        expect(isAuthor(n), isTrue, reason: n);
      }
    });

    test('nome noutro alfabeto perde para o de qualquer outra fonte', () {
      final ol = found(OpenLibraryProvider(_none).parse(isbn(code), openLibrary(code, [{'key': '/authors/OL22242A', 'name': 'Фёдор Михайлович Достоевский'}])));
      final google = BookMetadata.from('google_volume', isbn(code), title: 'Um título', authors: const ['Fiódor Dostoiévski']);
      final m = mergeMetadata(isbn(code), [ProviderFound('open_library', ol, ''), ProviderFound('google_volume', google, '')], priority: ['open_library', 'google_volume'])!;
      expect(m.authors, ['Fiódor Dostoiévski']);
      expect(mergeMetadata(isbn(code), [ProviderFound('open_library', ol, '')])!.authors, ['Фёдор Михайлович Достоевский'], reason: 'sozinho, ainda diz quem foi');
    });

    test('BrasilAPI: o que ela repassa da Open Library não vale como registro', () {
      String from(String provider, List<String> by) =>
          jsonEncode({'isbn': code, 'title': 'Grande sertão', 'authors': by, 'page_count': 560, 'provider': provider});
      final p = BrasilApiProvider(_none);
      final ol = found(p.parse(isbn(code), from('open-library', ['Raphael Montes'])));
      expect((ol.authors.length, ol.secondHand), (0, true));
      expect(found(p.parse(isbn(code), from('cbl', ['Raphael Montes']))).authors, ['Raphael Montes'], reason: 'a CBL registra os livros dele');
    });

    test('o subtítulo de outra fonte não repete o título', () {
      expect(repeatsTitle('Grande sertão: veredas', 'veredas: "o diabo na rua, no meio do redemoinho..."'), true);
      expect(repeatsTitle('Fausto - Uma tragédia', 'uma tragédia'), true);
      expect(repeatsTitle('Fausto', 'uma tragédia: primeira parte'), false);
      expect(repeatsTitle('Sapiens', 'uma breve história da humanidade'), false);
      final mine = BookMetadata(isbn13: isbn('9788535931983'), title: 'Grande sertão: veredas');
      expect(mine.filledFrom(BookMetadata(isbn13: isbn('9788535931983'), title: 'Grande sertão', subtitle: 'veredas', pageCount: 559)),
          isA<BookMetadata>().having((m) => m.subtitle, 'subtítulo', null).having((m) => m.pageCount, 'páginas', 559));
    });

    test('entre as fontes, a grafia com acentos e o nome com que se assina', () {
      BookMetadata by(String source, String name) => BookMetadata.from(source, isbn(code), title: 'Um título', authors: [name]);
      List<String> merged(String cbl, String google) => mergeMetadata(isbn(code), [
            ProviderFound('brasil_api', by('brasil_api', cbl), ''),
            ProviderFound('google_volume', by('google_volume', google), ''),
          ], priority: ['brasil_api', 'google_volume'])!
              .authors;
      expect(merged('Joao Guimaraes Rosa', 'João Guimarães Rosa'), ['João Guimarães Rosa']);
      expect(merged('Raphael Montes De Carvalho', 'Raphael Montes'), ['Raphael Montes']);
      expect(merged('Johann Wolfgang von Goeth', 'Johann Wolfgang von Goethe'), ['Johann Wolfgang von Goethe']);
      // Nomes curtos ou com outro número de palavras podem ser de outra pessoa.
      expect(merged('Ana Lim', 'Ana Lima'), ['Ana Lim']);
      expect(merged('Machado de Assis', 'Joaquim Maria Machado de Assis'), ['Machado de Assis']);
      expect(merged('Ana Maria Machado', 'Maria Machado'), ['Ana Maria Machado'], reason: 'outra pessoa');
    });

    test('"Sobrenome, Nome" volta à ordem; duas pessoas ficam como estão', () {
      final v = GoogleFeedProvider.volumes(feed([entry('a', 'Noites brancas', by: ['Dostoiévski, Fiódor', 'Gilles Deleuze, Félix Guattari', 'Silva, Jr'])])).single;
      expect(v.authors, ['Fiódor Dostoiévski', 'Gilles Deleuze, Félix Guattari', 'Silva, Jr']);
    });
  });

  group('páginas', () {
    const code = '9788573264791';
    test('duas fichas do mesmo ISBN: a segunda completa a primeira', () {
      final body = feed([
        entry('a', 'Fausto', by: ['Goethe'], id: code, pages: 0, year: '2011'),
        entry('b', 'Fausto', by: ['Goethe'], id: code, pages: 413, house: 'Editora 34'),
        entry('c', 'Direito penal', id: code, pages: 900),
      ]);
      final m = found(GoogleFeedProvider(_none).parse(isbn(code), body));
      expect((m.pageCount, m.publisher, m.publishedYear), (413, 'Editora 34', 2011));
    });

    test('pelo código exato, a ficha sem páginas pede ajuda à outra do mesmo ISBN', () async {
      final f = Fake(
        byIsbn: {code: 'f1'},
        volumes: {'f1': "<?xml version='1.0' encoding='UTF-8'?>${entry('f1', 'Fausto', by: ['Johann Wolfgang von Goethe'], id: code, year: '2011')}"},
        queries: {'intitle:"Fausto" inauthor:"Goethe" inpublisher:editora': [entry('x', 'Fausto', by: ['Goethe'], id: '9788551306673', pages: 652), entry('f2', 'Fausto', id: code, pages: 413)]},
      );
      final r = await GoogleVolumeProvider(f.client).lookup(isbn(code)) as ProviderFound;
      expect((r.metadata.pageCount, r.metadata.publishedYear), (413, 2011));
      expect(found(GoogleVolumeProvider(f.client).parse(isbn(code), r.rawPayload)).pageCount, 413, reason: 'guardado, continua completo');
    });

    test('uma página só é "não sei"', () {
      final m = found(BrasilApiProvider(_none).parse(isbn(code), jsonEncode({'isbn': code, 'title': 'Fausto', 'authors': ['Goethe'], 'page_count': 1, 'provider': 'cbl'})));
      expect(m.pageCount, isNull);
    });
  });

  group('Google pelo código exato', () {
    const code = '9788582850572';
    final fake = Fake(byIsbn: {code: 'y4f'}, volumes: {'y4f': entry('y4f', 'Mrs. Dalloway', by: ['Virginia Woolf'], id: code, house: 'Penguin', pages: 328)});

    test('do ISBN ao volume, e a ficha dele', () async {
      final m = found(await GoogleVolumeProvider(fake.client).lookup(isbn(code)));
      expect((m.title, m.authors.single, m.publisher, m.pageCount), ('Mrs. Dalloway', 'Virginia Woolf', 'Penguin', 328));
      expect(m.sources['pageCount'], 'google_volume');
    });

    test('sem volume, volume de outra edição, limite e resposta estranha', () async {
      expect(await GoogleVolumeProvider(fake.client).lookup(isbn('9780140328721')), isA<ProviderNotFound>());
      final other = Fake(byIsbn: {code: 'z'}, volumes: {'z': entry('z', 'Mrs. Dalloway', id: '9788543810638', pages: 173)});
      expect(await GoogleVolumeProvider(other.client).lookup(isbn(code)), isA<ProviderNotFound>().having((r) => r.identifierMismatch, 'outra edição', isTrue));
      Future<ProviderResult> on(http.Response r) => GoogleVolumeProvider(MockClient((_) async => r)).lookup(isbn(code));
      expect(await on(utf('', 429)), isA<ProviderRateLimited>());
      expect(await on(utf('<html>')), isA<ProviderParseError>());
      expect(await on(utf('', 503)), isA<ProviderNetworkError>());
    });
  });

  group('o que se escreveu na busca', () {
    test('a editora junto do título', () {
      (String, String?) read(String s) {
        final q = SearchQuery(s);
        return (q.rest, q.publisher);
      }

      expect(read('fausto 34'), ('fausto', '34'));
      expect(read('Fausto editora 34'), ('Fausto', '34'));
      expect(read('mrs dalloway autêntica'), ('mrs dalloway', 'autêntica'));
      expect(read('mrs dalloway - Penguin'), ('mrs dalloway', 'penguin'));
      expect(read('a metamorfose L&PM'), ('a metamorfose', 'l&pm'));
      expect(read('neve companhia das letras'), ('neve', 'companhia'));
      expect(read('o livro das coisas editora pequena casa'), ('o livro das coisas', 'pequena casa'), reason: 'dita com todas as letras, qualquer editora');
      expect(read('o conto da aia editora planeta'), ('o conto da aia', 'planeta'));
      // Títulos que têm uma dessas palavras.
      for (final t in ['o dia seguinte', 'viagem ao planeta', 'borges o aleph', 'o aleph', '34', 'planeta', 'os irmãos karamázov', 'a editora', 'recordações da casa dos mortos', 'record']) {
        expect(read(t), (t, null));
      }
    });
  });

  group('a ordem da lista', () {
    BookSearchResult r(String title, {String by = 'Virginia Woolf', String? id, String? house, String lang = 'pt', int? pages, int editions = 1, String from = 'google_feed', String? gid}) =>
        BookSearchResult(
            title: title, authors: [if (by.isNotEmpty) by], isbn: id == null ? null : isbn(id), publisher: house, languageCode: lang, pageCount: pages, editions: editions, sources: {from}, gid: gid);
    List<BookSearchResult> order(String q, List<BookSearchResult> l) => SearchRanking(SearchQuery(q), const ['pt']).order(l);

    test('a editora pedida primeiro, mesmo quando a ficha não diz qual é', () {
      final all = [
        r('Mrs. Dalloway', id: '9780143136132', house: 'Penguin', lang: 'en'),
        r('Mrs. Dalloway', id: '9788575265970'),
        r('Mrs. Dalloway', id: '9788543810638', house: 'Editora Schwarcz - Companhia das Letras'),
      ];
      expect(order('mrs dalloway autêntica', all).first.isbn!.value, '9788575265970');
      expect(order('mrs dalloway penguin', all).first.isbn!.value, '9788543810638', reason: 'no Brasil a Penguin é da Companhia das Letras');
      expect(order('mrs dalloway', all).last.languageCode, 'en');
    });

    test('palavra comum que também é editora: o título primeiro', () {
      final l = order('o dia seguinte', [
        r('O diário de Zlata', by: 'Zlata Filipović', id: '9788543807072', house: 'Editora Seguinte'),
        r('O dia seguinte', by: 'Alguém', id: '9788550404875'),
      ]);
      expect(l.first.title, 'O dia seguinte');
      expect(order('torto arado todavia', [r('Torto arado', id: '9788535914849'), r('Torto arado', id: '9786580309313', house: 'Todavia')]).first.publisher, 'Todavia');
    });

    test('a obra conhecida antes de um livro qualquer com o mesmo nome; adaptação e impressão por encomenda depois', () {
      final l = order('fausto', [
        r('Fausto', by: 'Fulano de Tal', id: '9788550404875', house: 'Uma editora', pages: 150),
        r('Fausto', by: 'Johann Wolfgang von Goethe', id: '9788535914849', pages: 90),
        r('Fausto', by: 'J. W. Goethe', id: '9781494869830', house: 'CreateSpace', pages: 406),
        r('Fausto: uma tragédia', by: 'Goethe', id: '9788573264791', pages: 413),
        r('Fausto', by: 'Johann Wolfgang Goethe', id: '9788551306673', house: 'Autêntica', pages: 652),
        r('Resumo de Fausto', by: 'Goethe', id: '9786555611243'),
      ]);
      expect(l.first.isbn!.value, '9788551306673');
      expect(l[1].isbn!.value, '9788573264791');
      expect(l.last.title, 'Resumo de Fausto');
      expect(l.indexWhere((x) => x.pageCount == 90), greaterThan(1));
    });

    test('a mesma edição em duas fontes é uma só; manda a ficha do Google', () {
      final l = order('neve', [
        r('Snow', by: 'Orhan Pamuk', id: '9788535909227', lang: 'en', from: 'open_library', editions: 43),
        r('Neve', by: 'Orhan Pamuk', id: '9788535909227', house: 'Companhia das Letras', pages: 487, gid: 'g'),
      ]);
      expect((l.single.title, l.single.languageCode, l.single.editions), ('Neve', 'pt', 43));
    });

    test('ficha sem editora: o começo do ISBN diz qual é', () {
      final l = order('fausto', [r('Fausto', by: 'Goethe', id: '9788573264791', pages: 413), r('Fausto', by: 'Goethe', id: '9788550404875')]);
      expect({for (final x in l) x.isbn!.value: x.publisher}, {'9788573264791': 'Editora 34', '9788550404875': null});
      expect((l.first.pageCount, l.first.sources.single), (413, 'google_feed'));
    });

    test('sem ISBN: a que não acrescenta nada some, a edição antiga fica', () {
      const old = BookSearchResult(title: 'Fome', authors: ['Knut Hamsun'], year: 1977, languageCode: 'pt', publisher: 'Nova Fronteira');
      const vague = BookSearchResult(title: 'Fome', authors: ['Knut Hamsun'], languageCode: 'pt');
      const nameless = BookSearchResult(title: 'Fome', year: 2020);
      final l = order('fome', [vague, old, nameless, r('Fome', by: 'Knut Hamsun', id: '9789895644223')]);
      expect([for (final x in l) (x.isbn?.value, x.year)], [('9789895644223', null), (null, 1977)]);
    });
  });

  group('a busca inteira', () {
    const cia = '9788535909227';
    String open(List<Map<String, Object?>> docs) => jsonEncode({'docs': docs});

    test('acha pela Open Library a edição que o Google esconde, com a ficha do Google', () async {
      final f = Fake(
        byIsbn: {cia: 'nv'},
        volumes: {'nv': entry('nv', 'Neve', by: ['Orhan Pamuk'], id: cia, house: 'Companhia das Letras', pages: 487)},
        open: () async => utf(open([
          {'title': 'Snow', 'author_name': ['Orhan Pamuk'], 'author_key': ['OL1A'], 'edition_count': 43, 'isbn': ['9780571309689', cia], 'publisher': ['W.F. Howes'], 'first_publish_year': 2002},
        ])),
      );
      final s = await f.search.watch('neve').last;
      final r = s.results.single;
      expect((r.title, r.publisher, r.pageCount, r.isbn!.value), ('Neve', 'Companhia das Letras', 487, cia));
    });

    test('Open Library sem dizer a edição: a editora e o ano de outra não entram', () async {
      final f = Fake(open: () async => utf(open([
            {'title': 'Crime e castigo', 'author_name': ['Fiódor Dostoiévski'], 'edition_count': 1181, 'isbn': ['9788573262087'], 'publisher': ['Read Books'], 'first_publish_year': 1866, 'number_of_pages_median': 500},
          ])));
      final r = (await f.search.watch('crime e castigo').last).results.single;
      expect((r.isbn!.value, r.publisher, r.year, r.pageCount), ('9788573262087', 'Editora 34', null, null), reason: 'a editora vem do começo do ISBN');
    });

    test('autor errado e noutro alfabeto não chegam à lista', () async {
      final f = Fake(open: () async => utf(open([
            {'title': 'Absalão, Absalão!', 'author_name': ['Raphael Montes'], 'author_key': ['OL2965820A'], 'language': ['por']},
            {'title': 'Absalão e o duplo', 'author_name': ['Фёдор Достоевский'], 'author_key': ['OL22242A'], 'language': ['por']},
            {'title': 'Absalão idiota', 'author_name': ['Fiódor Dostoievski'], 'author_key': ['OL22242A'], 'language': ['por']},
          ])));
      final s = await f.search.watch('absalão').last;
      expect({for (final r in s.results) r.title: r.authors.join()},
          {'Absalão, Absalão!': '', 'Absalão e o duplo': 'Fiódor Dostoievski', 'Absalão idiota': 'Fiódor Dostoievski'});
    });

    test('completa a ficha do que veio sem editora ou sem páginas', () async {
      final f = Fake(
        queries: {'fausto': [entry('f1', 'Fausto', by: ['Goethe'], id: '9788573264791')]},
        volumes: {'f1': entry('f1', 'Fausto', by: ['Goethe'], id: '9788573264791', house: 'Editora 34', pages: 413)},
      );
      final r = (await f.search.watch('fausto').last).results.single;
      expect((r.publisher, r.pageCount), ('Editora 34', 413));
      expect(f.asked.where((u) => u.path.endsWith('/f1')).length, 1);
      expect(f.asks, containsAll(['fausto inpublisher:editora', 'intitle:"Fausto" inauthor:"Goethe" inpublisher:editora']));
    });

    test('uma fonte lenta não segura as outras, e quem desiste interrompe a busca', () async {
      final slow = Completer<http.Response>();
      final f = Fake(queries: {'fausto': [entry('f1', 'Fausto', by: ['Goethe'], id: '9788573264791')]}, open: () => slow.future);
      final first = await f.search.watch('fausto').first;
      expect((first.results.single.title, first.done), ('Fausto', false));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      final before = f.asked.length;
      slow.complete(utf(open([{'title': 'Fausto', 'isbn': ['9788551306673']}])));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(f.asked.length, before, reason: 'ninguém mais está olhando');
    });

    test('quem está lendo a lista não a vê pular', () {
      BookSearchResult r(String t) => BookSearchResult(title: t);
      final s = SearchSnapshot([r('c'), r('a'), r('b'), r('d')], done: true).keeping([r('a'), r('b'), r('sumiu')]);
      expect([for (final x in s.results) x.title], ['a', 'b', 'c', 'd']);
    });
  });
}
