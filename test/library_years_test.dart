// Na tela: os anos em que se leu, sob a situação; e a lembrança como nota.
import 'package:biblioteca/core/widgets.dart';
import 'package:biblioteca/core/prefs.dart';
import 'package:biblioteca/domain/snapshot.dart';
import 'package:biblioteca/features/library/library_page.dart';
import 'package:biblioteca/features/library/library_view.dart';
import 'package:biblioteca/features/notes/memorize_page.dart';
import 'package:biblioteca/features/notes/note_edit_page.dart';
import 'package:biblioteca/features/notes/review_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/screens.dart';

void main() {
  Finder year(int y) => find.byKey(ValueKey('ano $y'));
  bool on(WidgetTester t, int y) => t.widget<FilterChip>(year(y)).selected;

  /// Dois livros por ler passam a lidos, um em cada ano.
  Future<(Screens, List<String>)> open(WidgetTester t) async {
    final s = await Screens.open(t);
    final names = <String>[];
    await t.runAsync(() async {
      final books = s.store.snap.books.where((b) => s.store.snap.statusOf(b) == BookStatus.notStarted).take(2).toList();
      for (final (i, b) in books.indexed) {
        names.add(b.title);
        await s.store.addPastRead(b.id, finishedAt: DateTime(2011 + i, 5, 9, 12));
      }
      await s.store.setLibrarySort('read:desc');
      await s.store.reload();
    });
    await s.show(t, const Scaffold(body: LibraryPage()));
    return (s, names);
  }

  Future<void> tapYear(WidgetTester t, Screens s, int y) async {
    await t.scrollUntilVisible(year(y), 120, scrollable: find.ancestor(of: year(DateTime.now().year), matching: find.byType(Scrollable)).first);
    await s.settle(t, 2);
    await t.tap(year(y));
    await s.settle(t, 3);
  }

  testWidgets('os anos ficam sob a situação; tocar mostra só o que se leu nele, e um ano solta o outro', (t) async {
    final (s, names) = await open(t);
    final status = find.widgetWithText(FilterChip, 'Lido').evaluate().isEmpty ? find.byType(FilterChip).first : find.widgetWithText(FilterChip, 'Lido');
    final now = DateTime.now().year;
    expect(t.getTopLeft(year(now)).dy, greaterThanOrEqualTo(t.getBottomLeft(status).dy));
    final line = t.getTopLeft(year(now)).dy;

    await tapYear(t, s, 2012);
    expect(on(t, 2012), isTrue);
    expect(find.text('1 livro'), findsOneWidget);
    expect(find.byType(BookCell), findsOneWidget);
    expect(find.text(names[1]), findsWidgets);
    expect(t.getTopLeft(year(2012)).dy, line, reason: 'os anos não saem do lugar');
    expect(find.byType(InputChip), findsNothing, reason: 'o ano marcado já se vê na faixa');

    await tapYear(t, s, 2011);
    expect((on(t, 2011), on(t, 2012)), (true, false));
    expect(find.text('1 livro'), findsOneWidget);
    expect(find.text(names[0]), findsWidgets);
    expect(find.text(names[1]), findsNothing);

    await t.tap(year(2011));
    await s.settle(t, 2);
    expect(on(t, 2011), isFalse, reason: 'tocar de novo mostra todos');
    expect(find.byType(BookCell).evaluate().length, greaterThan(2));
    await s.close(t);
  });

  testWidgets('um livro do ano que já está em releitura continua entre os lidos dele, e o número da faixa é o da lista', (t) async {
    final (s, names) = await open(t);
    await t.runAsync(() async {
      await s.store.startReread(s.store.snap.books.firstWhere((b) => b.title == names[1]).id, startedAt: DateTime.now());
      await s.store.reload();
    });
    await s.settle(t, 3);
    final done = find.byWidgetPredicate((w) => w is FilterChip && w.label is CountLabel && (w.label as CountLabel).name == 'Lido', skipOffstage: false);
    await t.scrollUntilVisible(done, 120, scrollable: find.ancestor(of: find.byKey(const ValueKey('metas'), skipOffstage: false), matching: find.byType(Scrollable)).first);
    await s.settle(t, 2);
    await t.tap(done);
    await s.settle(t, 3);
    expect(find.text(names[1]), findsNothing, reason: 'agora a situação dele é Lendo');
    await tapYear(t, s, 2012);
    expect(on(t, 2012), isTrue);
    expect(t.widget<FilterChip>(done).selected, isTrue);
    expect(find.text('1 livro'), findsOneWidget);
    expect(find.text(names[1]), findsWidgets);
    await s.close(t);
  });

  Finder status(String name) => find.byWidgetPredicate((w) => w is FilterChip && w.label is CountLabel && (w.label as CountLabel).name == name, skipOffstage: false);
  bool picked(WidgetTester t, String name) => t.widget<FilterChip>(status(name)).selected;

  testWidgets('com um ano marcado as situações continuam, com os mesmos números; tocar numa que não é Lido solta o ano e os recolhe', (t) async {
    final (s, _) = await open(t);
    List<String> all() => [
          for (final w in t.widgetList<FilterChip>(find.byType(FilterChip)))
            if (w.label case final CountLabel l) '${l.name} ${l.count}',
        ];
    final before = all();
    expect(before.length, greaterThan(1));
    await tapYear(t, s, 2012);
    expect(all(), before);

    await t.tap(status('Lendo'));
    await s.settle(t, 3);
    expect(picked(t, 'Lendo'), isTrue);
    expect(year(2012), findsNothing, reason: 'só o que se leu tem ano');

    // Voltando a todos, os anos voltam, e o de antes ficou solto.
    await t.tap(status('Lendo'));
    await s.settle(t, 3);
    await tapYear(t, s, 2012);
    expect((on(t, 2012), picked(t, 'Lendo')), (true, false));
    expect(find.byType(BookCell), findsOneWidget);

    await t.scrollUntilVisible(status('Lido'), 60, scrollable: find.ancestor(of: status('Lendo'), matching: find.byType(Scrollable)).first);
    await s.settle(t, 2);
    await t.tap(status('Lido'));
    await s.settle(t, 3);
    expect((on(t, 2012), picked(t, 'Lido')), (true, true), reason: 'Lido convive com o ano');
    expect(find.byType(BookCell), findsOneWidget);
    await s.close(t);
  });

  testWidgets('lembrança: escolhe-se na nota nova, e na revisão ela vem inteira', (t) async {
    final s = await Screens.open(t);
    final id = s.ids['Dom Casmurro']!;
    await s.show(
        t,
        Builder(
          builder: (context) => TextButton(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => NoteEditPage(bookId: id))),
              child: const Text('escrever')),
        ));
    await t.tap(find.text('escrever'));
    await s.settle(t, 5);
    await t.tap(find.text('Lembrança'));
    await s.settle(t, 2);
    await t.enterText(find.byType(TextField).first, 'A varanda da casa antiga');
    await t.tap(find.text('Guardar'));
    await s.settle(t, 6);
    final n = s.store.snap.notesOf(id).firstWhere((n) => n.body.startsWith('A varanda'));
    expect(n.kind, 'memory');

    await s.show(t, ReviewPage(ids: [n.id]));
    expect(find.text('A varanda da casa antiga'), findsOneWidget);
    await s.show(t, const Scaffold(body: MemorizePage()));
    expect(t.takeException(), isNull);
    await s.close(t);
  });

  testWidgets('dar a nota na ficha guarda a nota', (t) async {
    final s = await Screens.open(t);
    final id = s.ids['Dom Casmurro']!;
    await s.show(t, Scaffold(body: Center(child: StarRating(value: null, size: 40, onChanged: (v) => s.store.setRating(id, v)))));
    await t.tapAt(t.getTopLeft(find.byType(StarRating)) + const Offset(50, 20));
    await s.settle(t, 4);
    expect(s.store.snap.book(id)!.rating, 1.5);
    await s.close(t);
  });
}
