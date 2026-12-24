// Países e épocas das obras: contas, linha do tempo e o mapa que se toca.
import 'dart:io';

import 'package:biblioteca/core/countries.dart';
import 'package:biblioteca/core/country_field.dart';
import 'package:biblioteca/core/world_map.dart';
import 'package:biblioteca/data/book_repository.dart';
import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/domain/origins.dart';
import 'package:biblioteca/domain/snapshot.dart';
import 'package:biblioteca/domain/stats.dart';
import 'package:biblioteca/features/books/book_list_page.dart';
import 'package:biblioteca/features/stats/charts.dart' show BarRow;
import 'package:biblioteca/features/stats/stats_origins.dart';
import 'package:biblioteca/features/stats/stats_page.dart';
import 'package:biblioteca/services/csv_service.dart';
import 'package:biblioteca/services/import/list_reader.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart' hide Table;
import 'package:flutter_test/flutter_test.dart';

import 'support/screens.dart';
import 'support/tour.dart' show onMap;

BookRow _book(int id, {String? from, int? year}) => BookRow(
    id: id, title: 'Livro $id', authors: '["A"]', originCountry: from, originalYear: year, createdAt: DateTime(2026), updatedAt: DateTime(2026),
    metadataStatus: 'manual', userEditedFields: '[]', translators: '[]', acquisition: 'owned', wishlist: false);

void main() {
  test('séculos e anos por extenso', () {
    expect([for (final y in [1, 100, 101, 1899, 1900, 1901, 2000, 2001, -1, -100, -101, -800]) centuryOf(y)],
        [1, 1, 2, 19, 19, 20, 20, 21, -1, -1, -2, -8]);
    expect(centuryLabel(19), 'Século XIX');
    expect(centuryLabel(-8), 'Século VIII a.C.');
    expect(originalYearText(-800), '800 a.C.');
  });

  test('épocas: séculos até 1799, décadas depois, sem buraco nem repetição', () {
    final o = originsOfBooks([
      for (final (i, y) in [1899, -750, 1605, 1600, 1800, 1890, 1927, 1799, 2026, -1, 1].indexed) _book(i, year: y),
      _book(99),
    ]);
    final l = eras(o.dated);
    expect([for (final e in l) (e.from, e.to, e.books.length)], [
      (-800, -701, 1), (-100, -1, 1), (1, 100, 1), (1501, 1600, 1), (1601, 1700, 1), (1701, 1800, 1),
      (1800, 1809, 1), (1890, 1899, 2), (1920, 1929, 1), (2020, 2029, 1), //
    ]);
    expect([for (final e in l) e.short], ['VIII a.C.', 'I a.C.', 'I', 'XVI', 'XVII', 'XVIII', '1800', '1890', '1920', '2020']);
    for (final e in l) {
      expect(e.books.every((b) => b.originalYear! >= e.from && b.originalYear! <= e.to), isTrue, reason: e.label);
    }
    expect(busiestEra(l)!.from, 1890);
    expect(o.withoutYear, 1);
  });

  test('ranking: do mais lido ao menos, empate pelo nome; quem não tem país fica à parte', () {
    final o = originsOfBooks([_book(1, from: 'FR'), _book(2, from: 'BR'), _book(3, from: 'BR'), _book(4, from: 'DE'), _book(5)]);
    expect([for (final c in o.countries) (c.name, c.books.length)], [('Brasil', 2), ('Alemanha', 1), ('França', 1)]);
    expect((o.withCountry, o.withoutCountry), (4, 1));
  });

  testWidgets('todo país que se pode escolher está no mapa, e nenhum ponto cai em outro país', (t) async {
    final m = (await t.runAsync(WorldMap.load))!;
    // Tuvalu não vem nos contornos que usamos.
    expect(kCountryNames.keys.where((c) => !m.countries.containsKey(c)).toList(), ['TV']);
    for (final c in ['BR', 'PT', 'JP', 'RU', 'US', 'ZA', 'AU', 'IN', 'FR', 'AR', 'CN']) {
      expect(m.countries[c]!.path.contains(m.countries[c]!.center), isTrue, reason: c);
      expect((Offset.zero & m.size).contains(m.countries[c]!.center), isTrue);
      expect(m.countries.entries.where((e) => e.key != c && e.value.path.contains(m.countries[c]!.center)), isEmpty, reason: c);
    }
    expect(m.countries['PT']!.center.dx, lessThan(m.countries['ES']!.center.dx));
    expect(m.countries['AR']!.center.dy, greaterThan(m.countries['BR']!.center.dy));
  });

  test('país escrito de vários jeitos', () {
    for (final (n, c) in [('Brasil', 'BR'), ('inglaterra', 'GB'), ('Holanda', 'NL'), ('URSS', 'RU'), ('república tcheca', 'CZ'), ('EUA', 'US'), ('Estados Unidos da América', 'US'), ('BR', 'BR')]) {
      expect(countryFromName(n), c, reason: n);
    }
    expect(countryFromName('Nárnia'), isNull);
  });

  testWidgets('tocar no país mostra os livros dele; tocar de novo volta à legenda', (t) async {
    final s = await Screens.open(t);
    await s.show(t, const StatsPage(start: StatsSection.origins));
    final br = originsOf(s.store.snap, DateRange.year(DateTime.now().year)).country('BR')!.books.length;
    await t.tapAt(onMap(t, 'BR'));
    await s.settle(t, 3);
    expect(find.text('América, $br livros lidos em ${DateTime.now().year}'), findsOneWidget);
    await t.tapAt(onMap(t, 'AU'));
    await s.settle(t, 3);
    expect(find.textContaining('Oceania, nenhum livro lido'), findsOneWidget);
    await t.tapAt(onMap(t, 'AU'));
    await s.settle(t, 3);
    expect(find.text('Toque num país para ver os livros'), findsOneWidget);
    // Portugal é pequeno na tela: o ponto dele aceita um dedo.
    await t.tapAt(onMap(t, 'PT') + const Offset(-6, 5));
    await s.settle(t, 3);
    expect(find.text('Portugal'), findsWidgets);
    await s.close(t);
  });

  testWidgets('tocar num país do ranking mostra só os livros contados', (t) async {
    final s = await Screens.open(t);
    final c = originsOf(s.store.snap, DateRange.year(DateTime.now().year)).countries.first;
    // Um livro do mesmo país que ninguém leu não entra na conta nem na lista.
    await t.runAsync(() async {
      await BookRepository(s.db)
          .insert(BookDraft(isbn13: null, title: 'Nunca aberto', authors: const ['X'], originCountry: c.code, status: MetadataStatus.manual));
      await s.store.reload();
    });
    await s.show(t, const StatsPage(start: StatsSection.origins));
    await t.scrollUntilVisible(find.text('Países mais lidos'), 300, scrollable: find.byType(Scrollable).first);
    final row = find.widgetWithText(BarRow, c.name).first;
    await t.ensureVisible(row);
    await t.pump();
    await t.tap(row);
    await s.settle(t, 5);
    final page = t.widget<BookListPage>(find.byType(BookListPage));
    expect(page.filter.apply(s.store.snap).map((b) => b.id).toSet(), {for (final b in c.books) b.id});
    await s.close(t);
  });

  testWidgets('biblioteca sem nenhuma origem: explica e leva a preencher', (t) async {
    final s = await Screens.open(t, sample: false);
    await t.runAsync(() async {
      final id = await BookRepository(s.db)
          .insert(const BookDraft(isbn13: null, title: 'Os Lusíadas', authors: ['Camões'], status: MetadataStatus.manual));
      await s.store.addPastRead(id, finishedAt: DateTime.now());
      await s.store.reload();
    });
    await s.show(t, const StatsPage(start: StatsSection.origins));
    await t.tap(find.text('Preencher os livros'));
    await s.settle(t, 6);
    await t.tap(find.text('País de origem'));
    await s.settle(t, 5);
    await t.enterText(find.widgetWithText(TextField, 'Procurar país'), 'portug');
    await s.settle(t, 2);
    await t.tap(find.text('Portugal'));
    await s.settle(t, 4);
    await t.enterText(find.widgetWithText(TextField, 'Escrito em'), '1572');
    // Sai antes do tempo de guardar: não pode perder o que foi digitado.
    await t.tap(find.text('Acervo'));
    await t.pump(const Duration(milliseconds: 400));
    await s.settle(t, 10);
    await t.tap(find.text('Origens'));
    await s.settle(t, 4);
    final b = s.store.snap.books.single;
    expect((b.originCountry, b.originalYear), ('PT', 1572));
    expect(find.byType(BookTimeline), findsOneWidget);
    await s.close(t);
  });

  // Três de Machado, um deles completo e o único lido no ano: a relação não pode
  // depender do período escolhido em cima (era por isso que ela sumia).
  Future<(Screens, Map<String, int>)> machado(WidgetTester t) async {
    final s = await Screens.open(t, sample: false);
    final ids = <String, int>{};
    await t.runAsync(() async {
      Future<void> add(String title, String author, {String? from, int? year}) async => ids[title] = await BookRepository(s.db).insert(BookDraft(
          isbn13: null, title: title, authors: [author], originCountry: from, originalYear: year, status: MetadataStatus.manual));
      await add('Dom Casmurro', 'Machado de Assis', from: 'BR', year: 1899);
      await add('Quincas Borba', 'Machado de Assis');
      await add('Esaú e Jacó', 'Machado de Assis');
      await add('Helena', 'Machado de Assis', from: 'BR');
      await add('Le Rouge et le Noir', 'Stendhal', year: 1830);
      await add('Memorial de Aires', 'Machado de Assis');
      await s.store.setStatus(ids['Memorial de Aires']!, BookStatus.wishlist);
      await s.store.addPastRead(ids['Dom Casmurro']!, finishedAt: DateTime.now());
      await s.store.reload();
    });
    await s.show(t, const StatsPage(start: StatsSection.origins));
    return (s, ids);
  }

  Finder row(String title) => find.ancestor(of: find.text(title), matching: find.byType(DecoratedBox)).first;
  Finder inRow(String title, Finder f) => find.descendant(of: row(title), matching: f);

  testWidgets('relação: todos os livros sem país OU sem ano, com o ano escolhido já completo', (t) async {
    final (s, ids) = await machado(t);
    expect(find.text('Completar 5 livros sem país ou ano'), findsOneWidget);
    await t.tap(find.text('Completar 5 livros sem país ou ano'));
    await s.settle(t, 6);
    expect(find.text('0 de 5 completos'), findsOneWidget);
    expect(find.text('Dom Casmurro'), findsNothing, reason: 'já tem os dois');
    expect([for (final b in withoutOrigin(s.store.snap)) b.title], ['Esaú e Jacó', 'Helena', 'Quincas Borba', 'Le Rouge et le Noir', 'Memorial de Aires']);

    // Um atrás do outro, sem sair dali: o país do autor num toque, o ano no campo.
    Future<void> see(String title) async {
      await t.ensureVisible(find.text(title));
      await s.settle(t, 3);
    }

    await see('Esaú e Jacó');
    await t.tap(inRow('Esaú e Jacó', find.text('Brasil, como outro livro de Machado de Assis')));
    await s.settle(t, 3);
    await t.enterText(inRow('Esaú e Jacó', find.byType(TextField)), '1904');
    await see('Helena');
    await t.enterText(inRow('Helena', find.byType(TextField)), '1876');
    await see('Le Rouge et le Noir');
    expect(inRow('Le Rouge et le Noir', find.byType(ActionChip)), findsNothing, reason: 'autor sem país conhecido');
    await t.tap(inRow('Le Rouge et le Noir', find.text('País de origem')));
    await s.settle(t, 5);
    await t.enterText(find.widgetWithText(TextField, 'Procurar país'), 'franc');
    await s.settle(t, 2);
    await t.tap(find.text('França'));
    await s.settle(t, 5);
    await t.pump(const Duration(seconds: 1));
    await s.settle(t, 5);
    (String?, int?) of(String title) => switch (s.store.snap.book(ids[title]!)!) { final b => (b.originCountry, b.originalYear) };
    expect([for (final x in ['Esaú e Jacó', 'Helena', 'Le Rouge et le Noir']) of(x)], [('BR', 1904), ('BR', 1876), ('FR', 1830)]);
    expect(of('Quincas Borba'), (null, null), reason: 'só o que foi preenchido');
    expect(of('Dom Casmurro'), ('BR', 1899));
    // Continuam na lista até a próxima visita: nada sai de baixo do dedo.
    expect(find.text('3 de 5 completos', skipOffstage: false), findsOneWidget);
    await t.tap(find.text('Acervo'));
    await s.settle(t, 3);
    await t.tap(find.text('Origens'));
    await s.settle(t, 3);
    expect(find.text('Completar 2 livros sem país ou ano'), findsOneWidget);
    await s.close(t);
  });

  testWidgets('país do autor em todos os livros dele de uma vez, e desfazer guarda o ano digitado', (t) async {
    final (s, ids) = await machado(t);
    await t.tap(find.text('Completar 5 livros sem país ou ano'));
    await s.settle(t, 6);
    await t.tap(find.text('Usar o país já informado do autor em 3 livros'));
    await s.settle(t, 8);
    final machados = ['Quincas Borba', 'Esaú e Jacó', 'Memorial de Aires'];
    expect({for (final x in machados) s.store.snap.book(ids[x]!)!.originCountry}, {'BR'});
    expect(s.store.snap.book(ids['Le Rouge et le Noir']!)!.originCountry, isNull);
    await t.ensureVisible(find.text('Esaú e Jacó'));
    await s.settle(t, 2);
    await t.enterText(inRow('Esaú e Jacó', find.byType(TextField)), '1904');
    await t.tap(find.text('Desfazer'));
    await s.settle(t, 8);
    expect({for (final x in machados) s.store.snap.book(ids[x]!)!.originCountry}, {null});
    expect(s.store.snap.book(ids['Esaú e Jacó']!)!.originalYear, 1904);
    await s.close(t);
  });

  test('autor com livros de dois países: ninguém decide pela pessoa', () {
    expect(sureCountry({'A': {'BR'}}, ['A']), 'BR');
    expect(sureCountry({'A': {'BR', 'PT'}}, ['A']), isNull);
    expect(sureCountry({'B': {'FR'}}, ['A', 'B']), 'FR');
    expect(sureCountry({}, ['A']), isNull);
  });

  testWidgets('as contas de cima crescem sem tirar o campo de baixo do dedo', (t) async {
    final s = await Screens.open(t);
    await t.runAsync(() async {
      for (final b in s.store.snap.books) {
        if (s.store.snap.readsOf(b.id).isNotEmpty) await s.store.updateBook(b.id, const BooksCompanion(originCountry: Value(null), originalYear: Value(null)));
      }
      await s.store.reload();
    });
    await s.show(t, const StatsPage(start: StatsSection.origins));
    await t.tap(find.text('Preencher os livros'));
    await s.settle(t, 6);
    final title = withoutOrigin(s.store.snap).first.title;
    final field = inRow(title, find.byType(TextField));
    await t.tap(field);
    await s.settle(t, 2);
    final before = t.getTopLeft(field);
    // O primeiro ano faz nascer a linha do tempo inteira ali em cima.
    await t.enterText(field, '1899');
    await t.pump(const Duration(seconds: 1));
    await s.settle(t, 6);
    expect(find.byType(BookTimeline, skipOffstage: false), findsOneWidget);
    expect((t.getTopLeft(field) - before).distance, lessThan(1));
    await s.close(t);
  });

  testWidgets('antes de Cristo, na ficha', (t) async {
    final s = await Screens.open(t);
    final c = OriginChoice();
    await s.show(t, Scaffold(body: OriginFields(choice: c)));
    await t.enterText(find.widgetWithText(TextField, 'Escrito em'), '750');
    expect(c.year, 750);
    await t.tap(find.text('d.C.'));
    await t.pump();
    expect(c.year, -750);
    await s.close(t);
  });

  testWidgets('planilha: país, ano da obra e "terminei em 2019" vão e voltam', (t) async {
    final s = await Screens.open(t, sample: false);
    await t.runAsync(() async {
      final id = await BookRepository(s.db).insert(const BookDraft(
          isbn13: null, title: 'Odisseia', authors: ['Homero'], originCountry: 'GR', originalYear: -750, status: MetadataStatus.manual));
      await s.store.addPastRead(id, finishedAt: DateTime(2019, 12, 31, 12), yearOnly: true);
      await s.store.reload();
    });
    final csv = CsvService.export(s.store.snap);
    expect(csv, contains('Grécia'));
    expect(csv, contains('750 a.C.'));
    expect(csv, isNot(contains('2019-12-31')), reason: 'o dia guardado é só para ordenar');
    final back = readList(csv).books.single;
    expect((back.originCountry, back.originalYear), ('GR', -750));
    final r = back.reads.single;
    expect((r.status, r.end?.year, r.yearOnly), ('done', 2019, true));
    await s.close(t);
  });

  test('todo país da lista tem a sua bandeira no app', () {
    for (final c in kCountryNames.keys) {
      expect(File('assets/flags/${c.toLowerCase()}.webp').existsSync(), isTrue, reason: countryName(c));
    }
  });
}
