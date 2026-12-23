import 'dart:math' as math;
import 'dart:ui';

/// Uma palavra reconhecida numa foto, no lugar em que está.
class PageWord {
  final String text;
  final Rect box;

  /// Linha e bloco (parágrafo, em geral) a que pertence, na ordem de leitura.
  final int line, block;
  const PageWord(this.text, this.box, {required this.line, required this.block});
}

/// O texto de uma foto: as palavras em ordem de leitura e o tamanho da imagem.
class PhotoText {
  final Size size;
  final List<PageWord> words;

  /// Onde passa a dobra do livro, quando a foto pega duas páginas.
  final double? gutter;
  const PhotoText(this.size, this.words, {this.gutter});

  /// Põe os blocos na ordem de leitura: de cima para baixo e, com o livro
  /// aberto, a página da esquerda inteira antes da direita.
  factory PhotoText.arranged(Size size, List<PageWord> raw) {
    final blocks = <int, List<PageWord>>{};
    for (final w in raw) {
      (blocks[w.block] ??= []).add(w);
    }
    Rect frame(List<PageWord> ws) => ws.map((w) => w.box).reduce((a, b) => a.expandToInclude(b));
    final all = [for (final ws in blocks.values) (words: ws, box: frame(ws))];
    final gutter = _gutter(all);
    int side(Rect r) => gutter != null && r.center.dx > gutter ? 1 : 0;
    all.sort((a, b) {
      final c = side(a.box).compareTo(side(b.box));
      return c != 0 ? c : a.box.top.compareTo(b.box.top);
    });
    final out = <PageWord>[];
    var line = -1;
    for (final (i, b) in all.indexed) {
      int? last;
      for (final w in b.words) {
        if (w.line != last) line++;
        last = w.line;
        out.add(PageWord(w.text, w.box, line: line, block: i));
      }
    }
    return PhotoText(size, out, gutter: gutter);
  }

  static double? _gutter(List<({List<PageWord> words, Rect box})> blocks) {
    if (blocks.length < 2) return null;
    final left = blocks.map((b) => b.box.left).reduce(math.min), right = blocks.map((b) => b.box.right).reduce(math.max);
    final spans = [for (final b in blocks) (b.box.left, b.box.right)]..sort((a, b) => a.$1.compareTo(b.$1));
    double? at;
    var widest = (right - left) * .015, reach = spans.first.$2;
    for (final (l, r) in spans.skip(1)) {
      final mid = (reach + l) / 2;
      if (l - reach > widest && mid > left + (right - left) * .3 && mid < left + (right - left) * .7) {
        widest = l - reach;
        at = mid;
      }
      reach = math.max(reach, r);
    }
    if (at == null) return null;
    int lines(bool leftSide) => {for (final b in blocks) if (b.box.center.dx < at! == leftSide) for (final w in b.words) w.line}.length;
    return lines(true) >= 4 && lines(false) >= 4 ? at : null;
  }

  bool get isEmpty => words.isEmpty;

  /// Linha por linha, como está no papel.
  String get plain {
    final b = StringBuffer();
    for (var i = 0; i < words.length; i++) {
      if (i > 0) b.write(words[i].line == words[i - 1].line ? ' ' : '\n');
      b.write(words[i].text);
    }
    return b.toString();
  }

  /// A palavra sob o dedo ou, no espaço em branco, a mais próxima da linha.
  int? wordAt(Offset p) {
    int? best;
    var score = double.infinity;
    for (var i = 0; i < words.length; i++) {
      final r = words[i].box;
      if (r.contains(p)) return i;
      final dx = p.dx < r.left ? r.left - p.dx : math.max(0.0, p.dx - r.right);
      final dy = p.dy < r.top ? r.top - p.dy : math.max(0.0, p.dy - r.bottom);
      // Fora da altura da linha pesa mais: o dedo escolhe primeiro a linha.
      final d = dx + dy * 3;
      if (d < score && dy < r.height * 1.6 && dx < size.width * .25) {
        score = d;
        best = i;
      }
    }
    return best;
  }

  /// O trecho entre duas palavras, corrido: a hifenização de fim de linha some e
  /// só fica a quebra que separa parágrafos.
  String passage(int from, int to) {
    final a = math.min(from, to), z = math.max(from, to);
    final b = StringBuffer();
    for (var i = a; i <= z; i++) {
      final w = words[i];
      if (i > a) {
        final prev = words[i - 1];
        if (prev.line != w.line) {
          final soFar = b.toString();
          if (soFar.endsWith('-') && soFar.length > 1) {
            // "guarda-/-chuva" repete o hífen na outra linha: é da palavra.
            if (w.text.startsWith('-') && w.text.length > 1) {
              b.write(w.text.substring(1));
              continue;
            }
            if (RegExp(r'^[\p{Ll}]', unicode: true).hasMatch(w.text)) {
              b.clear();
              b.write(soFar.substring(0, soFar.length - 1));
              b.write(w.text);
              continue;
            }
          }
          b.write(prev.block != w.block && _endsSentence(prev.text) && _startsSentence(w.text) ? '\n' : ' ');
        } else {
          b.write(' ');
        }
      }
      b.write(w.text);
    }
    return b.toString().replaceAllMapped(RegExp(r' +([,.;:!?…»”])'), (m) => m[1]!).trim();
  }

  /// O número impresso no alto ou no pé da página; `null` se não há um claro.
  /// Com duas páginas na foto, vale a que contém a palavra [near].
  int? pageNumber({int? near}) {
    if (this.words.isEmpty) return null;
    final g = gutter;
    final words = g == null
        ? this.words
        : [for (final w in this.words) if ((w.box.center.dx > g) == (this.words[near ?? 0].box.center.dx > g)) w];
    final lines = <int, List<PageWord>>{};
    for (final w in words) {
      (lines[w.line] ??= []).add(w);
    }
    final top = words.map((w) => w.box.top).reduce(math.min), bottom = words.map((w) => w.box.bottom).reduce(math.max);
    final span = bottom - top;
    if (span <= 0 || lines.length < 3) return null;
    int? number(String s) => switch (RegExp(r'^[^\p{L}\d]*(\d{1,4})[^\p{L}\d]*$', unicode: true).firstMatch(s)) {
          final m? => int.parse(m[1]!),
          null => null,
        };
    final found = <int>[];
    for (final line in lines.values) {
      final y = line.map((w) => w.box.center.dy).reduce((a, b) => a + b) / line.length;
      final head = y < top + span * .08, foot = y > bottom - span * .08;
      if (!head && !foot) continue;
      final alone = number(line.map((w) => w.text).join());
      if (alone != null && alone > 0) {
        found.insert(0, alone); // sozinho na linha: é o melhor sinal
      } else if (head && line.length > 1) {
        // Cabeçalho "124  DOM CASMURRO" ou "MACHADO DE ASSIS  125", mas não "Capítulo 12".
        final n = number(line.first.text) ?? (_chapter.hasMatch(line[line.length - 2].text) ? null : number(line.last.text));
        if (n != null && n > 0) found.add(n);
      }
    }
    return found.isEmpty ? null : found.first;
  }
}

final _chapter = RegExp(r'^(cap[ií]tulo|cap|chapter|chapitre|kapitel|parte|part|partie|teil|livro|book|livre|buch|vol|volume|n[º°o])\W*$', caseSensitive: false);

bool _endsSentence(String w) => RegExp(r'''[.!?…:]["'”’»)\]]*$''').hasMatch(w);
bool _startsSentence(String w) => RegExp(r'''^["'“‘«(\[]*[\p{Lu}\d—–-]''', unicode: true).hasMatch(w);
