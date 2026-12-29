// Regras puras: busca e ordem da biblioteca, velocidade, previsão, arrumação da
// prateleira, histórico do livro, retrospectiva, avisos e cronômetro.
import 'package:biblioteca/domain/stats.dart';
import 'package:biblioteca/domain/year_style.dart';
import 'package:biblioteca/features/rewind/scenes.dart';
import 'package:drift/drift.dart' show Value;
import 'package:biblioteca/domain/insights.dart';
import 'package:biblioteca/features/home/home_rewind.dart';
import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/domain/book_history.dart';
import 'package:biblioteca/domain/library_query.dart';
import 'package:biblioteca/domain/reading_pace.dart';
import 'package:biblioteca/domain/rewind.dart';
import 'package:biblioteca/domain/shelf_names.dart';
import 'package:biblioteca/domain/shelf_order.dart';
import 'package:biblioteca/domain/snapshot.dart';
import 'package:biblioteca/services/notifications.dart';
import 'package:flutter_test/flutter_test.dart';

BookRow book(int id, String title,
        {String authors = '["A"]',
        String? lang = 'pt',
        String? isbn,
        int? pages,
        int? year,
        double? rating,
        String? series,
        double? n,
        int? color,
        String? original,
        String translators = '[]',
        String acquisition = 'owned',
        bool wishlist = false,
        DateTime? due,
        DateTime? created}) =>
    BookRow(
        id: id,
        title: title,
        authors: authors,
        languageCode: lang,
        isbn13: isbn,
        pageCount: pages,
        publishedYear: year,
        rating: rating,
        seriesName: series,
        seriesIndex: n,
        coverColor: color,
        originalLanguage: original,
        translators: translators,
        acquisition: acquisition,
        wishlist: wishlist,
        dueAt: due,
        metadataStatus: 'manual',
        userEditedFields: '[]',
        createdAt: created ?? DateTime(2026, 1, id),
        updatedAt: DateTime(2026));

ReadRow read(int id, int bookId, String status, DateTime from, {DateTime? to, int page = 0, bool known = true}) =>
    ReadRow(id: id, bookId: bookId, status: status, startedAt: from, finishedAt: to, currentPage: page, yearOnly: false, startKnown: known);

SessionRow session(int id, int readId, int bookId, DateTime at, int seconds, int from, int to) =>
    SessionRow(id: id, readId: readId, bookId: bookId, startedAt: at, seconds: seconds, startPage: from, endPage: to);

PageMarkRow mark(int id, int readId, int bookId, DateTime at, int from, int to) =>
    PageMarkRow(id: id, readId: readId, bookId: bookId, at: at, fromPage: from, toPage: to, undated: false);

NoteRow note(int id, int bookId, String body, DateTime at, {String kind = 'quote', bool liked = false}) =>
    NoteRow(id: id, bookId: bookId, kind: kind, body: body, liked: liked, createdAt: at, reviewLevel: 0);

List<String> titles(Iterable<BookRow> l) => [for (final b in l) b.title];

void main() {
  group('busca', () {
    final b = book(1, 'Memórias Póstumas de Brás Cubas', authors: '["Machado de Assis"]', isbn: '9788535914849');
    final s = Snapshot(books: [b]);
    bool hit(String q) => LibraryQuery.matchesText(s, b, q);

    test('palavras em qualquer ordem, sem acento', () {
      expect(hit('assis bras'), isTrue);
      expect(hit('  MEMORIAS  '), isTrue);
      expect(hit('assis cortiço'), isFalse);
      expect(hit(''), isTrue);
    });

    test('ISBN de 13, de 10 e um pedaço dele', () {
      expect(hit('978-85-359-1484-9'), isTrue);
      expect(hit('ISBN 9788535914849'), isTrue);
      expect(hit('14849'), isTrue);
      expect(hit('8535914846'), isTrue, reason: 'o livro antigo traz o ISBN de 10 dígitos');
      expect(hit('85-359-1484-6'), isTrue);
      expect(hit('8535914853'), isFalse);
      expect(hit('1484'), isFalse, reason: 'pedaço curto demais casaria com qualquer coisa');
      final x = book(2, 'Outro', isbn: '9780306406157');
      expect(LibraryQuery.matchesText(Snapshot(books: [x]), x, '030640615X'), isTrue);
    });
  });

  group('lista da biblioteca', () {
    final s = Snapshot(books: [
      book(1, 'O Cortiço', authors: '["Aluísio Azevedo"]', rating: 4.5),
      book(2, 'The Waves', authors: '["Virginia Woolf"]', lang: 'en', rating: 3),
      book(3, 'Água Viva', authors: '["Clarice Lispector"]'),
      book(4, '1984', authors: '["George Orwell"]', original: 'en'),
      book(5, 'Ulysses', authors: '["James Joyce"]', wishlist: true).copyWith(acquisition: 'none'),
    ], reads: [
      read(1, 1, 'done', DateTime(2024, 3, 1), to: DateTime(2024, 4, 1)),
      read(2, 2, 'done', DateTime(2026, 3, 1), to: DateTime(2026, 4, 1)),
      read(3, 3, 'reading', DateTime(2026, 5, 1)),
    ]);

    test('título: sem o artigo do idioma, números no "#"', () {
      final l = const LibraryQuery(sort: LibrarySort.title, desc: false).sections(s, s.books);
      expect([for (final x in l) '${x.title}: ${titles(x.books).join(', ')}'],
          ['#: 1984', 'A: Água Viva', 'C: O Cortiço', 'U: Ulysses', 'W: The Waves']);
    });

    test('só desejado não se mistura à biblioteca, mas aparece quando é procurado', () {
      const q = LibraryQuery(ownedFirst: true);
      expect(titles(q.run(s, s.books)), isNot(contains('Ulysses')));
      expect(titles(const LibraryQuery(ownedFirst: true, text: 'joyce').run(s, s.books)), ['Ulysses']);
      expect(titles(const LibraryQuery(ownedFirst: true, picked: {Facet.status: {'wishlist'}}).run(s, s.books)), ['Ulysses']);
      expect([for (final o in q.options(Facet.status, s, s.books)) (o.key, o.count)],
          [('done', 2), ('reading', 1), ('wishlist', 1), ('notStarted', 1), (kShelfKey, 4)], reason: 'a opção mostra que há desejos escondidos');
    });

    test('dentro de um critério as opções somam; entre critérios, restringem', () {
      final both = LibraryQuery(picked: const {Facet.language: {'pt', 'en'}, Facet.status: {'done'}}).run(s, s.books);
      expect(titles(both)..sort(), ['O Cortiço', 'The Waves']);
      const q = LibraryQuery(picked: {Facet.language: {'en'}, Facet.rating: {'4'}});
      expect(q.run(s, s.books), isEmpty);
      final rating = q.options(Facet.rating, s, s.books);
      expect(rating.firstWhere((o) => o.key == '4').count, 0, reason: 'o que está marcado continua à vista');
      expect(rating.firstWhere((o) => o.key == '3').count, 1);
    });

    test('quem não tem o dado fica no fim, nos dois sentidos', () {
      for (final desc in [true, false]) {
        final l = LibraryQuery(sort: LibrarySort.rating, desc: desc).sections(s, s.books);
        expect(l.last.title, 'Sem nota');
        expect([for (final x in l.take(2)) x.title], desc ? ['4,5 estrelas', '3 estrelas'] : ['3 estrelas', '4,5 estrelas']);
        final r = LibraryQuery(sort: LibrarySort.read, desc: desc).sections(s, s.books);
        expect(r.last.title, 'Ainda não lidos');
        expect([for (final x in r) x.title].take(2), desc ? ['Em andamento', '2026'] : ['2024', '2026']);
      }
    });

    test('autor pelo sobrenome só quando pedido', () {
      final first = const LibraryQuery(sort: LibrarySort.author, desc: false).run(s, s.books);
      final last = const LibraryQuery(sort: LibrarySort.author, desc: false, authorLastFirst: true).run(s, s.books);
      expect(titles(first), ['O Cortiço', 'Água Viva', '1984', 'Ulysses', 'The Waves']);
      expect(titles(last), ['O Cortiço', 'Ulysses', 'Água Viva', '1984', 'The Waves']);
    });
  });

  group('velocidade e previsão', () {
    final now = DateTime(2026, 6, 20, 21);
    test('a do livro; senão a do idioma; senão a geral; senão a das configurações', () {
      final s = Snapshot(books: [
        book(1, 'Um', pages: 300), book(2, 'Dois', lang: 'de'), book(3, 'Três', lang: 'de'), book(4, 'Quatro', lang: 'fr'),
      ], sessions: [
        session(1, 1, 1, DateTime(2026, 6, 1), 3600, 0, 40),
        session(2, 2, 2, DateTime(2026, 6, 2), 7200, 0, 60),
        session(3, 1, 1, DateTime(2026, 6, 3), 600, 40, 300), // folheado: não conta
        session(4, 1, 1, DateTime(2026, 6, 4), 36000, 40, 42), // cronômetro esquecido
      ]);
      final own = speedFor(s, s.book(1)!, fallback: 30);
      expect((own.pagesPerHour, own.basis), (40, SpeedBasis.book));
      final lang = speedFor(s, s.book(3)!, fallback: 30);
      expect((lang.pagesPerHour, lang.basis), (30, SpeedBasis.language));
      final all = speedFor(s, s.book(4)!, fallback: 25);
      expect((all.pagesPerHour.toStringAsFixed(1), all.basis), ('33.3', SpeedBasis.overall));
      expect(speedFor(Snapshot(books: [book(1, 'Um')]), book(1, 'Um'), fallback: 25).basis, SpeedBasis.setting);
      // Acertar a página com o cronômetro ligado não é ler 190 páginas por hora.
      final odd = Snapshot(books: [book(1, 'Um')], reads: [read(1, 1, 'reading', DateTime(2026, 6, 1))], sessions: [
        for (var i = 0; i < 4; i++) session(i + 1, 1, 1, DateTime(2026, 6, 1 + i), 1200, i * 63, i * 63 + 63),
      ]);
      expect((overallSpeed(odd, fallback: 40).pagesPerHour, overallSpeed(odd, fallback: 40).basis), (40, SpeedBasis.setting));
      final brief = Snapshot(books: [book(1, 'Um')], reads: [read(1, 1, 'reading', DateTime(2026, 6, 1))], sessions: [session(1, 1, 1, DateTime(2026, 6, 1), 1750, 0, 58)]);
      expect(speedFor(brief, book(1, 'Um'), fallback: 40).basis, SpeedBasis.setting, reason: 'menos de meia hora');
      expect(own.secondsFor(20), 1800);
    });

    // Um livro de 200 páginas começado há [ago] dias, com as páginas de cada marca.
    Snapshot marked(int ago, List<(int, int)> marks, {List<(int, int)> past = const []}) => Snapshot(books: [
          book(1, 'Um', pages: 200),
          for (final (i, x) in past.indexed) book(10 + i, 'P$i', pages: x.$1),
        ], reads: [
          read(1, 1, 'reading', addDays(now, -ago), page: marks.isEmpty ? 0 : marks.last.$2),
          for (final (i, x) in past.indexed)
            read(10 + i, 10 + i, 'done', addDays(now, -60 - x.$2 + 1), to: addDays(now, -60), page: x.$1),
        ], marks: [
          for (final (i, m) in marks.indexed) mark(i + 1, 1, 1, addDays(now, -m.$1), i == 0 ? 0 : marks[i - 1].$2, m.$2),
        ]);
    FinishForecast? end(Snapshot s) => finishForecast(s, s.book(1)!, now);

    test('o término sai das páginas por dia registradas, e hoje só conta depois de se ler', () {
      // Dez por dia, de quatro dias atrás até ontem.
      final s = marked(4, [(4, 10), (3, 20), (2, 30), (1, 40)]);
      expect(end(s)!.pagesPerDay, closeTo(10, .001));
      expect((end(s)!.day, end(s)!.own), (addDays(now, 15), true), reason: 'faltam 160: 16 dias, com o de hoje');
      final today = marked(4, [(4, 10), (3, 20), (2, 30), (1, 40), (0, 50)]);
      expect(end(today)!.day, addDays(now, 15), reason: 'faltam 150, a partir de amanhã');
    });

    test('o registrado de uma vez vale pelos dias desde o último registro', () {
      expect(end(marked(9, [(0, 50)]))!.pagesPerDay, closeTo(5, .001), reason: 'começou há nove dias, marcou só hoje');
    });

    test('os dias recentes pesam mais, e os parados contam', () {
      final up = end(marked(9, [(5, 10), (0, 60)]))!.pagesPerDay;
      final down = end(marked(9, [(5, 50), (0, 60)]))!.pagesPerDay;
      expect(up, greaterThan(6), reason: 'média simples: 6');
      expect(down, lessThan(6));
      final stopped = end(marked(9, [(9, 30), (8, 60)]))!.pagesPerDay;
      expect(stopped, lessThan(60 / 9));
    });

    test('no começo, os últimos livros terminados seguram a previsão', () {
      const past = [(300, 30), (200, 20), (400, 20)]; // 10, 10 e 20 por dia
      final fresh = end(marked(0, [], past: past))!;
      expect((fresh.pagesPerDay, fresh.own, fresh.day), (10, false, addDays(now, 19)));
      final burst = end(marked(0, [(0, 60)], past: past))!;
      expect(burst.pagesPerDay, closeTo((60 + 30) / 4, .001), reason: 'um dia ótimo não vira 60 por dia');
      expect(burst.own, isTrue);
      expect(end(marked(0, [], past: past.sublist(0, 1))), isNull, reason: 'um livro só não diz o ritmo de ninguém');
      expect(forecastLine(fresh, '9 de janeiro'), 'No ritmo dos seus últimos livros, cerca de 10 páginas por dia, termina por volta de 9 de janeiro.');
    });

    test('sem ritmo, sem total ou já terminado não há previsão', () {
      final stale = Snapshot(books: [book(1, 'Um', pages: 300)], reads: [read(1, 1, 'reading', DateTime(2026, 1, 1), page: 90)],
          sessions: [session(1, 1, 1, DateTime(2026, 1, 2), 3600, 0, 90)]);
      expect(finishForecast(stale, stale.book(1)!, now), isNull);
      final noTotal = Snapshot(books: [book(1, 'Um')], reads: [read(1, 1, 'reading', DateTime(2026, 6, 18), page: 30)],
          sessions: [session(1, 1, 1, DateTime(2026, 6, 19), 3600, 0, 30)]);
      expect(finishForecast(noTotal, noTotal.book(1)!, now), isNull);
    });
  });

  group('arrumar a prateleira', () {
    test('autor: a série fica junta e na ordem, no meio dos outros livros dele', () {
      // Com a regra antiga (série entre si, o resto por título) a ordem se
      // contradizia: Zebra < Abelha < Macaco < Zebra.
      final books = [
        book(1, 'Macaco'),
        book(2, 'Abelha', series: 'Floresta', n: 2),
        book(3, 'Zebra', series: 'Floresta', n: 1),
        book(4, 'Casa'),
        book(5, 'Outro', authors: '["Zé Alves"]'),
      ];
      final want = ['Outro', 'Casa', 'Zebra', 'Abelha', 'Macaco'];
      final s = Snapshot(books: books);
      for (final order in [books, books.reversed.toList(), [books[2], books[0], books[4], books[1], books[3]]]) {
        final got = titles(arrangeShelf(s, order, ShelfOrder.author));
        expect(got.where((t) => t != 'Outro'), want.where((t) => t != 'Outro'));
        expect(got.indexOf('Outro'), anyOf(0, 4));
      }
    });

    test('sobrenome: Júnior e Neto não contam', () {
      expect(authorKey('Machado de Assis'), 'assis machado de');
      expect(authorKey('João Silva Neto'), 'silva neto joao');
      expect(authorKey('Homero'), 'homero');
      expect(authorKey('José Neto'), 'neto jose', reason: 'só dois nomes: é o sobrenome');
      expect(authorKey(null).compareTo('zzz'), greaterThan(0));
    });

    test('cor: claros, arco-íris, escuros e, no fim, os sem capa', () {
      final s = Snapshot(books: [
        book(1, 'Sem capa'), book(2, 'Preto', color: 0xFF101010), book(3, 'Azul', color: 0xFF2040D0),
        book(4, 'Branco', color: 0xFFF8F8F8), book(5, 'Vermelho', color: 0xFFD02020), book(6, 'Verde', color: 0xFF20A040),
      ]);
      expect(titles(arrangeShelf(s, s.books, ShelfOrder.rainbow)), ['Branco', 'Vermelho', 'Verde', 'Azul', 'Preto', 'Sem capa']);
    });

    test('espessura e ano: quem não tem o dado vai para o fim, empate mantém a ordem', () {
      final s = Snapshot(books: [book(1, 'A', pages: 300), book(2, 'B'), book(3, 'C', pages: 100, year: 1990), book(4, 'D', pages: 300, year: 1980)]);
      expect(titles(arrangeShelf(s, s.books, ShelfOrder.thickness)), ['C', 'A', 'D', 'B']);
      expect(titles(arrangeShelf(s, s.books, ShelfOrder.year)), ['D', 'C', 'A', 'B']);
    });

    test('siglas e rótulos sugeridos não repetem os que existem', () {
      expect(suggestCode('Sala', []), 'SA');
      expect(suggestCode('Sala', ['SA', 'SA2']), 'SA3');
      expect(suggestCode('Quarto do Léo', []), 'QL');
      expect(suggestCode('São João', []), 'SJ');
      expect(suggestCode('de', []), '');
      expect(nextShelfLabel([]), '1');
      expect(nextShelfLabel(['A1', 'A2']), 'A3');
      expect(nextShelfLabel(['A3', 'A1', 'A2']), 'A4');
      expect(nextShelfLabel(['A', 'B']), 'C');
      expect(nextShelfLabel(['B', 'A']), 'A2');
      expect(nextShelfLabel(['Alto']), 'Alto2');
    });
  });

  group('história do livro e do ano', () {
    test('do mais recente ao mais antigo; data desconhecida no fim', () {
      final s = Snapshot(books: [book(1, 'Um', pages: 100)], reads: [
        read(1, 1, 'done', kUnknownDate, page: 100),
        read(2, 1, 'done', DateTime(2026, 3, 1), to: DateTime(2026, 3, 10), page: 100),
        read(3, 1, 'done', DateTime(2026, 5, 9), to: DateTime(2026, 5, 9), page: 100, known: false), // só o fim é conhecido
      ], loans: [
        LoanRow(id: 1, bookId: 1, person: 'Bia', lentAt: DateTime(2026, 4, 1), returnedAt: DateTime(2026, 4, 20)),
      ]);
      final h = bookHistory(s, 1);
      expect([for (final e in h) e.runtimeType.toString()], ['ReadEnded', 'LoanBack', 'LentOut', 'ReadEnded', 'ReadStarted', 'ReadEnded']);
      expect((h[0] as ReadEnded).days, 0, reason: 'não se sabe quando começou');
      expect((h[3] as ReadEnded).days, 10);
      expect((h[4] as ReadStarted).number, 2, reason: 'a primeira leitura é a de data desconhecida');
      expect(h.last.at, isNull);
    });

    test('retrospectiva: mês com mais livros, favoritos, o mais longo e o trecho', () {
      final long = 'x' * 300;
      final s = Snapshot(books: [
        book(1, 'Um', pages: 900, rating: 4), book(2, 'Dois', pages: 200, rating: 5), book(3, 'Três', pages: 150), book(4, 'Quatro', pages: 90),
      ], reads: [
        read(1, 1, 'done', DateTime(2026, 1, 1), to: DateTime(2026, 2, 1), page: 900).copyWith(rating: const Value(4)),
        read(2, 2, 'done', DateTime(2026, 5, 1), to: DateTime(2026, 5, 4), page: 200).copyWith(rating: const Value(5)),
        read(3, 3, 'done', DateTime(2026, 5, 5), to: DateTime(2026, 5, 20), page: 150),
        read(4, 4, 'done', DateTime(2026, 7, 1), to: DateTime(2026, 7, 1, 12), page: 90),
        read(5, 2, 'done', DateTime(2025, 5, 1), to: DateTime(2025, 5, 4), page: 200),
      ], notes: [
        note(1, 1, long, DateTime(2026, 3, 1), liked: true),
        note(2, 1, 'Um trecho que cabe no cartaz.', DateTime(2026, 3, 2)),
        note(3, 1, 'Outro trecho, este com coração.', DateTime(2026, 3, 1), liked: true),
        note(4, 1, 'Do ano passado, com coração também.', DateTime(2025, 3, 1), liked: true),
      ]);
      final y = yearStory(s, 2026);
      expect(titles(y.books), ['Um', 'Dois', 'Três', 'Quatro']);
      expect(y.bestMonth, 5);
      expect(titles(y.bestMonthBooks), ['Dois', 'Três']);
      expect(titles(y.favorites), ['Dois'], reason: 'com um 5, o 4 não entra');
      expect(y.longest?.title, 'Um');
      expect(y.fastest?.book.title, 'Dois');
      expect(y.quote?.id, 3);
      expect(y.notes, 3);
      expect(yearStory(s, 2020).isEmpty, isTrue);
      expect(y.before, 1, reason: 'o ano anterior serve de comparação');
      expect([for (final m in y.months) m.length], [0, 1, 0, 0, 2, 0, 1, 0, 0, 0, 0, 0]);
      expect((y.rating, y.pagesPerBook), (4.5, 335));
      expect(y.style, isNull, reason: 'com quatro livros não se diz o jeito do ano');
    });

    test('o convite da retrospectiva vai de 1º de dezembro a 10 de janeiro', () {
      final s = Snapshot(books: [book(1, 'A', pages: 90)], reads: [read(1, 1, 'done', DateTime(2026, 5), to: DateTime(2026, 5, 9), page: 90)]);
      expect([for (final d in [DateTime(2026, 11, 30), DateTime(2026, 12), DateTime(2027, 1, 10, 23, 59), DateTime(2027, 1, 11), DateTime(2027, 12)]) rewindInviteYear(s, d)],
          [null, 2026, 2026, null, null]);
      expect((favoritesYear(s, DateTime(2027, 1, 3)), favoritesYear(s, DateTime(2027, 2)), favoritesYear(s, DateTime(2028, 1))), (2026, 2027, 2028));
    });

    test('a retrospectiva abre em 1º de dezembro e não fecha mais', () {
      final s = Snapshot(books: [book(1, 'A', pages: 90)], reads: [
        read(1, 1, 'done', DateTime(2026, 5), to: DateTime(2026, 5, 9), page: 90),
        read(2, 1, 'done', DateTime(2027, 5), to: DateTime(2027, 5, 9), page: 90),
      ]);
      expect([
        for (final d in [DateTime(2026, 11, 30, 23, 59), DateTime(2026, 12), DateTime(2027, 1), DateTime(2027, 11, 30), DateTime(2027, 12), DateTime(2040, 3)])
          openRewinds(s, d),
      ], [<int>[], [2026], [2026], [2026], [2027, 2026], [2027, 2026]]);
    });

    test('um emblema só, o da façanha mais difícil', () {
      const world = ['BR', 'AR', 'CL', 'PE', 'FR', 'DE', 'IT', 'GB', 'JP', 'EG'];
      BookRow b(int i, {String? lang, bool abroad = false, int? year, int pages = 90, String? original}) => book(i, 'L$i', pages: pages, lang: lang, authors: '["A$i"]')
          .copyWith(originCountry: Value(abroad ? world[i % world.length] : null), originalYear: Value(year), originalLanguage: Value(original));
      Snapshot of(List<BookRow> l) => Snapshot(books: l, reads: [
            for (final (i, x) in l.indexed) read(i + 1, x.id, 'done', DateTime(2026, i % 10 + 1), to: DateTime(2026, i % 10 + 1, 20), page: x.pageCount ?? 0),
          ]);
      String key(List<BookRow> l) => yearStory(of(l), 2026).style!.key;
      const four = ['pt', 'pt', 'pt', 'pt', 'pt', 'pt', 'pt', 'en', 'fr', 'de'];
      expect(key([for (var i = 0; i < 10; i++) b(i, abroad: true)]), 'viajante');
      expect(key([for (var i = 0; i < 10; i++) b(i, abroad: true, lang: four[i])]), 'poliglota',
          reason: 'quatro idiomas pedem mais do que dez países, ainda que quase tudo seja em um só');
      expect(key([for (var i = 0; i < 6; i++) b(i, year: [-700, 1605, 1759, 1866, 1899, 1950][i])]), 'seculos');
      expect(key([for (var i = 0; i < 7; i++) b(i, lang: i < 3 ? 'en' : 'pt', original: i < 3 ? 'en' : 'fr')]), 'original');
      expect(key([for (var i = 0; i < 40; i++) b(i)]), 'curiosa', reason: 'ler muitos livros, por si, não dá emblema');
      final s = of([for (var i = 0; i < 10; i++) b(i, abroad: true, lang: four[i], year: 1500 + i * 50)]);
      final all = yearStyles(s, 2026, finishedIn(s, DateRange.year(2026)), languages: yearStory(s, 2026).languages, heat: YearHeat.of(s, 2026), elapsed: 365, streak: 0);
      expect(all.length, greaterThan(3));
      expect(all.map((x) => x.difficulty), orderedEquals([...all.map((x) => x.difficulty)]..sort((a, b) => b.compareTo(a))));
      expect(yearStyleIcons.keys.toSet(), kYearStyles, reason: 'todo emblema tem desenho');
    });

    test('o jeito do ano sai do traço mais forte, com o fato que o sustenta', () {
      Snapshot of(List<BookRow> l) => Snapshot(books: l, reads: [
            for (final (i, b) in l.indexed) read(i + 1, b.id, 'done', DateTime(2026, i + 1), to: DateTime(2026, i + 1, 20), page: b.pageCount ?? 0),
          ]);
      YearStyle style(List<BookRow> l) => yearStory(of(l), 2026).style!;
      final long = style([for (var i = 1; i <= 6; i++) book(i, 'L$i', pages: 800)]);
      expect((long.key, long.reason), ('folego', 'Os livros tinham, em média, 800 páginas.'));
      final langs = ['pt', 'en', 'fr', 'de', 'it', 'pt'];
      final many = style([for (var i = 1; i <= 6; i++) book(i, 'I$i', pages: 90, lang: langs[i - 1])]);
      expect((many.key, many.reason), ('poliglota', 'Os livros vieram em 5 idiomas, e nenhum passou da metade.'));
      expect(style([for (var i = 1; i <= 6; i++) book(i, 'C$i', pages: 90, authors: '["A$i"]')]).key, 'curiosa', reason: 'sem traço forte, nada é inventado');
    });
  });

  group('avisos', () {
    test('o lembrete fala da leitura em curso, e com senha não conta nada', () {
      final s = Snapshot(books: [book(1, 'Um', pages: 100)], reads: [read(1, 1, 'reading', DateTime(2026, 5, 1), page: 40)]);
      expect(reminderText(s).$2, 'Você parou na página 40 de Um.');
      expect(reminderText(s, private: true).$2, isNot(contains('Um.')));
      expect(reminderText(Snapshot(books: [book(1, 'Um')])).$2, 'Que tal começar Um?');
      expect(reminderText(Snapshot()).$2, 'Reserve um tempo para um livro hoje.');
    });

    test('devoluções nos dois sentidos, sem as já resolvidas', () {
      final due = DateTime(2026, 6, 30);
      final s = Snapshot(books: [book(1, 'Da biblioteca', due: due), book(2, 'Meu')], loans: [
        LoanRow(id: 7, bookId: 2, person: 'Bia', lentAt: DateTime(2026, 6, 1), dueAt: due),
        LoanRow(id: 8, bookId: 2, person: 'Caio', lentAt: DateTime(2026, 1, 1), dueAt: due, returnedAt: DateTime(2026, 2, 1)),
      ]);
      final l = returnNotices(s);
      expect([for (final n in l) (n.bookId, n.due)], [(1, due), (2, due)]);
      expect(l.last.text, 'Bia combinou de devolver Meu amanhã.');
      expect({for (final n in l) n.id}, hasLength(2));
    });

  });
}
