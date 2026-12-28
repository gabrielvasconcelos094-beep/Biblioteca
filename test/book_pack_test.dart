// O pacote de livros: ler o arquivo, escolher, e gravar sem repetir nem estragar nada.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/features/settings/pack_page.dart';
import 'package:biblioteca/services/import/book_pack.dart';
import 'package:biblioteca/services/import/open_file.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'support/screens.dart';

Uint8List _jpg(int r) => Uint8List.fromList(img.encodeJpg(img.fill(img.Image(width: 120, height: 180), color: img.ColorRgb8(r, 60, 90))));

Uint8List _zip(Object json, {Map<String, List<int>> covers = const {}}) {
  final a = Archive()..addFile(ArchiveFile.bytes('pacote.json', utf8.encode(json is String ? json : jsonEncode(json))));
  for (final e in covers.entries) {
    a.addFile(ArchiveFile.bytes('capas/${e.key}', e.value));
  }
  return Uint8List.fromList(ZipEncoder().encode(a));
}

const _clube = 'Clube de Literatura Clássica', _tag = 'TAG - Experiências Literárias';

Uint8List _pack() => _zip({
      'versao': 1,
      'nome': 'Livros dos clubes',
      'livros': [
        {'grupo': 'Clube', 'titulo': 'Frankenstein', 'autores': ['Mary Shelley'], 'editora': _clube, 'idioma': 'pt', 'isbn': '9786587036564', 'ano': 2022, 'paginas': 416, 'capa': '0.jpg'},
        {'grupo': 'Clube', 'titulo': 'Os Três Mosqueteiros', 'autores': ['Alexandre Dumas'], 'editora': _clube, 'idioma': 'pt', 'capa': '1.jpg'},
        {
          'grupo': 'TAG', 'titulo': 'Memphis', 'autores': ['Tara M. Stringfellow'], 'editora': _tag, 'edicao': 'TAG Inéditos, maio de 2023', 'idioma': 'pt', 'ano': 2023, 'capa': '2.jpg', //
          'paginas': 288, 'isbn': '9786587036380', 'traducao': ['Quem Traduziu'], 'idioma_original': 'en', 'pais': 'US', 'ano_obra': 2022, 'sinopse': 'Três gerações.',
        },
        {'grupo': 'TAG', 'titulo': 'Mama', 'autores': ['Terry McMillan'], 'editora': _tag, 'idioma': 'pt', 'capa': '3.jpg'},
      ],
    }, covers: {for (var i = 0; i < 4; i++) '$i.jpg': _jpg(i * 60)});

BookPack _open(Uint8List b) => openLibraryFileSync(b, Directory.systemTemp) as BookPack;

void main() {
  test('lê os livros e as capas', () {
    final p = _open(_pack());
    expect((p.name, p.books.length, p.groups.join('+')), ('Livros dos clubes', 4, 'Clube+TAG'));
    final f = p.books.first;
    expect((f.title, f.isbn13, f.year, f.pages, f.publisher), ('Frankenstein', '9786587036564', 2022, 416, _clube));
    expect(p.books.every((b) => b.cover != null), isTrue);
  });

  test('pacote estragado, vazio ou de uma versão futura: uma frase clara, e nada mais', () {
    for (final (bytes, says) in [
      (_zip('{"versao": 1, "livros": ['), 'danificado'),
      (_zip({'versao': 1}), 'danificado'),
      (_zip({'versao': 1, 'livros': <Object>[]}), 'nenhum livro'),
      (_zip({'versao': 9, 'livros': <Object>[]}), 'Atualize o app'),
    ]) {
      expect(() => _open(bytes), throwsA(isA<FormatException>().having((e) => e.message, 'frase', contains(says))));
    }
  });

  testWidgets('os daqui sem capa vêm marcados e a recebem; o resto da ficha não muda, e nada se repete', (t) async {
    final s = await Screens.open(t, sample: false);
    late int memphis, penguin, mama;
    await t.runAsync(() async {
      Future<int> add(String title, String author, {String? publisher, String? isbn, String? cover}) => s.db.into(s.db.books).insert(BooksCompanion.insert(
          title: title,
          authors: Value(jsonEncode([author])),
          publisher: Value(publisher),
          isbn13: Value(isbn),
          coverFile: Value(cover),
          rating: const Value(4),
          metadataStatus: 'complete',
          createdAt: DateTime(2026),
          updatedAt: DateTime(2026)));
      memphis = await add('Memphis', 'Tara Stringfellow');
      penguin = await add('Frankenstein', 'Mary Shelley', publisher: 'Penguin', isbn: '9788582850183');
      mama = await add('Mama', 'Terry McMillan', cover: 'minha.jpg');
      await (s.db.update(s.db.books)..where((b) => b.id.equals(mama))).write(const BooksCompanion(publisher: Value(_tag), languageCode: Value('pt')));
      await s.store.reload();
    });
    await s.show(t, PackPage(_open(_pack())));

    expect(find.textContaining('Um livro da sua biblioteca está incompleto'), findsOneWidget);
    expect(find.text('Aqui, incompleto'), findsOneWidget, reason: 'a edição da Penguin é outra: não ganha a capa do Clube sozinha');
    expect(find.text('Já está aqui'), findsWidgets);
    expect(find.text('Continuar com 1 livro'), findsOneWidget);

    // marcar todos: os que faltam; os que já estão aqui com capa ficam de fora
    await t.tap(find.text('Marcar todos (2)'));
    await s.settle(t, 2);
    expect(find.text('Continuar com 2 livros'), findsOneWidget);
    await t.tap(find.text('Continuar com 2 livros'));
    await s.settle(t);
    expect(find.text('2 livros vieram do pacote'), findsOneWidget);
    await t.tap(find.text('Trazer 1 livro'));
    for (var i = 0; i < 60 && find.text('1 livro chegou').evaluate().isEmpty; i++) {
      await s.settle(t, 10);
    }

    final snap = s.store.snap;
    expect(snap.books, hasLength(4));
    final m = snap.book(memphis)!;
    expect((m.title, m.rating, m.publisher, m.publishedYear, m.coverFile != null), ('Memphis', 4.0, _tag, 2023, true));
    expect((m.edition, m.pageCount, m.isbn13, m.translators, m.originalLanguage), ('TAG Inéditos, maio de 2023', 288, '9786587036380', '["Quem Traduziu"]', 'en'));
    expect((m.languageCode, m.originCountry, m.originalYear, m.description), ('pt', 'US', 2022, 'Três gerações.'));
    expect(m.authors, jsonEncode(['Tara Stringfellow']));
    expect((snap.book(penguin)!.publisher, snap.book(penguin)!.coverFile, snap.book(penguin)!.isbn13), ('Penguin', null, '9788582850183'));
    expect(snap.book(mama)!.coverFile, 'minha.jpg');
    final novo = snap.books.firstWhere((b) => b.title == 'Os Três Mosqueteiros');
    expect((novo.publisher, novo.acquisition, novo.wishlist, novo.coverFile != null), (_clube, 'owned', false, true));

    await t.tap(find.text('Desfazer'));
    await s.settle(t, 3);
    await t.tap(find.text('Desfazer').last);
    for (var i = 0; i < 60 && s.store.snap.books.length != 3; i++) {
      await s.settle(t, 10);
    }
    expect((s.store.snap.books.length, s.store.snap.book(memphis)!.coverFile, s.store.snap.book(memphis)!.publisher), (3, null, null));
    await s.close(t);
  });

  testWidgets('uma edição diferente, escolhida à mão, ganha a capa sem misturar páginas nem ano', (t) async {
    final s = await Screens.open(t, sample: false);
    late int id;
    await t.runAsync(() async {
      id = await s.db.into(s.db.books).insert(BooksCompanion.insert(
          title: 'Frankenstein', authors: Value(jsonEncode(['Mary Shelley'])), isbn13: const Value('9788582850183'), //
          metadataStatus: 'complete', createdAt: DateTime(2026), updatedAt: DateTime(2026)));
      await s.store.reload();
    });
    await s.show(t, PackPage(_open(_pack())));
    expect(find.text('Marque os seus'), findsOneWidget);
    await t.tap(find.text('Frankenstein'));
    await s.settle(t, 2);
    await t.tap(find.text('Continuar com 1 livro'));
    await s.settle(t);
    await t.tap(find.text('Completar 1 livro'));
    for (var i = 0; i < 60 && s.store.snap.book(id)!.coverFile == null; i++) {
      await s.settle(t, 10);
    }
    final b = s.store.snap.book(id)!;
    expect((b.coverFile != null, b.isbn13, b.pageCount, b.publishedYear, b.publisher), (true, '9788582850183', null, null, null));
    expect(s.store.snap.books, hasLength(1));
    await s.close(t);
  });

  testWidgets('quem já tinha trazido só a capa recebe o resto, sem mudar o que foi escrito à mão nem repetir um código', (t) async {
    final s = await Screens.open(t, sample: false);
    late int memphis, frank;
    await t.runAsync(() async {
      Future<int> add(BooksCompanion b) => s.db.into(s.db.books).insert(b);
      memphis = await add(BooksCompanion.insert(
          title: 'Memphis', authors: Value(jsonEncode(['Tara M. Stringfellow'])), publisher: const Value(_tag), publishedYear: const Value(2023), languageCode: const Value('pt'), coverFile: const Value('c.jpg'), //
          isbn13: const Value('9786587036380'), pageCount: const Value(300), userEditedFields: Value(jsonEncode(['pageCount', 'description', 'originCountry'])), //
          metadataStatus: 'manual', createdAt: DateTime(2026), updatedAt: DateTime(2026)));
      frank = await add(BooksCompanion.insert(
          title: 'Frankenstein', authors: Value(jsonEncode(['Mary Shelley'])), publisher: const Value(_clube), coverFile: const Value('f.jpg'), //
          metadataStatus: 'manual', createdAt: DateTime(2026), updatedAt: DateTime(2026)));
      // o código do Frankenstein do pacote já está noutra ficha
      await add(BooksCompanion.insert(title: 'Ficha com o código trocado', isbn13: const Value('9786587036564'), metadataStatus: 'manual', createdAt: DateTime(2026), updatedAt: DateTime(2026)));
      await s.store.reload();
    });
    await s.show(t, PackPage(_open(_pack())));
    final wanted = find.textContaining('incomplet');
    expect(wanted, findsWidgets);
    await t.tap(find.textContaining('Continuar com'));
    await s.settle(t);
    await t.tap(find.textContaining(RegExp(r'^Completar \d')));
    for (var i = 0; i < 60 && s.store.snap.book(memphis)!.edition == null; i++) {
      await s.settle(t, 10);
    }
    final m = s.store.snap.book(memphis)!;
    expect((m.edition, m.translators, m.originalLanguage, m.originalYear), ('TAG Inéditos, maio de 2023', '["Quem Traduziu"]', 'en', 2022));
    expect((m.pageCount, m.description, m.originCountry, m.coverFile), (300, null, null, 'c.jpg'), reason: 'escrito, ou apagado, à mão');
    final books = s.store.snap.books;
    expect(books, hasLength(3));
    expect(books.where((b) => b.isbn13 == '9786587036564').single.title, isNot('Memphis'));
    if (books.any((b) => b.id == frank && b.pageCount != null)) expect(s.store.snap.book(frank)!.isbn13, isNull);
    await s.show(t, PackPage(_open(_pack())));
    expect(find.textContaining('Memphis'), findsOneWidget);
    await s.close(t);
  });

  testWidgets('procura pelo título ou autor e por clube', (t) async {
    final s = await Screens.open(t, sample: false);
    await s.show(t, PackPage(_open(_pack())));
    expect(covers(t), 4);
    await t.tap(find.text('TAG'));
    await s.settle(t, 2);
    expect(covers(t), 2);
    await t.enterText(find.byType(TextField), 'mcmillan');
    await s.settle(t, 2);
    expect(covers(t), 1);
    await t.enterText(find.byType(TextField), 'nada disto');
    await s.settle(t, 2);
    expect(find.textContaining('Nenhum livro do pacote'), findsOneWidget);
    await s.close(t);
  });
}

int covers(WidgetTester t) => t.widgetList(find.byType(Image)).length;
