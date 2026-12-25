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
    expect(t.state<StarRatingState>(find.byType(StarRating)).shown, 4.5);
    expect(sent, isEmpty);
    await g.up();
    await t.pump();
    expect(sent, [4.5]);
  });

  testWidgets('dar a nota anima as estrelas, e a animação acaba', (t) async {
    await show(t, null);
    StarRatingState state() => t.state<StarRatingState>(find.byType(StarRating));
    await t.tapAt(at(t, 5));
    await t.pump(const Duration(milliseconds: 16));
    await t.pump(const Duration(milliseconds: 60));
    expect(state().moving, isTrue);
    await t.pumpAndSettle();
    expect(state().moving, isFalse);
    expect(sent, [5]);
    // Com o dedo parado em cima, espera sem gastar bateria.
    final g = await t.startGesture(at(t, 1));
    await g.moveBy(const Offset(30, 0));
    await g.moveTo(at(t, 3));
    await t.pumpAndSettle();
    expect(state().moving, isFalse);
    await g.up();
    await t.pumpAndSettle();
    expect(state().moving, isFalse);
    expect(sent, [5, 3]);
  });

  testWidgets('com as animações do sistema desligadas, só o desenho muda', (t) async {
    t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await show(t, null);
    await t.tapAt(at(t, 5));
    await t.pump();
    final state = t.state<StarRatingState>(find.byType(StarRating));
    expect(state.moving, isFalse);
    expect(state.shown, 5);
    expect(sent, [5]);
  });

  testWidgets('a nota dada já se vê enquanto é gravada; se não for guardada, volta a que estava', (t) async {
    await t.pumpWidget(MaterialApp(
      theme: buildTheme(kPalettes.first),
      home: Scaffold(body: Center(child: StarRating(value: 5, size: 40, onChanged: (_) {}))),
    ));
    final state = t.state<StarRatingState>(find.byType(StarRating));
    await t.tapAt(at(t, 3));
    await t.pump(const Duration(milliseconds: 16));
    expect(state.shown, 3);
    await t.pumpAndSettle();
    expect(state.shown, 5);
  });

  testWidgets('sair da tela no meio da animação não quebra', (t) async {
    await show(t, 2);
    await t.tapAt(at(t, 4));
    await t.pump(const Duration(milliseconds: 40));
    await t.pumpWidget(const SizedBox());
    expect(t.takeException(), isNull);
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
