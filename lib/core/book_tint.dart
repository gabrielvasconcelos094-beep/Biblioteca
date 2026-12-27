import 'package:flutter/material.dart';

import '../data/app_database.dart';
import 'theme.dart';
import 'widgets.dart';

/// Cor do livro: a predominante da capa ou a do tecido da encadernação gerada.
Color bookColor(BookRow b) => b.coverColor != null ? Color(b.coverColor!) : BookCoverArt.clothFor(b.title);

/// Cor da lombada: a que a pessoa disse ou, sem ela, a da capa.
Color spineOf(BookRow b) => b.spineColor != null ? Color(b.spineColor!) : bookColor(b);

/// Tom profundo da cor do livro, escuro o bastante para texto branco por cima,
/// inclusive o de apoio (`white70`). Capa branca ou cinza não vira um cabeçalho
/// cinza: puxa para a cor do tema.
Color bookInk(BookRow b, AppPalette p) {
  final h = HSLColor.fromColor(bookColor(b));
  var deep = h
      .withSaturation((h.saturation * .85).clamp(0.0, .58))
      .withLightness((h.lightness * .5).clamp(.17, .27))
      .toColor();
  if (h.saturation < .14) deep = Color.lerp(deep, p.primaryDark, .65)!;
  // Amarelo e verde continuam claros mesmo com pouca luz. O degradê das telas
  // clareia até 7% no alto, e é lá que fica o texto.
  bool reads(Color c) {
    final top = Color.lerp(c, Colors.white, .07)!;
    return contrastOf(Color.lerp(top, Colors.white, .7)!, top) >= 4.5;
  }

  while (!reads(deep)) {
    deep = Color.lerp(deep, Colors.black, .05)!;
  }
  return deep;
}

/// Claro ou escuro, o que se lê melhor sobre [c]. Empate técnico fica com o
/// claro, que é como as lombadas costumam ser.
Color inkOn(Color c) {
  const light = Color(0xFFFFFBF3), dark = Color(0xFF1E1A16);
  final l = contrastOf(light, c);
  return l >= 4.5 || l >= contrastOf(dark, c) ? light : dark;
}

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
  final h = HSLColor.fromColor(bookColor(b));
  final step = bg.computeLuminance() > .3 ? -.04 : .04;
  var c = h.toColor();
  for (var l = h.lightness; contrastOf(c, bg) < 2.6 && l > .04 && l < .96; l += step) {
    c = h.withLightness((l + step).clamp(0.0, 1.0)).toColor();
  }
  return c;
}
