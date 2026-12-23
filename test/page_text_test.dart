import 'dart:ui';

import 'package:biblioteca/domain/page_text.dart';
import 'package:flutter_test/flutter_test.dart';

/// Monta uma foto de mentira: cada texto é uma linha; '¶' começa outro bloco.
PhotoText photo(List<String> lines, {double left = 100}) {
  final words = <PageWord>[];
  var block = 0;
  for (final (i, raw) in lines.indexed) {
    var line = raw;
    if (line.startsWith('¶')) {
      block++;
      line = line.substring(1);
    }
    var x = left;
    for (final w in line.split(' ')) {
      words.add(PageWord(w, Rect.fromLTWH(x, 100.0 + i * 50, w.length * 20.0, 34), line: i, block: block));
      x += w.length * 20 + 16;
    }
  }
  return PhotoText(const Size(1000, 1400), words);
}

void main() {
  String all(PhotoText p) => p.passage(0, p.words.length - 1);

  test('junta as linhas e desfaz a hifenização', () {
    expect(all(photo(['Não consultes dicioná-', 'rios. Casmurro não está aqui'])), 'Não consultes dicionários. Casmurro não está aqui');
  });

  test('hífen que é da palavra fica', () {
    expect(all(photo(['abriu o guarda-', '-chuva e saiu'])), 'abriu o guarda-chuva e saiu');
    expect(all(photo(['a linha Rio-', 'Santos continua'])), 'a linha Rio- Santos continua');
    expect(all(photo(['disse-me ele', 'ontem'])), 'disse-me ele ontem');
  });

  test('parágrafo novo quebra; bloco partido no meio da frase não', () {
    expect(all(photo(['Acabou assim.', '¶Outro dia começou', '¶e seguiu.'])), 'Acabou assim.\nOutro dia começou e seguiu.');
    expect(all(photo(['— Quem é?', '¶— Sou eu.'])), '— Quem é?\n— Sou eu.');
  });

  test('pontuação solta volta para a palavra; a ordem dos toques não importa', () {
    final p = photo(['Sim , disse ela .']);
    expect(all(p), 'Sim, disse ela.');
    expect(p.passage(3, 2), 'disse ela');
  });

  test('a palavra mais próxima do dedo, dando preferência à linha', () {
    final p = photo(['um dois', 'três quatro']);
    expect(p.words[p.wordAt(const Offset(110, 110))!].text, 'um');
    expect(p.words[p.wordAt(const Offset(500, 165))!].text, 'quatro');
    expect(p.words[p.wordAt(const Offset(92, 170))!].text, 'três');
    expect(p.wordAt(const Offset(500, 1200)), isNull);
  });

  test('número da página: sozinho no pé ou no cabeçalho; capítulo não', () {
    final body = [for (var i = 0; i < 20; i++) 'linha de texto corrido número $i'];
    expect(photo([...body, '¶124']).pageNumber(), 124);
    expect(photo([...body, '¶— 124 —']).pageNumber(), 124);
    expect(photo(['MACHADO DE ASSIS 125', ...body.map((e) => '$e fim')]).pageNumber(), 125);
    expect(photo(['126 DOM CASMURRO', ...body.map((e) => '$e fim')]).pageNumber(), 126);
    expect(photo(['Capítulo 12', ...body.map((e) => '$e fim')]).pageNumber(), isNull);
    expect(photo(body.map((e) => '$e fim').toList()).pageNumber(), isNull);
    expect(photo(['12']).pageNumber(), isNull);
  });

  test('livro aberto: a página da esquerda inteira antes da direita', () {
    final raw = <PageWord>[
      for (var i = 0; i < 6; i++) ...[
        // o reconhecedor devolve os blocos embaralhados
        PageWord('d$i', Rect.fromLTWH(560, 100.0 + i * 40, 380, 30), line: 100 + i, block: 0),
        PageWord('e$i', Rect.fromLTWH(60, 100.0 + i * 40, 380, 30), line: i, block: 1),
      ],
      PageWord('210', const Rect.fromLTWH(220, 420, 60, 30), line: 50, block: 2),
      PageWord('211', const Rect.fromLTWH(720, 420, 60, 30), line: 51, block: 3),
    ];
    final p = PhotoText.arranged(const Size(1000, 700), raw);
    expect([for (final w in p.words) w.text], ['e0', 'e1', 'e2', 'e3', 'e4', 'e5', '210', 'd0', 'd1', 'd2', 'd3', 'd4', 'd5', '211']);
    expect(p.gutter, closeTo(500, 1));
    expect((p.pageNumber(near: 2), p.pageNumber(near: 9)), (210, 211));
    expect(p.words.last.line, 13);
  });

  test('uma página só: blocos de cima para baixo', () {
    final p = PhotoText.arranged(const Size(1000, 700), [
      PageWord('b', const Rect.fromLTWH(60, 300, 380, 30), line: 0, block: 0),
      PageWord('a', const Rect.fromLTWH(60, 100, 800, 30), line: 1, block: 1),
      PageWord('c', const Rect.fromLTWH(560, 500, 300, 30), line: 2, block: 2),
    ]);
    expect(p.plain, 'a\nb\nc');
    expect(p.gutter, isNull);
  });
}
