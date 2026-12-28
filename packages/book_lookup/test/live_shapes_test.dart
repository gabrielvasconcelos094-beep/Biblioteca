// Respostas com a forma exata do que as bases devolveram ao vivo em 23/12/2026
// (tool/live_check.dart), encurtadas. Cada caso já saiu errado no app.
import 'dart:async';
import 'dart:convert';

import 'package:book_lookup/book_lookup.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:isbn_core/isbn_core.dart';
import 'package:test/test.dart';

Isbn13 isbn(String s) => (parseManual(s) as IsbnAccepted).isbn;
BookMetadata found(ProviderResult r) => (r as ProviderFound).metadata;
http.Response utf(String body, [int code = 200]) => http.Response.bytes(utf8.encode(body), code);

/// Um volume do feed do Google.
String entry(String title, List<String> by, {String lang = 'pt-BR', String? sub, String? id, String? about, bool cover = true}) => '<entry>'
    '<id>http://www.google.com/books/feeds/volumes/${title.hashCode}</id>'
    '${cover ? '<link rel="http://schemas.google.com/books/2008/thumbnail" href="x"/>' : ''}'
    '${by.map((a) => '<dc:creator>$a</dc:creator>').join()}'
    '${about == null ? '' : '<dc:description>$about</dc:description>'}<dc:format>100 pages</dc:format>'
    '<dc:identifier>${id == null ? 'UOM:39015056504817' : 'ISBN:$id'}</dc:identifier>'
    '<dc:language>$lang</dc:language><dc:title>$title</dc:title>${sub == null ? '' : '<dc:title>$sub</dc:title>'}</entry>';
String feed(List<String> entries) =>
    '<feed xmlns="http://www.w3.org/2005/Atom" xmlns:dc="http://purl.org/dc/terms">${entries.join()}</feed>';

String cbl(String isbn, String title, {List<String> authors = const [], String? publisher, int? year, int? pages, String? synopsis, String? cover}) =>
    jsonEncode({
      'isbn': isbn, 'title': title, 'subtitle': null, 'authors': authors, 'publisher': publisher, 'synopsis': synopsis, //
      'year': year, 'format': 'DIGITAL', 'page_count': pages ?? 0, 'cover_url': cover, 'provider': 'cbl',
    });

void main() {
  group('textos', () {
    test('maiúsculas: títulos e nomes voltam ao normal; siglas ficam', () {
      expect(calm('O ANDAR DO BÊBADO : COMO O ACASO DETERMINA NOSSAS VIDAS'), 'O Andar do Bêbado : Como o Acaso Determina Nossas Vidas');
      expect(calm('KATSUHIRO OTOMO'), 'Katsuhiro Otomo');
      expect(calm('J. R. R. TOLKIEN'), 'J. R. R. Tolkien');
      expect(calm("MARIA D'ÁVILA E SILVA"), "Maria D'Ávila e Silva");
      expect(calm('WMF MARTINS FONTES'), 'WMF Martins Fontes');
      expect(calm('HENRIQUE VIII'), 'Henrique VIII');
      expect(tidyTitle('HOBBIT, O - 75 ANOS DA 1a EDIÇAO'), 'O Hobbit - 75 Anos da 1a Ediçao');
      expect(tidyTitle('Pequeno príncipe, O'), 'O Pequeno príncipe');
      expect(tidyTitle('Ontem, hoje, amanhã'), 'Ontem, hoje, amanhã');
      expect(tidyTitle('Top 3 Da ColeÇÃo Orwell'), 'Top 3 Da Coleção Orwell');
      expect(tidyTitle('Ética e Água'), 'Ética e Água');
      for (final same in ['LTC', 'L&PM', 'SPQR', '1984', 'O Hobbit', 'Торжество', 'IT']) {
        expect(calm(same), same);
      }
    });

    test('título e subtítulo num campo só', () {
      expect(splitTitle('Crime e castigo: romance em seis partes com epílogo'), (title: 'Crime e castigo', subtitle: 'romance em seis partes com epílogo'));
      expect(splitTitle('Sapiens : uma breve história'), (title: 'Sapiens', subtitle: 'uma breve história'));
      expect(splitTitle('2001: uma odisseia no espaço').subtitle, isNull, reason: '"2001" sozinho não diz que livro é');
      expect(splitTitle('Vidas secas').title, 'Vidas secas');
    });

    test('sinopse: entidades escapadas duas vezes, marcação e texto vazio', () {
      expect(plainText('&amp;quot;Winston&amp;quot; &amp;amp; Julia'), '"Winston" & Julia');
      expect(plainText('<p>Um.</p><p>Dois<br>três</p>'), 'Um.\nDois\ntrês');
      expect(plainText('5 < 6 e 7 > 2'), '5 < 6 e 7 > 2');
      expect(synopsis('Para o lado de Swann', title: 'Para o lado de Swann'), isNull);
      expect(textLanguage('Os mais de doze mil versos do grande épico de Homero em uma nova tradução para o leitor'), 'pt');
      expect(textLanguage('An irreverent look at how randomness influences our lives, and how our successes are the product of it'), 'en');
      expect(textLanguage('Curto demais'), isNull);
    });
  });

  group('fontes', () {
    test('BrasilAPI: registro antigo só com título pergunta de novo pela Open Library', () async {
      final asked = <String>[];
      final p = BrasilApiProvider(MockClient((r) async {
        asked.add(r.url.query);
        return utf(r.url.hasQuery
            ? cbl('9788595084742', 'O Hobbit', authors: ['J.R.R. Tolkien'], publisher: 'HarperCollins', year: 2019, pages: 336, cover: 'https://covers.openlibrary.org/b/id/1-L.jpg')
            : cbl('9788595084742', 'O hobbit: ou lá e de volta outra vez', publisher: 'HarperCollins Brasil'));
      }));
      final r = await p.lookup(isbn('9788595084742')) as ProviderFound;
      expect(asked, ['', 'providers=open-library']);
      final m = r.metadata;
      expect((m.title, m.subtitle), ('O hobbit', 'ou lá e de volta outra vez'));
      expect((m.authors.join(), m.publisher, m.publishedYear, m.pageCount), ('J.R.R. Tolkien', 'HarperCollins Brasil', 2019, 336));
      expect(m.allCoverUrls, ['https://covers.openlibrary.org/b/id/1-L.jpg']);
      // O que veio da segunda base é de segunda mão; e tudo se refaz do cache.
      expect(m.weak, containsAll(['authors', 'pageCount']));
      expect(m.weak, isNot(contains('title')));
      expect(found(p.parse(isbn('9788595084742'), r.rawPayload)).pageCount, 336);
    });

    test('BrasilAPI: com autor não pergunta duas vezes; "0 páginas" é não saber', () async {
      var calls = 0;
      final p = BrasilApiProvider(MockClient((_) async {
        calls++;
        return utf(cbl('9788545702870', 'Akira', authors: ['KATSUHIRO OTOMO', 'DRIK SADA']));
      }));
      final m = found(await p.lookup(isbn('9788545702870')));
      expect(calls, 1);
      expect(m.authors, ['Katsuhiro Otomo', 'Drik Sada']);
      expect(m.pageCount, isNull);
    });

    test('feed: sinopse limpa; livro digitalizado sem ISBN na ficha vale como segunda mão', () {
      final p = GoogleFeedProvider(MockClient((_) async => utf('')));
      final i = isbn('9788535902778');
      final m = found(p.parse(i, feed([entry('A ditadura envergonhada', ['Elio Gaspari'], about: '&amp;quot;Relata&amp;quot; o golpe militar de 1964 no Brasil e a luta pelo poder.')])));
      expect(m.description, '"Relata" o golpe militar de 1964 no Brasil e a luta pelo poder.');
      expect(m.secondHand, isTrue);
      // Mais de um candidato, ou um com outro ISBN: não dá para saber.
      expect(p.parse(i, feed([entry('A', ['X']), entry('B', ['Y'])])), isA<ProviderNotFound>());
      expect(p.parse(i, feed([entry('A', ['X'], id: '9788535914849')])), isA<ProviderNotFound>());
      expect(found(p.parse(i, feed([entry('A', ['X'], id: '8535902775')]))).secondHand, isFalse);
    });

    test('Open Library: função de cada pessoa e idioma de origem', () {
      final m = found(OpenLibraryProvider(MockClient((_) async => utf(''))).parse(
          isbn('9780140328721'),
          jsonEncode({
            'ISBN:9780140328721': {
              'thumbnail_url': 'https://covers.openlibrary.org/b/id/15152634-S.jpg',
              'details': {
                'title': 'Fantastic Mr. Fox', 'number_of_pages': 96, 'publish_date': 'October 1, 1988', 'publishers': ['Puffin'], //
                'authors': [{'key': '/authors/OL34184A', 'name': 'Roald Dahl'}, {'name': 'Ana Souza'}], 'covers': [15152634, 8739161, -1],
                'contributions': ['Tony Ross (Illustrator)', 'Ana Souza (Translator)'],
                'contributors': [{'role': 'Tradução', 'name': 'Rui Lima'}, {'role': 'Editor', 'name': 'Bia Reis'}],
                'translated_from': [{'key': '/languages/eng'}], 'isbn_13': ['9780140328721'],
              },
            },
          })));
      expect((m.authors.join(), m.translators.join(', '), m.originalLanguage), ('Roald Dahl', 'Ana Souza, Rui Lima', 'en'));
      expect((m.publishedYear, m.pageCount, m.allCoverUrls.last), (1988, 96, 'https://covers.openlibrary.org/b/id/8739161-L.jpg'));
    });

    test('BnF e DNB: registros antigos', () {
      const bnf = '<r xmlns:mxc="info:lc/xmlns/marcxchange-v2"><mxc:record id="ark:/12148/x">'
          '<mxc:datafield tag="010" ind1=" " ind2=" "><mxc:subfield code="a">2-07-036002-4</mxc:subfield></mxc:datafield>'
          '<mxc:datafield tag="101" ind1="0" ind2=" "><mxc:subfield code="a">fre</mxc:subfield></mxc:datafield>'
          '<mxc:datafield tag="200" ind1="1" ind2=" "><mxc:subfield code="a">L\'Étranger</mxc:subfield></mxc:datafield>'
          '<mxc:datafield tag="215" ind1=" " ind2=" "><mxc:subfield code="a">1 volume/191 pages</mxc:subfield></mxc:datafield></mxc:record></r>';
      final a = found(BnfProvider(MockClient((_) async => utf(''))).parse(isbn('9782070360024'), bnf));
      expect((a.title, a.pageCount, a.originalLanguage), ("L'Étranger", 191, 'fr'));
      const dnb = '<r><record xmlns="http://www.loc.gov/MARC21/slim">'
          '<datafield tag="020" ind1=" " ind2=" "><subfield code="a">9782070360024</subfield></datafield>'
          '<datafield tag="245" ind1="1" ind2="0"><subfield code="a">\u0098L\'\u009c etranger</subfield><subfield code="n">[Hauptbd.].</subfield></datafield></record></r>';
      final b = found(DnbProvider(MockClient((_) async => utf(''))).parse(isbn('9782070360024'), dnb));
      expect((b.title, b.seriesName), ("L'etranger", null));
    });
  });

  group('fusão', () {
    final i = isbn('9783518366752');
    ProviderFound p(String id, String title, {List<String> by = const [], int? pages, String? cover, String? about, String? lang, Set<String> weak = const {}}) =>
        ProviderFound(
            id,
            BookMetadata.from(id, i,
                title: title, authors: by, pageCount: pages, coverUrls: [?cover], description: about, languageCode: lang, weak: weak),
            '');

    test('código ligado ao livro errado: a outra ficha não empresta nada', () {
      final m = mergeMetadata(i, [
        p('google_feed', 'Das Glasperlenspiel', by: ['Hermann Hesse'], pages: 600, cover: 'https://x/errada.jpg'),
        p('dnb', 'Der Steppenwolf', by: ['Hermann Hesse']),
      ], priority: ['dnb', 'google_feed'])!;
      expect((m.title, m.pageCount), ('Der Steppenwolf', null));
      expect(m.allCoverUrls, isEmpty);
      // Duas contra uma: vence a maioria, mesmo com menos prioridade.
      final most = mergeMetadata(i, [
        p('brasil_api', 'Outra coisa'),
        p('google_books', 'Vidas secas', pages: 176),
        p('open_library', 'Vidas Secas: edição oficial'),
      ], priority: ['brasil_api', 'google_books', 'open_library'])!;
      expect((most.title, most.pageCount), ('Vidas secas', 176));
    });

    test('o mesmo livro escrito de outro jeito continua valendo', () {
      expect(titlesAgree('As Ilusoes Armadas - A Ditadura Envergonhada', 'A ditadura envergonhada'), isTrue);
      expect(titlesAgree('1984', '1984: edição especial'), isTrue);
      expect(titlesAgree('O Hobbit', 'O hobbit ou lá e de volta outra vez'), isTrue);
      expect(titlesAgree('Der Steppenwolf', 'Das Glasperlenspiel'), isFalse);
    });

    test('dado de segunda mão perde; título em maiúsculas é o último recurso', () {
      final m = mergeMetadata(i, [
        p('brasil_api', 'O Andar do Bêbado', by: ['Jonathan C. Young'], weak: {'title', 'authors'}),
        p('google_feed', 'O andar do bêbado', by: ['Leonard Mlodinow']),
      ], priority: ['brasil_api', 'google_feed'])!;
      expect((m.title, m.authors.join()), ('O andar do bêbado', 'Leonard Mlodinow'));
      final second = mergeMetadata(i, [
        p('brasil_api', 'As Ilusoes Armadas - A Ditadura Envergonhada', by: ['Elio Gaspari'], weak: {'title'}),
        ProviderFound('google_feed', p('google_feed', 'A ditadura envergonhada').metadata.asWeak(), ''),
      ], priority: ['brasil_api', 'google_feed'])!;
      expect(second.title, 'A ditadura envergonhada');
    });

    test('entre as sinopses, a do idioma do livro', () {
      final m = mergeMetadata(i, [
        p('google_feed', 'O andar do bêbado', lang: 'pt', about: 'An irreverent look at how randomness influences our lives, and how our successes are the product of it.'),
        p('brasil_api', 'O andar do bêbado', about: 'Um olhar irreverente sobre como o acaso influencia a nossa vida e como o sucesso depende dele mais do que parece.'),
      ], priority: ['google_feed', 'brasil_api'])!;
      expect((m.description!.substring(0, 9), m.sources['description']), ('Um olhar ', 'brasil_api'));
    });
  });

  group('quem escreveu e quem traduziu', () {
    final i = isbn('9788535914849');
    BookMetadata book(List<String> by, {String source = 'google_feed', String? lang = 'pt'}) =>
        BookMetadata.from(source, i, title: 'T', authors: by, languageCode: lang);

    /// Google de mentira: [abroad] são as duplas (ou nomes) publicadas fora.
    (AuthorRoles, List<String>) google(Map<String, List<String>> answers) {
      final asked = <String>[];
      return (
        AuthorRoles(MockClient((r) async {
          final q = r.url.queryParameters['q']!;
          asked.add(q);
          return utf(feed(answers[q] ?? const []));
        })),
        asked,
      );
    }

    List<String> editions(List<String> by, int n, String lang) => [for (var k = 0; k < n; k++) entry('Livro $k', by, lang: lang)];

    test('quem só assina a edição daqui sai da lista de autores', () async {
      final (roles, asked) = google({
        'inauthor:"Steven D. Levitt"': editions(['Steven D. Levitt'], 8, 'en'),
        'inauthor:"Steven D. Levitt" inauthor:"Stephen J. Dubner"': editions(['Steven Levitt', 'Stephen Dubner'], 3, 'en'),
        'inauthor:"Steven D. Levitt" inauthor:"Regina Lyra"': editions(['Steven D. Levitt', 'Regina Lyra'], 2, 'pt-BR'),
      });
      final r = await roles.ask(book(['Steven D. Levitt', 'Stephen J. Dubner', 'Regina Lyra']))!;
      expect(r!.metadata.translators, ['Regina Lyra']);
      expect(asked, hasLength(3));
      final m = mergeMetadata(i, [ProviderFound('google_feed', book(['Steven D. Levitt', 'Stephen J. Dubner', 'Regina Lyra']), ''), r])!;
      expect(m.authors, ['Steven D. Levitt', 'Stephen J. Dubner']);
      expect(m.translators, ['Regina Lyra']);
      expect(found(roles.parse(i, r.rawPayload)).translators, ['Regina Lyra']);
    });

    test('autores brasileiros: não há edição de fora para comparar, a lista fica', () async {
      final (roles, asked) = google({'inauthor:"Lilia Schwarcz"': [...editions(['Lilia Schwarcz'], 15, 'pt-BR'), ...editions(['Lilia Schwarcz'], 5, 'en')]});
      expect(await roles.ask(book(['Lilia Schwarcz', 'Heloisa Starling']))!, isNull);
      expect(asked, hasLength(1), reason: 'nem chega a perguntar pelas duplas');
    });

    test('nem pergunta quando não há o que separar', () {
      final (roles, _) = google({});
      expect(roles.ask(book(['George Orwell'])), isNull);
      expect(roles.ask(book(['A', 'B'], source: 'dnb')), isNull, reason: 'o catálogo já distingue as funções');
      expect(roles.ask(BookMetadata.from('google_feed', i, title: 'T', authors: const ['A', 'B'], translators: const ['B'])), isNull);
      expect(roles.ask(BookMetadata.from('google_feed', i, title: 'T', authors: const ['A', 'B'], languageCode: 'pt', originalLanguage: 'pt')), isNull,
          reason: 'edição na língua original não tem tradução');
    });

    test('numa série pergunta uma vez por nome; uma falha não fica guardada', () async {
      var calls = 0, down = true;
      final roles = AuthorRoles(MockClient((r) async {
        calls++;
        if (down) return http.Response('', 503);
        return utf(feed('inauthor'.allMatches(r.url.queryParameters['q']!).length > 1 ? const [] : editions(['J. K. Rowling'], 9, 'en')));
      }));
      const names = ['J. K. Rowling', 'Lia Wyler'];
      await expectLater(roles.helpersIn(names, 'pt'), throwsA(isA<http.ClientException>()));
      down = false;
      calls = 0;
      for (var k = 0; k < 7; k++) {
        expect(await roles.helpersIn(names, 'pt'), ['Lia Wyler']);
      }
      expect(calls, 2);
      expect(await roles.helpersIn(const ['Só um'], 'pt'), isEmpty);
    });

    test('é a última etapa da consulta; se falhar, vale a lista como veio', () async {
      Future<List<LookupSnapshot>> run(AuthorRoles roles) =>
          LookupOrchestrator([_One(ProviderFound('google_feed', book(['George Orwell', 'Heloisa Jahn']), 'x'))], roles: roles).lookup(i).toList();
      final (roles, _) = google({'inauthor:"George Orwell"': editions(['George Orwell'], 9, 'en')});
      final ok = await run(roles);
      expect([for (final s in ok) (s.done, s.metadata!.authors.length)], [(false, 2), (true, 1)]);
      expect(ok.last.metadata!.translators, ['Heloisa Jahn']);
      final bad = await run(AuthorRoles(MockClient((_) async => throw http.ClientException('sem rede'))));
      expect(bad.last.done, isTrue);
      expect(bad.last.metadata!.authors, ['George Orwell', 'Heloisa Jahn']);
    });

    test('grafias da mesma pessoa', () {
      expect(samePerson('James Robinson', 'James A. Robinson'), isTrue);
      expect(samePerson('J. K. Rowling', 'Joanne K. Rowling'), isTrue);
      expect(samePerson('Gabriel García Márquez', 'Gabriel Garcia Marquez'), isTrue);
      expect(samePerson('Heloisa Jahn', 'George Orwell'), isFalse);
    });
  });

  group('busca pelo nome', () {
    BookSearch search(Map<String, String> byQuery, {String open = '{"docs":[]}', List<String>? asked}) => BookSearch(
          MockClient((r) async {
            if (r.url.host != 'books.google.com') return utf(open);
            final q = r.url.queryParameters['q']!;
            asked?.add(q);
            final a = byQuery[q];
            return a == null ? http.Response('', 500) : utf(a);
          }),
          google: GoogleBooksProvider(MockClient((_) async => http.Response('', 500))),
        );
    final plain = feed([
      entry('Nineteen Eighty-Four', ['George Orwell'], lang: 'en', id: '9780547249643'),
      entry('1984 Orwell: Summary and analysis', ['Study Notes'], lang: 'en', id: '9780140328721'),
      entry('1984', ['George Orwell'], lang: 'en', id: '9780882339726'),
      entry('1984', ['George Orwell'], lang: 'fr', id: '9782070360024'),
    ]);
    final hinted = feed([
      entry('Após o fim da arte', ['Arthur Danto'], id: '9788535914849'),
      entry('1984', ['George Orwell', 'Heloisa Jahn'], id: '9786555611243'),
    ]);

    test('o idioma de quem lê vem na frente e resumos vão para o fim', () async {
      final asked = <String>[];
      final s = await search({'1984 orwell': plain, '1984 orwell uma': hinted}, asked: asked).watch('1984 orwell', readIn: ['pt', 'fr']).last;
      expect(asked, containsAll(['1984 orwell', '1984 orwell uma', 'intitle:"1984 orwell"', '1984 orwell inpublisher:editora']));
      expect(asked.toSet().length, asked.length, reason: 'nenhuma pergunta repetida');
      expect([for (final r in s.results) (r.languageCode, r.title)], [
        ('pt', '1984'),
        ('fr', '1984'),
        ('en', '1984'),
        ('en', 'Nineteen Eighty-Four'),
        ('en', '1984 Orwell: Summary and analysis'),
      ]);
    });

    test('só um idioma: só edições nele', () async {
      final asked = <String>[];
      final s = await search({'orwell les': plain}, asked: asked).watch('orwell', only: 'fr').last;
      expect(asked, allOf(contains('orwell les'), isNot(contains('orwell'))));
      expect([for (final r in s.results) r.languageCode], ['fr']);
    });

    test('o livro procurado, noutro idioma, vem antes de um livro sobre ele', () async {
      final a = feed([
        entry('The Ministry of Truth', ['Dorian Lynskey'], lang: 'en', sub: 'the biography of Orwell 1984', id: '9780385544054'),
        entry('1984', ['George Orwell'], lang: 'es', id: '9786587921877'),
      ]);
      final s = await search({'1984 orwell': a}).watch('1984 orwell', readIn: ['pt', 'en']).last;
      expect([for (final r in s.results) r.languageCode], ['es', 'en']);
    });

    test('quem escreve em inglês recebe as edições em inglês primeiro', () async {
      final a = feed([entry('O Hobbit', ['J. R. R. Tolkien'], id: '9788595085800'), entry('The Hobbit', ['J. R. R. Tolkien'], lang: 'en', id: '9780544115552')]);
      final s = await search({'the hobbit': a, 'the hobbit the': a}).watch('the hobbit').last;
      expect(s.results.first.title, 'The Hobbit');
    });

    test('procurou por uma pessoa: os livros dela antes dos livros sobre ela; o que não combina sai', () async {
      final a = feed([
        entry('Clarice Lispector', ['Telma Vieira'], sub: 'uma leitura', id: '9788574190303'),
        entry('Água viva', ['Clarice Lispector'], id: '9789895836949'),
        entry('Um sopro de vida', ['Clarice Lispector'], id: '9789895836956'),
        entry('Direito penal', ['Fulano'], id: '9788535914849'),
      ]);
      final s = await search({'clarice lispector': a}).watch('clarice lispector').last;
      expect([for (final r in s.results) r.title], ['Água viva', 'Um sopro de vida', 'Clarice Lispector']);
      expect(s.failures.keys, isNot(contains('google_feed')), reason: 'uma das duas consultas falhou, a outra bastou');
    });

    test('Open Library: a edição no idioma de quem lê, não a obra na língua original', () async {
      Uri? asked;
      const editions = '{"docs":[{"title":"Преступление и наказание","author_name":["Fiódor Dostoiévski"],"first_publish_year":1866,'
          '"language":["rus","por","eng"],"isbn":["9780140449136","9788573266467"],"cover_i":1,"number_of_pages_median":500,'
          '"editions":{"numFound":290,"start":0,"docs":[{"key":"/books/OL1M","title":"CRIME E CASTIGO","language":["por"],'
          '"isbn":["8573266465","9788573266467"],"publisher":["Editora 34"],"publish_year":[2016],"cover_i":7}]}},'
          '{"title":"Castigo sem edição apontada","language":["por"],"number_of_pages_median":90,"editions":{"docs":[]}}]}';
      final c = MockClient((r) async {
        if (r.url.host == 'openlibrary.org') asked = r.url;
        return utf(r.url.host == 'openlibrary.org' ? editions : feed(const []));
      });
      final s = await BookSearch(c, fallbacks: false).watch('crime e castigo').last;
      expect(asked!.queryParameters['lang'], 'pt');
      final r = s.results.first;
      expect((r.title, r.languageCode, r.isbn!.value, r.publisher, r.year), ('Crime e Castigo', 'pt', '9788573266467', 'Editora 34', 2016));
      expect((r.authors.join(), r.pageCount), ('Fiódor Dostoiévski', null), reason: 'a média das edições não é o tamanho desta');
      expect(r.coverUrls.first, 'https://covers.openlibrary.org/b/id/7-L.jpg');
      expect(s.results.last.pageCount, 90);
      await BookSearch(c, fallbacks: false).watch('crime', only: 'fr').last;
      expect(asked!.queryParameters['q'], 'crime language:fre');
    });

    test('com chave, usa o filtro oficial de idioma', () async {
      final langs = <String?>[];
      final c = MockClient((r) async {
        if (r.url.host == 'www.googleapis.com') langs.add(r.url.queryParameters['langRestrict']);
        return utf(r.url.host == 'openlibrary.org' ? '{"docs":[]}' : '{"items":[]}');
      });
      await BookSearch(c, google: GoogleBooksProvider(c, apiKey: 'K'), fallbacks: false).watch('orwell', readIn: ['de', 'pt']).last;
      expect(langs, unorderedEquals([null, 'de']));
    });
  });
}

final class _One implements BookMetadataProvider {
  final ProviderFound r;
  _One(this.r);
  @override
  String get id => r.providerId;
  @override
  Future<ProviderResult> lookup(Isbn13 isbn) async => r;
  @override
  ProviderResult parse(Isbn13 isbn, String body) => r;
}
