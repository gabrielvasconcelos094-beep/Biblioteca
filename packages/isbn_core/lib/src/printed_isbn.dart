import 'isbn.dart';

/// O que a câmera confunde com algarismos. Só vale logo depois de um "ISBN"
/// escrito: fora dali, uma letra é uma letra.
const _lookalikes = {
  'O': '0', 'o': '0', 'Q': '0', 'D': '0', //
  'I': '1', 'l': '1', 'i': '1', '|': '1', '!': '1',
  'Z': '2', 'z': '2', 'S': '5', 's': '5', 'G': '6', 'B': '8',
};

final _label = RegExp(r'[I1l|][S5][B8]N(?:[\s\-–—]{0,2}1[03](?=\s*[:.)\s]))?', caseSensitive: false);
final _dash = RegExp(r'[‐‑‒–—−]');
final _loose13 = RegExp(r'(?<!\d)97[89](?:[ .\-]?\d){10}(?!\d)');
final _loose10 = RegExp(r'(?<![\d\-])\d{1,5}-\d{1,7}-\d{1,6}-[\dXx](?![\d\-])');

/// ISBNs impressos num texto reconhecido por câmera (verso da folha de rosto,
/// ficha catalográfica, quarta capa), na ordem em que aparecem.
///
/// Só entram números com o dígito verificador certo: um algarismo lido errado
/// não vira outro livro.
List<Isbn13> findPrintedIsbns(String text) {
  final t = text.replaceAll(_dash, '-').replaceAll('\u00a0', ' ');
  final found = <(int, Isbn13)>[];
  void add(int at, String digits) {
    if (parseManual(digits) case IsbnAccepted(:final isbn)) found.add((at, isbn));
  }

  final labels = _label.allMatches(t).toList();
  for (final (i, m) in labels.indexed) {
    final end = i + 1 < labels.length ? labels[i + 1].start : t.length;
    // O número pode ter caído na linha de baixo.
    final number = _digitsAfter(t.substring(m.end, end));
    if (number.length >= 13 && (number.startsWith('978') || number.startsWith('979'))) {
      add(m.start, number.substring(0, 13));
    } else if (number.length >= 10) {
      add(m.start, number.substring(0, 10));
    }
  }
  for (final m in _loose13.allMatches(t)) {
    add(m.start, m[0]!.replaceAll('.', ''));
  }
  for (final m in _loose10.allMatches(t)) {
    if (m[0]!.replaceAll('-', '').length == 10) add(m.start, m[0]!);
  }
  found.sort((a, b) => a.$1.compareTo(b.$1));
  return {for (final f in found) f.$2}.toList();
}

/// Algarismos que vêm depois do rótulo, até a primeira coisa que não pode ser
/// parte de um ISBN.
String _digitsAfter(String tail) {
  final out = StringBuffer();
  var gap = 0; // separadores seguidos
  for (final c in tail.split('')) {
    if (out.length == 13) break;
    if (c == 'X' || c == 'x') {
      if (out.length != 9) break;
      out.write('X');
      break;
    }
    final d = _lookalikes[c] ?? c;
    if (d.compareTo('0') >= 0 && d.compareTo('9') <= 0 && d.length == 1) {
      out.write(d);
      gap = 0;
    } else if (' -.:()\n\t'.contains(c)) {
      if (++gap > 4) break;
    } else {
      break;
    }
  }
  return out.toString();
}
