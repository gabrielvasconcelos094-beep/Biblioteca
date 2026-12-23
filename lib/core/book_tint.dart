import 'package:flutter/material.dart';

import '../data/app_database.dart';
import 'theme.dart';
import 'widgets.dart';

/// Cor do livro: a predominante da capa ou a do tecido da encadernação gerada.
Color bookColor(BookRow b) => b.coverColor != null ? Color(b.coverColor!) : BookCoverArt.clothFor(b.title);

/// Tom profundo da cor do livro, escuro o bastante para texto branco por cima.
/// Capa branca ou cinza não vira um cabeçalho cinza: puxa para a cor do tema.
Color bookInk(BookRow b, AppPalette p) {
  final h = HSLColor.fromColor(bookColor(b));
  final deep = h
      .withSaturation((h.saturation * .85).clamp(0.0, .58))
      .withLightness((h.lightness * .5).clamp(.17, .27))
      .toColor();
  return h.saturation < .14 ? Color.lerp(deep, p.primaryDark, .65)! : deep;
}

/// Preto ou branco, o que se lê melhor sobre [c].
Color inkOn(Color c) => c.computeLuminance() > .36 ? const Color(0xFF1E1A16) : const Color(0xFFFFFBF3);
