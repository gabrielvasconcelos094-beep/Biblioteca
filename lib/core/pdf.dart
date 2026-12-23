/// O PDF mais simples que imprime bem: retângulos, linhas e texto nas fontes
/// que todo leitor de PDF já tem. Medidas em milímetros, a partir do canto
/// superior esquerdo da folha.
library;

import 'dart:convert';
import 'dart:typed_data';

const _mm = 72 / 25.4;

/// Onde se desenha uma folha: no arquivo ou na prévia da tela.
abstract interface class Sheet {
  void rects(Iterable<(double, double, double, double)> all, {double gray});
  void line(double x1, double y1, double x2, double y2, {double gray, double width, double? dash});
  void text(String s, double x, double y, double size, {bool bold, double gray});
}

class PdfPage implements Sheet {
  /// Folha, em milímetros (A4 em pé).
  final double width, height;
  PdfPage({this.width = 210, this.height = 297});

  final _ops = BytesBuilder();
  void _add(String s) => _ops.add(latin1.encode('$s\n'));
  static String _n(double v) => v.toStringAsFixed(3);
  String _pt(double x, double y) => '${_n(x * _mm)} ${_n((height - y) * _mm)}';

  /// Vários retângulos (x, y, largura, altura) numa pintura só: entre módulos
  /// vizinhos de um QR não pode sobrar fresta.
  @override
  void rects(Iterable<(double, double, double, double)> all, {double gray = 0}) {
    _add('${_n(gray)} g');
    for (final (x, y, w, h) in all) {
      _add('${_pt(x, y + h)} ${_n(w * _mm)} ${_n(h * _mm)} re');
    }
    _add('f');
  }

  @override
  void line(double x1, double y1, double x2, double y2, {double gray = .6, double width = .15, double? dash}) {
    _add('${_n(gray)} G ${_n(width * _mm)} w [${dash == null ? '' : '${_n(dash * _mm)} ${_n(dash * _mm)}'}] 0 d');
    _add('${_pt(x1, y1)} m ${_pt(x2, y2)} l S');
  }

  /// [size] em pontos; [y] é a linha de base.
  @override
  void text(String s, double x, double y, double size, {bool bold = false, double gray = 0}) {
    _add('BT ${_n(gray)} g /${bold ? 'B' : 'R'} ${_n(size)} Tf ${_pt(x, y)} Td');
    _ops
      ..addByte(0x28)
      ..add([
        for (final c in winAnsi(s)) ...[if (c == 0x28 || c == 0x29 || c == 0x5C) 0x5C, c]
      ]);
    _add(') Tj ET');
  }
}

Uint8List buildPdf(List<PdfPage> pages, {required String title}) {
  final out = BytesBuilder();
  final at = <int>[];
  void raw(String s) => out.add(latin1.encode(s));
  void object(String body, [Uint8List? stream]) {
    at.add(out.length);
    raw('${at.length} 0 obj\n$body');
    if (stream != null) {
      raw('\nstream\n');
      out.add(stream);
      raw('\nendstream');
    }
    raw('\nendobj\n');
  }

  raw('%PDF-1.4\n');
  out.add([0x25, 0xE2, 0xE3, 0xCF, 0xD3, 0x0A]); // diz a quem transporta que o arquivo é binário
  object('<< /Type /Catalog /Pages 2 0 R /Lang (pt-BR) >>');
  object('<< /Type /Pages /Count ${pages.length} /Kids [${[for (var i = 0; i < pages.length; i++) '${6 + i * 2} 0 R'].join(' ')}] >>');
  object('<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding /WinAnsiEncoding >>');
  object('<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold /Encoding /WinAnsiEncoding >>');
  object('<< /Title <FEFF${[for (final u in title.codeUnits) u.toRadixString(16).padLeft(4, '0')].join()}> >>');
  for (final (i, p) in pages.indexed) {
    object('<< /Type /Page /Parent 2 0 R /MediaBox [0 0 ${PdfPage._n(p.width * _mm)} ${PdfPage._n(p.height * _mm)}] '
        '/Resources << /Font << /R 3 0 R /B 4 0 R >> >> /Contents ${7 + i * 2} 0 R >>');
    final ops = p._ops.toBytes();
    object('<< /Length ${ops.length} >>', ops);
  }
  final xref = out.length;
  raw('xref\n0 ${at.length + 1}\n0000000000 65535 f \n');
  for (final o in at) {
    raw('${o.toString().padLeft(10, '0')} 00000 n \n');
  }
  raw('trailer\n<< /Size ${at.length + 1} /Root 1 0 R /Info 5 0 R >>\nstartxref\n$xref\n%%EOF\n');
  return out.toBytes();
}

const _special = {
  0x20AC: 0x80, 0x201A: 0x82, 0x0192: 0x83, 0x201E: 0x84, 0x2026: 0x85, 0x0160: 0x8A, 0x0152: 0x8C, 0x017D: 0x8E, //
  0x2018: 0x91, 0x2019: 0x92, 0x201C: 0x93, 0x201D: 0x94, 0x2022: 0x95, 0x2013: 0x96, 0x2014: 0x97, 0x0161: 0x9A,
  0x0153: 0x9C, 0x017E: 0x9E, 0x0178: 0x9F,
};

/// Texto na codificação das fontes padrão; o que elas não têm vira "?".
List<int> winAnsi(String s) => [
      for (final r in s.runes)
        if (_special[r] case final c?) c else if ((r >= 0x20 && r < 0x7F) || (r >= 0xA0 && r <= 0xFF)) r else 0x3F,
    ];

// Larguras (milésimos do corpo) de 0x20 a 0x7E.
const _regular = [
  278, 278, 355, 556, 556, 889, 667, 191, 333, 333, 389, 584, 278, 333, 278, 278, 556, 556, 556, 556, 556, 556, 556, 556, //
  556, 556, 278, 278, 584, 584, 584, 556, 1015, 667, 667, 722, 722, 667, 611, 778, 722, 278, 500, 667, 556, 833, 722, 778,
  667, 778, 722, 667, 611, 722, 667, 944, 667, 667, 611, 278, 278, 278, 469, 556, 333, 556, 556, 500, 556, 556, 278, 556,
  556, 222, 222, 500, 222, 833, 556, 556, 556, 556, 333, 500, 278, 556, 500, 722, 500, 500, 500, 334, 260, 334, 584,
];
const _bold = [
  278, 333, 474, 556, 556, 889, 722, 238, 333, 333, 389, 584, 278, 333, 278, 278, 556, 556, 556, 556, 556, 556, 556, 556, //
  556, 556, 333, 333, 584, 584, 584, 611, 975, 722, 722, 722, 722, 667, 611, 778, 722, 278, 556, 722, 611, 833, 722, 778,
  667, 778, 722, 667, 611, 722, 667, 944, 667, 667, 611, 333, 278, 333, 584, 556, 333, 556, 611, 556, 611, 556, 333, 611,
  611, 278, 278, 556, 278, 889, 611, 611, 611, 611, 389, 556, 333, 611, 556, 778, 556, 556, 500, 389, 280, 389, 584,
];
const _accented = 'ÀÁÂÃÄÅÇÈÉÊËÌÍÎÏÑÒÓÔÕÖÙÚÛÜÝàáâãäåçèéêëìíîïñòóôõöùúûüýÿ', _base = 'AAAAAACEEEEIIIINOOOOOUUUUYaaaaaaceeeeiiiinooooouuuuyy';

/// Largura de [s], em milímetros, no corpo [size] (pontos).
double pdfWidth(String s, double size, {bool bold = false}) {
  var w = 0;
  for (var c in winAnsi(s)) {
    final i = _accented.codeUnits.indexOf(c);
    if (i >= 0) c = _base.codeUnitAt(i);
    w += c >= 0x20 && c < 0x7F ? (bold ? _bold : _regular)[c - 0x20] : 600;
  }
  return w * size / 1000 / _mm;
}

/// [s] cortado com reticências para caber em [width] milímetros.
String pdfClip(String s, double width, double size, {bool bold = false}) {
  if (pdfWidth(s, size, bold: bold) <= width) return s;
  var t = s;
  while (t.isNotEmpty && pdfWidth('$t…', size, bold: bold) > width) {
    t = String.fromCharCodes(t.runes.toList()..removeLast());
  }
  return '${t.trimRight()}…';
}

/// O maior corpo até [max] em que [s] cabe em [width] milímetros.
double pdfFit(String s, double width, double max, {bool bold = false}) {
  final w = pdfWidth(s, max, bold: bold);
  return w <= width ? max : max * width / w;
}
