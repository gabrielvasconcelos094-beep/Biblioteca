import 'package:book_lookup/book_lookup.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:isbn_core/isbn_core.dart';
import 'package:test/test.dart';

// Fixture escrita a partir do formato documentado da BrasilAPI (não é captura ao vivo).
const body = '''{"isbn":"9786559211319","title":"Um livro de teste","subtitle":null,
"authors":["Fulana de Tal"],"publisher":"Editora X","synopsis":"Sinopse.","dimensions":{"width":14,"height":21,"unit":"CENTIMETER"},
"year":2021,"format":"PHYSICAL","page_count":256,"subjects":["Ficção"],"location":"SAO PAULO, SP","retail_price":null,
"cover_url":"http://exemplo.com/capa.jpg","provider":"cbl"}''';

Isbn13 isbn(String s) => (parseManual(s) as IsbnAccepted).isbn;

void main() {
  test('parse: campos, https na capa, idioma ausente', () {
    final p = BrasilApiProvider(MockClient((_) async => http.Response('', 200)));
    final r = p.parse(isbn('9786559211319'), body) as ProviderFound;
    expect(r.metadata.title, 'Um livro de teste');
    expect(r.metadata.authors, ['Fulana de Tal']);
    expect(r.metadata.pageCount, 256);
    expect(r.metadata.publishedYear, 2021);
    expect(r.metadata.coverUrl, 'https://exemplo.com/capa.jpg');
    expect(r.metadata.languageCode, isNull);
  });

  test('resposta de OUTRO isbn é rejeitada', () {
    final p = BrasilApiProvider(MockClient((_) async => http.Response('', 200)));
    final r = p.parse(isbn('9780140328721'), body);
    expect(r, isA<ProviderNotFound>());
  });

  test('404/400 = não encontrado; 429 = limite; 500 = rede', () async {
    Future<ProviderResult> go(int code) =>
        BrasilApiProvider(MockClient((_) async => http.Response('{}', code))).lookup(isbn('9786559211319'));
    expect(await go(404), isA<ProviderNotFound>());
    expect(await go(400), isA<ProviderNotFound>());
    expect(await go(429), isA<ProviderRateLimited>());
    expect(await go(503), isA<ProviderNetworkError>());
  });

  test('Google Books: 429 → tenta de novo uma vez e usa a chave dinâmica', () async {
    var calls = 0;
    String? usedKey;
    final g = GoogleBooksProvider(
      MockClient((req) async {
        calls++;
        usedKey = req.url.queryParameters['key'];
        return http.Response('{}', 429);
      }),
      apiKeyProvider: () => 'MINHA-CHAVE',
      retryDelay: Duration.zero,
    );
    final r = await g.lookup(isbn('9786559211319'));
    expect(r, isA<ProviderRateLimited>());
    expect(calls, 2);
    expect(usedKey, 'MINHA-CHAVE');
  });
}
