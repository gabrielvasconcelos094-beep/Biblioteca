// Dez anos de uso, 50 livros lidos por ano e mais de dois mil no acervo: as contas
// guardadas têm de dar o mesmo que as feitas livro a livro, e as guias que não se
// refazem enquanto escondidas têm de voltar em dia.
import 'package:biblioteca/core/prefs.dart';
import 'package:biblioteca/core/shown.dart';
import 'package:biblioteca/data/library_store.dart';
import 'package:biblioteca/domain/reread.dart';
import 'package:biblioteca/domain/stats.dart';
import 'package:biblioteca/features/shell/main_shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'support/big_library.dart';
import 'support/screens.dart';

class _Title extends StatelessWidget {
  final void Function() built;
  const _Title(this.built);
  @override
  Widget build(BuildContext context) {
    built();
    return Text(context.watch<LibraryStore>().readerName);
  }
}

void main() {
  testWidgets('biblioteca grande: contas iguais e as cinco guias abrem sem erro', (t) async {
    final s = await Screens.open(t);
    await t.runAsync(() async {
      await growLibrary(s.db, s.store);
      await s.store.reload();
    });
    final snap = s.store.snap;
    expect(snap.books.length, greaterThan(2300));

    for (var y = 2017; y <= DateTime.now().year; y++) {
      for (var m = 1; m <= 12; m++) {
        final r = DateRange.month(y, m), fast = totals(snap, r);
        var slow = Metrics();
        for (final b in snap.books) {
          slow = slow + bookMetrics(snap, b, r);
        }
        expect((fast.books, fast.pages, fast.seconds), (slow.books, slow.pages, slow.seconds), reason: '$m/$y');
      }
    }
    for (final b in snap.books) {
      final names = [
        ...snap.tagNamesOf(b.id),
        for (final c in snap.collections) if (snap.collectionIdsOf(b.id).contains(c.id)) c.name,
      ];
      final found = [for (final r in Reread.values) if (names.any(r.named)) r];
      expect(rereadOf(snap, b), found.length == 1 ? found.single : null, reason: b.title);
    }

    await s.show(t, const MainShell());
    for (final tab in ['Biblioteca', 'Números', 'Acervo', 'Perfil', 'Início']) {
      await t.tap(find.text(tab).last);
      await s.settle(t, 4);
      expect(t.takeException(), isNull, reason: tab);
    }
    await s.close(t);
  });

  testWidgets('escondida não se refaz; ao voltar, está em dia', (t) async {
    final s = await Screens.open(t, sample: false);
    var builds = 0;
    late StateSetter set;
    var on = true;
    final child = WhenShown(child: _Title(() => builds++));
    await s.show(t, StatefulBuilder(builder: (_, f) {
      set = f;
      return TickerMode(enabled: on, child: child);
    }));
    Future<void> name(String n) async {
      await t.runAsync(() async {
        await s.store.setReaderName(n);
        await s.store.reload();
      });
      await s.settle(t, 2);
    }

    await name('Ana');
    expect(find.text('Ana'), findsOneWidget);
    set(() => on = false);
    await t.pump();
    final before = builds;
    await name('Bia');
    await name('Caio');
    expect(builds, before);
    set(() => on = true);
    await t.pump();
    expect(find.text('Caio'), findsOneWidget);
    await name('Davi');
    expect(find.text('Davi'), findsOneWidget);
    // Coberta por outra página inteira, e de volta.
    final nav = t.state<NavigatorState>(find.byType(Navigator).first);
    nav.push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('por cima'))));
    await s.settle(t, 8);
    await name('Eva');
    nav.pop();
    await s.settle(t, 8);
    expect(find.text('Eva'), findsOneWidget);
    await s.close(t);
  });
}
