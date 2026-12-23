// Uma "foto" de página de livro para os testes: desenha o texto (Machado de
// Assis, domínio público) e sabe onde cada palavra ficou.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:biblioteca/domain/page_text.dart';
import 'package:flutter/painting.dart';

const _lines = [
  'DOM CASMURRO 14',
  '',
  'Uma noite destas, vindo da cidade para o Engenho',
  'Novo, encontrei no trem da Central um rapaz aqui do',
  'bairro, que eu conheço de vista e de chapéu. Cumpri-',
  'mentou-me, sentou-se ao pé de mim, falou da lua e',
  'dos ministros, e acabou recitando-me versos.',
  '',
  'Não consultes dicionários. Casmurro não está aqui',
  'no sentido que eles lhe dão, mas no que lhe pôs o',
  'vulgo de homem calado e metido consigo. Dom veio',
  'por ironia, para atribuir-me fumos de fidalgo.',
  '',
  'Também não achei melhor título para a minha',
  'narração; se não tiver outro daqui até ao fim do',
  'livro, vai este mesmo.',
];

Future<(String, PhotoText)> samplePage(Directory dir) async {
  const size = Size(1200, 1500);
  final rec = ui.PictureRecorder();
  final canvas = Canvas(rec);
  canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFFEDE4D3));
  canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(colors: [Color(0x55000000), Color(0x00000000)], stops: [0, .16]).createShader(Offset.zero & size));
  final words = <PageWord>[];
  var y = 130.0, line = 0, block = 0;
  for (final l in _lines) {
    if (l.isEmpty) {
      y += 46;
      block++;
      continue;
    }
    var x = 130.0;
    for (final w in l.split(' ')) {
      final t = TextPainter(
          text: TextSpan(text: w, style: const TextStyle(fontFamily: 'Literata', fontSize: 39, color: Color(0xFF2B2520))),
          textDirection: TextDirection.ltr)
        ..layout();
      t.paint(canvas, Offset(x, y));
      words.add(PageWord(w, Rect.fromLTWH(x, y + 8, t.width, t.height - 14), line: line, block: block));
      x += t.width + 11;
    }
    line++;
    y += 72;
  }
  final img = await rec.endRecording().toImage(size.width.toInt(), size.height.toInt());
  final png = await img.toByteData(format: ui.ImageByteFormat.png);
  final f = File('${dir.path}/pagina.png')..writeAsBytesSync(png!.buffer.asUint8List());
  return (f.path, PhotoText.arranged(size, words));
}
