// Exportar: a lista vai para outro app ou fica em Downloads, e a tela diz o que
// aconteceu.
import 'dart:convert';
import 'dart:io';

import 'package:biblioteca/core/widgets.dart' show SoftCard;
import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/data/library_store.dart';
import 'package:biblioteca/domain/days.dart';
import 'package:biblioteca/domain/snapshot.dart';
import 'package:biblioteca/features/settings/backup_page.dart';
import 'package:biblioteca/features/settings/export_page.dart';
import 'package:biblioteca/services/csv_service.dart';
import 'package:biblioteca/services/import/incoming.dart';
import 'package:biblioteca/services/import/list_reader.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart' show Scrollable;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/sample_library.dart';
import 'support/screens.dart';

void main() {
  late Directory temp;
  final copied = <String, List<int>>{};
  final shared = <String>[];
  var storage = true;

  setUp(() {
    temp = Directory.systemTemp.createTempSync('bib_export');
    copied.clear();
    shared.clear();
    storage = true;
    final m = TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
    m.setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), (_) async => temp.path);
    m.setMockMethodCallHandler(const MethodChannel('dev.fluttercommunity.plus/share'), (c) async {
      shared.addAll(((c.arguments as Map)['paths'] as List).cast<String>());
      return 'app.de.destino';
    });
    m.setMockMethodCallHandler(const MethodChannel('br.app.biblioteca/device'), (c) async {
      switch (c.method) {
        case 'askStorage':
          return storage;
        case 'copyToDownloads':
          final a = c.arguments as Map;
          copied[a['name'] as String] = File(a['path'] as String).readAsBytesSync();
          return true;
      }
      return null;
    });
  });
  tearDown(() => temp.deleteSync(recursive: true));

  /// O botão [label] do cartão [title], trazido para a tela.
  Future<Finder> button(WidgetTester t, String title, String label) async {
    final list = find.byType(Scrollable).first;
    await t.scrollUntilVisible(find.text(title), 200, scrollable: list);
    await t.drag(list, const Offset(0, -160));
    await t.pump(const Duration(milliseconds: 400));
    return find.descendant(of: find.ancestor(of: find.text(title), matching: find.byType(SoftCard)), matching: find.text(label));
  }

  Future<void> tapAndWait(WidgetTester t, Screens s, Finder f) async {
    await t.runAsync(() async {
      await t.tap(f);
      await Future<void>.delayed(const Duration(milliseconds: 250));
    });
    await s.settle(t, 3);
  }

  test('a planilha é para gente ler, e volta inteira', () async {
    final db = AppDatabase(NativeDatabase.memory());
    final store = LibraryStore(db);
    await fillSampleLibrary(db, store);
    // Uma releitura, um preço e um título que a planilha tentaria calcular.
    final one = store.snap.books.firstWhere((b) => store.snap.statusOf(b) == BookStatus.done);
    await store.updateBook(one.id, BooksCompanion(
        title: const Value('=1+1; "aspas"'), rating: const Value(4.5), price: const Value(39.9), edition: const Value('2ª; revista'), translators: const Value('["Lia Wyler"]'),
        acquiredAt: Value(DateTime(2025, 3, 9)), seriesName: const Value('Saga'), seriesIndex: const Value(1.5)));
    await db.into(db.reads).insert(ReadsCompanion.insert(bookId: one.id, status: 'done', startedAt: kUnknownDate, finishedAt: Value(kUnknownDate)));
    await store.reload();
    final s = store.snap;
    final csv = CsvService.export(s);

    final row = CsvService.parse(csv).firstWhere((r) => r.first.contains('1+1'));
    String cell(String name) => row[CsvService.header.indexOf(name)];
    expect(cell('Título'), startsWith("'="), reason: 'a planilha não executa');
    expect((cell('Situação'), cell('Nota'), cell('Preço'), cell('Comprado em'), cell('Volume'), cell('Vezes lido')),
        ('Lido', '4,5', '39,90', '2025-03-09', '1,5', '2'));
    expect(cell('Idioma'), isNot(hasLength(2)), reason: 'o nome, não o código');

    final back = readList(csv);
    expect(back.source, IncomingSource.biblioteca);
    expect(back.books, hasLength(s.books.length));
    for (final (i, b) in s.books.indexed) {
      final x = back.books[i], r = s.latestRead(b.id);
      expect([x.title, x.subtitle, x.isbn13, x.language, x.originalLanguage, x.pages, x.publisher, x.edition, x.year, x.format, x.rating, x.series, x.volume],
          [b.title, b.subtitle, b.isbn13, b.languageCode, b.originalLanguage, b.pageCount, b.publisher, b.edition, b.publishedYear, b.format, b.rating, b.seriesName, b.seriesIndex]);
      expect((x.authors.join('|'), x.translators.join('|')), (s.authorsOf(b).join('|'), s.translatorsOf(b).join('|')));
      expect(x.wished, s.statusOf(b) == BookStatus.wishlist, reason: b.title);
      expect(x.reads.where((r) => r.status == 'done').length, s.readsOf(b.id).where((r) => r.status == 'done').length, reason: b.title);
      if (x.reads.isNotEmpty) {
        expect((x.reads.last.status, x.reads.last.page), (r!.status, r.currentPage), reason: b.title);
        if (r.finishedAt case final end? when isKnownDate(end)) expect(daysBetween(x.reads.last.end!, end), 0);
      }
      expect(x.tags, unorderedEquals(s.tagNamesOf(b.id)));
      expect(x.collections.length, s.collectionIdsOf(b.id).length);
    }
    store.dispose();
    await db.close();
  });

  testWidgets('guardar em Downloads leva a planilha inteira, com a data no nome', (t) async {
    final s = await Screens.open(t);
    await s.show(t, const ExportPage());
    await tapAndWait(t, s, await button(t, 'Lista de livros', 'Guardar em Downloads'));
    final MapEntry(key: name, value: bytes) = copied.entries.single;
    expect(name, matches(RegExp(r'^biblio-livros-\d{4}-\d\d-\d\d\.csv$')));
    expect(bytes.take(3), [0xEF, 0xBB, 0xBF], reason: 'sem isto o Excel erra os acentos');
    expect(utf8.decode(bytes).trim().split('\n'), hasLength(greaterThan(s.store.snap.books.length)));
    expect(find.text('Está na pasta Downloads/Biblioteca.'), findsOneWidget);
    await t.pump(const Duration(seconds: 8));
    await s.close(t);
  });

  testWidgets('o catálogo e o relatório saem em PDF', (t) async {
    final s = await Screens.open(t);
    await s.show(t, const ExportPage());
    for (final (i, card) in ['Catálogo em PDF', 'Relatório de leitura em PDF'].indexed) {
      await tapAndWait(t, s, await button(t, card, 'Guardar em Downloads'));
      for (var k = 0; k < 200 && copied.length <= i; k++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      }
      await t.pump(const Duration(seconds: 8));
    }
    expect(copied.keys, ['biblio-catalogo.pdf', matches(RegExp(r'^biblio-leituras-\d{4}\.pdf$'))]);
    expect([for (final b in copied.values) latin1.decode(b.take(5).toList())], ['%PDF-', '%PDF-']);
    await s.close(t);
  });

  testWidgets('sem acesso aos arquivos: explica e aponta o outro caminho', (t) async {
    storage = false;
    final s = await Screens.open(t);
    await s.show(t, const ExportPage());
    await tapAndWait(t, s, await button(t, 'Anotações e diário', 'Guardar em Downloads'));
    expect(copied, isEmpty);
    expect(find.textContaining('Toque em Enviar'), findsOneWidget);
    await t.pump(const Duration(seconds: 8));
    await tapAndWait(t, s, await button(t, 'Anotações e diário', 'Enviar'));
    expect(shared.single, matches(RegExp(r'/biblio-notas-\d{4}-\d\d-\d\d\.txt$')));
    await s.close(t);
  });

  testWidgets('biblioteca vazia: nada para exportar, e a cópia de segurança continua à mão', (t) async {
    final s = await Screens.open(t, sample: false);
    await s.show(t, const ExportPage());
    expect(find.text('Guardar em Downloads'), findsNothing);
    await t.scrollUntilVisible(find.text('Abrir a cópia de segurança'), 200, scrollable: find.byType(Scrollable).first);
    await t.tap(find.text('Abrir a cópia de segurança'));
    await s.settle(t, 5);
    expect(find.byType(BackupPage), findsOneWidget);
    await s.close(t);
  });
}
