import 'dart:convert';

import 'package:book_lookup/book_lookup.dart';
import 'package:book_lookup/src/club_covers.dart' show clubCoversByTitle;
import 'package:book_lookup/src/club_facts.dart';
import 'package:book_lookup/src/club_table.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:isbn_core/isbn_core.dart';
import 'package:test/test.dart';

Isbn13 isbn(String s) => (parseManual(s) as IsbnAccepted).isbn;

void main() {
  group('Clube de Literatura Clássica', () {
    test('pelo ISBN, mesmo que a ficha tenha outro título ou nenhum', () {
      expect(clubCovers(isbn: isbn('9786587036380')).sure.single, contains('/box-10.webp#cantos='));
      expect(clubCovers(isbn: isbn('9786587036977'), title: 'A Gaivota + O Tio Vânia').sure.single, contains('/box-51.'));
    });

    test('pela editora: título e autor têm de combinar', () {
      List<String> of(String t, List<String> a, {String p = 'Clube de Literatura Clássica'}) => clubCovers(title: t, authors: a, publisher: p).sure;
      expect(of('Os três mosqueteiros', ['Alexandre Dumas']).single, contains('/box-76.'));
      expect(of('Idiota', ['Fiódor Mikhailovitch Dostoiévski']).single, contains('/box-57.'));
      expect(of('Obras Completas', ['Arthur Rimbaud']).single, contains('/box-54.'));
      expect(of('Obras Completas de Virgílio', ['Virgílio']).single, contains('/box-31.'));
      expect(of('Ifigênia', ['Francisco Dias Gomes']), isEmpty, reason: 'o livreto que acompanha a caixa é outro livro');
      expect(of('Os três mosqueteiros', ['Alexandre Dumas'], p: 'Zahar'), isEmpty, reason: 'edição de outra editora');
    });

    test('os livretos da caixa não ganham a capa do livro grande', () {
      expect(clubCovers(isbn: isbn('9786587036267'), title: 'A Peste Escarlate', authors: ['Jack London'], publisher: 'Clube de Literatura Clássica').sure, isEmpty);
    });
  });

  group('TAG', () {
    test('com o ISBN da TAG a capa dela vem primeiro, ainda que a ficha traga outro nome como autor', () {
      final i = isbn('9786588526279');
      final c = coverCandidates(i, BookMetadata(isbn13: i, title: 'A conspiração do violino', authors: ['Quem organizou'], coverUrl: 'https://p/c.jpg'));
      expect(c.first, startsWith('https://taglivros.com/'));
      expect(c, contains('https://p/c.jpg'));
    });

    test('com o ISBN da editora parceira fica por último, e nunca se o ano for outro', () {
      final i = isbn('9788501926616');
      BookMetadata m({int? year, String author = 'Matt Haig'}) => BookMetadata(isbn13: i, title: 'A vida impossível', authors: [author], publisher: 'Editora parceira', publishedYear: year);
      final box = tagTable.firstWhere((t) => t.$1 == 'A vida impossível').$4;
      expect(coverCandidates(i, m(year: box)).last, contains('taglivros.com'));
      expect(coverCandidates(i, m(year: box)).first, isNot(contains('taglivros.com')));
      expect(coverCandidates(i, m()).last, contains('taglivros.com'), reason: 'sem ano, nada contradiz');
      for (final other in [m(year: box - 9), m(year: box, author: 'Outra Pessoa')]) {
        expect(coverCandidates(i, other).where((u) => u.contains('taglivros')), isEmpty);
      }
    });
  });

  group('ficha completa', () {
    test('o começo novo do Clube e os outros códigos da mesma edição', () {
      expect(clubEditionByIsbn(isbn('9786585968041'))?.title, 'O Idiota');
      final box = clubEditionByIsbn(isbn('9786587036472'))!;
      expect((box.title, box.isbn?.value), ('Guerra e Paz', '9786587036496'));
      expect(clubCovers(isbn: isbn('9786588526569')).sure, hasLength(1));
      // O livreto da caixa tem o mesmo começo, e não é o livro.
      expect(mergeMetadata(isbn('9786585968058'), const []), isNull);
    });

    test('cada livro das tabelas tem a sua, com códigos válidos e sem repetição', () {
      expect(clubFacts.length, clubeTable.length + tagTable.length);
      final codes = [for (final f in clubFacts) if (f.$4.isNotEmpty) ...f.$4.split(' ')];
      expect(codes.every((c) => parseManual(c) is IsbnAccepted), isTrue);
      expect(codes.toSet().length, codes.length);
      expect(clubEditions.where((e) => e.edition.isEmpty || e.originalLanguage.isEmpty || e.country.isEmpty), isEmpty);
    });

    test('na busca vêm páginas, edição, tradução e país', () async {
      final s = BookSearch(MockClient((_) async => throw http.ClientException('sem rede')));
      final r = (await s.search('morro dos ventos uivantes clube', clubs: true)).first;
      expect((r.pageCount, r.year, r.club?.edition), (328, 2024, 'Box #53, setembro de 2024'));
      expect((r.club?.translators.single, r.club?.originalLanguage, r.club?.country, r.club?.written), ('Eduardo Levy', 'en', 'GB', 1847));
    });

    test('pelo código de barras: sozinha sem internet, e completando a editora parceira', () {
      final own = clubEditions.firstWhere((e) => e.isbn?.value == '9786587036564');
      final m = mergeMetadata(own.isbn!, const [])!;
      expect((m.title, m.publisher, m.pageCount, m.edition), ('Frankenstein', own.club, own.pages, own.edition));
      final partner = clubEditions.firstWhere((e) => e.isbn != null && e.club.contains('TAG') && !e.isbn!.value.startsWith('9786588526') && e.pages != null && e.title.length > 12);
      ProviderFound found(String title) => ProviderFound('x', BookMetadata(isbn13: partner.isbn!, title: title, authors: [?partner.author], publisher: 'Parceira', pageCount: 7), '');
      final p = mergeMetadata(partner.isbn!, [found(partner.title)])!;
      expect((p.publisher, p.pageCount, p.edition), ('Parceira', 7, partner.edition));
      expect(mergeMetadata(partner.isbn!, [found('Zzyzx quadrilátero')])!.edition, isNull, reason: 'a fonte fala de outro livro');
    });
  });

  test('na escolha à mão aparecem as capas dos clubes para aquele título e autor', () {
    expect(clubCoversByTitle('Frankenstein', 'Mary Shelley').single, contains('/box-30.'));
    expect(clubCoversByTitle('Mama', 'Terry McMillan').single, contains('taglivros'));
    expect(clubCoversByTitle('Mama', 'Outra Pessoa'), isEmpty);
    expect(clubCoversByTitle('Livro que não existe', null), isEmpty);
  });

  group('na busca pelo nome', () {
    BookSearch search([Object? feed]) => BookSearch(MockClient((r) async => feed == null ? throw http.ClientException('sem rede') : http.Response.bytes(utf8.encode(jsonEncode(feed)), 200)));

    test('a edição do clube aparece com capa, mesmo sem internet', () async {
      final r = (await search().search('os tres mosqueteiros dumas', clubs: true)).single;
      expect((r.title, r.publisher, r.languageCode), ('Os Três Mosqueteiros', 'Clube de Literatura Clássica', 'pt'));
      expect(r.coverUrls.single, contains('/box-76.webp#cantos='));
      expect((await search().search('frankenstein clube', clubs: true)).first.isbn?.value, '9786587036564');
      expect((await search().search('memphis tag', clubs: true)).first.publisher, contains('TAG'));
    });

    test('só entra o que tem tudo o que se escreveu, e só em português', () async {
      expect(await search().search('memphis elvis presley', clubs: true), isEmpty);
      expect(await search().search('frankenstein', only: 'en', clubs: true), isEmpty);
    });

    test('não se repete com a ficha de outra fonte, nem some por causa dela', () async {
      Map<String, Object> doc(String title, String by, String house, {String? isbn, int? year}) =>
          {'title': title, 'author_name': [by], 'publisher': [house], 'isbn': [?isbn], 'first_publish_year': ?year, 'language': ['por']};
      final r = await search({
        'docs': [
          doc('Memphis', 'Tara M. Stringfellow', 'TAG', isbn: '9788501926616'),
          doc('Memphis', 'Tara M. Stringfellow', 'Outra Editora', isbn: '9788535910704'),
        ]
      }).search('memphis stringfellow', clubs: true);
      expect(r, hasLength(2));
      final tag = r.firstWhere((x) => x.isbn?.value == '9788501926616');
      expect(tag.coverUrls.any((u) => u.contains('taglivros')), isTrue);
      expect({for (final x in r) x.key}, hasLength(2));
    });

    test('a ficha simples de outra fonte continua na lista', () async {
      final r = await search({
        'docs': [
          {'title': 'Memórias Póstumas de Brás Cubas', 'author_name': ['Machado de Assis'], 'language': ['por']},
          {'title': 'O Idiota', 'author_name': ['Fiódor Dostoiévski'], 'language': ['por']},
        ]
      }).search('o idiota', clubs: true);
      expect(r, hasLength(2), reason: 'a do Clube e a outra, as duas sem ISBN e sem ano');
      expect({for (final x in r) x.key}, hasLength(2));
    });

    test('todas têm uma chave só delas', () {
      final all = [for (final e in clubEditions) BookSearchResult(title: e.title, authors: [?e.author], year: e.year, isbn: e.isbn, publisher: e.club, sources: const {'clubes'}).key];
      expect(all.toSet(), hasLength(all.length));
    });
  });

  test('o mesmo nome em outra grafia é a mesma pessoa', () {
    expect(sameAuthor(['Fyodor Dostoyevsky'], 'Fiódor Dostoiévski'), isTrue);
    expect(sameAuthor(['Anne Brontë'], 'Jane Austen'), isFalse);
    expect(titleKey('Os Trabalhadores do Mar'), titleKey('Trabalhadores do mar'));
  });

  test('a tabela está inteira', () {
    expect(clubeTable.length, greaterThan(80));
    expect(tagTable.length, greaterThan(160));
    final tails = [for (final e in clubeTable) ...e.$4.split(' ').where((s) => s.isNotEmpty)];
    expect(tails.toSet().length, tails.length, reason: 'nenhum ISBN em duas caixas');
    for (final t in tails) {
      expect(parseManual('9786587036$t'), isA<IsbnAccepted>());
    }
    for (final e in clubeTable) {
      final q = e.$5.split(',').map(int.parse).toList();
      expect(q.length, 8);
      expect(q.every((v) => v > 0 && v < 1000), isTrue, reason: e.$1);
    }
    expect(tagTable.every((t) => Uri.parse(t.$3).isScheme('https') && t.$2.isNotEmpty), isTrue);
  });
}
