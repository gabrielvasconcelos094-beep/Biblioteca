// "Quem traduziu": a conferência da biblioteca inteira. O Google é de mentira:
// diz quem assina edições de fora com quem.
import 'dart:convert';

import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/data/book_repository.dart';
import 'package:biblioteca/domain/mixed_authors.dart';
import 'package:biblioteca/features/organize/index_page.dart';
import 'package:biblioteca/features/organize/roles_page.dart';
import 'package:book_lookup/book_lookup.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'support/screens.dart';

/// [pairs]: duplas publicadas fora do Brasil, além de cada autor sozinho.
AuthorRoles _google({Set<String> pairs = const {}, bool Function()? down, List<String>? asked}) => AuthorRoles(MockClient((r) async {
      final names = [for (final m in RegExp('inauthor:"([^"]+)"').allMatches(r.url.queryParameters['q']!)) m[1]!];
      asked?.add(names.join('+'));
      if (down?.call() ?? false) return http.Response('', 503);
      final n = names.length == 1 ? 8 : (pairs.contains(names.join('+')) ? 3 : 0);
      return http.Response.bytes(
          utf8.encode('<feed xmlns="http://www.w3.org/2005/Atom" xmlns:dc="http://purl.org/dc/terms">'
              '${[for (var i = 0; i < n; i++) '<entry><id>v$i</id>${names.map((a) => '<dc:creator>$a</dc:creator>').join()}<dc:language>en</dc:language><dc:title>T$i</dc:title></entry>'].join()}</feed>'),
          200);
    }));

Future<Map<String, int>> _shelf(Screens s) async {
  final repo = BookRepository(s.db);
  final ids = <String, int>{};
  Future<void> add(String title, List<String> authors, {String? lang = 'pt', String? original, List<String> translators = const [], Set<String> edited = const {}}) async =>
      ids[title] = await repo.insert(BookDraft(
          isbn13: null, title: title, authors: authors, languageCode: lang, originalLanguage: original,
          translators: translators, userEditedFields: edited, status: MetadataStatus.complete));
  await add('1984', ['George Orwell', 'Alexandre Hubner', 'Heloisa Jahn']);
  await add('Freakonomics', ['Steven Levitt', 'Stephen Dubner', 'Regina Lyra']);
  await add('Belas maldições', ['Neil Gaiman', 'Terry Pratchett']);
  await add('Dom Casmurro', ['Machado de Assis']);
  await add('Lido no original', ['A. Autor', 'B. Prefácio'], original: 'pt');
  await add('Já separado', ['Kafka', 'Brod'], translators: ['Modesto Carone']);
  await add('Escrito à mão', ['Fulano', 'Beltrano'], edited: {'authors'});
  await s.store.reload();
  return ids;
}

void main() {
  testWidgets('mostra nome por nome, muda só o confirmado e dá para desfazer', (t) async {
    final asked = <String>[];
    final s = await Screens.open(t, sample: false, roles: _google(pairs: {'Steven Levitt+Stephen Dubner', 'Neil Gaiman+Terry Pratchett'}, asked: asked));
    final ids = (await t.runAsync(() => _shelf(s)))!;
    expect([for (final b in mixedAuthors(s.store.snap)) b.title], unorderedEquals(['1984', 'Freakonomics', 'Belas maldições']));

    await s.show(t, const IndexPage());
    expect(find.text('3 livros têm mais de um nome como autor'), findsOneWidget);
    await t.tap(find.text('Conferir'));
    await s.settle(t, 6);
    await t.tap(find.text('Conferir 3 livros'));
    await s.settle(t, 8);
    expect(find.text('2 livros com quem traduziu entre os autores'), findsOneWidget);
    expect(find.text('De George Orwell'), findsOneWidget);
    expect(find.text('De Steven Levitt e Stephen Dubner'), findsOneWidget);
    expect(find.text('Belas maldições'), findsNothing, reason: 'os dois assinam as edições de fora');
    expect(find.textContaining('Outro livro ficou como estava'), findsOneWidget);
    expect(s.store.snap.authorsOf(s.store.snap.book(ids['1984']!)!), hasLength(3), reason: 'ainda nada mudou');

    // "Alexandre Hubner também escreveu": fica como autor.
    await t.tap(find.widgetWithText(FilterChip, 'Alexandre Hubner'));
    await s.settle(t, 2);
    expect(find.text('De George Orwell e Alexandre Hubner'), findsOneWidget);
    await t.tap(find.text('Mudar 2 livros'));
    await s.settle(t, 10);
    await t.runAsync(s.store.reload);
    var book = s.store.snap.book(ids['1984']!)!;
    expect(s.store.snap.authorsOf(book), ['George Orwell', 'Alexandre Hubner']);
    expect(s.store.snap.translatorsOf(book), ['Heloisa Jahn']);
    expect(find.text('Quem traduziu saiu dos autores em 2 livros.'), findsOneWidget);
    expect(find.text('Conferir'), findsNothing, reason: 'o convite some quando não há nada novo');
    expect(find.text('Regina Lyra'), findsNothing, reason: 'não está mais no índice de autores');

    await t.tap(find.text('Desfazer'));
    await s.settle(t, 8);
    await t.runAsync(s.store.reload);
    book = s.store.snap.book(ids['1984']!)!;
    expect(s.store.snap.authorsOf(book), ['George Orwell', 'Alexandre Hubner', 'Heloisa Jahn']);
    expect(s.store.snap.translatorsOf(book), isEmpty);
    expect(asked.toSet(), hasLength(asked.length), reason: 'nenhuma pergunta repetida');
    await s.close(t);
  });

  testWidgets('sem internet: diz quantos ficaram sem resposta e tenta de novo', (t) async {
    var down = true;
    final s = await Screens.open(t, sample: false, roles: _google(pairs: {'Steven Levitt+Stephen Dubner', 'Neil Gaiman+Terry Pratchett'}, down: () => down));
    await t.runAsync(() => _shelf(s));
    await s.show(t, const RolesPage());
    await t.tap(find.text('Conferir 3 livros'));
    await s.settle(t, 6);
    expect(find.text('3 livros ficaram sem resposta.'), findsOneWidget);
    expect(uncheckedAuthors(s.store), hasLength(3), reason: 'quem não respondeu continua por conferir');
    down = false;
    await t.tap(find.text('Tentar de novo'));
    await s.settle(t, 8);
    expect(find.text('Mudar 2 livros'), findsOneWidget);
    expect(find.textContaining('sem resposta'), findsNothing);
    // Sair sem confirmar não muda nada, e os dois continuam por conferir.
    await t.runAsync(s.store.reload);
    expect([for (final b in uncheckedAuthors(s.store)) b.title], unorderedEquals(['1984', 'Freakonomics']));
    await s.close(t);
  });

  testWidgets('tudo conferido: oferece ver de novo', (t) async {
    final s = await Screens.open(t, sample: false, roles: _google(pairs: {'Neil Gaiman+Terry Pratchett'}));
    await t.runAsync(() async {
      await BookRepository(s.db).insert(const BookDraft(
          isbn13: null, title: 'Belas maldições', authors: ['Neil Gaiman', 'Terry Pratchett'], languageCode: 'pt', status: MetadataStatus.complete));
      await s.store.reload();
    });
    await s.show(t, const RolesPage());
    expect(find.text('1 livro tem mais de um nome como autor'), findsOneWidget);
    await t.tap(find.text('Conferir 1 livro'));
    await s.settle(t, 6);
    expect(find.textContaining('Nenhum nome para separar'), findsOneWidget);
    await t.runAsync(s.store.reload);
    await s.close(t);
    await s.show(t, const RolesPage(key: ValueKey('de novo')));
    expect(find.text('Nada novo para conferir'), findsOneWidget);
    expect(find.text('Conferir de novo 1 livro'), findsOneWidget);
    await s.close(t);
  });
}
