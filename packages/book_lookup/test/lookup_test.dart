// ATENÇÃO: os JSONs abaixo são fixtures escritas à mão a partir do formato
// documentado das APIs. NÃO são capturas ao vivo (nesta sessão o Open Library
// estava bloqueado e o Google Books respondia HTTP 429). A validação contra
// respostas reais é um item pendente do protocolo de testes.
import 'dart:async';
import 'dart:convert';

import 'package:book_lookup/book_lookup.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:isbn_core/isbn_core.dart';
import 'package:test/test.dart';

final isbn = (parseManual('9780140328721') as IsbnAccepted).isbn;

String googleBody({
  String id = '9780140328721',
  String title = 'Fantastic Mr Fox',
  String? date = '1988-09-01',
}) => jsonEncode({
  'kind': 'books#volumes',
  'totalItems': 1,
  'items': [
    {
      'volumeInfo': {
        'title': title,
        'subtitle': 'Edição escolar',
        'authors': ['Roald Dahl'],
        'publisher': 'Puffin',
        'publishedDate': date,
        'description': 'Mr Fox outwits three farmers.',
        'industryIdentifiers': [
          {'type': 'ISBN_10', 'identifier': '0140328726'},
          {'type': 'ISBN_13', 'identifier': id},
        ],
        'pageCount': 96,
        'language': 'en',
        'imageLinks': {
          'thumbnail': 'http://books.google.com/books/content?id=x&zoom=1',
        },
      },
    },
  ],
});

String olBody({
  List<String> isbn13 = const ['9780140328721'],
  List<String> isbn10 = const ['0140328726'],
}) => jsonEncode({
  'ISBN:9780140328721': {
    'thumbnail_url': 'https://covers.openlibrary.org/b/id/1-S.jpg',
    'details': {
      'title': 'Fantastic Mr. Fox',
      'authors': [
        {'name': 'Roald Dahl', 'key': '/authors/OL34184A'},
      ],
      'publishers': ['Puffin Books'],
      'publish_date': 'Sep 1988',
      'number_of_pages': 96,
      'isbn_13': isbn13,
      'isbn_10': isbn10,
      'languages': [
        {'key': '/languages/eng'},
      ],
      'description': {'type': '/type/text', 'value': 'Classic.'},
    },
  },
});

class _Fake implements BookMetadataProvider {
  @override
  final String id;
  final Duration delay;
  final ProviderResult Function() make;
  _Fake(this.id, this.delay, this.make);
  @override
  Future<ProviderResult> lookup(Isbn13 isbn) => Future.delayed(delay, make);
  @override
  ProviderResult parse(Isbn13 isbn, String body) => make();
}

void main() {
  group('GoogleBooksProvider.parse', () {
    final p = GoogleBooksProvider(
      MockClient((_) async => http.Response('', 500)),
    );

    test('extrai campos e força https na capa', () {
      final r = p.parse(isbn, googleBody()) as ProviderFound;
      final m = r.metadata;
      expect(m.title, 'Fantastic Mr Fox');
      expect(m.authors, ['Roald Dahl']);
      expect(m.publishedYear, 1988);
      expect(m.pageCount, 96);
      expect(m.languageCode, 'en');
      expect(m.coverUrl, startsWith('https://'));
      expect(m.sources['title'], 'google_books');
    });

    test('A5: volume de OUTRA edição é rejeitado (identifierMismatch)', () {
      final r = p.parse(
        isbn,
        googleBody(id: '9780000000002').replaceAll('0140328726', '0000000002'),
      );
      expect(r, isA<ProviderNotFound>());
      expect((r as ProviderNotFound).identifierMismatch, isTrue);
    });

    test('sem itens → NotFound; JSON quebrado → ParseError', () {
      expect(p.parse(isbn, '{"totalItems":0}'), isA<ProviderNotFound>());
      expect(p.parse(isbn, 'not json'), isA<ProviderParseError>());
    });
  });

  group('GoogleBooksProvider.lookup (rede simulada)', () {
    test('429 → RateLimited com Retry-After', () async {
      final p = GoogleBooksProvider(
        MockClient(
          (_) async => http.Response('', 429, headers: {'retry-after': '30'}),
        ),
      );
      final r = await p.lookup(isbn) as ProviderRateLimited;
      expect(r.retryAfter, const Duration(seconds: 30));
    });

    test('exceção de socket → NetworkError (≠ NotFound)', () async {
      final p = GoogleBooksProvider(
        MockClient((_) async => throw http.ClientException('sem rede')),
      );
      expect(await p.lookup(isbn), isA<ProviderNetworkError>());
    });

    test('consulta usa q=isbn:<13> e inclui chave quando fornecida', () async {
      late Uri seen;
      final p = GoogleBooksProvider(
        MockClient((req) async {
          seen = req.url;
          return http.Response(googleBody(), 200);
        }),
        apiKey: 'K',
      );
      expect(await p.lookup(isbn), isA<ProviderFound>());
      expect(seen.queryParameters['q'], 'isbn:9780140328721');
      expect(seen.queryParameters['key'], 'K');
    });
  });

  group('OpenLibraryProvider.parse', () {
    final p = OpenLibraryProvider(
      MockClient((_) async => http.Response('', 500)),
    );

    test('extrai campos, idioma MARC→ISO e capa por ISBN', () {
      final m = (p.parse(isbn, olBody()) as ProviderFound).metadata;
      expect(m.title, 'Fantastic Mr. Fox');
      expect(m.authors, ['Roald Dahl']);
      expect(m.publisher, 'Puffin Books');
      expect(m.publishedYear, 1988);
      expect(m.languageCode, 'en');
      expect(m.description, 'Classic.');
      expect(m.coverUrl, contains('/b/isbn/9780140328721-L.jpg?default=false'));
    });

    test('A5: identificadores de outra edição → mismatch', () {
      final r = p.parse(
        isbn,
        olBody(isbn13: ['9780000000002'], isbn10: ['0000000002']),
      );
      expect((r as ProviderNotFound).identifierMismatch, isTrue);
    });

    test('{} → NotFound', () {
      expect(p.parse(isbn, '{}'), isA<ProviderNotFound>());
    });
  });

  group('normalizeLanguageCode / parseYear', () {
    test('MARC, ISO e variantes regionais', () {
      expect(normalizeLanguageCode('/languages/por'), 'pt');
      expect(normalizeLanguageCode('pt-BR'), 'pt');
      expect(normalizeLanguageCode('ENG'), 'en');
      expect(normalizeLanguageCode('xxx'), isNull);
      expect(normalizeLanguageCode(''), isNull);
      expect(normalizeLanguageCode(null), isNull);
    });
    test('anos', () {
      expect(parseYear('2008-08-01'), 2008);
      expect(parseYear('Sep 1988'), 1988);
      expect(parseYear('c1999'), 1999);
      expect(parseYear('s.d.'), isNull);
      expect(parseYear('9999'), isNull);
    });
  });

  group('mergeMetadata', () {
    ProviderFound f(String id, BookMetadata m) => ProviderFound(id, m, '');
    test('prioridade por campo e autores não são misturados', () {
      final a = f(
        'a',
        BookMetadata(
          isbn13: isbn,
          title: 'A',
          authors: const ['X'],
          pageCount: null,
        ),
      );
      final b = f(
        'b',
        BookMetadata(
          isbn13: isbn,
          title: 'B',
          authors: const ['Y', 'Z'],
          pageCount: 10,
        ),
      );
      final m = mergeMetadata(isbn, [b, a], priority: ['a', 'b'])!;
      expect(m.title, 'A');
      expect(m.authors, ['X']);
      expect(m.pageCount, 10);
      expect(m.sources['title'], 'a');
      expect(m.sources['pageCount'], 'b');
    });
    test(
      'sem resultados → null',
      () => expect(mergeMetadata(isbn, []), isNull),
    );
  });

  group('LookupOrchestrator', () {
    BookMetadata meta({bool cover = true}) => BookMetadata(
      isbn13: isbn,
      title: 'T',
      authors: const ['A'],
      coverUrl: cover ? 'https://c' : null,
    );

    test('emite o primeiro resultado sem esperar o provedor lento', () async {
      final fast = _Fake(
        'fast',
        const Duration(milliseconds: 10),
        () => ProviderFound('fast', meta(), ''),
      );
      final slow = _Fake(
        'slow',
        const Duration(milliseconds: 200),
        () => ProviderFound('slow', meta(), ''),
      );
      final snaps = await LookupOrchestrator(
        [slow, fast],
        priority: ['fast', 'slow'],
      ).lookup(isbn).toList();
      expect(snaps.length, 2);
      expect(snaps.first.done, isFalse);
      expect(snaps.first.metadata?.title, 'T');
      expect(snaps.first.status, LookupStatus.complete);
      expect(snaps.last.done, isTrue);
    });

    test('todos NotFound → notFound', () async {
      final ps = [
        _Fake('a', Duration.zero, () => const ProviderNotFound('a')),
        _Fake('b', Duration.zero, () => const ProviderNotFound('b')),
      ];
      final last = (await LookupOrchestrator(ps).lookup(isbn).toList()).last;
      expect(last.status, LookupStatus.notFound);
      expect(last.metadata, isNull);
    });

    test(
      'NotFound + erro de rede → inconclusive (nem "não encontrado", nem "sem internet")',
      () async {
        final ps = [
          _Fake('a', Duration.zero, () => const ProviderNotFound('a')),
          _Fake('b', Duration.zero, () => const ProviderNetworkError('b', 'x')),
        ];
        final last = (await LookupOrchestrator(ps).lookup(isbn).toList()).last;
        expect(last.status, LookupStatus.inconclusive);
      },
    );

    test('NotFound + 429 → failedRateLimited', () async {
      final ps = [
        _Fake('a', Duration.zero, () => const ProviderNotFound('a')),
        _Fake('b', Duration.zero, () => const ProviderRateLimited('b')),
      ];
      final last = (await LookupOrchestrator(ps).lookup(isbn).toList()).last;
      expect(last.status, LookupStatus.failedRateLimited);
    });

    test('um achou sem capa + outro falhou → partial', () async {
      final ps = [
        _Fake(
          'a',
          Duration.zero,
          () => ProviderFound('a', meta(cover: false), ''),
        ),
        _Fake('b', Duration.zero, () => const ProviderNetworkError('b', 'x')),
      ];
      final last = (await LookupOrchestrator(ps).lookup(isbn).toList()).last;
      expect(last.status, LookupStatus.partial);
      expect(last.metadata?.title, 'T');
    });

    test('provedor que estoura o timeout vira NetworkError', () async {
      final ps = [
        _Fake(
          'slow',
          const Duration(seconds: 5),
          () => ProviderFound('slow', meta(), ''),
        ),
      ];
      final last = (await LookupOrchestrator(
        ps,
        providerTimeout: const Duration(milliseconds: 50),
      ).lookup(isbn).toList()).last;
      expect(last.status, LookupStatus.failedNetwork);
    });
  });
}
