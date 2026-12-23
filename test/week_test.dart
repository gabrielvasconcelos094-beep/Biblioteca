// A semana começa na segunda em todo o app, inclusive nos seletores de data.
import 'package:biblioteca/core/week.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('seletor de data: segunda na primeira coluna, domingo na última', (t) async {
    await t.pumpWidget(MaterialApp(
      locale: const Locale('pt', 'BR'),
      supportedLocales: const [Locale('pt', 'BR')],
      localizationsDelegates: appTexts,
      home: Scaffold(
        body: CalendarDatePicker(
          initialDate: DateTime(2026, 12, 23),
          firstDate: DateTime(2026),
          lastDate: DateTime(2027),
          onDateChanged: (_) {},
        ),
      ),
    ));
    expect(find.text('dezembro de 2026'), findsOneWidget, reason: 'aparece já no primeiro quadro, em português');
    double x(int day) => t.getCenter(find.text('$day')).dx;
    // 21/12/2026 é uma segunda; 27, um domingo.
    expect(x(21), lessThan(x(22)));
    expect(x(22), lessThan(x(27)));
    expect(x(21), x(28));
    final names = [for (final e in find.byType(ExcludeSemantics).evaluate()) ...find.descendant(of: find.byWidget(e.widget), matching: find.byType(Text)).evaluate()];
    expect([for (final n in names.take(7)) (n.widget as Text).data], ['S', 'T', 'Q', 'Q', 'S', 'S', 'D']);
  });
}
