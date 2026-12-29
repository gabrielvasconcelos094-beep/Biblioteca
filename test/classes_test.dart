// Classificações: o vocabulário, o que se marca, as mais amplas, a combinação, as
// contas e a ajuda da IA.
import 'dart:convert';
import 'dart:io';

import 'package:biblioteca/core/text.dart';
import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/data/book_repository.dart';
import 'package:biblioteca/data/cover_store.dart';
import 'package:biblioteca/data/library_store.dart';
import 'package:biblioteca/data/vocabulary_seed.dart';
import 'package:biblioteca/domain/class_answer.dart';
import 'package:biblioteca/domain/classes.dart';
import 'package:biblioteca/domain/library_query.dart';
import 'package:biblioteca/domain/report.dart' show makeup;
import 'package:biblioteca/domain/vocabulary.dart';
import 'package:biblioteca/features/classes/ai_classes_page.dart';
import 'package:biblioteca/features/classes/class_picker.dart';
import 'package:biblioteca/features/classes/manage_classes_page.dart';
import 'package:biblioteca/services/backup.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'support/screens.dart';

void main() {
  late AppDatabase db;
  late LibraryStore store;
  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    store = LibraryStore(db);
    await store.reload();
  });
  tearDown(() async {
    store.dispose();
    await db.close();
  });

  int id(String code) => store.snap.allTags.singleWhere((t) => t.code == code).id;
  Set<int> ids(String codes) => {for (final c in codes.split(' ')) if (c.isNotEmpty) id(c)};
  Set<String> has(int book) => {for (final t in store.snap.classesOf(book)) t.name};
  Future<int> add(String title, {String author = 'Autora', String classes = '', double? rating, String? country, int? year}) async {
    final b = await BookRepository(db).insert(BookDraft(isbn13: null, title: title, authors: [author], status: MetadataStatus.manual));
    await store.updateBook(b, BooksCompanion(rating: Value(rating), originCountry: Value(country), originalYear: Value(year)));
    await store.changeTags({b: (add: ids(classes), remove: const <int>{})});
    await store.reload();
    return b;
  }

  group('vocabulário', () {
    test('nomes e códigos não se repetem, e toda relação leva a algum lugar sem dar volta', () {
      final all = [for (final d in kVocabulary) for (final g in d.groups) ...g.tags];
      expect({for (final t in all) t.code}.length, all.length);
      expect({for (final t in all) fold(t.name)}.length, all.length);
      for (final t in all) {
        final seen = <String>{};
        for (String? at = t.code; at != null; at = kSeedTags[at]!.within) {
          expect(kSeedTags, contains(at));
          expect(seen.add(at), isTrue, reason: '${t.name} dá volta');
        }
      }
      for (final e in kTraditionOf.entries) {
        expect(e.value.every(kSeedTags.containsKey), isTrue, reason: e.key);
      }
    });

    test('a primeira versão do vocabulário está inteira na de hoje', () {
      expect(kFirstVocabulary.length, 166);
      expect(kFirstVocabulary.where((c) => !kSeedTags.containsKey(c)), isEmpty);
      expect(kSeedTags.keys, containsAll(['pos_colonial', 'decolonial', 'quadrinhos', 'romance_grafico', 'manga', 'l_indigena', 'autoficcao', 'afrofuturismo', 'solarpunk', 'negritude', 'harlem']));
    });

    test('ao crescer, chega o que é novo e o que a pessoa excluiu ou mudou continua como está', () async {
      // Um banco da 1.13: só as primeiras, com movimento, tradição e estilo sem grupos.
      final s0 = store.snap;
      int root(String d) => s0.dimensions.singleWhere((x) => x.code == d).id;
      await (db.delete(db.tags)..where((t) => t.code.isNotIn(kFirstVocabulary))).go();
      final mine = await store.saveTag(name: 'Literatura pós-colonial', categoryId: root(kDimMovement));
      for (final d in [kDimMovement, kDimTradition, kDimStyle]) {
        final groups = [for (final g in s0.groupsOf(root(d))) g.id];
        await (db.update(db.tags)..where((t) => t.categoryId.isIn(groups))).write(TagsCompanion(categoryId: Value(root(d))));
        await (db.delete(db.tagCategories)..where((c) => c.id.isIn(groups))).go();
      }
      await store.deleteTag(id('memoria'));
      await store.addTags([await add('Um', classes: 'modernismo')], ['Manga', 'clube']);
      await store.reload();
      final moved = store.snap.tag(id('barroco'))!;
      await store.saveTag(id: moved.id, name: 'Barrocos', categoryId: root(kDimTheme));

      await seedVocabulary(db, growing: true);
      await store.reload();
      final s = store.snap;
      expect(s.allTags.where((t) => t.code == 'memoria'), isEmpty);
      expect(kSeedTags.keys.toSet().difference({for (final t in s.allTags) t.code}), {'memoria'});
      expect((s.tag(moved.id)!.name, s.tag(moved.id)!.categoryId), ('Barrocos', root(kDimTheme)));
      expect(s.tag(mine)!.code, 'pos_colonial', reason: 'a que a pessoa criou é a mesma');
      final book = s.books.single.id;
      expect(has(book), {'Modernismo', 'Mangá'}, reason: 'a tag livre de mesmo nome vira a classificação');
      expect(s.freeTagsOf(book).map((t) => t.name), ['clube']);
      expect(s.groupsOf(root(kDimMovement)).map((g) => g.name), ['Da Antiguidade ao século XVIII', 'Século XIX', 'Do século XX em diante']);
      expect(s.allCategories.singleWhere((c) => c.id == s.tag(id('realismo'))!.categoryId).name, 'Século XIX');
      expect(s.tag(id('manga'))!.broaderId, id('quadrinhos'));
      // Duas vezes dá no mesmo.
      final n = s.allTags.length;
      await seedVocabulary(db, growing: true);
      await store.reload();
      expect(store.snap.allTags.length, n);
    });

    test('dimensão excluída não volta com a ampliação', () async {
      final style = store.snap.dimensions.singleWhere((d) => d.code == kDimStyle).id;
      final cats = [style, for (final g in store.snap.groupsOf(style)) g.id];
      await (db.delete(db.tags)..where((t) => t.categoryId.isIn(cats))).go();
      await (db.delete(db.tagCategories)..where((c) => c.id.isIn(cats))).go();
      await seedVocabulary(db, growing: true);
      await store.reload();
      expect(store.snap.dimensions.map((d) => d.code), isNot(contains(kDimStyle)));
    });

    test('a tradição combina com o país quando é a dele, uma mais ampla ou uma parte dela', () async {
      final a = await add('Um', country: 'BR'), b = await add('Dois', country: 'FR');
      final br = store.snap.book(a)!, fr = store.snap.book(b)!;
      String? odd(BookRow b, String c) => classMismatch(store.snap, b, store.snap.tag(id(c))!);
      for (final c in ['l_brasileira', 'l_latino_americana', 'l_afro_brasileira', 'l_indigena']) {
        expect(odd(br, c), isNull, reason: c);
      }
      expect(odd(br, 'l_europeia'), isNotNull);
      expect((odd(fr, 'l_europeia'), odd(fr, 'l_francesa')), (null, null));
      expect(odd(fr, 'l_alema'), isNotNull);
    });

    test('entra uma vez só, nas seis dimensões; o que a pessoa mudou não volta atrás', () async {
      final n = store.snap.allTags.length;
      expect(store.snap.dimensions.map((d) => d.name), [for (final d in kVocabulary) d.name]);
      final row = store.snap.tag(id('modernismo'))!;
      await store.saveTag(id: row.id, name: 'Modernismos', categoryId: row.categoryId, hint: 'meu');
      await seedVocabulary(db);
      await store.reload();
      expect(store.snap.allTags.length, n);
      expect((store.snap.tag(row.id)!.name, store.snap.tag(row.id)!.hint), ('Modernismos', 'meu'));
    });

    test('repor traz só o que foi excluído, com a relação', () async {
      await store.deleteTag(id('soneto'));
      await store.reload();
      final n = store.snap.allTags.length;
      await store.restoreVocabulary();
      await store.reload();
      expect(store.snap.allTags.length, n + 1);
      expect(store.snap.tag(id('soneto'))!.broaderId, id('lirica'));
    });
  });

  test('quem tem Soneto tem Poesia: na busca, no filtro e nas contas, mas não na ficha', () async {
    final a = await add('Sonetos', classes: 'soneto');
    await add('Outro', classes: 'conto');
    expect(has(a), {'Soneto'});
    expect(store.snap.booksWithTag(id('poesia')).map((b) => b.id), [a]);
    expect(classPicture(store.snap, store.snap.books).withCode('poesia')!.books.length, 1);
    expect(LibraryQuery(picked: {Facet.classes: {'${id('poesia')}'}}).run(store.snap, store.snap.books).map((b) => b.id), [a]);
  });

  test('combinar restringe: Memória com Literatura brasileira são os livros que têm as duas', () async {
    final both = await add('A', classes: 'memoria l_brasileira');
    await add('B', classes: 'memoria');
    await add('C', classes: 'l_brasileira');
    final want = ids('memoria l_brasileira');
    expect(BookFilter(classes: want).apply(store.snap).map((b) => b.id), [both]);
    expect(withAll(store.snap, store.snap.books, want).single.id, both);
    final q = LibraryQuery(picked: {Facet.classes: {for (final t in want) '$t'}});
    expect(q.run(store.snap, store.snap.books).map((b) => b.id), [both]);
    // As opções que restam contam dentro da escolha.
    expect({for (final o in q.options(Facet.classes, store.snap, store.snap.books)) o.label: o.count}, containsPair('Memória', 1));
  });

  test('a busca da biblioteca continua a mesma: acha tags livres e não mistura as classificações', () async {
    final about = await add('Um livro', classes: 'morte');
    final title = await add('A Morte de Ivan Ilitch');
    await store.addTags([about], ['clube']);
    await store.reload();
    List<int> run(String t) => [for (final b in LibraryQuery(text: t).run(store.snap, store.snap.books)) b.id];
    expect(run('morte'), [title]);
    expect(run('clube'), [about]);
    expect(classesNamed(store.snap, 'mort').first.name, 'Morte');
  });

  group('marcar', () {
    test('mudar as tags livres ou a vontade de reler não mexe nas classificações', () async {
      final b = await add('A', classes: 'romance memoria');
      await store.addTags([b], ['clube']);
      await store.reload();
      await store.setBookTags(b, [...store.snap.tagNamesOf(b).where((t) => t != 'clube'), 'nova']);
      await store.reload();
      expect(has(b), {'Romance', 'Memória'});
      expect(store.snap.freeTagsOf(b).map((t) => t.name), ['nova']);
      expect(store.snap.freeTags.map((t) => t.name), ['nova'], reason: 'tag livre sem livro some, classificação fica');
    });

    test('escrever "memoria" como tag usa a classificação que existe', () async {
      final b = await add('A');
      await store.addTags([b], ['memoria']);
      await store.reload();
      expect(has(b), {'Memória'});
      expect(store.snap.freeTags, isEmpty);
    });

    test('desativada some de todo lugar e volta com os mesmos livros', () async {
      final b = await add('A', classes: 'romance memoria');
      final m = store.snap.tag(id('memoria'))!;
      Future<void> use(bool on) async {
        await store.saveTag(id: m.id, name: m.name, categoryId: m.categoryId, hidden: !on);
        await store.reload();
      }

      await use(false);
      expect(has(b), {'Romance'});
      expect(store.snap.booksWithTag(m.id), isEmpty);
      await store.setBookTags(b, ['Romance', 'clube']);
      await use(true);
      expect(has(b), {'Romance', 'Memória'});
      // Pela dimensão inteira também.
      final d = store.snap.rootOf(m)!;
      await store.saveCategory(id: d.id, name: d.name, hidden: true);
      await store.reload();
      expect(has(b), {'Romance'});
    });

    test('excluir desfaz por inteiro: livros, lugar e as que faziam parte dela', () async {
      final b = await add('A', classes: 'poesia');
      final before = store.snap.tag(id('poesia'))!, lyric = id('lirica');
      final undo = await store.deleteTag(before.id);
      await store.reload();
      expect(has(b), isEmpty);
      expect(store.snap.tag(lyric)!.broaderId, isNull);
      await undo();
      await store.reload();
      expect(has(b), {'Poesia'});
      expect(store.snap.tag(before.id), before);
      expect(store.snap.tag(lyric)!.broaderId, before.id);
    });

    test('excluir um livro e desfazer traz as classificações', () async {
      final b = await add('A', classes: 'romance');
      final undo = await store.deleteBooks([b]);
      await undo();
      await store.reload();
      expect(has(b), {'Romance'});
    });

    test('categoria só se exclui vazia', () async {
      final full = store.snap.groupsOf(store.snap.dimensions.first.id).first.id;
      await store.deleteCategory(full);
      await store.deleteCategory(store.snap.dimensions.first.id);
      final mine = await store.saveCategory(name: 'Clube');
      await store.reload();
      expect(store.snap.category(full), isNotNull);
      expect(store.snap.dimensions.length, kVocabulary.length + 1);
      await store.deleteCategory(mine);
      await store.reload();
      expect(store.snap.dimensions.length, kVocabulary.length);
    });
  });

  test('a cópia de segurança leva o vocabulário da pessoa; a antiga ganha o do app', () async {
    final dir = Directory.systemTemp.createTempSync('bib_classes');
    addTearDown(() => dir.deleteSync(recursive: true));
    final b = await add('A', classes: 'soneto');
    await store.addTags([b], ['clube']);
    final mine = await store.saveTag(name: 'Bruxaria', categoryId: store.snap.dimensions.last.id, hint: 'magia');
    await store.reload();
    final was = (store.snap.allTags, store.snap.allCategories, store.snap.bookTags);
    final svc = BackupService(db, CoverStore(Directory('${dir.path}/capas'), http.Client()));
    final all = await BackupService.open((await svc.exportToFile(dir)).readAsBytesSync());
    await store.deleteTag(mine);
    await store.deleteTag(id('soneto'));
    await svc.restore(all);
    await store.reload();
    expect((store.snap.allTags, store.snap.allCategories, store.snap.bookTags).toString(), was.toString());

    final old = jsonDecode(jsonEncode(all.data)) as Map<String, Object?>
      ..remove('tagCategories')
      ..['version'] = 4
      ..['tags'] = [{'id': 1, 'name': 'infancia'}, {'id': 2, 'name': 'clube'}]
      ..['bookTags'] = [{'bookId': b, 'tagId': 1}, {'bookId': b, 'tagId': 2}];
    await svc.restore(await BackupService.open(Uint8List.fromList(utf8.encode(jsonEncode(old)))));
    await store.reload();
    expect(has(b), {'Infância'});
    expect(store.snap.freeTags.single.name, 'clube');
    expect(store.snap.dimensions.length, kVocabulary.length);
  });

  group('contas', () {
    test('livro sem nota não conta como zero, e a média diz quantos a formam', () async {
      for (final r in [5.0, 4.0, 3.0, null]) {
        await add('L$r', classes: 'memoria', rating: r);
      }
      await add('Só um', classes: 'morte', rating: 5);
      final pic = classPicture(store.snap, store.snap.books);
      final theme = store.snap.dimensions.singleWhere((d) => d.code == kDimTheme);
      final l = ratedTags(pic, theme);
      expect(l.map((r) => (r.count.tag.name, r.mean, r.rated.length, r.count.books.length)), [('Memória', 4.0, 3, 4)], reason: 'com uma nota só, Morte não entra');
    });

    test('os pares não juntam o que já anda junto por definição', () async {
      for (var i = 0; i < 4; i++) {
        await add('A$i', classes: 'soneto memoria l_brasileira');
      }
      for (var i = 0; i < 4; i++) {
        await add('B$i', classes: 'conto guerra l_russa');
      }
      final pairs = strongPairs(classPicture(store.snap, store.snap.books));
      expect(pairs, isNotEmpty);
      for (final x in pairs) {
        expect(related(store.snap, x.a, x.b), isFalse, reason: '${x.a.name} e ${x.b.name}');
        expect(x.lift, greaterThan(1));
      }
    });

    test('o cruzamento conta os livros de cada encontro e o século segue a ordem do tempo', () async {
      await add('A', classes: 'memoria', year: 1950, country: 'BR');
      await add('B', classes: 'memoria', year: 1890, country: 'BR');
      await add('C', classes: 'morte', year: 1950, country: 'FR');
      await add('D', classes: 'morte');
      final theme = CrossAxis.dimension(store.snap.dimensions.singleWhere((d) => d.code == kDimTheme));
      final t = crossTable(store.snap, store.snap.books, theme, CrossAxis.century);
      expect(t.cols.map((c) => c.$2), ['XIX', 'XX']);
      expect(t.rows.map((r) => (r.$2, r.$3)), [('Memória', 2), ('Morte', 1)]);
      expect([for (var c = 0; c < 2; c++) t.at(0, c).length], [1, 1]);
      expect(t.at(1, 0), isEmpty);
    });

    test('o retrato não chama empate de preferência, e o resumo da meta usa as mesmas', () async {
      await add('A', classes: 'ficcao romance memoria');
      await add('B', classes: 'ficcao romance morte');
      await add('C', classes: 'nao_ficcao ensaio guerra');
      final text = portrait(classPicture(store.snap, store.snap.books))!;
      expect(text, contains('67%'));
      expect(text, contains('Romance (2)'));
      expect(text, isNot(contains('tema')));
      expect(makeup(store.snap, store.snap.books).firstWhere((g) => g.title == 'Gêneros e formas').rows, [('Romance', 2), ('Ensaio', 1)]);
    });

    test('as ideias vêm do país e dos outros livros do autor, e nada é gravado', () async {
      await add('A', author: 'X', classes: 'romance modernismo');
      final b = await add('B', author: 'X', country: 'BR');
      final i = classIdeas(store.snap, store.snap.book(b)!);
      expect(i.country.map((t) => t.name), ['Literatura brasileira']);
      expect(i.author.map((t) => t.name), ['Romance', 'Modernismo']);
      expect(has(b), isEmpty);
    });
  });

  group('IA', () {
    ClassAnswers read(Object answer, {bool again = false}) => readClassAnswer(store.snap, answer is String ? answer : jsonEncode(answer), again: again);
    List<String> names(List<TagRow> l) => [for (final t in l) t.name];

    test('o pedido leva o vocabulário em uso e os livros; devolvido sem resposta, não muda nada', () async {
      final a = await add('Diz "olá", {mundo}', country: 'BR', year: 1950);
      final m = store.snap.tag(id('memoria'))!;
      await store.saveTag(id: m.id, name: m.name, categoryId: m.categoryId, hidden: true);
      await store.reload();
      final text = classRequest(store.snap, withoutClasses(store.snap));
      expect(text, contains('- Soneto: já inclui Poesia lírica'));
      expect(text, isNot(contains('- Memória:')));
      final list = (jsonDecode(text.substring(text.indexOf('{"livros"'))) as Map)['livros'] as List;
      expect(list.single, containsPair('id', a));
      expect(list.single, containsPair('pais', 'Brasil'));
      final back = read(text);
      expect((back.total, back.found.length, back.blank, back.ideas.length), (1, 0, 1, 0));
    });

    test('só entra o que existe; nome novo vira sugestão, e dúvida fica desmarcada', () async {
      final a = await add('Úrsula', author: 'Maria Firmina dos Reis');
      final r = read('Claro! Aqui está:\n```json\n{"livros": [{"id": $a, "título": "Úrsula", "classificações": ["ficcao", "ROMANCE", "Cartografia",], "dúvidas": ["Romantismo"]}],\n'
          '"sugestoes": [{"nome": "Cartografia", "dimensao": "Temas e assuntos", "motivo": "central", "livros": [$a]}]}\n```');
      expect(names(r.found.single.add), ['Ficção', 'Romance']);
      expect(names(r.found.single.maybe), ['Romantismo']);
      expect(r.ideas.map((x) => (x.name, x.dimension, x.books)).toList().toString(), [('Cartografia', 'Temas e assuntos', {a})].toString());
      expect(store.snap.allTags.any((t) => t.name == 'Cartografia'), isFalse);
      expect(has(a), isEmpty);
    });

    test('a mais ampla não se repete, e o que não combina com a ficha vai para as dúvidas', () async {
      final a = await add('Cândido', country: 'FR', year: 1759);
      final x = read({'livros': [{'id': a, 'titulo': 'Cândido', 'classificacoes': ['Poesia', 'Soneto', 'Surrealismo', 'Literatura russa', 'Literatura europeia']}]}).found.single;
      expect(names(x.add), ['Soneto', 'Literatura europeia']);
      expect(names(x.maybe), ['Surrealismo', 'Literatura russa']);
      expect(x.why[id('surrealismo')], contains('1759'));
    });

    test('o que a pessoa marcou fica: ao avaliar de novo, a IA só propõe tirar', () async {
      final a = await add('A', classes: 'romance amor');
      final answer = {'livros': [{'id': a, 'titulo': 'A', 'classificacoes': ['Romance', 'Memória']}]};
      expect(read(answer).found.single.drop, isEmpty);
      final x = read(answer, again: true).found.single;
      expect((names(x.add).single, names(x.drop).single), ('Memória', 'Amor'));
      expect(read({'livros': [{'id': a, 'titulo': 'A', 'classificacoes': ['Romance', 'Amor']}]}, again: true).same, 1);
    });

    test('livro trocado não recebe a classificação de outro', () async {
      final a = await add('Um');
      await add('Dois');
      final r = read({'livros': [
        {'id': a, 'titulo': 'Dois', 'classificacoes': ['Conto']},
        {'id': 999, 'titulo': 'Três', 'classificacoes': ['Conto']},
      ]});
      expect(r.found.single.book.title, 'Dois');
      expect(r.found.single.doubts, isNotEmpty);
      expect(r.unknown, ['Três']);
    });
  });

  testWidgets('da resposta colada à ficha: confere, tira uma, cria a sugerida e desfaz', (t) async {
    final s = await Screens.open(t);
    final b = s.ids['Siddhartha']!;
    final answer = jsonEncode({
      'livros': [{'id': b, 'titulo': 'Siddhartha', 'classificacoes': ['Romance', 'Espiritualidade'], 'duvidas': ['Existência']}],
      'sugestoes': [{'nome': 'Iluminação', 'dimensao': 'Temas e assuntos', 'motivo': 'o caminho', 'livros': [b]}],
    });
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async => c.method == 'Clipboard.getData' ? {'text': answer} : null);
    await s.show(t, const AiClassesPage());
    Future<void> tap(Finder f) async {
      await t.ensureVisible(f);
      await s.settle(t, 2);
      await t.tap(f);
      await s.settle(t, 6);
    }

    await tap(find.text('Colar a resposta copiada'));
    await tap(find.widgetWithText(FilterChip, 'Romance'));
    await tap(find.widgetWithText(FilterChip, 'Existência'));
    await tap(find.text('Criar'));
    await tap(find.descendant(of: find.byType(BottomSheet), matching: find.text('Criar')));
    expect(find.textContaining('Criada'), findsOneWidget);
    await tap(find.text('Classificar 1 livro'));
    Set<String> now() => {for (final x in s.store.snap.classesOf(b)) x.name};
    await t.runAsync(s.store.reload);
    expect(now(), {'Espiritualidade', 'Existência', 'Iluminação'});
    await s.settle(t, 4);
    await t.tap(find.text('Desfazer'));
    await s.settle(t, 4);
    await t.runAsync(s.store.reload);
    expect(now(), isEmpty);
    await s.close(t);
  });

  testWidgets('classificar um livro vale ao sair da tela', (t) async {
    final s = await Screens.open(t);
    final b = s.ids['Siddhartha']!;
    await s.show(t, Builder(builder: (c) => Scaffold(body: TextButton(onPressed: () => openPage(c, ClassifyPage(bookId: b)), child: const Text('abrir')))));
    await t.tap(find.text('abrir'));
    await s.settle(t, 6);
    await t.enterText(find.byType(TextField).first, 'espirit');
    await s.settle(t, 2);
    await t.tap(find.widgetWithText(FilterChip, 'Espiritualidade'));
    await s.settle(t, 2);
    await t.tap(find.text('Concluir'));
    await s.settle(t, 6);
    await t.runAsync(s.store.reload);
    expect(s.store.snap.classesOf(b).single.name, 'Espiritualidade');
    expect(find.text('Desfazer'), findsOneWidget);
    await s.close(t);
  });

  testWidgets('durante a busca, o resultado vem logo abaixo do campo, à vista com o teclado', (t) async {
    final s = await Screens.open(t);
    final b = s.ids['Dom Casmurro']!;
    expect(s.store.snap.classesOf(b).length, greaterThan(4));
    await s.show(t, ClassifyPage(bookId: b));
    expect(find.textContaining('escolhidas'), findsOneWidget);
    await t.enterText(find.byType(TextField).first, 'viol');
    await s.settle(t, 3);
    final field = t.getRect(find.byType(TextField).first), hit = t.getRect(find.widgetWithText(FilterChip, 'Violência'));
    expect(hit.top - field.bottom, lessThan(80));
    await s.close(t);
  });

  testWidgets('administrar não deixa dois nomes iguais', (t) async {
    final s = await Screens.open(t);
    await s.show(t, const ManageClassesPage());
    await t.tap(find.text('Movimento'));
    await s.settle(t, 3);
    await t.tap(find.text('Barroco'));
    await s.settle(t, 5);
    await t.enterText(find.widgetWithText(TextField, 'Barroco'), 'romantismo');
    await t.tap(find.text('Salvar'));
    await s.settle(t, 3);
    expect(find.text('Já existe Romantismo.'), findsOneWidget);
    // Mas dá para juntar as duas, levando os livros.
    final b = s.ids['Siddhartha']!;
    int id(String code) => s.store.snap.allTags.firstWhere((t) => t.code == code).id;
    await t.runAsync(() => s.store.changeTags({b: (add: {id('barroco')}, remove: const <int>{})}));
    await t.tap(find.text('Juntar com Romantismo'));
    await s.settle(t, 5);
    await t.runAsync(s.store.reload);
    expect(s.store.snap.classesOf(b).map((t) => t.name), ['Romantismo']);
    expect(s.store.snap.allTags.any((t) => t.code == 'barroco'), isFalse);
    await s.close(t);
  });
}
