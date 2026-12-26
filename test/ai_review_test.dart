// Rever com uma IA o que já está preenchido: tags, países e anos, por ano de leitura.
import 'dart:convert';

import 'package:biblioteca/core/prefs.dart';
import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/domain/class_answer.dart';
import 'package:biblioteca/domain/favorites.dart';
import 'package:biblioteca/domain/origin_answer.dart';
import 'package:biblioteca/features/classes/ai_classes_page.dart';
import 'package:biblioteca/features/settings/ai_review.dart';
import 'package:biblioteca/features/stats/ai_origins_page.dart';
import 'package:biblioteca/features/stats/stats_page.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/screens.dart';

void main() {
  late String clip;
  Future<Screens> open(WidgetTester t) async {
    final s = await Screens.open(t);
    clip = '';
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
      if (c.method == 'Clipboard.setData') clip = (c.arguments as Map)['text'] as String;
      return c.method == 'Clipboard.getData' ? {'text': clip} : null;
    });
    addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    return s;
  }

  Future<void> tap(WidgetTester t, Screens s, Finder f) async {
    await t.ensureVisible(f);
    await s.settle(t, 2);
    await t.tap(f);
    await s.settle(t, 6);
  }

  /// Aprova e espera a cópia de segurança, que é de verdade.
  Future<void> approve(WidgetTester t, Screens s, Finder f, Finder done) async {
    await tap(t, s, f);
    for (var i = 0; i < 60 && done.evaluate().isEmpty; i++) {
      await s.settle(t, 2);
    }
    expect(done, findsOneWidget);
    expect([for (final b in await t.runAsync(s.autoBackup.list) ?? const []) b.file.path.split('/').last], contains(startsWith('antes-de-rever')));
  }

  testWidgets('a revisão só aparece com as opções de desenvolvedor, nas duas guias', (t) async {
    final s = await open(t);
    for (final on in [false, true]) {
      await t.runAsync(() => s.store.setDevMode(on));
      await s.show(t, StatsPage(key: ValueKey('temas $on'), start: StatsSection.themes));
      expect(find.text('Rever as tags com uma IA'), on ? findsOneWidget : findsNothing);
      await s.show(t, StatsPage(key: ValueKey('origens $on'), start: StatsSection.origins));
      expect(find.text('Rever países e anos com uma IA'), on ? findsOneWidget : findsNothing);
    }
    await s.close(t);
  });

  testWidgets('tags de um ano: pedido sem as de hoje, troca de uma vez, cópia antes e desfazer', (t) async {
    final s = await open(t);
    final year = yearsWithBooks(s.store.snap).first;
    final books = booksToReview(s.store.snap, year);
    final b = books.first;
    Set<String> now() => {for (final x in s.store.snap.classesOf(b.id)) x.name};
    int tag(String n) => s.store.snap.classes.firstWhere((x) => x.name == n).id;
    await t.runAsync(() async {
      final had = {for (final x in s.store.snap.classesOf(b.id)) x.id};
      final add = {tag('Romance'), tag('Espiritualidade')};
      await s.store.changeTags({b.id: (add: add, remove: had.difference(add))});
      await s.store.reload();
    });
    await s.show(t, AiClassesPage.review(year: year));
    await tap(t, s, find.text('Copiar o texto'));
    final asked = (jsonDecode(clip.substring(clip.indexOf('{"livros": ['))) as Map)['livros'] as List;
    expect({for (final x in asked) x['id']}, {for (final x in books.take(kClassBooksPerRequest)) x.id}, reason: 'só os do ano, classificados ou não');
    expect(asked.any((x) => (x as Map).containsKey('atuais')), isFalse);

    clip = jsonEncode({
      'livros': [{'id': b.id, 'titulo': b.title, 'classificacoes': ['Romance', 'Existência'], 'confianca': 'alta'}],
    });
    await tap(t, s, find.text('Colar a resposta copiada'));
    expect(find.text('Continuam: Romance'), findsOneWidget);
    await tap(t, s, find.text('Tirar a que a IA deixou de fora'));
    expect(find.text('Manter o que a IA deixou de fora'), findsOneWidget);
    await approve(t, s, find.text('Classificar 1 livro'), find.text('Desfazer'));
    expect(now(), {'Romance', 'Existência'});
    await tap(t, s, find.text('Desfazer'));
    await t.runAsync(s.store.reload);
    expect(now(), {'Romance', 'Espiritualidade'});
    await t.pump(const Duration(seconds: 8));
    await s.close(t);
  });

  testWidgets('sem tocar em nada, o que a IA deixou de fora fica', (t) async {
    final s = await open(t);
    final b = booksToReview(s.store.snap, yearsWithBooks(s.store.snap).first).first;
    int tag(String n) => s.store.snap.classes.firstWhere((x) => x.name == n).id;
    await t.runAsync(() async {
      await s.store.changeTags({b.id: (add: {tag('Espiritualidade')}, remove: {tag('Existência')})});
      await s.store.reload();
    });
    await s.show(t, const AiClassesPage.review());
    clip = '{"id": ${b.id}, "titulo": ${jsonEncode(b.title)}, "classificacoes": ["Existência"]}';
    await tap(t, s, find.text('Colar a resposta copiada'));
    await approve(t, s, find.text('Classificar 1 livro'), find.text('Desfazer'));
    expect({for (final x in s.store.snap.classesOf(b.id)) x.name}, containsAll(['Espiritualidade', 'Existência']));
    await t.pump(const Duration(seconds: 8));
    await s.close(t);
  });

  testWidgets('país e ano já preenchidos: aparece o de hoje, só muda o marcado, e desfaz', (t) async {
    final s = await open(t);
    final year = yearsWithBooks(s.store.snap).first;
    final l = booksToReview(s.store.snap, year).take(3).toList();
    (String?, int?) now(int i) => (s.store.snap.book(l[i].id)!.originCountry, s.store.snap.book(l[i].id)!.originalYear);
    await t.runAsync(() async {
      for (final (i, b) in l.indexed) {
        await s.store.updateBook(b.id, BooksCompanion(originCountry: const Value('PT'), originalYear: Value(1900 + i), publishedYear: const Value(null)));
      }
      await s.store.reload();
    });
    await s.show(t, AiOriginsPage.review(year: year));
    await tap(t, s, find.text('Copiar o texto'));
    final asked = (jsonDecode(clip.substring(clip.indexOf('{"livros": ['))) as Map)['livros'] as List;
    expect([for (final x in asked) if (x['pais'] != null || x['ano'] != null) x], isEmpty, reason: 'a IA responde sem ver o que há');
    // O primeiro muda, o segundo é igual, o terceiro veio sem resposta.
    clip = jsonEncode([
      {'id': l[0].id, 'titulo': l[0].title, 'pais': 'BR', 'ano': 1900, 'confianca': 'alta'},
      {'id': l[1].id, 'titulo': l[1].title, 'pais': 'PT', 'ano': 1901, 'confianca': 'alta'},
      {'id': l[2].id, 'titulo': l[2].title, 'pais': null, 'ano': null},
    ]);
    final a = readOriginAnswer(s.store.snap, clip, review: true);
    expect((a.found.single.country, a.found.single.year, a.complete, a.blank), ('BR', null, 1, 1));
    expect(readOriginAnswer(s.store.snap, clip).found, isEmpty, reason: 'fora da revisão, o preenchido não entra em conta');
    await tap(t, s, find.text('Colar a resposta copiada'));
    expect(find.text('Hoje: Portugal, 1900'), findsOneWidget);
    expect(t.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value, isFalse);
    await tap(t, s, find.text('Marcar todos'));
    await approve(t, s, find.text('Gravar em 1 livro'), find.text('Desfazer'));
    expect([now(0), now(1), now(2)], [('BR', 1900), ('PT', 1901), ('PT', 1902)]);
    await tap(t, s, find.text('Desfazer'));
    await t.runAsync(s.store.reload);
    expect(now(0), ('PT', 1900));
    await t.pump(const Duration(seconds: 8));
    await s.close(t);
  });
}
