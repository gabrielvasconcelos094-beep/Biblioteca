// Padronizar autores e editoras com uma IA: o pedido, a leitura e a troca nos livros.
import 'dart:convert';

import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/data/book_repository.dart';
import 'package:biblioteca/data/library_store.dart';
import 'package:biblioteca/domain/name_answer.dart';
import 'package:biblioteca/features/organize/ai_names_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/screens.dart';

Future<int> _add(AppDatabase db, String title, List<String> authors, {String? publisher, List<String> translators = const []}) => BookRepository(db)
    .insert(BookDraft(isbn13: null, title: title, authors: authors, publisher: publisher, translators: translators, languageCode: 'pt', status: MetadataStatus.manual));

void main() {
  testWidgets('o pedido, a resposta e a troca, com desfazer; o recusado volta com aviso', (t) async {
    final s = await Screens.open(t);
    late int a, b, c;
    await t.runAsync(() async {
      a = await _add(s.db, 'Aa', ['ZZTOLOVA, Anna'], publisher: 'Zz. das Letrinhas');
      b = await _add(s.db, 'Bb', ['Anna Zztolova', 'Zz Outra'], publisher: 'Companhia Zz das Letrinhas');
      c = await _add(s.db, 'Cc', ['Zz Outra'], translators: ['ZZTOLOVA, Anna']);
      await s.store.reload();
    });
    LibraryStore st() => s.store;
    final text = namesRequest(st().snap, {NameKind.person});
    expect(text, contains('"nome":"ZZTOLOVA, Anna","livros":2'));
    expect(text, isNot(contains('"tipo":"editora"')));
    // O próprio pedido colado de volta não muda nada; nem uma conversa sem lista.
    expect(readNames(st().snap, text) ?? const [], isEmpty);
    expect(readNames(st().snap, 'Olá'), isNull);
    expect(readNames(st().snap, '{"nomes": []}'), isEmpty);

    final answer = jsonEncode({
      'nomes': [
        {'tipo': 'autor', 'certo': 'Anna Zztolova', 'variantes': ['ZZTOLOVA, Anna', 'Anna Zztolova', 'Quem não existe'], 'confianca': 'alta'},
        {'tipo': 'editora', 'certo': 'Companhia Zz das Letrinhas', 'variantes': ['Zz. das Letrinhas'], 'confianca': 'alta'},
        {'tipo': 'autor', 'certo': 'Fulano', 'variantes': ['Zz Outra'], 'confianca': 'alta'},
      ],
    });
    final fixes = readNames(st().snap, answer)!;
    expect([for (final f in fixes) (f.kind, f.from, f.to, f.books, f.doubts.length)], [
      (NameKind.person, 'ZZTOLOVA, Anna', 'Anna Zztolova', 2, 0),
      (NameKind.person, 'Zz Outra', 'Fulano', 2, 1),
      (NameKind.publisher, 'Zz. das Letrinhas', 'Companhia Zz das Letrinhas', 1, 0),
    ]);

    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async => c.method == 'Clipboard.getData' ? {'text': answer} : null);
    await s.show(t, const AiNamesPage());
    final paste = find.text('Colar a resposta copiada');
    await t.scrollUntilVisible(paste, 200, scrollable: find.byType(Scrollable).last);
    await t.ensureVisible(paste);
    await t.pump();
    await t.tap(paste);
    await s.settle(t, 5);
    expect(find.byType(CheckNamesPage), findsOneWidget);
    await t.tap(find.text('Mudar 2 nomes'));
    await s.settle(t, 40);

    List<String> who(int id) => st().snap.authorsOf(st().snap.book(id)!);
    expect((who(a), who(b), st().snap.translatorsOf(st().snap.book(c)!)).toString(), '([Anna Zztolova], [Anna Zztolova, Zz Outra], [Anna Zztolova])');
    expect(st().snap.book(a)!.publisher, 'Companhia Zz das Letrinhas');
    expect(BookRepository.decodeList(st().snap.book(a)!.userEditedFields), containsAll(['authors', 'publisher']), reason: 'as consultas não voltam ao nome antigo');
    expect(readNames(st().snap, answer)!.single.doubts, contains('Você já recusou esta troca'));
    await t.tap(find.text('Desfazer'));
    await s.settle(t, 20);
    expect((who(a).single, st().snap.book(a)!.publisher), ('ZZTOLOVA, Anna', 'Zz. das Letrinhas'));
    expect(keptNames(st().snap), isEmpty);
    await t.pump(const Duration(seconds: 8));
    await s.close(t);
  });
}
