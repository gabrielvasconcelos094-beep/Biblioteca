// Os quadros da retrospectiva que nascem das classificações.
import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/data/book_repository.dart';
import 'package:biblioteca/data/library_store.dart';
import 'package:biblioteca/domain/rewind.dart';
import 'package:biblioteca/domain/rewind_classes.dart';
import 'package:biblioteca/domain/snapshot.dart';
import 'package:biblioteca/domain/vocabulary.dart';
import 'package:biblioteca/features/rewind/rewind_page.dart';
import 'package:biblioteca/features/rewind/scenes_classes.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/screens.dart';
import 'support/visual.dart';

void main() {
  setUpAll(loadVisualFonts);

  group('contas', () {
    late AppDatabase db;
    late LibraryStore store;
    var n = 0;
    setUp(() async {
      n = 0;
      db = AppDatabase(NativeDatabase.memory());
      store = LibraryStore(db);
      await store.reload();
    });
    tearDown(() async {
      store.dispose();
      await db.close();
    });

    Future<int> read(String title, String classes, {int year = 2025, String? author, String? country, int? written}) async {
      final code = {for (final t in store.snap.allTags) if (t.code != null) t.code!: t.id};
      final b = await BookRepository(db).insert(BookDraft(isbn13: null, title: title, authors: [author ?? 'Autor $title'], status: MetadataStatus.manual));
      await store.setStatus(b, BookStatus.done, now: DateTime(year, 1 + n ~/ 28, 1 + n++ % 28));
      await store.updateBook(b, BooksCompanion(originCountry: Value(country), originalYear: Value(written)));
      await store.changeTags({b: (add: {for (final c in classes.split(' ')) if (c.isNotEmpty) code[c]!}, remove: const <int>{})});
      return b;
    }

    Future<YearClasses> of(int year) async {
      await store.reload();
      return yearStory(store.snap, year).classes;
    }

    test('sem classificação, ou com muito pouca, não há quadro nenhum', () async {
      for (var i = 0; i < 8; i++) {
        await read('L$i', i < 2 ? 'romance morte modernismo' : '');
      }
      final c = await of(2025);
      expect([c.shelves, c.currents, c.doors, c.voices], everyElement(isEmpty));
      expect([c.thread, c.encounter, c.card], everyElement(isNull));
    });

    test('estante: cada livro numa forma só; se todos são romances, pelo gênero da história', () async {
      await read('A', 'romance_psicologico gotico');
      await read('B', 'romance_historico');
      await read('C', 'romance');
      await read('D', 'soneto');
      await read('E', 'haicai infantil');
      await read('F', 'manga fantasia');
      final c = await of(2025);
      expect([for (final x in c.shelves) (x.tag.name, x.books.length)], [('Romance', 3), ('Poesia', 2), ('Quadrinhos', 1)]);

      for (var i = 0; i < 6; i++) {
        await read('R$i', i < 4 ? 'romance fantasia' : 'romance terror', year: 2024);
      }
      expect([for (final x in (await of(2024)).shelves) (x.tag.name, x.books.length)], [('Fantasia', 4), ('Terror', 2)]);
    });

    test('correntes: na ordem das obras, sem a mais ampla que já está dita', () async {
      await read('A', 'surrealismo', written: 1928);
      await read('B', 'romantismo', written: 1850);
      await read('C', 'romantismo', written: 1844);
      await read('D', 'harlem', written: 1937);
      final c = await of(2025);
      expect([for (final x in c.currents) x.tag.code], ['romantismo', 'surrealismo', 'harlem']);
      expect(c.currentCount, 3);
    });

    test('fio: o tema que mais volta, mas não um que está em tudo', () async {
      for (var i = 0; i < 6; i++) {
        await read('L$i', 'amor ${i < 3 ? 'morte' : ''} ${i < 2 ? 'mar' : ''}');
      }
      final c = await of(2025);
      expect(c.thread!.tag.code, 'morte');
      expect([for (final x in c.alongside) x.tag.code], containsAll(['amor', 'mar']));
    });

    test('conversa: distantes no tempo e no espaço, sobre a mesma coisa; do mesmo autor não vale', () async {
      final a = await read('Velho', 'fome morte', country: 'FR', written: 1759);
      await read('Vizinho', 'fome', country: 'FR', written: 1760);
      final b = await read('Novo', 'fome', country: 'BR', written: 1960);
      await read('Outro', 'amor', country: 'JP', written: 1200);
      final e = (await of(2025)).encounter!;
      expect((e.a.id, e.b.id, e.years, e.about.single.code), (a, b, 201, 'fome'));

      for (final (i, x) in ['FR', 'BR', 'JP'].indexed) {
        await read('M$i', 'fome', year: 2024, author: 'Um só', country: x, written: 1700 + i * 100);
      }
      expect((await of(2024)).encounter, isNull);
    });

    test('portas: só o que nunca tinha aparecido, e só quando há um antes', () async {
      await read('N1', 'manga l_indigena morte');
      await read('N2', 'solarpunk');
      await read('N3', 'romance modernismo');
      expect((await of(2025)).doors, isEmpty, reason: 'sem leituras anteriores, tudo seria novo');
      for (var i = 0; i < 5; i++) {
        await read('V$i', 'romance modernismo', year: 2024);
      }
      final d = (await of(2025)).doors;
      // Mangá abre a porta de Quadrinhos; Solarpunk, a da Ficção especulativa. Tema não conta.
      expect({for (final x in d) x.tag.name}, {'Literatura indígena', 'Ficção especulativa'});
      expect({for (final x in d) x.book.id}, hasLength(d.length), reason: 'cada livro abre uma porta só');
    });

    test('ficha: natureza, formas e assuntos, sem dizer duas vezes a mesma coisa', () async {
      for (var i = 0; i < 4; i++) {
        await read('L$i', '${i == 0 ? 'nao_ficcao ensaio' : 'ficcao romance_historico'} l_brasileira guerra poder modernismo_brasileiro');
      }
      final k = (await of(2025)).card!;
      expect(k.fiction, .75);
      expect([for (final t in k.forms) t.name], ['Romance histórico', 'Ensaio']);
      expect([for (final t in k.movements) t.name], ['Modernismo brasileiro']);
      expect({for (final t in k.subjects) t.name}, {'Guerra', 'Poder', 'Literatura brasileira'});
    });
  });

  test('no meio da frase, só a inicial de palavra comum fica minúscula', () {
    expect([for (final t in ['Desigualdade social', 'LGBTQIA+', 'Solidão']) inText(t)], ['desigualdade social', 'LGBTQIA+', 'solidão']);
  });

  testWidgets('todo jeito de narrar cabe e é lido pelo nome, até em tela pequena com letra grande', (t) async {
    final styles = [for (final g in seedDimension(kDimStyle)!.groups) for (final x in g.tags) x.code];
    t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final s = await Screens.open(t, sample: false, size: const Size(720, 1184), ratio: 2);
    final spoken = t.ensureSemantics();
    final y = DateTime.now().year;
    // Quatro livros por ano, com cinco jeitos de narrar em cada um.
    for (var i = 0; i < styles.length; i += 5) {
      final part = styles.sublist(i, i + 5 > styles.length ? styles.length : i + 5);
      await t.runAsync(() async {
        await s.store.reload();
        final code = {for (final x in s.store.snap.allTags) if (x.code != null) x.code!: x.id};
        for (var k = 0; k < 4; k++) {
          final b = await BookRepository(s.db).insert(BookDraft(isbn13: null, title: 'Um título bastante comprido, número $i.$k', authors: ['A$k'], status: MetadataStatus.manual));
          await s.store.setStatus(b, BookStatus.done, now: DateTime(y - 1 - i ~/ 5, 1 + k, 3));
          await s.store.changeTags({b: (add: {for (final c in part) code[c]!}, remove: const <int>{})});
        }
        await s.store.reload();
      });
      if (part.length < 3) continue;
      await s.show(t, RewindPage(year: y - 1 - i ~/ 5));
      for (var k = 0; k < 30 && find.byType(VoicesScene).evaluate().isEmpty; k++) {
        await t.tapAt(const Offset(300, 60 + 200));
        await t.pump();
        await t.pump(const Duration(milliseconds: 300));
      }
      expect(find.byType(VoicesScene), findsOneWidget);
      expect(t.takeException(), isNull, reason: part.join(' '));
      // O truque da letra não chega ao leitor de tela: ele diz o nome inteiro.
      final said = [
        for (final c in part)
          if (find.bySemanticsLabel(RegExp(RegExp.escape(s.store.snap.allTags.singleWhere((x) => x.code == c).name))).evaluate().isNotEmpty) c,
      ];
      expect(said.length, greaterThanOrEqualTo(3), reason: part.join(' '));
      await s.shot(t, 'vozes_${i ~/ 5}');
    }
    spoken.dispose();
    await s.close(t);
  });
}
