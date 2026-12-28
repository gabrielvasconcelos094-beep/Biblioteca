import 'package:book_lookup/book_lookup.dart';
import 'package:book_lookup/src/club_covers.dart' show clubCoversByTitle;
import 'package:book_lookup/src/club_table.dart';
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

    test('com o ISBN da editora parceira fica por último, e só no ano da caixinha', () {
      final i = isbn('9788501926616');
      BookMetadata m({int? year, String author = 'Matt Haig'}) => BookMetadata(isbn13: i, title: 'A vida impossível', authors: [author], publisher: 'Editora parceira', publishedYear: year);
      final box = tagTable.firstWhere((t) => t.$1 == 'A vida impossível').$4;
      expect(coverCandidates(i, m(year: box)).last, contains('taglivros.com'));
      expect(coverCandidates(i, m(year: box)).first, isNot(contains('taglivros.com')));
      for (final other in [m(), m(year: box - 9), m(year: box, author: 'Outra Pessoa')]) {
        expect(coverCandidates(i, other).where((u) => u.contains('taglivros')), isEmpty);
      }
    });
  });

  test('na escolha à mão aparecem as capas dos clubes para aquele título e autor', () {
    expect(clubCoversByTitle('Frankenstein', 'Mary Shelley').single, contains('/box-30.'));
    expect(clubCoversByTitle('Mama', 'Terry McMillan').single, contains('taglivros'));
    expect(clubCoversByTitle('Mama', 'Outra Pessoa'), isEmpty);
    expect(clubCoversByTitle('Livro que não existe', null), isEmpty);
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
