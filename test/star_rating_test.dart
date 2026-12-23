// A nota em estrelas: toque, arrasto, rolagem que começa em cima delas e leitor
// de tela.
import 'package:biblioteca/core/theme.dart';
import 'package:biblioteca/core/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late List<double?> sent;
  Future<void> show(WidgetTester t, double? start) async {
    sent = [];
    var v = start;
    await t.pumpWidget(MaterialApp(
      theme: buildTheme(kPalettes.first),
      home: Scaffold(
        body: ListView(children: [
          const SizedBox(height: 300),
          Center(
            child: StatefulBuilder(
              builder: (_, set) => StarRating(
                  value: v,
                  size: 40,
                  onChanged: (x) {
                    sent.add(x);
                    set(() => v = x);
                  }),
            ),
          ),
          const SizedBox(height: 1500),
        ]),
      ),
    ));
  }

  Offset at(WidgetTester t, double stars) => t.getTopLeft(find.byType(StarRating)) + Offset(stars * 40 - 8, 20);

  testWidgets('toque: estrela inteira, meia, e de novo na mesma para tirar', (t) async {
    await show(t, null);
    await t.tapAt(at(t, 4));
    await t.pump();
    await t.tapAt(at(t, 3.5));
    await t.pump();
    await t.tapAt(at(t, 3.5));
    await t.pump();
    expect(sent, [4, 3.5, null]);
  });

  testWidgets('arrastar mostra a nota sob o dedo e grava uma vez só, ao soltar', (t) async {
    await show(t, null);
    final g = await t.startGesture(at(t, 1));
    await g.moveBy(const Offset(30, 0));
    await g.moveTo(at(t, 4.5));
    await t.pump();
    expect(find.byIcon(Icons.star_half), findsOneWidget);
    expect(sent, isEmpty);
    await g.up();
    await t.pump();
    expect(sent, [4.5]);
  });

  testWidgets('rolar a página com o dedo nas estrelas não muda a nota', (t) async {
    await show(t, 5);
    final g = await t.startGesture(at(t, 2));
    await t.pump(const Duration(milliseconds: 200));
    for (var i = 0; i < 6; i++) {
      await g.moveBy(const Offset(0, -40));
      await t.pump(const Duration(milliseconds: 16));
    }
    await g.up();
    await t.pumpAndSettle();
    expect(sent, isEmpty);
    expect(t.getTopLeft(find.byType(StarRating)).dy, lessThan(200), reason: 'a página rolou');
  });

  testWidgets('leitor de tela: diz a nota e ajusta de meia em meia', (t) async {
    final handle = t.ensureSemantics();
    await show(t, 4.5);
    final node = t.getSemantics(find.byType(StarRating));
    expect(node, matchesSemantics(label: 'Nota', value: '4,5 de 5', increasedValue: '5 de 5', decreasedValue: '4 de 5', hasIncreaseAction: true, hasDecreaseAction: true));
    t.binding.performSemanticsAction(SemanticsActionEvent(type: SemanticsAction.increase, nodeId: node.id, viewId: t.view.viewId));
    await t.pump();
    expect(sent, [5]);
    handle.dispose();
  });
}
