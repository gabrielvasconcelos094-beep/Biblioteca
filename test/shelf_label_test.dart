// Etiquetas das prateleiras: o que o QR diz, como a folha se divide e se o PDF
// é um PDF de verdade.
import 'dart:convert';
import 'dart:io';

import 'package:biblioteca/core/pdf.dart';
import 'package:biblioteca/domain/shelf_label.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('só reconhece QR feito por este app', () {
    expect(shelfCodeIn(shelfLabelData('SA-A1')), 'SA-A1');
    expect(shelfCodeIn(' BIBLIOTECA:LF-B2 '), 'LF-B2');
    for (final other in ['https://editora.example/livro', 'BIBLIOTECA:', 'SA-A1', '']) {
      expect(shelfCodeIn(other), isNull, reason: other);
    }
  });

  test('o QR usa o menor quadro que cabe e não deixa módulo de fora', () {
    expect(qrModules(shelfLabelData('SA-A1')), hasLength(21));
    expect(qrModules(shelfLabelData('ESCRITORIO-PRATELEIRA12')).length, greaterThan(21));
    final m = qrModules(shelfLabelData('SA-A1'));
    final dark = m.expand((r) => r).where((x) => x).length;
    final bars = qrBars(shelfLabelData('SA-A1'), 0, 0, 21);
    expect(bars.fold<double>(0, (a, b) => a + b.$3 * b.$4), closeTo(dark, .001));
    expect(bars.every((b) => b.$1 >= 0 && b.$1 + b.$3 <= 21.001 && b.$2 + b.$4 <= 21.001), isTrue);
  });

  test('etiquetas cabem na folha e se dividem em páginas', () {
    for (final z in LabelSize.values) {
      final (x, y) = z.at(z.perPage - 1);
      expect(x + z.width, lessThanOrEqualTo(210 - LabelSize.margin + .001), reason: z.name);
      expect(y + z.height, lessThanOrEqualTo(297 - LabelSize.margin + .001), reason: z.name);
    }
    final labels = [for (var i = 0; i < 50; i++) (code: 'SA-$i', bookcase: 'Sala', shelf: '$i')];
    expect([for (final p in labelPages(LabelSize.edge, labels)) p.length], [45, 5]);
    expect(labelPages(LabelSize.card, labels), hasLength(5));
  });

  test('largura do texto: acentos contam como a letra, e o corte cabe', () {
    expect(pdfWidth('Não', 10), pdfWidth('Nao', 10));
    expect(pdfWidth('MMMM', 10, bold: true), closeTo(4 * .833 * 10 / 72 * 25.4, .001));
    final cut = pdfClip('Escritório do andar de cima', 20, 10);
    expect(cut, endsWith('…'));
    expect(pdfWidth(cut, 10), lessThanOrEqualTo(20));
    expect(pdfFit('SA-A1', 1000, 25, bold: true), 25);
    expect(winAnsi('ção “x” 漢'), [0xE7, 0xE3, 0x6F, 0x20, 0x93, 0x78, 0x94, 0x20, 0x3F]);
  });

  test('o PDF tem os objetos onde o índice diz', () async {
    final labels = [
      for (final (c, name) in const [('SA', 'Sala'), ('EC', 'Escritório (canto)')])
        for (var i = 1; i <= 24; i++) (code: '$c-A$i', bookcase: name, shelf: 'A$i'),
    ];
    final pages = [
      for (final z in LabelSize.values)
        for (final part in labelPages(z, labels))
          () {
            final p = PdfPage();
            drawLabels(p, z, part);
            return p;
          }(),
    ];
    final bytes = buildPdf(pages, title: 'Etiquetas (teste)');
    final text = latin1.decode(bytes);
    expect(text, startsWith('%PDF-1.4'));
    final start = int.parse(RegExp(r'startxref\n(\d+)').firstMatch(text)!.group(1)!);
    expect(text.substring(start), startsWith('xref'));
    final offsets = RegExp(r'(\d{10}) 00000 n').allMatches(text).map((m) => int.parse(m.group(1)!)).toList();
    for (final (i, o) in offsets.indexed) {
      expect(text.substring(o), startsWith('${i + 1} 0 obj'));
    }
    expect(text, contains(r'Escrit' '\u00F3' r'rio \(canto\)'));
    // Para conferir com um leitor de QR de fora: LABELS_PDF=arquivo.pdf
    if (Platform.environment['LABELS_PDF'] case final out?) await File(out).writeAsBytes(bytes);
  });
}
