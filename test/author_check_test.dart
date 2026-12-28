// Autor que uma fonte errou: o app pergunta às outras, mostra e só corrige com o
// sim da pessoa. E, uma vez, volta a perguntar pelos livros sem páginas.
import 'dart:convert';

import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/data/book_repository.dart';
import 'package:biblioteca/domain/suspect_authors.dart';
import 'package:biblioteca/features/shell/main_shell.dart';
import 'package:biblioteca/features/organize/author_check_page.dart';
import 'package:biblioteca/services/catch_up.dart';
import 'package:book_lookup/book_lookup.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'support/screens.dart';

const _sertao = '9788535931983', _absalao = '9788535932584', _jantar = '9788535928358', _duplo = '9788573264722', _anon = '9788573264791', _own = '9788535914849';

/// Quem as fontes dizem que escreveu; o que falta aqui elas não conhecem.
const _who = {
  _sertao: (['João Guimarães Rosa'], <String>[], 560),
  _absalao: (['William Faulkner'], ['Celso Mauro Paciornik'], 400),
  _jantar: (['Raphael Montes'], <String>[], 376),
  _duplo: (['Fiodor Dostoievski'], ['Paulo Bezerra'], 256),
  _anon: (<String>[], <String>[], 413),
  _own: (['George Orwell'], <String>[], 416),
};

FakeSource _source({bool Function()? down}) => FakeSource('google_volume', (id, i) async {
      if (down?.call() ?? false) return ProviderNetworkError(id, 'sem rede');
      final w = _who[i.value];
      if (w == null) return ProviderNotFound(id);
      return ProviderFound(
          id, BookMetadata.from(id, i, title: 'Das fontes', authors: w.$1, translators: w.$2, pageCount: w.$3, languageCode: 'pt', publisher: 'Editora'), '');
    });

/// A busca pelo título: só conhece "Fome".
BookSearch _search() => BookSearch(MockClient((r) async => http.Response.bytes(
    utf8.encode(r.url.host != 'openlibrary.org' || !(r.url.queryParameters['q'] ?? '').contains('Fome')
        ? '{"docs":[]}'
        : jsonEncode({
            'docs': [
              {'title': 'Fome de tudo', 'author_name': ['Outra Pessoa'], 'language': ['por']},
              {'title': 'Fome', 'author_name': ['Knut Hamsun'], 'language': ['por']},
            ]
          })),
    200)));

Future<Map<String, int>> _books(Screens s, List<(String, String?, List<String>)> l, {Set<String> edited = const {}, int? pages = 100, String? language = 'pt'}) async {
  final repo = BookRepository(s.db);
  final ids = {
    for (final (title, isbn, by) in l)
      title: await repo.insert(BookDraft(
          isbn13: isbn, title: title, authors: by, languageCode: language, pageCount: pages, userEditedFields: edited, status: MetadataStatus.complete)),
  };
  await s.store.reload();
  return ids;
}

void main() {
  group('quem é suspeito', () {
    BookRow row(List<String> by, {String edited = '[]', String? lang = 'pt'}) => BookRow(
        id: 1, title: 'T', authors: jsonEncode(by), languageCode: lang, metadataStatus: 'complete', userEditedFields: edited, translators: '[]', //
        createdAt: DateTime(2026), updatedAt: DateTime(2026), wishlist: false, acquisition: 'bought');
    test('o nome trocado, o "sem autor" e o alfabeto de outra língua', () {
      expect(suspectAuthors(row(['Raphael Montes'])), isTrue);
      expect(suspectAuthors(row(['Raphael Montes'], edited: '["authors"]')), isTrue, reason: 'a marca de "escrito à mão" podia estar errada');
      expect(suspectAuthors(row(['[author not identified]'])), isTrue);
      expect(suspectAuthors(row(['Фёдор Достоевский'])), isTrue);
      expect(suspectAuthors(row(['Фёдор Достоевский'], lang: 'ru')), isFalse);
      expect(suspectAuthors(row(['Фёдор Достоевский'], edited: '["authors"]')), isFalse, reason: 'quem escreveu assim foi a pessoa');
      for (final ok in ['Clarice Lispector', 'Anônimo', 'Rafael Montes']) {
        expect(suspectAuthors(row([ok])), isFalse, reason: ok);
      }
      expect(suspectAuthors(row([])), isFalse);
    });

    test('outra grafia não é outra pessoa', () {
      expect(otherPeople(['Fyodor Dostoevsky'], ['Fiódor Dostoiévski']), isFalse);
      expect(otherPeople(['Leo Tolstoy'], ['Liev Tolstói']), isFalse);
      expect(otherPeople(['J. K. Rowling'], ['Joanne Rowling']), isFalse);
      expect(otherPeople(['Goethe'], ['Johann Wolfgang von Goethe', 'Jenny Klabin Segall']), isFalse);
      expect(otherPeople(['Raphael Montes'], ['João Guimarães Rosa']), isTrue);
      expect(otherPeople([], ['João Guimarães Rosa']), isFalse);
    });

    test('o que se guardou volta igual, e uma ficha mudada derruba a proposta', () {
      final b = row(['Raphael Montes']);
      const f = AuthorFix(bookId: 1, title: 'T', was: ['Raphael Montes'], authors: ['William Faulkner'], translators: ['Alguém']);
      final c = AuthorChecks.read(const AuthorChecks().propose(f).write());
      expect((c.fixes.single.authors.single, c.fixes.single.translators.single, c.fixes.single.holds(b)), ('William Faulkner', 'Alguém', true));
      expect(c.unasked([b]), isEmpty);
      expect(f.holds(b.copyWith(authors: '["Outro"]')), isFalse);
      expect(f.holds(b.copyWith(title: 'Outro livro')), isFalse, reason: 'depois de restaurar uma cópia o número pode ser de outro livro');
      expect(c.settle([b]).fixes, isEmpty);
      expect(AuthorChecks.read('estragado').fixes, isEmpty);
    });
  });

  testWidgets('do aviso no Início à correção, com desfazer', (t) async {
    final source = _source();
    final s = await Screens.open(t, sample: false, sources: [source]);
    s.search = _search();
    final ids = (await t.runAsync(() async {
      final ids = await _books(s, const [
        ('Grande sertão: veredas', _sertao, ['Raphael Montes']),
        ('Absalão, Absalão!', _absalao, ['Raphael Montes']),
        ('Jantar secreto', _jantar, ['Raphael Montes']),
        ('O duplo', _duplo, ['Фёдор Достоевский']),
        ('Fome', null, ['Raphael Montes']),
        ('Fausto', _anon, ['Raphael Montes']),
        ('1984', _own, ['George Orwell']),
        ('Noites brancas', null, ['Fiódor Dostoiévski']), // a grafia que a biblioteca já usa
      ]);
      await s.catchUp.run();
      await s.store.reload();
      return ids;
    }))!;
    List<String> by(String title) => s.store.snap.authorsOf(s.store.snap.book(ids[title]!)!);
    expect(by('Grande sertão: veredas'), ['Raphael Montes'], reason: 'nada muda sem o sim');
    expect({for (final (b, f) in authorFixes(s.store)) b.title: f.authors.join()}, {
      'Grande sertão: veredas': 'João Guimarães Rosa',
      'Absalão, Absalão!': 'William Faulkner',
      'O duplo': 'Fiódor Dostoiévski',
      'Fome': 'Knut Hamsun',
      'Fausto': '',
    });

    await s.show(t, const MainShell());
    expect(find.text('4 livros com o autor errado'), findsOneWidget);
    await t.tap(find.text('Corrigir'));
    await s.settle(t, 4);
    expect(find.text('Corrigir 4 livros'), findsOneWidget);
    expect(find.text('Jantar secreto'), findsNothing, reason: 'este é dele mesmo');
    expect(find.text('Nas fontes: João Guimarães Rosa'), findsOneWidget);
    expect(find.text('Tradução: Celso Mauro Paciornik'), findsOneWidget);
    // Um deles fica de fora.
    await t.ensureVisible(find.text('Nas fontes: Fiódor Dostoiévski'));
    await s.settle(t, 2);
    await t.tap(find.text('Nas fontes: Fiódor Dostoiévski'));
    await s.settle(t, 2);
    await t.tap(find.text('Corrigir 3 livros'));
    await s.settle(t, 8);
    await t.runAsync(s.store.reload);
    expect(find.text('Autor corrigido em 3 livros.'), findsOneWidget);
    expect(by('Grande sertão: veredas'), ['João Guimarães Rosa']);
    expect((by('Absalão, Absalão!'), s.store.snap.translatorsOf(s.store.snap.book(ids['Absalão, Absalão!']!)!)).toString(), '([William Faulkner], [Celso Mauro Paciornik])');
    expect(by('Fome'), ['Knut Hamsun']);
    expect(by('O duplo'), ['Фёдор Достоевский']);
    expect(find.text('Confira o autor de 1 livro'), findsOneWidget, reason: 'o Fausto ainda espera por alguém');

    await t.tap(find.text('Desfazer'));
    await s.settle(t, 6);
    await t.runAsync(s.store.reload);
    expect(by('Grande sertão: veredas'), ['Raphael Montes']);
    expect(s.store.snap.book(ids['Absalão, Absalão!']!)!.userEditedFields, '[]');
    // Nem o que se deixou nem o que se desfez volta a ser oferecido.
    final before = source.asked.length;
    await t.runAsync(() async {
      await s.catchUp.run();
      await s.store.reload();
    });
    expect(source.asked.length, before);
    expect([for (final (b, _) in authorFixes(s.store)) b.title], ['Fausto']);
    await s.close(t);
  });

  testWidgets('ninguém sabe quem escreveu: a pessoa diz que está certo', (t) async {
    final s = await Screens.open(t, sample: false, sources: [_source()]);
    await t.runAsync(() async {
      await _books(s, const [('Fausto', _anon, ['Raphael Montes'])]);
      await s.catchUp.run();
      await s.store.reload();
    });
    await s.show(t, const AuthorCheckPage());
    expect(find.text('Um livro para você conferir'), findsOneWidget);
    expect(find.text('Mudar o autor'), findsOneWidget);
    await t.tap(find.text('Está certo'));
    await s.settle(t, 4);
    await t.runAsync(s.store.reload);
    await s.settle(t, 2);
    expect(find.text('Nenhum autor para corrigir'), findsOneWidget);
    await s.close(t);
  });

  testWidgets('a biblioteca inteira: mostra as diferenças sem marcar nada', (t) async {
    final s = await Screens.open(t, sample: false, sources: [_source()]);
    await t.runAsync(() => _books(s, const [
          ('Mil novecentos e oitenta e quatro', _own, ['Aldous Huxley']),
          ('O duplo', _duplo, ['Fyodor Dostoevsky']),
          ('Grande sertão: veredas', _sertao, ['João Guimarães Rosa']),
          ('Um que ninguém conhece', '9780140328721', ['Alguém']),
          ('Sem código', null, ['Alguém']),
        ]));
    await s.show(t, const AuthorCheckPage());
    expect(find.text('Nenhum autor para corrigir'), findsOneWidget);
    await t.tap(find.text('Conferir 4 livros'));
    await s.settle(t, 8);
    expect(find.text('Um livro com outro nome nas fontes'), findsOneWidget);
    expect(find.text('Nas fontes: George Orwell'), findsOneWidget);
    expect(find.text('Nenhum livro marcado'), findsOneWidget);
    await t.tap(find.text('Nas fontes: George Orwell'));
    await s.settle(t, 2);
    await t.tap(find.text('Corrigir 1 livro'));
    await s.settle(t, 6);
    await t.runAsync(s.store.reload);
    expect(s.store.snap.authorsOf(s.store.snap.books.firstWhere((b) => b.isbn13 == _own)), ['George Orwell']);
    await s.close(t);
  });

  testWidgets('sem internet: não conclui nada e pergunta de novo depois', (t) async {
    var down = true;
    final s = await Screens.open(t, sample: false, sources: [_source(down: () => down)]);
    await t.runAsync(() async {
      await _books(s, const [('Grande sertão: veredas', _sertao, ['Raphael Montes'])]);
      await s.catchUp.run();
      await s.store.reload();
    });
    expect(s.store.setting(AuthorChecks.key), isNull);
    down = false;
    await t.runAsync(() async {
      await s.catchUp.run();
      await s.store.reload();
    });
    expect(authorFixes(s.store).single.$2.authors, ['João Guimarães Rosa']);
    await s.close(t);
  });

  testWidgets('livros sem páginas são perguntados de novo, uma vez; o que se escreveu à mão fica', (t) async {
    final source = _source();
    final s = await Screens.open(t, sample: false, sources: [source]);
    await t.runAsync(() async {
      final ids = {
        ...await _books(s, const [('Grande sertão: veredas', _sertao, ['João G. Rosa'])], pages: null, edited: {'title', 'authors'}),
        ...await _books(s, const [('O duplo', _duplo, ['Dostoiévski'])], pages: null, edited: {'pageCount', 'cover', 'coverUrl'}),
        ...await _books(s, const [('Sem código', null, ['Alguém'])], pages: null),
      };
      await s.catchUp.run();
      await s.store.reload();
      final b = s.store.snap.book(ids['Grande sertão: veredas']!)!;
      expect((b.title, b.authors, b.pageCount, b.publisher), ('Grande sertão: veredas', '["João G. Rosa"]', 560, 'Editora'));
      expect(s.store.snap.book(ids['O duplo']!)!.pageCount, isNull, reason: 'a pessoa apagou as páginas de propósito');
      expect(await s.db.select(s.db.pendingLookups).get(), isEmpty);
      // Um livro que entre depois sem páginas não é perguntado a cada abertura.
      await _books(s, const [('Absalão, Absalão!', _absalao, ['William Faulkner'])], pages: null);
      final n = source.asked.length;
      await CatchUp(s.db, s.covers, s.flow).run();
      expect(source.asked.length, n);
    });
    await s.close(t);
  });
}
