// A chave da Books API: o que o Google responde a cada tipo de chave e o que o
// app faz depois. Os corpos de erro são os que o serviço devolve de verdade
// (chave inválida e cota zero colhidos em 23/12/2026).
import 'package:book_lookup/book_lookup.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:isbn_core/isbn_core.dart';
import 'package:test/test.dart';

const invalid = '{"error":{"code":400,"message":"API key not valid. Please pass a valid API key.","errors":[{"domain":"global",'
    '"reason":"badRequest"}],"status":"INVALID_ARGUMENT","details":[{"reason":"API_KEY_INVALID","domain":"googleapis.com"}]}}';
const noQuota = '{"error":{"code":429,"message":"Quota exceeded for quota metric \'Queries\'","errors":[{"reason":"rateLimitExceeded"}],'
    '"status":"RESOURCE_EXHAUSTED","details":[{"reason":"RATE_LIMIT_EXCEEDED","metadata":{"quota_limit_value":"0"}}]}}';
const off = '{"error":{"code":403,"status":"PERMISSION_DENIED","details":[{"reason":"SERVICE_DISABLED"}]}}';
const blocked = '{"error":{"code":403,"status":"PERMISSION_DENIED","details":[{"reason":"API_KEY_ANDROID_APP_BLOCKED"}]}}';

void main() {
  final i = (parseManual('9788535914849') as IsbnAccepted).isbn;

  test('cada resposta diz o que há com a chave', () async {
    Future<KeyCheck> check(http.Response r) => GoogleBooksProvider(MockClient((_) async => r)).checkKey(' K ');
    expect(await check(http.Response('{"totalItems":1}', 200)), KeyCheck.works);
    expect(await check(http.Response(invalid, 400)), KeyCheck.invalid);
    expect(await check(http.Response(off, 403)), KeyCheck.apiOff);
    expect(await check(http.Response(blocked, 403)), KeyCheck.restricted);
    expect(await check(http.Response(noQuota, 429)), KeyCheck.limited);
    expect(await check(http.Response('', 503)), KeyCheck.offline);
    expect(await GoogleBooksProvider(MockClient((_) async => throw http.ClientException('sem rede'))).checkKey('K'), KeyCheck.offline);
  });

  test('chave recusada sai de uso sozinha; outra chave volta a valer', () async {
    final keys = <String?>[];
    var key = 'errada';
    final g = GoogleBooksProvider(
      MockClient((r) async {
        final k = r.url.queryParameters['key'];
        keys.add(k);
        return k == 'errada' ? http.Response(invalid, 400) : http.Response('{"totalItems":0}', 200);
      }),
      apiKeyProvider: () => key,
    );
    expect(g.hasKey, isTrue);
    expect(await g.lookup(i), isA<ProviderParseError>().having((r) => r.message, 'motivo', 'chave recusada'));
    expect(g.hasKey, isFalse, reason: 'uma chave errada não deixa o app pior do que sem chave');
    expect(g.refusal, KeyCheck.invalid);
    key = 'certa';
    expect(g.hasKey, isTrue);
    expect(g.refusal, isNull);
    expect(await g.lookup(i), isA<ProviderNotFound>());
    expect(keys, ['errada', 'certa']);
  });

  test('sem chave não insiste: a cota é diária', () async {
    var calls = 0;
    final g = GoogleBooksProvider(MockClient((_) async {
      calls++;
      return http.Response(noQuota, 429);
    }));
    expect(await g.lookup(i), isA<ProviderRateLimited>());
    expect(calls, 1);
  });

  test('busca pelo nome sem chave vai direto ao feed', () async {
    final hosts = <String>{};
    final c = MockClient((r) async {
      hosts.add(r.url.host);
      return http.Response(r.url.host == 'openlibrary.org' ? '{"docs":[]}' : '<feed/>', 200);
    });
    final last = await BookSearch(c, google: GoogleBooksProvider(c)).watch('dom casmurro').last;
    expect(hosts, isNot(contains('www.googleapis.com')));
    expect(hosts, containsAll(['books.google.com', 'openlibrary.org']));
    expect(last.failures.keys, isNot(contains('google_books')));
  });

  test('capas pelo título: as fontes se intercalam e a que falha não atrapalha', () async {
    const feed = '<feed xmlns="http://www.w3.org/2005/Atom" xmlns:dc="http://purl.org/dc/terms">'
        '<entry><id>http://www.google.com/books/feeds/volumes/AAA</id>'
        '<link rel="http://schemas.google.com/books/2008/thumbnail" href="x"/><dc:title>Um</dc:title></entry>'
        '<entry><id>http://www.google.com/books/feeds/volumes/BBB</id><dc:title>Sem capa</dc:title></entry></feed>';
    Future<List<List<String>>> covers({required bool google}) {
      final c = MockClient((r) async => r.url.host == 'openlibrary.org'
          ? http.Response('{"docs":[{"cover_i":7},{"title":"sem"},{"cover_i":9}]}', 200)
          : http.Response(feed, google ? 200 : 500));
      return BookSearch(c, google: GoogleBooksProvider(c)).coversByTitle('Um', author: 'A');
    }

    final all = await covers(google: true);
    expect(all.map((x) => Uri.parse(x.first).host), ['books.google.com', 'covers.openlibrary.org', 'covers.openlibrary.org']);
    expect(await covers(google: false), [
      ['https://covers.openlibrary.org/b/id/7-L.jpg'],
      ['https://covers.openlibrary.org/b/id/9-L.jpg'],
    ]);
  });
}
