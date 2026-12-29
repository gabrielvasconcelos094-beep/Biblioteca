// Marcar o progresso a partir do widget e do atalho do ícone, e a ficha sem
// cronômetro nem pausa.
import 'package:biblioteca/domain/snapshot.dart';
import 'package:biblioteca/features/books/book_detail_page.dart';
import 'package:biblioteca/features/shell/main_shell.dart';
import 'package:biblioteca/services/launch_actions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'support/screens.dart';

void main() {
  testWidgets('o widget e o atalho abrem a página para marcar, também os de versões antigas', (t) async {
    final s = await Screens.open(t);
    final launch = LaunchActions();
    addTearDown(launch.dispose);
    final id = s.store.snap.withStatus(BookStatus.reading).first.id;
    await s.show(t, ChangeNotifierProvider<LaunchActions>.value(value: launch, child: const MainShell()));
    for (final target in ['page:$id', 'read:$id', 'read']) {
      launch.open(target);
      await s.settle(t, 6);
      expect(find.byKey(const ValueKey('page-input')), findsOneWidget, reason: target);
      await t.binding.handlePopRoute();
      await s.settle(t, 6);
      expect(find.byKey(const ValueKey('page-input')), findsNothing);
    }
    for (final old in ['timer', 'finish', 'page:999999']) {
      launch.open(old);
      await s.settle(t, 4);
      expect(t.takeException(), isNull, reason: old);
    }
    await s.close(t);
  });

  testWidgets('ficha: atualizar e terminar à mão; o pausado de antes pode continuar', (t) async {
    final s = await Screens.open(t);
    final id = s.ids['Crime e Castigo']!;
    await s.show(t, BookDetailPage(bookId: id));
    expect(find.text('Atualizar progresso'), findsOneWidget);
    expect(find.text('Terminei'), findsOneWidget);
    for (final gone in ['Ler agora', 'Pausar', 'Cronômetro', 'Meu ritmo']) {
      expect(find.text(gone), findsNothing);
    }
    await t.runAsync(() async {
      await s.store.setStatus(id, BookStatus.paused);
      await s.store.reload();
    });
    await s.settle(t, 4);
    await t.tap(find.text('Continuar lendo'));
    await s.settle(t, 5);
    expect(s.store.snap.statusOf(s.store.snap.book(id)!), BookStatus.reading);
    await t.pump(const Duration(seconds: 8));
    await s.close(t);
  });
}
