// Gráficos e textos de contagem: o número fica na barra dele, e a frase
// concorda com um só.
import 'package:biblioteca/core/text.dart';
import 'package:biblioteca/core/theme.dart';
import 'package:biblioteca/core/widgets.dart';
import 'package:biblioteca/domain/goals.dart';
import 'package:biblioteca/features/stats/charts.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _show(WidgetTester t, Widget child) => t.pumpWidget(MaterialApp(
    theme: buildTheme(kPalettes.first), home: Scaffold(body: Center(child: SizedBox(width: 320, child: child)))));

void main() {
  for (final (n, peak) in const [(7, 0), (7, 6), (7, 3), (10, 9), (24, 21), (24, 0), (6, 1)]) {
    testWidgets('$n barras, a maior é a ${peak + 1}ª: o número fica em cima dela', (t) async {
      await _show(t, Bars(values: [for (var i = 0; i < n; i++) i == peak ? 711.0 : 40.0 + i], labels: List.filled(n, '')));
      final left = t.getTopLeft(find.byType(Bars)).dx, slot = 320 / n;
      final number = t.getRect(find.text('711'));
      final bar = (left + slot * peak, left + slot * (peak + 1));
      expect(number.left, greaterThanOrEqualTo(left), reason: 'não sai do gráfico');
      expect(number.right, lessThanOrEqualTo(left + 320));
      if (number.width <= slot) {
        expect(number.center.dx, closeTo((bar.$1 + bar.$2) / 2, .6));
      } else {
        expect(number.left < bar.$1 + .6 && number.right > bar.$2 - .6, isTrue, reason: 'cobre a barra inteira: $number × $bar');
      }
    });
  }

  testWidgets('tocar em outra barra leva o número para ela', (t) async {
    await _show(t, const Bars(values: [9, 5, 2], labels: ['a', 'b', 'c']));
    final r = t.getRect(find.byType(Bars));
    await t.tapAt(Offset(r.right - 20, r.center.dy));
    await t.pump();
    expect(t.getRect(find.text('2')).center.dx, closeTo(r.right - 320 / 6, .6));
  });

  testWidgets('capa de quem só tem o ISBN: número em grupos, sem quebrar no meio', (t) async {
    await _show(t, const Row(children: [
      BookCoverArt(title: 'ISBN 9788535914849', width: 64, height: 94),
      BookCoverArt(title: 'ISBN 9788535914849', width: 40, height: 58),
    ]));
    expect(find.text('ISBN 978 8535 914849'), findsOneWidget);
    expect(find.byIcon(Icons.barcode_reader), findsOneWidget);
  });

  test('um só: a frase concorda', () {
    expect(remaining(1, 'página', 'páginas'), 'Falta 1 página');
    expect(remaining(4159, 'página', 'páginas'), 'Faltam 4.159 páginas');
    String every(int goal) => PacePlan(goal, 300, 365, 40).everyText;
    expect(every(24), '1 livro a cada 2 semanas');
    expect(every(52), '1 livro a cada 7 dias');
    expect(every(280), '0,8 livro por dia', reason: 'nada de "a cada 1 dias"');
    expect(every(365), '1 livro por dia');
    expect(every(730), '2 livros por dia');
  });
}
