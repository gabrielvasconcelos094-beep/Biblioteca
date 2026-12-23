// Passeio por todas as telas com a biblioteca de exemplo: nenhuma pode lançar
// erro de layout, e tudo o que se toca tem nome para quem ouve a tela
// (TalkBack). Com VISUAL=1 também gera capturas; TOUR=a,b limita as telas.
import 'dart:io';
import 'dart:ui' show SemanticsAction, Tristate;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/screens.dart';
import 'support/tour.dart';

void main() {
  final only = (Platform.environment['TOUR'] ?? '').split(',').where((e) => e.isNotEmpty).toSet();
  for (final x in tourScreens) {
    testWidgets('tela ${x.name}', skip: only.isNotEmpty && !only.contains(x.name), (t) async {
      final spoken = t.ensureSemantics();
      final s = await Screens.open(t, sources: x.sources?.call(), roles: x.roles);
      s.onShot = (t, name) async {
        await expectLater(t, meetsGuideline(labeledTapTargetGuideline), reason: name);
        final (dead, odd) = _heard(t);
        expect(dead, isEmpty, reason: '$name: anunciado como botão, mas quem usa o leitor de tela não consegue tocar');
        expect(odd, isEmpty, reason: '$name: nome com sobras, lido em voz alta como está');
      };
      await x.visit(t, s);
      spoken.dispose();
    });
  }
}

/// O que o leitor de tela ouviria de errado: o que se diz botão, está ligado e
/// não aceita toque; e nomes com sobras de um campo vazio (", ." ou "null") ou
/// números longe do que contam.
(List<String>, List<String>) _heard(WidgetTester t) {
  final dead = <String>[], odd = <String>[];
  final leftover = RegExp(r'[,(] ?[.,;)]|^[,.;] |, $|\bnull\b|Instance of');
  // "19" sozinho, longe de "livros". Um ano sozinho se entende.
  final loose = RegExp(r'^(?!(19|20)\d\d$)[\d.,]+( ?(h|min|%))?$');
  void look(SemanticsNode n) {
    final d = n.getSemanticsData();
    final f = d.flagsCollection;
    if (f.isButton && f.isEnabled != Tristate.isFalse && !f.isHidden && !d.hasAction(SemanticsAction.tap)) dead.add(d.label);
    for (final x in [d.label, d.value, d.hint]) {
      if (leftover.hasMatch(x)) odd.add(x);
    }
    if (!f.isButton && loose.hasMatch(d.label)) odd.add(d.label);
    n.visitChildren((c) {
      look(c);
      return true;
    });
  }

  look(t.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!);
  return (dead, odd);
}
