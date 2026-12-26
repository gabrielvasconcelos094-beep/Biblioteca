/// Etiquetas das prateleiras: o QR guarda o código que está escrito nela
/// (SA-A1), e não um número interno. Quem lê acha a prateleira pelo código.
library;

import 'package:qr/qr.dart';

import '../core/pdf.dart';
import '../data/app_database.dart';
import 'snapshot.dart';

const _prefix = 'BIBLIOTECA:';

/// Conteúdo do QR da prateleira [code] ("SA-A1").
String shelfLabelData(String code) => '$_prefix$code';

/// Código da prateleira num QR lido, ou nulo se não é etiqueta deste app
/// (livros trazem QR de propaganda na capa).
String? shelfCodeIn(String qr) {
  final t = qr.trim();
  return t.length > _prefix.length && t.startsWith(_prefix) ? t.substring(_prefix.length) : null;
}

ShelfRow? shelfByCode(Snapshot s, String code) {
  for (final sh in s.shelves) {
    if (s.shelfCode(sh) == code) return sh;
  }
  // Etiqueta impressa quando a estante tinha uma coluna só, sem letra: a "SA-3" de então
  // é a SA-A3 de agora.
  final old = RegExp(r'^(.+)-(\d{1,2})$').firstMatch(code);
  if (old != null) {
    for (final sh in s.shelves) {
      if (s.shelfCode(sh) == '${old.group(1)}-A${old.group(2)}') return sh;
    }
  }
  return null;
}

/// Os módulos do QR de [data], linha por linha. Correção de erros média:
/// aguenta um risco ou um canto gasto sem deixar o código miúdo demais.
List<List<bool>> qrModules(String data) {
  for (var type = 1;; type++) {
    final code = QrCode(type, QrErrorCorrectLevel.M);
    if (RegExp(r'^[0-9A-Z $%*+\-./:]+$').hasMatch(data)) {
      code.addAlphaNumeric(data);
    } else {
      code.addData(data);
    }
    try {
      final img = QrImage(code);
      return [
        for (var r = 0; r < img.moduleCount; r++) [for (var c = 0; c < img.moduleCount; c++) img.isDark(r, c)],
      ];
    } on InputTooLongException {
      if (type == 40) rethrow;
    }
  }
}

/// As partes escuras do QR como faixas (x, y, largura, altura), num quadrado de
/// lado [side] em ([left], [top]).
List<(double, double, double, double)> qrBars(String data, double left, double top, double side) {
  final m = qrModules(data);
  final u = side / m.length;
  return [
    for (final (r, row) in m.indexed)
      for (var c = 0; c < row.length; c++)
        if (row[c] && (c == 0 || !row[c - 1]))
          (left + c * u, top + r * u, (row.indexWhere((on) => !on, c) < 0 ? row.length - c : row.indexWhere((on) => !on, c) - c) * u, u),
  ];
}

/// Um tamanho de etiqueta, em milímetros, para folha A4.
enum LabelSize {
  /// Cabe na frente da tábua.
  edge('Frente da tábua', 62, 18),

  /// Para pendurar ou colar na lateral.
  card('Cartão', 93, 50);

  final String label;
  final double width, height;
  const LabelSize(this.label, this.width, this.height);

  static const margin = 12.0;
  int get columns => (210 - 2 * margin) ~/ width;
  int get rows => (297 - 2 * margin) ~/ height;
  int get perPage => columns * rows;

  /// Canto da etiqueta [i] da folha.
  (double, double) at(int i) => (margin + (i % columns) * width, margin + (i ~/ columns) * height);
}

/// O que vai escrito numa etiqueta.
typedef ShelfLabel = ({String code, String bookcase, String shelf});

/// Desenha uma folha com até [LabelSize.perPage] etiquetas e as linhas de corte.
void drawLabels(Sheet sheet, LabelSize size, List<ShelfLabel> labels) {
  final w = size.width, h = size.height;
  for (final (i, l) in labels.indexed) {
    final (x, y) = size.at(i);
    final data = shelfLabelData(l.code);
    switch (size) {
      case LabelSize.edge:
        sheet.rects(qrBars(data, x + 2.5, y + 2, h - 4));
        final left = x + h + 1.5, room = w - h - 4;
        sheet.text(l.code, left, y + 9.8, pdfFit(l.code, room, 25, bold: true), bold: true);
        sheet.text(pdfClip(l.bookcase, room, 8.5), left, y + 14.4, 8.5, gray: .25);
      case LabelSize.card:
        sheet.rects(qrBars(data, x + 5, y + 6, h - 12));
        final left = x + h - 2, room = w - h - 3;
        sheet.text(l.code, left, y + 22, pdfFit(l.code, room, 38, bold: true), bold: true);
        sheet.text(pdfClip(l.bookcase, room, 12), left, y + 30, 12);
        sheet.text(pdfClip('Prateleira ${l.shelf}', room, 10), left, y + 36, 10, gray: .35);
    }
  }
  final rows = (labels.length / size.columns).ceil(), cols = labels.length < size.columns ? labels.length : size.columns;
  const m = LabelSize.margin;
  for (var r = 0; r <= rows; r++) {
    sheet.line(m, m + r * h, m + cols * w, m + r * h, gray: .7, dash: 1);
  }
  for (var c = 0; c <= cols; c++) {
    sheet.line(m + c * w, m, m + c * w, m + rows * h, gray: .7, dash: 1);
  }
}

/// Divide as etiquetas em folhas.
List<List<ShelfLabel>> labelPages(LabelSize size, List<ShelfLabel> labels) => [
      for (var i = 0; i < labels.length; i += size.perPage)
        labels.sublist(i, i + size.perPage > labels.length ? labels.length : i + size.perPage),
    ];
