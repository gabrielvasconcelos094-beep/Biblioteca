// O que se faz todo dia: marcar a página e fechar o cronômetro.
import 'package:biblioteca/features/books/page_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/screens.dart';

Widget _button(Future<void> Function(BuildContext c) go) =>
    Scaffold(body: Builder(builder: (c) => TextButton(onPressed: () => go(c), child: const Text('abrir'))));

TextField _field(WidgetTester t, String key) => t.widget<TextField>(find.byKey(ValueKey(key)));

/// Digita como no teclado do celular: o texto novo entra no lugar da seleção.
Future<void> _type(WidgetTester t, String key, String digits) async {
  final c = _field(t, key).controller!;
  final v = c.value;
  final at = v.selection.isValid ? v.selection : TextSelection.collapsed(offset: v.text.length);
  await t.enterText(find.byKey(ValueKey(key)), v.text.replaceRange(at.start, at.end, digits));
  await t.pump();
}

void main() {
  testWidgets('página: digitar troca o número, os atalhos somam e dá para desfazer', (t) async {
    final s = await Screens.open(t);
    final id = s.ids['Crime e Castigo']!;
    final was = s.store.snap.currentPage(s.store.snap.book(id)!);
    await s.show(t, _button((c) => showPageSheet(c, id)));
    await t.tap(find.text('abrir'));
    await s.settle(t, 4);
    await _type(t, 'page-input', '250');
    expect(_field(t, 'page-input').controller!.text, '250', reason: 'não emenda no número que já estava');
    await t.tap(find.text('+10'));
    await t.pump();
    expect(_field(t, 'page-input').controller!.text, '260');
    await _type(t, 'page-input', '271');
    expect(_field(t, 'page-input').controller!.text, '271', reason: 'depois do atalho também troca');
    await t.tap(find.text('Salvar progresso'));
    await s.settle(t, 6);
    expect(s.store.snap.currentPage(s.store.snap.book(id)!), 271);
    expect(find.textContaining('Página 271 de 592'), findsOneWidget);
    await t.tap(find.text('Desfazer'));
    await s.settle(t, 6);
    expect(s.store.snap.currentPage(s.store.snap.book(id)!), was);
    await t.pump(const Duration(seconds: 8));
    await s.close(t);
  });

  testWidgets('página: não aceita número maior que o livro; em % calcula a página', (t) async {
    final s = await Screens.open(t);
    final id = s.ids['Crime e Castigo']!;
    await s.show(t, _button((c) => showPageSheet(c, id)));
    await t.tap(find.text('abrir'));
    await s.settle(t, 4);
    await _type(t, 'page-input', '9999');
    expect(find.text('O livro tem 592 páginas'), findsOneWidget);
    expect(t.widget<FilledButton>(find.widgetWithText(FilledButton, 'Salvar progresso')).onPressed, isNull);
    await t.tap(find.text('Porcentagem'));
    await t.pump();
    await _type(t, 'page-input', '50');
    expect(find.textContaining('perto da página 296 de 592'), findsOneWidget);
    await t.tap(find.text('Salvar progresso'));
    await s.settle(t, 6);
    expect(s.store.snap.currentPage(s.store.snap.book(id)!), 296);
    await t.pump(const Duration(seconds: 8));
    await s.close(t);
  });

  testWidgets('horário digitado: aceita 14:08 mesmo com o celular em 12 horas', (t) async {
    final s = await Screens.open(t);
    expect(t.platformDispatcher.alwaysUse24HourFormat, isFalse);
    TimeOfDay? got;
    await s.show(t, _button((c) async => got = await showTimePicker(context: c, initialTime: const TimeOfDay(hour: 20, minute: 0))));
    await t.tap(find.text('abrir'));
    await s.settle(t, 4);
    await t.tap(find.byTooltip('Mudar para o modo de entrada de texto'));
    await s.settle(t, 4);
    await t.enterText(find.byType(TextField).first, '14');
    await t.enterText(find.byType(TextField).last, '08');
    await t.tap(find.text('OK'));
    await s.settle(t, 4);
    expect(got, const TimeOfDay(hour: 14, minute: 8));
    await s.close(t);
  });
}
