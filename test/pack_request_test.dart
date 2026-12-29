// O pedido de livros para uma IA: o texto, a resposta (perfeita ou não), a tela e o que
// entra na biblioteca.
import 'dart:convert';
import 'dart:io';

import 'package:biblioteca/features/settings/import_page.dart';
import 'package:biblioteca/features/settings/pack_page.dart';
import 'package:biblioteca/features/settings/pack_request_page.dart';
import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/services/backup.dart';
import 'package:biblioteca/services/import/book_pack.dart';
import 'package:biblioteca/services/import/open_file.dart';
import 'package:biblioteca/services/import/pack_request.dart';
import 'package:book_lookup/book_lookup.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as img;

import 'support/screens.dart';

Matcher _says(String part) => throwsA(isA<FormatException>().having((e) => e.message, 'frase', contains(part)));

const _answer = '''
Claro! Entendi que são {duas} edições:
```json
{"pacote": "Coleção Azul", "total": 3, "livros": [
 {"titulo": "A Casa Azul", "autores": ["Ana Lima"], "traducao": [], "editora": "Casa Um", "grupo": null, "isbn": "978-85-8285-018-3", "edicao": "Volume 1", "ano": 2020, "paginas": 320, "idioma": "pt", "idioma_original": "alemão", "pais": "Alemanha", "ano_obra": "1924", "sinopse": "Diz \\"olá\\".", "capa": "https://exemplo.com/a.jpg", "confianca": "alta",},
 {"título": "O Rio", "autores": "Bia Sá; Caio Reis", "editora": "Casa Um", "isbn": "9788582850184", "ano": "2021", "páginas": "210 p.", "idioma": "Português", "ano_obra": "380 a.C.", "capa": "não encontrada", "confiança": "alta"},
 {"titulo": "Cortado", "autores": ["Aut''';

void main() {
  test('o pedido leva o que se escreveu, e sozinho não passa por resposta', () {
    final r = packRequest('  livros do Thomas Mann\n da Companhia das Letras ');
    expect(r, contains('\nlivros do Thomas Mann da Companhia das Letras\n'));
    final example = jsonDecode(r.substring(r.indexOf('{"pacote"'))) as Map;
    final keys = ((example['livros'] as List).single as Map).keys;
    for (final k in keys) {
      expect(r, contains('"$k": '), reason: k as String);
    }
    expect(() => readPackAnswer(r), _says('arquivo do pedido'));
    expect(packRequestFile('Coleção da Pinard!'), 'biblio-pedido-colecao-da-pinard.txt');
    expect(packRequestFile('…'), 'biblio-pedido.txt');
  });

  test('a resposta entra com conversa em volta, vírgula sobrando, nomes por extenso e o fim cortado', () {
    final p = readPackAnswer(_answer, now: DateTime(2027));
    expect((p.name, p.books.length, p.missing, p.fromAi), ('Coleção Azul', 2, 1, true));
    final a = p.books.first, b = p.books.last;
    expect((a.title, a.isbn13, a.edition, a.year, a.pages, a.originalLanguage, a.country, a.written), ('A Casa Azul', '9788582850183', 'Volume 1', 2020, 320, 'de', 'DE', 1924));
    expect((a.synopsis, a.coverUrl, a.unsure, a.group), ('Diz "olá".', 'https://exemplo.com/a.jpg', false, ''));
    expect((b.authors.join('+'), b.pages, b.language, b.written, b.coverUrl), ('Bia Sá+Caio Reis', 210, 'pt', -380, null));
    expect((b.isbn13, b.unsure), (null, true), reason: 'o dígito não confere');
  });

  test('dados impossíveis ficam em branco; livro repetido entra uma vez; código repetido não é de nenhum', () {
    final p = readPackAnswer(
        jsonEncode({
          'livros': [
            {'titulo': 'Um', 'autores': ['X'], 'isbn': '9788582850183', 'ano': 3020, 'paginas': 0, 'ano_obra': 0, 'pais': 'Lugar nenhum', 'grupo': 'Série'},
            {'titulo': 'Um', 'autores': ['X'], 'isbn': '9788582850183'},
            {'titulo': 'Dois', 'autores': ['X'], 'isbn': '9788582850183', 'confianca': 'alta'},
            {'titulo': 'Três', 'autores': null, 'editora': 'null', 'confianca': 'baixa'},
          ],
        }),
        now: DateTime(2027));
    expect([for (final b in p.books) (b.title, b.isbn13, b.unsure, b.group)], [('Um', null, true, 'Série'), ('Dois', null, true, 'Outros'), ('Três', null, true, 'Outros')]);
    final u = p.books.first;
    expect((u.year, u.pages, u.written, u.country, p.books.last.publisher, p.missing), (null, null, null, null, null, 0));
  });

  test('o que não é resposta: uma frase clara', () {
    expect(() => readPackAnswer('Não consigo ajudar com isso.'), _says('Não encontrei a lista'));
    expect(() => readPackAnswer(''), _says('Não encontrei a lista'));
  });

  test('o arquivo da IA também abre por "Escolher o arquivo"; uma cópia de segurança continua sendo uma', () {
    Object open(String s) => openLibraryFileSync(Uint8List.fromList(utf8.encode(s)), Directory.systemTemp);
    expect((open(_answer) as BookPack).books, hasLength(2));
    expect(() => open(packRequest('x')), _says('arquivo do pedido'));
    expect(open(jsonEncode({'format': BackupService.format, 'version': 1, 'books': <Object>[]})), isA<BackupContent>());
  });

  testWidgets('escreve, copia o pedido, cola a resposta, e o ISBN de outro livro fica de fora', (t) async {
    final asked = <String>[];
    final s = await Screens.open(t, sample: false, sources: [
      FakeSource('fonte', (id, i) async {
        asked.add(i.value);
        return ProviderFound(
            id, BookMetadata.from(id, i, title: i.value == '9788582850183' ? 'A casa azul' : 'Zoologia fantástica', authors: const ['Outra Pessoa'], pageCount: 77, languageCode: 'pt'), '');
      }),
    ]);
    var clip = '';
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
      if (c.method == 'Clipboard.setData') clip = (c.arguments as Map)['text'] as String;
      return c.method == 'Clipboard.getData' ? {'text': clip} : null;
    });
    await s.show(t, const ImportPage());
    await t.tap(find.text('Pedir livros a uma IA'));
    await s.settle(t);
    expect(find.byType(PackRequestPage), findsOneWidget);
    expect(t.widget<TextButton>(find.widgetWithText(TextButton, 'Copiar o texto')).onPressed, isNull, reason: 'nada escrito ainda');
    await t.enterText(find.byType(TextField), 'coleção azul');
    await s.settle(t, 2);
    Future<void> press(String label) async {
      await t.scrollUntilVisible(find.text(label), 200, scrollable: find.byType(Scrollable).first);
      await t.ensureVisible(find.text(label));
      await t.pump();
      await t.tap(find.text(label));
      await s.settle(t);
    }

    await press('Copiar o texto');
    expect(clip, packRequest('coleção azul'));
    await press('Colar a resposta copiada');
    expect(find.textContaining('arquivo do pedido'), findsOneWidget);
    clip = jsonEncode({
      'pacote': 'Coleção Azul',
      'total': 2,
      'livros': [
        {'titulo': 'A Casa Azul', 'autores': ['Ana Lima'], 'isbn': '9788582850183', 'paginas': 320, 'confianca': 'alta'},
        {'titulo': 'O Rio', 'autores': ['Bia Sá'], 'isbn': '9788535914849', 'paginas': 210, 'confianca': 'alta'},
      ],
    });
    await press('Colar a resposta copiada');
    expect(find.byType(PackPage), findsOneWidget);
    expect(find.textContaining('A lista veio de uma IA'), findsOneWidget);
    await t.tap(find.text('Marcar todos (2)'));
    await s.settle(t, 2);
    await t.tap(find.text('Continuar com 2 livros'));
    for (var i = 0; i < 60 && find.byType(ImportReviewPage).evaluate().isEmpty; i++) {
      await s.settle(t, 5);
    }
    expect(asked.toSet(), {'9788582850183', '9788535914849'});
    await t.scrollUntilVisible(find.textContaining('Um ISBN da lista é de outro livro e fica de fora: O Rio.'), 200, scrollable: find.byType(Scrollable).first);
    await t.tap(find.text('Trazer 2 livros'));
    for (var i = 0; i < 60 && s.store.snap.books.length < 2; i++) {
      await s.settle(t, 10);
    }
    expect({for (final b in s.store.snap.books) b.title: (b.isbn13, b.pageCount)}, {'A Casa Azul': ('9788582850183', 320), 'O Rio': (null, 210)});
    await s.close(t);
  });

  testWidgets('um livro daqui só vem marcado se a IA tem certeza e é a mesma edição', (t) async {
    final s = await Screens.open(t, sample: false);
    await t.runAsync(() async {
      Future<void> add(String title, String? isbn) => s.db.into(s.db.books).insert(BooksCompanion.insert(
          title: title, authors: const Value('["Ana"]'), publisher: const Value('Casa Um'), isbn13: Value(isbn), metadataStatus: 'manual', createdAt: DateTime(2026), updatedAt: DateTime(2026)));
      await add('Certo', null);
      await add('Duvidoso', null);
      await add('Outra edição', '9788582850183');
      await s.store.reload();
    });
    PackBook b(String t, {bool unsure = false, String? isbn}) => PackBook(group: '', title: t, authors: const ['Ana'], publisher: 'Casa Um', pages: 100, isbn13: isbn, unsure: unsure);
    await s.show(t, PackPage(BookPack('X', [b('Certo'), b('Duvidoso', unsure: true), b('Outra edição', isbn: '9788535914849')], fromAi: true)));
    expect(find.text('Continuar com 1 livro'), findsOneWidget);
    expect(find.text('Aqui, incompleto'), findsNWidgets(2));
    expect(find.text('Já está aqui'), findsOneWidget);
    await s.close(t);
  });

  testWidgets('a capa que a IA não mandou aparece na escolha e entra com o livro', (t) async {
    final jpg = Uint8List.fromList(img.encodeJpg(img.Image(width: 320, height: 470)));
    final s = await Screens.open(t, sample: false,
        sources: [FakeSource('fonte', (id, i) async => ProviderFound(id, BookMetadata.from(id, i, title: 'A Casa Azul', authors: const ['Ana Lima'], coverUrls: const ['https://capas.invalid/azul.jpg']), ''))],
        images: MockClient((r) async => r.url.host == 'capas.invalid' ? http.Response.bytes(jpg, 200, headers: {'content-type': 'image/jpeg'}) : http.Response('', 404)));
    await s.show(t, PackPage(readPackAnswer(jsonEncode({
      'livros': [
        {'titulo': 'A Casa Azul', 'autores': ['Ana Lima'], 'isbn': '9788582850183', 'confianca': 'alta'},
      ],
    }))));
    await s.settle(t, 10);
    expect(find.byType(Image), findsOneWidget, reason: 'sem tocar em nada');
    await t.tap(find.text('A Casa Azul'));
    await t.pump();
    await t.tap(find.text('Continuar com 1 livro'));
    for (var i = 0; i < 40 && find.byType(ImportReviewPage).evaluate().isEmpty; i++) {
      await s.settle(t, 3);
    }
    final bring = find.textContaining('Trazer 1 livro');
    await t.scrollUntilVisible(bring, 200, scrollable: find.byType(Scrollable).first);
    await t.tap(bring);
    for (var i = 0; i < 60 && s.store.snap.books.isEmpty; i++) {
      await s.settle(t, 5);
    }
    expect(s.store.snap.books.single.coverFile, isNotNull);
    await s.close(t);
  });
}
