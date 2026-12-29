// Na tela: informar uma data de cada vez, começar outra leitura e achar cada uma.
import 'package:biblioteca/domain/library_query.dart';
import 'package:biblioteca/domain/reread.dart';
import 'package:biblioteca/domain/snapshot.dart';
import 'package:biblioteca/features/books/book_detail_page.dart';
import 'package:biblioteca/features/books/finish_date.dart';
import 'package:biblioteca/features/recovery/recovery_page.dart';
import 'package:biblioteca/services/recovery.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/screens.dart';

void main() {
  Future<void> press(WidgetTester t, Screens s, Finder f) async {
    await t.scrollUntilVisible(f, 200, scrollable: find.byType(Scrollable).first);
    await Scrollable.ensureVisible(t.element(f), alignment: .5);
    await s.settle(t, 2);
    await t.tap(f);
    await s.settle(t, 6);
  }

  testWidgets('início no próprio dia do término, informado na ficha, fica guardado', (t) async {
    final s = await Screens.open(t);
    final id = s.ids['Siddhartha']!;
    final end = DateTime(2023, 1, 22);
    await t.runAsync(() async {
      for (final r in s.store.snap.readsOf(id)) {
        await s.store.deleteRead(r);
      }
      await s.store.addPastRead(id, finishedAt: end); // como vem de um arquivo
      await s.store.reload();
    });
    await s.show(t, BookDetailPage(bookId: id));
    await press(t, s, find.text('Mudar as datas'));
    final start = find.byWidgetPredicate((w) => w is DateField && w.label == 'Início da leitura');
    expect(t.widget<DateField>(start).value, isNull);
    await t.tap(start);
    await s.settle(t, 5);
    // O calendário abre no término e não passa dele.
    await t.tap(find.text('OK'));
    await s.settle(t, 5);
    expect(t.widget<DateField>(start).value, isNotNull);
    await t.tap(find.text('Salvar datas'));
    await s.settle(t, 8);
    final r = s.store.snap.latestRead(id)!;
    expect((startKnown(r), r.startedAt, r.finishedAt), (true, end, end));
    await s.close(t);
  });

  testWidgets('ler de novo: outro ciclo, com o seu começo, e a lista das leituras', (t) async {
    final s = await Screens.open(t);
    final id = s.ids['Siddhartha']!;
    await t.runAsync(() async {
      for (final r in s.store.snap.readsOf(id)) {
        await s.store.deleteRead(r);
      }
      await s.store.addPastRead(id, startedAt: DateTime(2020, 1, 2), finishedAt: DateTime(2020, 2, 3, 12));
      await s.store.setReread(id, Reread.again);
      await s.store.reload();
    });
    await s.show(t, BookDetailPage(bookId: id));
    expect(find.text('Leituras'), findsNothing, reason: 'com uma só, o cartão de cima já diz tudo');
    await press(t, s, find.text('Ler de novo'));
    expect(find.text('2ª leitura'), findsOneWidget);
    await t.tap(find.text('Estou lendo, não lembro desde quando'));
    await s.settle(t, 10);
    var [first, second] = s.store.snap.readsOf(id);
    expect((first.startedAt, first.status, second.status, startKnown(second)), (DateTime(2020, 1, 2), 'done', 'reading', false));
    expect(rereadOf(s.store.snap, s.store.snap.book(id)!), Reread.again, reason: 'fica marcado até a pessoa desmarcar');
    expect(find.text('2ª leitura deste livro.'), findsOneWidget);
    expect(find.text('Informar o início'), findsOneWidget);
    await t.scrollUntilVisible(find.text('Leituras'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('Sem data de início'), findsOneWidget);
    expect(find.textContaining('De 02/01/2020 a 03/02/2020'), findsOneWidget);
    // Apagar a segunda deixa a primeira como estava.
    await press(t, s, find.byTooltip('Opções da 2ª leitura'));
    await t.tap(find.text('Apagar esta leitura'));
    await s.settle(t, 10);
    expect(s.store.snap.readsOf(id).single.id, first.id);
    await s.close(t);
  });

  test('nos filtros, "Lido em" vem antes de "Idioma"', () {
    expect(Facet.values.indexOf(Facet.readYear), Facet.values.indexOf(Facet.language) - 1);
  });

  testWidgets('se a biblioteca não abre, o app diz isso e oferece a última cópia', (t) async {
    final s = await Screens.open(t);
    await t.runAsync(() => s.autoBackup.save(now: DateTime(2026, 5, 1)));
    var tried = 0, back = 0;
    await s.show(t, RecoveryPage(recovery: Recovery(s.dir), retry: () async => tried++, goBack: (_) async => back++));
    expect(find.text('A sua biblioteca não abriu'), findsOneWidget);
    await t.tap(find.text('Tentar de novo'));
    await s.settle(t, 3);
    await t.tap(find.textContaining('Voltar à última cópia'));
    await s.settle(t, 4);
    await t.tap(find.text('Voltar à cópia'));
    await s.settle(t, 4);
    expect((tried, back), (1, 1));
    await s.close(t);
  });
}
