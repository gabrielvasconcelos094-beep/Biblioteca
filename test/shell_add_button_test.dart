// O "+" não cobre o que se lê: some ao descer, volta ao subir, e não aparece nas metas.
import 'package:biblioteca/features/shell/main_shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/screens.dart';

void main() {
  testWidgets('o botão de adicionar some ao descer, volta ao subir e fica fora da guia Metas', (t) async {
    final s = await Screens.open(t);
    await s.show(t, const MainShell());
    await t.tap(find.text('Biblioteca'));
    await s.settle(t, 5);
    final add = find.byType(FloatingActionButton);
    final list = find.byType(CustomScrollView).first;
    expect(add, findsOneWidget);
    await t.drag(list, const Offset(0, -400));
    await s.settle(t, 5);
    expect(add, findsNothing);
    await t.drag(list, const Offset(0, 120));
    await s.settle(t, 5);
    expect(add, findsOneWidget);

    final metas = find.byKey(const ValueKey('metas'), skipOffstage: false);
    await t.ensureVisible(metas);
    await s.settle(t, 2);
    await t.tap(metas);
    await s.settle(t, 5);
    expect(add, findsNothing);
    await t.tap(find.text('Início'));
    await s.settle(t, 5);
    expect(add, findsOneWidget);
    await t.tap(find.text('Biblioteca'));
    await s.settle(t, 5);
    expect(add, findsNothing);
    expect(SystemChrome.latestStyle?.systemNavigationBarContrastEnforced, isFalse);
    expect(t.takeException(), isNull);
    await s.close(t);
  });
}
