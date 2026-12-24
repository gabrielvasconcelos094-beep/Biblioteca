// Os cinco favoritos do ano e o nome de quem lê.
import 'package:biblioteca/core/prefs.dart';
import 'package:biblioteca/domain/favorites.dart';
import 'package:biblioteca/domain/goals.dart';
import 'package:biblioteca/domain/rewind.dart';
import 'package:biblioteca/features/books/book_detail_page.dart';
import 'package:biblioteca/features/library/library_view.dart' show MiniStars;
import 'package:biblioteca/features/rewind/favorites_page.dart';
import 'package:biblioteca/features/settings/settings_page.dart';
import 'package:biblioteca/features/shell/main_shell.dart';
import 'package:biblioteca/features/welcome/welcome_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/screens.dart';
import 'support/visual.dart';

final _year = DateTime.now().year;

void main() {
  setUpAll(loadVisualFonts);

  testWidgets('a escolha manda na retrospectiva e na cerimônia, em ordem, e sem ela valem as notas', (t) async {
    final s = await Screens.open(t);
    final all = favoriteCandidates(s.store.snap, _year);
    final byRating = yearStory(s.store.snap, _year);
    expect(byRating.picked, isFalse);
    expect(byRating.favorites.length, lessThanOrEqualTo(5));
    final last = all.reversed.take(6).toList();
    await t.runAsync(() async {
      await s.store.setFavorites(_year, [for (final b in last) b.id]);
      await s.store.reload();
    });
    final y = yearStory(s.store.snap, _year);
    expect(y.picked, isTrue);
    expect([for (final b in y.favorites) b.id], [for (final b in last.take(5)) b.id]);
    expect(yearRecap(s.store.snap, s.store.snap.settings, _year, DateTime.now()).favorite!.id, last.first.id);
    expect(pickedFavorites(s.store.snap, _year - 1), isEmpty, reason: 'cada ano tem os seus');

    // Livro apagado sai sozinho; tirar todos devolve a vez às notas.
    await t.runAsync(() async {
      await (s.db.delete(s.db.books)..where((b) => b.id.equals(last.first.id))).go();
      await s.store.reload();
    });
    expect(pickedFavorites(s.store.snap, _year).first.id, last[1].id);
    await t.runAsync(() async {
      await s.store.setFavorites(_year, []);
      await s.store.reload();
    });
    expect(yearStory(s.store.snap, _year).picked, isFalse);
    await s.close(t);
  });

  testWidgets('tocar escolhe, o sexto não entra, arrastar troca a ordem e tocar de novo tira', (t) async {
    final s = await Screens.open(t, size: const Size(1600, 4800), ratio: 2);
    final all = favoriteCandidates(s.store.snap, _year);
    List<int> saved() => parseIdList(s.store.snap.settings[favoritesKey(_year)]);
    await s.show(t, FavoritesPage(year: _year));
    for (var i = 0; i < 6; i++) {
      await t.tap(find.byType(MiniStars).at(i));
      await s.settle(t, 2);
    }
    expect(saved(), [for (final b in all.take(5)) b.id]);
    expect(find.textContaining('Já são cinco'), findsOneWidget);

    final first = t.getCenter(find.byKey(ValueKey(all[0].id))), third = t.getCenter(find.byKey(ValueKey(all[2].id)));
    final g = await t.startGesture(first);
    await t.pump(const Duration(milliseconds: 700));
    await g.moveTo(first + const Offset(20, 0));
    await t.pump(const Duration(milliseconds: 100));
    for (final to in [first + const Offset(80, 0), third, third + const Offset(30, 0)]) {
      await g.moveTo(to);
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
    }
    await g.up();
    await s.settle(t, 14);
    final order = saved();
    expect(order.first, all[1].id, reason: 'o primeiro saiu do lugar');
    expect(order.toSet(), {for (final b in all.take(5)) b.id});
    // o que se vê é o que ficou guardado
    final seen = [...order]..sort((a, b) => t.getCenter(find.byKey(ValueKey(a))).dx.compareTo(t.getCenter(find.byKey(ValueKey(b))).dx));
    expect(seen, order);

    await t.tap(find.byType(MiniStars).at(1));
    await s.settle(t, 6);
    expect(saved(), order.skip(1).toList());
    await s.close(t);
  });

  testWidgets('pela ficha do livro terminado', (t) async {
    final s = await Screens.open(t);
    final id = favoriteCandidates(s.store.snap, _year).last.id;
    await s.show(t, BookDetailPage(bookId: id));
    final row = find.text('Favorito de $_year');
    await Scrollable.ensureVisible(t.element(row), alignment: .5);
    await s.settle(t, 2);
    await t.tap(row);
    await s.settle(t);
    expect(pickedFavorites(s.store.snap, _year).single.id, id);
    expect(find.text('É o livro do ano'), findsOneWidget);
    await s.close(t);
  });

  testWidgets('o app pergunta o nome uma vez, cumprimenta com ele e deixa trocar', (t) async {
    final s = await Screens.open(t, sample: false);
    const home = WelcomeGate(child: MainShell());
    await s.show(t, home);
    expect(find.byType(MainShell), findsNothing);
    await t.enterText(find.byType(TextField), '  Ana Clara ');
    await t.pump();
    expect(find.textContaining(', Ana'), findsOneWidget);
    await t.tap(find.text('Entrar na biblioteca'));
    await s.settle(t, 8);
    expect(s.store.readerName, 'Ana Clara');
    expect(find.byType(WelcomePage), findsNothing);
    expect(find.textContaining(', Ana'), findsOneWidget);

    await s.show(t, const SettingsPage());
    await t.tap(find.text('Seu nome'));
    await s.settle(t, 3);
    await t.enterText(find.byType(TextField), '');
    await t.tap(find.text('Salvar'));
    await s.settle(t);
    expect(s.store.readerName, '');
    await s.show(t, home);
    expect(find.byType(MainShell), findsOneWidget, reason: 'já respondeu: não pergunta de novo');
    await s.close(t);
  });

  testWidgets('dá para entrar sem dizer o nome', (t) async {
    final s = await Screens.open(t, sample: false);
    await s.show(t, const WelcomeGate(child: MainShell()));
    await t.tap(find.text('Prefiro não dizer'));
    await s.settle(t, 8);
    expect(find.byType(MainShell), findsOneWidget);
    expect(s.store.readerName, '');
    await s.close(t);
  });
}
