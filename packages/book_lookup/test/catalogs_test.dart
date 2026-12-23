import 'dart:async';

import 'package:book_lookup/book_lookup.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:isbn_core/isbn_core.dart';
import 'package:test/test.dart';

Isbn13 isbn(String s) => (parseManual(s) as IsbnAccepted).isbn;
final _client = MockClient((_) async => http.Response('', 500));

const _dnb = '''
<?xml version="1.0" encoding="UTF-8"?>
<searchRetrieveResponse xmlns="http://www.loc.gov/zing/srw/"><version>1.1</version><numberOfRecords>2</numberOfRecords><records>
<record><recordSchema>MARC21-xml</recordSchema><recordPacking>xml</recordPacking><recordData>
<record xmlns="http://www.loc.gov/MARC21/slim" type="Bibliographic"><leader>00000nam a2200000 c 4500</leader>
<controlfield tag="007">cr||||||||||||</controlfield>
<datafield tag="020" ind1=" " ind2=" "><subfield code="a">9783453315839</subfield></datafield>
<datafield tag="245" ind1="1" ind2="4"><subfield code="a">\u0098Der\u009c Marsianer</subfield></datafield>
<datafield tag="300" ind1=" " ind2=" "><subfield code="a">Online-Ressource</subfield></datafield></record>
</recordData></record>
<record><recordSchema>MARC21-xml</recordSchema><recordPacking>xml</recordPacking><recordData>
<record xmlns="http://www.loc.gov/MARC21/slim" type="Bibliographic"><leader>00000nam a2200000 c 4500</leader>
<controlfield tag="001">1046887732</controlfield><controlfield tag="007">tu</controlfield>
<controlfield tag="008">140124s2014    gw |||||r|||| 00||||ger  </controlfield>
<datafield tag="020" ind1=" " ind2=" "><subfield code="a">9783453315839</subfield><subfield code="c">kart. : EUR 14.99 (DE)</subfield><subfield code="9">978-3-453-31583-9</subfield></datafield>
<datafield tag="041" ind1="1" ind2=" "><subfield code="a">ger</subfield><subfield code="h">eng</subfield></datafield>
<datafield tag="100" ind1="1" ind2=" "><subfield code="0">(DE-588)1053109149</subfield><subfield code="a">Weir, Andy</subfield><subfield code="d">1972-</subfield><subfield code="e">Verfasser</subfield><subfield code="4">aut</subfield></datafield>
<datafield tag="245" ind1="1" ind2="4"><subfield code="a">\u0098Der\u009c Marsianer</subfield><subfield code="b">Roman</subfield><subfield code="c">Andy Weir. Aus dem Amerikan. von Jakob Schmidt</subfield></datafield>
<datafield tag="264" ind1=" " ind2="1"><subfield code="a">München</subfield><subfield code="b">Heyne</subfield><subfield code="c">2014</subfield></datafield>
<datafield tag="300" ind1=" " ind2=" "><subfield code="a">509 S.</subfield><subfield code="b">Kt.</subfield><subfield code="c">21 cm</subfield></datafield>
<datafield tag="700" ind1="1" ind2=" "><subfield code="a">Schmidt, Jakob</subfield><subfield code="e">Übersetzer</subfield><subfield code="4">trl</subfield></datafield></record>
</recordData></record></records></searchRetrieveResponse>''';

const _bnf = '''
<?xml version="1.0" encoding="UTF-8"?>
<srw:searchRetrieveResponse xmlns:srw="http://www.loc.gov/zing/srw/"><srw:version>1.2</srw:version><srw:numberOfRecords>1</srw:numberOfRecords>
<srw:records><srw:record><srw:recordSchema>unimarcxchange</srw:recordSchema><srw:recordPacking>xml</srw:recordPacking><srw:recordData>
<mxc:record xmlns:mxc="info:lc/xmlns/marcxchange-v2" format="Unimarc" id="ark:/12148/cb42296537s" type="Bibliographic">
<mxc:leader>     cam  22        450 </mxc:leader>
<mxc:datafield tag="010" ind1=" " ind2=" "><mxc:subfield code="a">978-2-07-064302-8</mxc:subfield><mxc:subfield code="b">br.</mxc:subfield><mxc:subfield code="d">8,70 EUR</mxc:subfield></mxc:datafield>
<mxc:datafield tag="101" ind1="1" ind2=" "><mxc:subfield code="a">fre</mxc:subfield><mxc:subfield code="c">eng</mxc:subfield></mxc:datafield>
<mxc:datafield tag="200" ind1="1" ind2=" "><mxc:subfield code="a">Harry Potter</mxc:subfield><mxc:subfield code="b">Texte imprimé</mxc:subfield><mxc:subfield code="h">I</mxc:subfield><mxc:subfield code="i">\u0088Harry Potter \u0089à l'école des sorciers</mxc:subfield><mxc:subfield code="f">J. K. Rowling</mxc:subfield><mxc:subfield code="g">traduit de l'anglais par Jean-François Ménard</mxc:subfield></mxc:datafield>
<mxc:datafield tag="210" ind1=" " ind2=" "><mxc:subfield code="a">[Paris]</mxc:subfield><mxc:subfield code="c">Gallimard jeunesse</mxc:subfield><mxc:subfield code="d">impr. 2011</mxc:subfield></mxc:datafield>
<mxc:datafield tag="215" ind1=" " ind2=" "><mxc:subfield code="a">1 vol. (308 p.)</mxc:subfield><mxc:subfield code="d">18 cm</mxc:subfield></mxc:datafield>
<mxc:datafield tag="700" ind1=" " ind2="|"><mxc:subfield code="3">12410090</mxc:subfield><mxc:subfield code="a">Rowling</mxc:subfield><mxc:subfield code="b">J. K.</mxc:subfield><mxc:subfield code="f">1965-....</mxc:subfield><mxc:subfield code="4">070</mxc:subfield></mxc:datafield>
<mxc:datafield tag="702" ind1=" " ind2="|"><mxc:subfield code="a">Ménard</mxc:subfield><mxc:subfield code="b">Jean-François</mxc:subfield><mxc:subfield code="4">0730</mxc:subfield></mxc:datafield>
</mxc:record></srw:recordData></srw:record></srw:records></srw:searchRetrieveResponse>''';

const _feed = '''
<?xml version='1.0' encoding='UTF-8'?>
<feed xmlns='http://www.w3.org/2005/Atom' xmlns:openSearch='http://a9.com/-/spec/opensearchrss/1.0/' xmlns:gbs='http://schemas.google.com/books/2008' xmlns:dc='http://purl.org/dc/terms' xmlns:gd='http://schemas.google.com/g/2005'>
<id>http://www.google.com/books/feeds/volumes</id><title type='text'>Search results for isbn:9786559211319</title><openSearch:totalResults>1</openSearch:totalResults>
<entry><id>http://www.google.com/books/feeds/volumes/abcDEF123</id><title type='text'>Um livro</title>
<link rel='http://schemas.google.com/books/2008/thumbnail' type='image/x-unknown' href='http://books.google.com/books/content?id=abcDEF123&amp;printsec=frontcover&amp;img=1&amp;zoom=5&amp;edge=curl'/>
<dc:creator>Autora Um</dc:creator><dc:creator>Autor Dois</dc:creator><dc:date>2022-05-10</dc:date><dc:description>Sinopse.</dc:description>
<dc:format>312 pages</dc:format><dc:format>book</dc:format><dc:identifier>abcDEF123</dc:identifier><dc:identifier>ISBN:6559211312</dc:identifier><dc:identifier>ISBN:9786559211319</dc:identifier>
<dc:language>pt-BR</dc:language><dc:publisher>Editora X</dc:publisher><dc:subject>Fiction</dc:subject><dc:title>Um livro</dc:title><dc:title>e seu subtítulo</dc:title></entry></feed>''';

const _mercado = '''
{"status":{"success":true,"code":101},"books":[
 {"isbn":"9786559211319","titulo":"Um livro","subtitulo":"","sinopse":"Texto.","ano_edicao":"2022","idioma":"Português","paginas":"312","formato":"BROCHURA",
  "contribuicao":[{"nome":"Autora","sobrenome":"Um","tipo_de_contribuicao":"Autor","codigo_contribuicao":"A01"},{"nome":"Tia","sobrenome":"Dutora","tipo_de_contribuicao":"Tradutor","codigo_contribuicao":"B06"},{"nome":"Zé","sobrenome":"Capista","tipo_de_contribuicao":"Capista"}],
  "editora":{"razao_social":"X LTDA","nome_fantasia":"Editora X"},
  "imagens":{"imagem_primeira_capa":{"pequena":"http://img/p.jpg","media":"http://img/m.jpg","grande":"http://img/g.jpg"}}}]}''';

final class _Fake implements BookMetadataProvider {
  @override
  final String id;
  final FutureOr<ProviderResult> Function(Isbn13) f;
  int calls = 0;
  _Fake(this.id, this.f);
  @override
  Future<ProviderResult> lookup(Isbn13 isbn) async {
    calls++;
    return f(isbn);
  }

  @override
  ProviderResult parse(Isbn13 isbn, String body) => throw UnimplementedError();
}

void main() {
  BookMetadata found(ProviderResult r) => (r as ProviderFound).metadata;

  test('DNB: prefere o impresso, limpa o título e separa autor de tradutor', () {
    final m = found(DnbProvider(_client).parse(isbn('9783453315839'), _dnb));
    expect(m.title, 'Der Marsianer');
    expect(m.subtitle, isNull, reason: '"Roman" é o gênero, não subtítulo');
    expect(m.authors, ['Andy Weir']);
    expect(m.translators, ['Jakob Schmidt']);
    expect((m.publisher, m.publishedYear, m.pageCount), ('Heyne', 2014, 509));
    expect((m.languageCode, m.originalLanguage), ('de', 'en'));
    expect(m.sources['translators'], 'dnb');
  });

  test('BnF: volume com nome próprio vira título e a obra vira série', () {
    final m = found(BnfProvider(_client).parse(isbn('9782070643028'), _bnf));
    expect(m.title, "Harry Potter à l'école des sorciers");
    expect(m.seriesName, 'Harry Potter');
    expect(m.authors, ['J. K. Rowling']);
    expect(m.translators, ['Jean-François Ménard']);
    expect((m.publisher, m.publishedYear, m.pageCount), ('Gallimard jeunesse', 2011, 308));
    expect((m.languageCode, m.originalLanguage), ('fr', 'en'));
  });

  test('registro de outra edição, resposta vazia, diagnóstico e lixo', () {
    final p = DnbProvider(_client);
    expect(p.parse(isbn('9783453317178'), _dnb), isA<ProviderNotFound>().having((r) => r.identifierMismatch, 'mismatch', true));
    const empty = '<searchRetrieveResponse xmlns="http://www.loc.gov/zing/srw/"><numberOfRecords>0</numberOfRecords></searchRetrieveResponse>';
    expect(p.parse(isbn('9783453315839'), empty), isA<ProviderNotFound>());
    const diag = '<r xmlns:d="http://www.loc.gov/zing/srw/diagnostic/"><d:diagnostic><d:message>Unsupported index</d:message></d:diagnostic></r>';
    expect(p.parse(isbn('9783453315839'), diag), isA<ProviderParseError>().having((r) => r.message, 'm', 'Unsupported index'));
    expect(p.parse(isbn('9783453315839'), '<html><p>'), isA<ProviderParseError>());
  });

  test('feed do Google: título/subtítulo, páginas, idioma e capa maior', () {
    final m = found(GoogleFeedProvider(_client).parse(isbn('9786559211319'), _feed));
    expect((m.title, m.subtitle), ('Um livro', 'e seu subtítulo'));
    expect(m.authors, ['Autora Um', 'Autor Dois']);
    expect((m.pageCount, m.publishedYear, m.languageCode, m.publisher), (312, 2022, 'pt', 'Editora X'));
    expect(m.coverUrl, allOf(startsWith('https://books.google.com/books/content?id=abcDEF123'), contains('fife=w800')));
    expect(GoogleFeedProvider(_client).parse(isbn('9788535914849'), _feed), isA<ProviderNotFound>());
  });

  test('Mercado Editorial: papéis, capa em https e idioma por extenso', () {
    final m = found(MercadoEditorialProvider(_client).parse(isbn('9786559211319'), _mercado));
    expect((m.title, m.subtitle), ('Um livro', null));
    expect(m.authors, ['Autora Um']);
    expect(m.translators, ['Tia Dutora']);
    expect((m.pageCount, m.languageCode, m.publisher), (312, 'pt', 'Editora X'));
    expect(m.allCoverUrls, ['https://img/g.jpg', 'https://img/m.jpg', 'https://img/p.jpg']);
    expect(MercadoEditorialProvider(_client).parse(isbn('9786559211319'), '{"books":[]}'), isA<ProviderNotFound>());
  });

  test('páginas, nomes e idiomas dos catálogos', () {
    expect(parsePages('XV, 320 S.'), 320);
    expect(parsePages('1 vol. (185 p.)'), 185);
    expect(parsePages('509 Seiten'), 509);
    expect(parsePages('237, [2] p. ; 21 cm'), 237);
    expect(parsePages('624 pages'), 624);
    expect(parsePages('3 CDs (ca. 180 Min.)'), isNull);
    expect(personName('Assis, Machado de, 1839-1908'), 'Machado de Assis');
    expect(personName('Homerus'), 'Homerus');
    expect(personName('Platão, 427-347 a.C.'), 'Platão');
    expect(normalizeLanguageCode('grc'), 'grc');
    expect(normalizeLanguageCode('Português'), 'pt');
    expect(normalizeLanguageCode('mul'), isNull);
  });

  group('fusão', () {
    final i = isbn('9783453315839');
    ProviderFound p(String id, {String? t, String? s, List<String> a = const [], List<String> tr = const []}) =>
        ProviderFound(id, BookMetadata.from(id, i, title: t, subtitle: s, authors: a, translators: tr), '');

    test('tradutor listado como coautor sai dos autores', () {
      final m = mergeMetadata(i, [
        p('google_books', t: 'Der Marsianer', a: ['Andy Weir', 'Jakob  Schmidt']),
        p('dnb', t: 'Der Marsianer', a: ['Andy Weir'], tr: ['Jakob Schmidt']),
      ], priority: ['google_books', 'dnb'])!;
      expect(m.authors, ['Andy Weir']);
      expect(m.translators, ['Jakob Schmidt']);
    });

    test('subtítulo não é misturado entre títulos diferentes', () {
      final a = mergeMetadata(i, [p('dnb', t: 'Der Marsianer'), p('open_library', t: 'The Martian', s: 'a novel')], priority: ['dnb'])!;
      expect(a.subtitle, isNull);
      final b = mergeMetadata(i, [p('dnb', t: 'Dom Casmurro'), p('x', t: 'DOM CASMURRO', s: 'edição crítica')], priority: ['dnb'])!;
      expect((b.subtitle, b.sources['subtitle']), ('edição crítica', 'x'));
    });
  });

  group('plano por grupo do ISBN', () {
    test('cada país começa pelo catálogo certo', () {
      expect(planByIsbnGroup(isbn('9786559211319')).first, contains('mercado_editorial'));
      expect(planByIsbnGroup(isbn('9783453315839')).priority.first, 'dnb');
      expect(planByIsbnGroup(isbn('9782070643028')).priority.first, 'bnf');
      expect(planByIsbnGroup(isbn('9780140328721')).first, ['google_books', 'open_library']);
      // Sem chave a API do Google não aceita nada: o feed vai no lugar dela.
      for (final x in ['9786559211319', '9783453315839', '9782070643028', '9780140328721']) {
        final p = planByIsbnGroup(isbn(x), googleKey: false);
        expect([...p.first, ...p.then, ...p.priority], isNot(contains('google_books')));
        expect(p.first, contains('google_feed'));
        expect(p.then, isNot(contains('google_feed')));
        expect(p.priority.toSet().length, p.priority.length);
      }
    });

    ProviderFound full(String id, Isbn13 i) => ProviderFound(
        id,
        BookMetadata.from(id, i, title: 'T', authors: const ['A'], pageCount: 10, languageCode: 'pt', coverUrls: const ['https://x/y.jpg']),
        '');
    LookupPlan plan(Isbn13 _) => const LookupPlan(first: ['a', 'b'], then: ['c'], priority: ['a', 'b', 'c']);

    test('a segunda etapa não roda quando a primeira já trouxe tudo', () async {
      final c = _Fake('c', (i) => full('c', i));
      final o = LookupOrchestrator([_Fake('a', (i) => full('a', i)), _Fake('b', (_) => const ProviderNotFound('b')), c], plan: plan);
      final last = await o.lookup(isbn('9780140328721')).last;
      expect(last.status, LookupStatus.complete);
      expect(last.asked, ['a', 'b']);
      expect(c.calls, 0);
    });

    test('sem resultado (ou com limite atingido) na primeira, entra a reserva', () async {
      final c = _Fake('c', (i) => full('c', i));
      final o = LookupOrchestrator([_Fake('a', (_) => const ProviderRateLimited('a')), _Fake('b', (_) => const ProviderNotFound('b')), c], plan: plan);
      final last = await o.lookup(isbn('9780140328721')).last;
      expect(last.metadata!.title, 'T');
      expect(last.asked, ['a', 'b', 'c']);
    });

    test('primeira etapa lenta: a reserva começa antes de ela desistir', () async {
      final slow = Completer<ProviderResult>();
      final c = _Fake('c', (i) => full('c', i));
      final o = LookupOrchestrator([_Fake('a', (_) => slow.future), _Fake('b', (_) => const ProviderNotFound('b')), c],
          plan: plan, hedgeAfter: const Duration(milliseconds: 30));
      final first = await o.lookup(isbn('9780140328721')).firstWhere((s) => s.metadata != null).timeout(const Duration(seconds: 2));
      expect(first.metadata!.title, 'T');
      slow.complete(const ProviderNotFound('a'));
    });

    test('todas sem rede → sem conexão; umas sem rede e outras "não tenho" → inconclusivo', () async {
      Future<LookupStatus> run(ProviderResult a, ProviderResult b, ProviderResult c) async => (await LookupOrchestrator(
              [_Fake('a', (_) => a), _Fake('b', (_) => b), _Fake('c', (_) => c)], plan: plan)
          .lookup(isbn('9780140328721'))
          .last)
          .status;
      const net = ProviderNetworkError('x', 'e'), no = ProviderNotFound('x'), lim = ProviderRateLimited('x');
      expect(await run(net, net, net), LookupStatus.failedNetwork);
      expect(await run(net, no, no), LookupStatus.inconclusive);
      expect(await run(lim, no, no), LookupStatus.failedRateLimited);
      expect(await run(no, no, no), LookupStatus.notFound);
    });
  });

  test('Google: depois de um 429 não insiste até a pausa acabar; trocar a chave libera', () async {
    var calls = 0;
    String? key;
    final g = GoogleBooksProvider(
      MockClient((r) async {
        calls++;
        return r.url.queryParameters['key'] == null ? http.Response('', 429) : http.Response('{"totalItems":0}', 200);
      }),
      apiKeyProvider: () => key,
      retryDelay: Duration.zero,
    );
    final i = isbn('9780140328721');
    expect(await g.lookup(i), isA<ProviderRateLimited>());
    final after = calls;
    expect(await g.lookup(i), isA<ProviderRateLimited>());
    expect(calls, after, reason: 'nem chega a consultar');
    key = 'minha-chave';
    expect(await g.lookup(i), isA<ProviderNotFound>());
  });

  test('endereços das consultas', () {
    final i = isbn('9783453315839');
    expect('${DnbProvider(_client).uriFor(i)}', startsWith('https://services.dnb.de/sru/dnb?'));
    expect(DnbProvider(_client).uriFor(i).queryParameters['query'], 'num=9783453315839');
    expect(K10plusProvider(_client).uriFor(i).queryParameters['query'], 'pica.isb=9783453315839');
    expect(BnfProvider(_client).uriFor(i).queryParameters['query'], 'bib.isbn all "9783453315839"');
  });
}
