import 'package:biblioteca/features/profile/about_page.dart';
import 'package:biblioteca/features/profile/profile_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/screens.dart';

void main() {
  testWidgets('Sobre o Biblio: do Perfil à dedicatória, com os nomes de quem criou e inspirou', (t) async {
    final s = await Screens.open(t);
    await s.show(t, const Scaffold(body: ProfilePage()));
    final line = find.text('Sobre o Biblio');
    await t.scrollUntilVisible(line, 400, scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(line);
    await t.pump();
    await t.tap(line);
    await s.settle(t, 5);
    expect(find.text('A Gualberto'), findsOneWidget);
    for (final x in ['Este aplicativo é dedicado a Gualberto, de onde nasceu sua primeira ideia.', 'Antonio Gabriel Pereira Vasconcelos', 'gabrielvasconcelos094@gmail.com', 'Licenças de código aberto']) {
      await t.scrollUntilVisible(find.text(x), 200, scrollable: find.descendant(of: find.byType(AboutPage), matching: find.byType(Scrollable)).first);
      expect(find.text(x), findsOneWidget);
    }
    await s.close(t);
  });
}
