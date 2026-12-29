// Os documentos em PDF: o conteúdo (puro) e as folhas (com a biblioteca de exemplo).
import 'dart:convert';
import 'dart:io';

import 'package:biblioteca/core/prefs.dart';
import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/data/book_repository.dart';
import 'package:biblioteca/domain/goals.dart';
import 'package:biblioteca/domain/report.dart';
import 'package:biblioteca/domain/snapshot.dart';
import 'package:biblioteca/features/settings/report_sheet.dart';
import 'package:biblioteca/services/report_pdf.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'domain_rules_test.dart' show book, read;
import 'support/screens.dart';

/// Confere a estrutura: cada objeto está onde a tabela diz, e quantas folhas há.
int _pages(List<int> pdf) {
  final t = latin1.decode(pdf);
  expect(t, startsWith('%PDF-1.5'));
  expect(t.trimRight(), endsWith('%%EOF'));
  final xref = int.parse(RegExp(r'startxref\n(\d+)').firstMatch(t)![1]!);
  final rows = t.substring(xref).split('\n').skip(3).takeWhile((l) => l.endsWith('n ')).toList();
  for (final (i, r) in rows.indexed) {
    expect(t.startsWith('${i + 1} 0 obj', int.parse(r.substring(0, 10))), isTrue, reason: 'objeto ${i + 1}');
  }
  return RegExp(r'/Type /Page /').allMatches(t).length;
}

void main() {
  testWidgets('a meta, o catálogo e o relatório viram folhas', (t) async {
    final s = await Screens.open(t);
    await s.show(t, const SizedBox());
    final now = DateTime.now();
    await t.runAsync(() async {
      // título noutra escrita, título enorme e livro sem nada além do nome
      final repo = BookRepository(s.db);
      for (final (title, author, lang) in [('雪国', '川端康成', 'ja'), ('Um título muito comprido, desses que não cabem numa linha nem em duas, com subtítulo e tudo o mais que o editor quis pôr na capa', 'Autora de Nome Bastante Longo dos Santos e Albuquerque', 'pt'), ('Só o nome', '', null)]) {
        await repo.insert(BookDraft(isbn13: null, title: title, authors: [if (author.isNotEmpty) author], languageCode: lang, status: MetadataStatus.manual));
      }
      await s.store.reload();
      final snap = s.store.snap;
      final goal = s.store.yearGoal(now.year)!;
      final made = {
        'meta': goalReport(snap, goal, now, reader: 'Ana'),
        'catalogo': catalogReport(snap),
        'leituras': yearReport(snap, now.year),
        'proxima': goalReport(snap, YearGoal(year: now.year + 1, books: 5, motto: 'Ler devagar'), now),
      };
      if (visual) {
        final all = [for (final b in snap.books) b.id].take(55).toList();
        final g = YearGoal(year: now.year + 1, books: all.length, bookIds: all, langs: const {'en': 6, 'de': 8});
        made['cheia'] = goalReport(snap, g, now, reader: 'Ana');
        made['cheia_lista'] = made['cheia']!.only(numbers: false);
      }
      // Séculos distantes, muitos livros num ano só, e nenhum país.
      made['tempo'] = Report(title: 'Meta de leitura', big: '1', file: 'x.pdf', written: [-800, -750, -20, 30, 1605, for (var i = 0; i < 90; i++) 1999, 2020], undated: 1, sections: const []);
      made['tempo2'] = Report(title: 'Meta de leitura', big: '2', file: 'x.pdf', written: [for (var c = -8; c < 21; c++) if (c != 0) c * 100 - 50], sections: const []);
      for (final e in made.entries) {
        final pdf = await reportPdf(e.value);
        final n = _pages(pdf);
        expect(n, e.key == 'proxima' || e.key.startsWith('tempo') ? 1 : greaterThan(0));
        expect(pdf.length, lessThan(1500000));
        if (visual) File('${Platform.environment['VISUAL_DIR'] ?? 'build/telas'}/${e.key}.pdf').writeAsBytesSync(pdf);
      }
      final c = made['catalogo']!;
      expect(c.sections.expand((x) => x.books).length, snap.books.where((b) => snap.readsOf(b.id).isNotEmpty || c.sections.any((x) => x.books.any((r) => r.title == b.title))).length);
      expect(c.sections.last.title, 'Sem autor');
      expect(made['proxima']!.sections.single.title, 'Faltam escolher 5 livros');
    });
    await s.close(t);
  });

  test('os idiomas da meta são os dos exemplares: a obra alemã lida em português conta em português', () {
    BookRow b(int id, {String? lang, String? of, String? from, int? year, String author = 'A'}) =>
        book(id, 'L$id').copyWith(languageCode: Value(lang), originalLanguage: Value(of), originCountry: Value(from), originalYear: Value(year), authors: '["$author $id"]');
    final books = [
      b(1, lang: 'de', of: 'de', from: 'DE', year: 1901),
      b(2, lang: 'de', of: 'de', from: 'AT', year: 1910),
      b(3, lang: 'pt', of: 'de', from: 'DE', year: 1774),
      b(4, lang: 'pt', from: 'DE'),
      b(5, lang: 'pt', of: 'pt', from: 'BR', year: 1890),
      b(6, from: 'JP'),
      b(7, lang: 'pt', of: 'pt', from: 'BR', year: 2001),
    ];
    final s = Snapshot(books: books, reads: [read(1, 7, 'done', DateTime(2025, 3), to: DateTime(2025, 3, 9), page: 100)]);
    final r = goalReport(s, YearGoal(year: 2027, books: 6, bookIds: const [1, 2, 3, 4, 5, 6], langs: const {'de': 3}), DateTime(2026, 12, 29));
    ReportGroup g(String t) => r.groups.firstWhere((x) => x.title == t);
    expect(g('Idiomas em que vão ser lidos').rows, [('Português', 3), ('Alemão', 2), ('Sem idioma na ficha', 1)]);
    expect(g('Idiomas em que vão ser lidos').note, 'A meta pede 3 em alemão.');
    expect(g('Traduções').rows, [('Do alemão', 1)], reason: 'o livro alemão sem idioma original não vira tradução por palpite');
    expect(r.groups.where((x) => x.title.contains('riginais')), isEmpty);
    expect(r.written, [1901, 1910, 1774, 1890]);
    expect(r.undated, 2);
    expect(r.map!.counts, {'DE': 3, 'BR': 1, 'AT': 1, 'JP': 1});
    expect(r.map!.fresh, {'DE', 'AT', 'JP'});
    expect(r.summary.first, startsWith('6 livros de 6 autores e 4 países'));

    final list = r.only(numbers: false);
    expect(list.written, r.written);
    expect((list.places, list.works.length), (null, 0));
    expect(r.only(map: false).places!.fresh, {'DE', 'AT', 'JP'}, reason: 'os países novos também estão no retrato');
    expect([for (final w in r.works) w.year], [1774, 1890, 1901, 1910]);
    expect(r.sections.first.books[2].details, 'Alemanha, 1774, português');
    expect(r.only(map: false).written, isEmpty);
    expect((list.map != null, list.summary.isEmpty, list.groups.isEmpty, list.sections.length), (true, true, true, r.sections.length));
    expect(r.only(map: false, books: false).sections, isEmpty);
  });

  test('o mesmo autor com e sem acento é um só no documento', () {
    BookRow b(int id, String author) => book(id, 'L$id').copyWith(authors: '["$author"]');
    final books = [b(1, 'Zoé Lima'), b(2, 'Zoe Lima'), b(3, 'Outra Pessoa')];
    final r = catalogReport(Snapshot(books: [for (final x in books) x.copyWith(acquisition: 'owned')], reads: const []));
    expect(r.summary.first, startsWith('3 livros de 2 autores'));
    expect(r.groups.firstWhere((x) => x.title == 'Autores com mais de um livro').rows, [('Zoé Lima', 2)]);
  });

  testWidgets('antes de gerar, escolhe-se o que vai; nada marcado não gera folha vazia', (t) async {
    final s = await Screens.open(t);
    final now = DateTime.now();
    final r = goalReport(s.store.snap, s.store.yearGoal(now.year)!, now);
    await s.show(t, Builder(builder: (c) => TextButton(onPressed: () => sendReport(c, r), child: const Text('abrir'))));
    await t.tap(find.text('abrir'));
    await s.settle(t, 5);
    bool on(String x) => t.widget<CheckboxListTile>(find.widgetWithText(CheckboxListTile, x)).value!;
    for (final x in ['Mapa e linha do tempo', 'Lista dos livros', 'Retrato em números']) {
      expect(on(x), isTrue);
      await t.tap(find.text(x));
      await s.settle(t, 2);
      expect(on(x), isFalse);
    }
    expect(t.widget<ButtonStyleButton>(find.ancestor(of: find.text('Enviar'), matching: find.bySubtype<ButtonStyleButton>())).onPressed, isNull);
    await t.tap(find.text('Mapa e linha do tempo'));
    await s.settle(t, 2);
    expect(t.widget<ButtonStyleButton>(find.ancestor(of: find.text('Enviar'), matching: find.bySubtype<ButtonStyleButton>())).onPressed, isNotNull);
    expect(t.takeException(), isNull);
    await s.close(t);
  });
}
