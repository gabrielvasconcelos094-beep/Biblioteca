// País e ano com ajuda de uma IA: o pedido, a resposta (perfeita ou não) e a
// conferência antes de gravar.
import 'dart:convert';

import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/data/book_repository.dart';
import 'package:biblioteca/data/library_store.dart';
import 'package:biblioteca/domain/origin_answer.dart';
import 'package:biblioteca/domain/origins.dart';
import 'package:biblioteca/features/stats/stats_page.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/screens.dart';

void main() {
  late AppDatabase db;
  late LibraryStore store;
  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    store = LibraryStore(db);
  });
  tearDown(() async {
    store.dispose();
    await db.close();
  });

  Future<int> add(String title, String author, {String? country, int? year, int? edition}) async {
    final id = await BookRepository(db)
        .insert(BookDraft(isbn13: null, title: title, authors: [author], publishedYear: edition, status: MetadataStatus.manual));
    await store.updateBook(id, BooksCompanion(originCountry: Value(country), originalYear: Value(year)));
    await store.reload();
    return id;
  }

  OriginAnswers read(String text) => readOriginAnswer(store.snap, text, now: DateTime(2027));
  (String?, int?, bool) told(OriginAnswer a) => (a.country, a.year, a.sure);

  test('o pedido leva as instruções e, em cada livro, o que falta e o que já se sabe', () async {
    final a = await add('Dom Casmurro', 'Machado de Assis', country: 'BR');
    final b = await add('Diz "olá", {mundo}', 'Autora', edition: 1998);
    await add('Completo', 'Autora', country: 'PT', year: 1900);
    final text = originRequest(store.snap, withoutOrigin(store.snap));
    final list = (jsonDecode(text.substring(text.indexOf('{"livros"'))) as Map)['livros'] as List;
    expect({for (final x in list) x['id']: (x['titulo'], x['pais'], x['ano'], x['ano_da_edicao'])}, {
      a: ('Dom Casmurro', 'BR', null, null),
      b: ('Diz "olá", {mundo}', null, null, 1998),
    });
    // O próprio pedido, sem resposta, não é tomado por resposta.
    final back = read(text);
    expect((back.total, back.found.length, back.blank), (2, 0, 2));
  });

  test('a resposta entra mesmo com conversa em volta, vírgula sobrando e o fim cortado', () async {
    final a = await add('Dom Casmurro', 'Machado de Assis');
    final b = await add('A República', 'Platão');
    await add('Cortado', 'Autora');
    final r = read('''
Claro! Aqui está a lista {completa}:
```json
{"livros": [
 {"id": $a, "titulo": "Dom Casmurro", "autores": ["Machado de Assis"], "pais": "BR", "ano": 1899, "confianca": "alta",},
 {"id": "$b", "título": "A República", "autores": ["Platão"], "país": "Grécia", "ano": "380 a.C.", "confiança": "Alta"},
 {"id": 3, "titulo": "Cortado", "autores": ["Aut''');
    expect({for (final x in r.found) x.book.id: told(x)}, {a: ('BR', 1899, true), b: ('GR', -380, true)});
    expect((read('Não consigo ajudar com isso.').total, read('').total), (0, 0));
    // Aspas trocadas por um editor de texto.
    expect(told(read('{“id”: $a, “titulo”: “Dom Casmurro”, “pais”: “BR”, “ano”: 1899}').found.single), ('BR', 1899, true));
  });

  test('livro certo: número e título têm de combinar', () async {
    final a = await add('Dom Casmurro', 'Machado de Assis');
    final b = await add('Quincas Borba', 'Machado de Assis');
    await add('Contos', 'Um');
    await add('Contos', 'Outra');
    String row(int id, String title) => '{"id": $id, "titulo": "$title", "pais": "BR", "ano": 1891, "confianca": "alta"}';
    // Números embaralhados: vale o título, com aviso.
    var r = read('[${row(b, 'Dom Casmurro')}]');
    expect((r.found.single.book.id, r.found.single.sure), (a, false));
    // Título que não existe, ou que é de dois livros: não adivinha.
    r = read('[${row(a, 'Iracema')}, ${row(99, 'Contos')}, ${row(b, 'Quincas Borba: romance')}]');
    expect(r.unknown, ['Iracema', 'Contos']);
    expect((r.found.single.book.id, r.found.single.sure), (b, true));
  });

  test('o duvidoso vem apontado: ano impossível, país diferente do autor, pouca certeza', () async {
    await add('Dom Casmurro', 'Machado de Assis', country: 'BR', year: 1899);
    final a = await add('Quincas Borba', 'Machado de Assis', edition: 1950);
    Future<OriginAnswer> one(String pais, Object ano, [String trust = 'alta']) async =>
        read('{"id": $a, "titulo": "Quincas Borba", "pais": "$pais", "ano": ${jsonEncode(ano)}, "confianca": "$trust"}').found.single;
    expect((await one('BR', 1891)).doubts, isEmpty);
    expect((await one('BR', 1891, 'média')).doubts, ['A IA não tem certeza']);
    expect((await one('PT', 1891)).doubts, ['Na sua biblioteca, Machado de Assis está em Brasil']);
    expect((await one('BR', 1998)).doubts, ['Ano depois da sua edição, de 1950']);
    expect((await one('BR', 2099)).year, isNull);
    expect((await one('BR', 2099)).sure, isFalse);
    expect((await one('BR', 'século XIX')).sure, isFalse);
    expect((await one('Atlântida', 1891)).doubts, ['País não reconhecido: Atlântida']);
  });

  test('o que já estava informado não muda; desfazer volta ao que era', () async {
    final a = await add('Dom Casmurro', 'Machado de Assis', country: 'BR');
    final b = await add('Completo', 'Autora', country: 'PT', year: 1900);
    final r = read('[{"id": $a, "titulo": "Dom Casmurro", "pais": "PT", "ano": 1899}, {"id": $b, "titulo": "Completo", "pais": "FR", "ano": 1500}]');
    expect((r.found.single.country, r.found.single.year, r.complete), (null, 1899, 1));
    (String?, int?) now(int id) => (store.snap.book(id)!.originCountry, store.snap.book(id)!.originalYear);
    // Nem a gravação aceita trocar.
    final undo = await store.fillOrigins({a: ('PT', 1899), b: ('FR', 1500)});
    await store.reload();
    expect((now(a), now(b)), (('BR', 1899), ('PT', 1900)));
    await undo();
    await store.reload();
    expect((now(a), now(b)), (('BR', null), ('PT', 1900)));
    // Corrigido pela pessoa na conferência: aí sim.
    await store.fillOrigins({a: ('PT', 1899)}, byHand: {a});
    await store.reload();
    expect(now(a), ('PT', 1899));
  });

  testWidgets('de ponta a ponta: colar a resposta, conferir, preencher e desfazer', (t) async {
    final s = await Screens.open(t);
    final holmes = [for (final b in withoutOrigin(s.store.snap)) b];
    expect(holmes, hasLength(3));
    var clip = '';
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
      if (c.method == 'Clipboard.setData') clip = (c.arguments as Map)['text'] as String;
      if (c.method == 'Clipboard.getData') return {'text': clip};
      return null;
    });
    addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await s.show(t, const StatsPage(start: StatsSection.origins));
    await t.tap(find.textContaining('sem país ou ano').first);
    await s.settle(t, 6);
    final help = find.text('Preencher com a ajuda de uma IA');
    await t.tap(help);
    await s.settle(t, 5);
    await t.tap(find.text('Copiar o texto'));
    await s.settle(t, 2);
    expect(clip, contains('A Study in Scarlet'));
    // Colou o próprio pedido por engano.
    final paste = find.text('Colar a resposta copiada');
    await t.ensureVisible(paste);
    await t.tap(paste);
    await s.settle(t, 3);
    expect(find.textContaining('Este deve ser o arquivo do pedido'), findsOneWidget);
    clip = jsonEncode([
      for (final (i, b) in holmes.indexed) {'id': b.id, 'titulo': b.title, 'pais': 'GB', 'ano': 1887 + i, 'confianca': i == 0 ? 'baixa' : 'alta'},
    ]);
    await t.ensureVisible(paste);
    await t.tap(paste);
    await s.settle(t, 5);
    expect(find.text('Olhe com atenção'), findsOneWidget);
    expect([for (final c in t.widgetList<CheckboxListTile>(find.byType(CheckboxListTile))) c.value], [false, true, true]);
    await t.tap(find.text('Preencher 2 livros'));
    await s.settle(t, 7);
    expect([for (final b in holmes) s.store.snap.book(b.id)!.originalYear], [null, 1888, 1889]);
    expect([for (final b in holmes) s.store.snap.book(b.id)!.originCountry], [null, 'GB', 'GB']);
    await t.tap(find.text('Desfazer'));
    await s.settle(t, 7);
    expect([for (final b in holmes) s.store.snap.book(b.id)!.originCountry], [null, null, null]);
    expect(withoutOrigin(s.store.snap), hasLength(3));
    await t.pump(const Duration(seconds: 8));
    await s.close(t);
  });
}
