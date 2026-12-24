// Os documentos em PDF: o conteúdo (puro) e as folhas (com a biblioteca de exemplo).
import 'dart:convert';
import 'dart:io';

import 'package:biblioteca/core/prefs.dart';
import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/data/book_repository.dart';
import 'package:biblioteca/domain/goals.dart';
import 'package:biblioteca/domain/report.dart';
import 'package:biblioteca/services/report_pdf.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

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
      for (final e in made.entries) {
        final pdf = await reportPdf(e.value);
        final n = _pages(pdf);
        expect(n, e.key == 'proxima' ? 1 : greaterThan(0));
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
}
