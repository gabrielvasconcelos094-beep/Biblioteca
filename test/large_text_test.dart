// As mesmas telas num celular estreito e com a letra do sistema grande: nada
// pode estourar nem ficar cortado.
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/screens.dart';
import 'support/tour.dart';
import 'support/visual.dart';

void main() {
  final only = (Platform.environment['TOUR'] ?? '').split(',').where((e) => e.isNotEmpty).toSet();
  setUpAll(loadVisualFonts);
  for (final x in tourScreens) {
    testWidgets('letra grande: ${x.name}', skip: only.isNotEmpty && !only.contains(x.name), (t) async {
      t.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await x.visit(t, await Screens.open(t, sources: x.sources?.call(), roles: x.roles, size: const Size(720, 1440), ratio: 2));
    });
  }
}
