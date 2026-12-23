// O que vai para o widget da tela inicial, e a cor tirada de cada capa.
import 'dart:io';
import 'dart:typed_data';

import 'package:biblioteca/core/prefs.dart';
import 'package:biblioteca/data/cover_color.dart';
import 'package:biblioteca/domain/snapshot.dart';
import 'package:biblioteca/services/home_widget.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/screens.dart';

/// Imagem RGBA lisa, com uma mancha no meio.
Uint8List _cover(List<int> back, List<int> middle, {int w = 20, int h = 30, double part = .5}) {
  final out = Uint8List(w * h * 4);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final inside = (x - w / 2).abs() < w * part / 2 && (y - h / 2).abs() < h * part / 2;
      out.setRange((y * w + x) * 4, (y * w + x) * 4 + 4, [...(inside ? middle : back), 255]);
    }
  }
  return out;
}

void main() {
  test('cor da capa: o fundo vence a figura, e o degradê vence a mancha', () {
    expect(dominantArgb(_cover([200, 30, 40], [250, 250, 250]), 20, 30), 0xFFC81E28);
    // transparente não conta; sem nada para medir, cinza
    expect(dominantArgb(Uint8List(20 * 30 * 4), 20, 30), 0xFF6B6B6B);
    final fade = Uint8List(20 * 30 * 4);
    for (var i = 0; i < 600; i++) {
      final y = i ~/ 20;
      fade.setRange(i * 4, i * 4 + 4, y < 9 ? [240, 240, 60, 255] : [20, 40 + y, 100 + y, 255]);
    }
    final c = dominantArgb(fade, 20, 30);
    expect(c & 0xFF, greaterThan(100), reason: 'azul em degradê ocupa mais que o amarelo liso');
    expect(c >> 16 & 0xFF, lessThan(60));
  });

  testWidgets('cor da capa: arquivo que não é imagem não derruba nada', (t) async {
    final c = await t.runAsync(() async {
      final d = Directory.systemTemp.createTempSync('capa');
      final f = File('${d.path}/x.jpg')..writeAsStringSync('isto não é uma imagem');
      final r = (await coverColorOf(f), await coverColorOf(File('${d.path}/nao-existe.jpg')));
      d.deleteSync(recursive: true);
      return r;
    });
    expect(c, (null, null));
  });

  testWidgets('widget: livro em leitura, página, porcentagem e meta do dia', (t) async {
    final s = await Screens.open(t);
    final now = DateTime.now();
    final d = widgetData(s.store, now, coverPath: (r) => '/capas/$r');
    final b = s.store.snap.book(d['id']! as int)!;
    expect(s.store.snap.statusOf(b), BookStatus.reading);
    expect(d['title'], b.title);
    expect(d['page'], 'Página ${s.store.snap.currentPage(b)} de ${b.pageCount}');
    expect(d['percent'], (s.store.snap.currentPage(b) * 100 / b.pageCount!).round());
    expect(d['cover'], b.coverFile == null ? '' : '/capas/${b.coverFile}');
    expect(d['today'], matches(RegExp(r'^\d+ de \d+ min hoje$')));
    await t.runAsync(() async {
      await s.store.setDailyGoalMinutes(0);
      await s.store.reload();
    });
    expect(widgetData(s.store, now)['today'], isNot(contains(' de ')));
    // sem leitura em curso, o widget convida em vez de mostrar um livro velho
    await t.runAsync(() async {
      for (final b in s.store.snap.withStatus(BookStatus.reading)) {
        await s.store.setStatus(b.id, BookStatus.paused);
      }
      await s.store.reload();
    });
    expect(widgetData(s.store, now)['id'], 0);
    await s.close(t);
  });
}
