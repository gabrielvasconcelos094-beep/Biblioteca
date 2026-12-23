// Passeio por todas as telas com a biblioteca de exemplo: nenhuma pode lançar
// erro de layout. Com VISUAL=1 também gera capturas; TOUR=a,b limita as telas.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'support/screens.dart';
import 'support/tour.dart';

void main() {
  final only = (Platform.environment['TOUR'] ?? '').split(',').where((e) => e.isNotEmpty).toSet();
  for (final x in tourScreens) {
    testWidgets('tela ${x.name}', skip: only.isNotEmpty && !only.contains(x.name), (t) async {
      await x.visit(t, await Screens.open(t, sources: x.sources?.call(), roles: x.roles));
    });
  }
}
