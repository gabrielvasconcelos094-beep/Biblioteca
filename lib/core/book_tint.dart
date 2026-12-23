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

/// As cores de vários livros lado a lado: capas parecidas ganham tons que se
/// distinguem.
List<Color> bookMarks(List<BookRow> books, Color bg) {
  final out = <Color>[];
  final seen = <int, Color>{}; // releitura no mesmo mês continua com a mesma cor
  double gap(Color a, Color b) => (a.r - b.r).abs() + (a.g - b.g).abs() + (a.b - b.b).abs();
  for (final b in books) {
    final c = seen[b.id] ??= () {
      final first = bookMark(b, bg);
      final h = HSLColor.fromColor(first);
      final tries = [
        first,
        for (final d in const [.18, -.14, .3]) h.withLightness((h.lightness + d).clamp(.12, .88)).toColor(),
        for (final d in const [40.0, 320.0, 80.0]) h.withHue((h.hue + d) % 360).withSaturation(h.saturation < .25 ? .35 : h.saturation).toColor(),
      ];
      return tries.firstWhere((c) => seen.values.every((o) => gap(c, o) > .3), orElse: () => first);
    }();
    out.add(c);
  }
  return out;
}

/// Cor do livro para um traço fino sobre [bg]: a mesma, clareada ou escurecida
/// só até se destacar do fundo.
Color bookMark(BookRow b, Color bg) {
  double contrast(Color c) {
    final x = c.computeLuminance(), y = bg.computeLuminance();
    return x > y ? (x + .05) / (y + .05) : (y + .05) / (x + .05);
  }

  final h = HSLColor.fromColor(bookColor(b));
  final step = bg.computeLuminance() > .3 ? -.04 : .04;
  var c = h.toColor();
  for (var l = h.lightness; contrast(c) < 2.6 && l > .04 && l < .96; l += step) {
    c = h.withLightness((l + step).clamp(0.0, 1.0)).toColor();
  }
  return c;
}
