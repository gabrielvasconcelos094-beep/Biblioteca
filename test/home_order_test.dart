// A ordem dos cards do Início: guardada, completa e respeitada na tela.
import 'package:biblioteca/core/prefs.dart';
import 'package:biblioteca/domain/home_cards.dart';
import 'package:biblioteca/features/home/home_numbers.dart';
import 'package:biblioteca/features/home/home_page.dart';
import 'package:biblioteca/features/settings/settings_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/screens.dart';

void main() {
  test('a ordem guardada fica completa: o que ela não conhece entra no lugar de fábrica', () {
    final all = kHomeCards.keys.toList();
    expect(homeOrder(null), all);
    expect(homeOrder(''), all);
    expect(homeOrder(all.reversed.join(',')), all.reversed.toList());
    final some = homeOrder('rewind,streak,antigo,streak');
    expect(some.toSet(), all.toSet());
    expect(some.length, all.length);
    expect(some.take(3), ['rewind', 'streak', 'yearly'], reason: 'o ano vem logo depois de Hoje');
    expect(homeOrder([for (final x in all) if (x != 'streak') x].join(',')), all, reason: 'o primeiro volta ao começo');
  });

  testWidgets('arrastar muda a ordem do Início, e dá para voltar à original', (t) async {
    final s = await Screens.open(t);
    await s.show(t, const HomeSettings());
    expect(find.text('Voltar à ordem original'), findsNothing);
    final handles = find.byIcon(Icons.drag_handle);
    final g = await t.startGesture(t.getCenter(handles.at(1)));
    await t.pump(const Duration(milliseconds: 100));
    for (var i = 0; i < 8; i++) {
      await g.moveBy(const Offset(0, -25));
      await t.pump(const Duration(milliseconds: 60));
    }
    await g.up();
    await t.pump(const Duration(milliseconds: 400));
    await s.settle(t, 14);
    expect(s.store.homeCardOrder.take(3), ['yearly', 'streak', 'later']);
    expect(find.text('Voltar à ordem original', skipOffstage: false), findsOneWidget);

    await s.show(t, const Scaffold(body: HomePage()));
    expect(t.getTopLeft(find.byType(YearCard, skipOffstage: false)).dy, lessThan(t.getTopLeft(find.byType(TodayCard, skipOffstage: false)).dy));

    // Desligar um não mexe na ordem.
    await t.runAsync(() => s.store.setHiddenHomeCards({'streak'}));
    await s.settle(t, 14);
    expect(find.byType(TodayCard, skipOffstage: false), findsNothing);
    expect(s.store.homeCardOrder.take(2), ['yearly', 'streak']);

    await s.show(t, const HomeSettings());
    await t.scrollUntilVisible(find.text('Voltar à ordem original'), 200, scrollable: find.byType(Scrollable).first);
    await t.tap(find.text('Voltar à ordem original'));
    await s.settle(t, 14);
    expect(s.store.homeCardOrder, kHomeCards.keys);
    expect(s.store.setting('home_order'), isNull);
    await s.close(t);
  });
}
