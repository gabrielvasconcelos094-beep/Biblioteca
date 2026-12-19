import 'package:book_lookup/book_lookup.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:isbn_core/isbn_core.dart';
import 'package:test/test.dart';

Isbn13 isbn(String s) => (parseManual(s) as IsbnAccepted).isbn;

void main() {
  test('Google: https, sem dobra, versão maior primeiro e original como reserva', () {
    final v = googleCoverVariants({
      'smallThumbnail': 'http://books.google.com/books/content?id=A&printsec=frontcover&img=1&zoom=5&edge=curl&source=gbs_api',
      'thumbnail': 'http://books.google.com/books/content?id=A&printsec=frontcover&img=1&zoom=1&edge=curl&source=gbs_api',
    });
    expect(v.first, 'https://books.google.com/books/content?id=A&printsec=frontcover&img=1&zoom=1&source=gbs_api&fife=w800');
    expect(v[1], 'https://books.google.com/books/content?id=A&printsec=frontcover&img=1&zoom=1&source=gbs_api');
    expect(v.every((u) => u.startsWith('https://') && !u.contains('edge=curl')), isTrue);
    expect(v.length, 4);
  });

  test('fusão junta as capas de TODOS os provedores, na prioridade', () {
    final i = isbn('9780140328721');
    final m = mergeMetadata(i, [
      ProviderFound('b', BookMetadata(isbn13: i, title: 'T', coverUrl: 'https://b/1.jpg'), ''),
      ProviderFound('a', BookMetadata(isbn13: i, coverUrl: 'https://a/1.jpg', coverUrls: const ['https://a/1.jpg', 'https://a/2.jpg']), ''),
    ], priority: const ['a', 'b'])!;
    expect(m.coverUrl, 'https://a/1.jpg');
    expect(m.allCoverUrls, ['https://a/1.jpg', 'https://a/2.jpg', 'https://b/1.jpg']);
  });

  test('candidatas: provedores → Open Library por ISBN → Amazon (só 978)', () {
    final i = isbn('9780140328721');
    final c = coverCandidates(i, BookMetadata(isbn13: i, coverUrl: 'https://p/c.jpg'));
    expect(c, [
      'https://p/c.jpg',
      'https://covers.openlibrary.org/b/isbn/9780140328721-L.jpg?default=false',
      'https://m.media-amazon.com/images/P/0140328726.01.L.jpg',
    ]);
    // Sem metadados ainda há o que tentar.
    expect(coverCandidates(i, null).length, 2);
    // 979 não tem ISBN-10 → sem Amazon.
    final j = isbn('9791032305690');
    expect(coverCandidates(j, null), ['https://covers.openlibrary.org/b/isbn/9791032305690-L.jpg?default=false']);
  });

  test('Open Library oferece a capa por ISBN e pelos ids de capa', () {
    final i = isbn('9780140328721');
    final r = OpenLibraryProvider(MockClient((_) async => http.Response('', 404))).parse(i, '''
{"ISBN:9780140328721": {"details": {"title": "Fantastic Mr Fox", "covers": [8739161, -1]}}}''');
    expect(r, isA<ProviderFound>());
    final m = (r as ProviderFound).metadata;
    expect(m.allCoverUrls, [
      'https://covers.openlibrary.org/b/isbn/9780140328721-L.jpg?default=false',
      'https://covers.openlibrary.org/b/id/8739161-L.jpg',
    ]);
  });

  test('busca de capas de outras edições pelo título (e autor)', () async {
    Uri? asked;
    final g = GoogleBooksProvider(MockClient((req) async {
      asked = req.url;
      return http.Response('''{"items": [
        {"volumeInfo": {"title": "A", "imageLinks": {"thumbnail": "http://books.google.com/books/content?id=1&zoom=1"}}},
        {"volumeInfo": {"title": "B"}},
        {"volumeInfo": {"title": "C", "imageLinks": {"thumbnail": "http://books.google.com/books/content?id=1&zoom=1"}}},
        {"volumeInfo": {"title": "D", "imageLinks": {"smallThumbnail": "http://books.google.com/books/content?id=2&zoom=5"}}}
      ]}''', 200, headers: {'content-type': 'application/json; charset=utf-8'});
    }));
    final groups = await g.searchCovers('Dom Casmurro', author: 'Machado de Assis');
    expect(asked!.queryParameters['q'], 'intitle:Dom Casmurro inauthor:Machado de Assis');
    expect(groups.length, 2, reason: 'volume sem imagem fica de fora; repetido também');
    expect(groups.first.first, 'https://books.google.com/books/content?id=1&zoom=1&fife=w800');
    expect(await GoogleBooksProvider(MockClient((_) async => http.Response('x', 500))).searchCovers('X'), isEmpty);
  });
}
