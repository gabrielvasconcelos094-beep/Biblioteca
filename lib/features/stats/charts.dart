import 'package:flutter/material.dart';

import '../../core/theme.dart';

/// Cor fixa por idioma: a mesma cor em todos os gráficos, nunca por ordem ou
/// por hash (dois idiomas não podem cair na mesma cor). Paleta categórica
/// validada para daltonismo (skill de dataviz), com degraus próprios para o
/// fundo escuro. Idiomas fora da lista e "não informado" ficam em cinza neutro,
/// identificados pela legenda.
const kLanguageSlots = ['pt', 'en', 'es', 'fr', 'it', 'de', 'ja', 'ru'];
const _slotsLight = [
  Color(0xFF257DE0), Color(0xFFF47230), Color(0xFF00B894), Color(0xFFF2A600),
  Color(0xFFEE7FAC), Color(0xFF008A17), Color(0xFF6A4CE2), Color(0xFFEC4647),
];
const _slotsDark = [
  Color(0xFF338CED), Color(0xFFE76624), Color(0xFF00A888), Color(0xFFD28E05),
  Color(0xFFE24D8B), Color(0xFF0AAC23), Color(0xFF9887EF), Color(0xFFEB6263),
];

Color languageColor(String? code, {bool dark = false}) {
  final i = code == null ? -1 : kLanguageSlots.indexOf(code);
  if (i < 0) return dark ? const Color(0xFF7D838A) : const Color(0xFF9AA0A6);
  return (dark ? _slotsDark : _slotsLight)[i];
}

/// Barras simples (um valor por rótulo).
class SimpleBars extends StatelessWidget {
  final List<double> values;
  final List<String> labels;
  final Color? color;
  final double height;
  final String Function(double)? format;
  const SimpleBars({super.key, required this.values, required this.labels, this.color, this.height = 150, this.format});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final max = values.fold<double>(0, (a, b) => b > a ? b : a);
    return SizedBox(
      height: height + 34,
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        for (var i = 0; i < values.length; i++)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                // Rótulo seletivo: só o maior valor (os demais se leem pela altura).
                if (values[i] > 0 && values[i] == max)
                  Text(format?.call(values[i]) ?? values[i].round().toString(),
                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: p.text)),
                const SizedBox(height: 2),
                Container(
                  height: max == 0 ? 2 : (values[i] / max * height).clamp(2.0, height),
                  decoration: BoxDecoration(
                    color: values[i] == 0 ? p.muted.withValues(alpha: .2) : (color ?? p.primary),
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                  ),
                ),
                const SizedBox(height: 4),
                Text(labels[i], style: TextStyle(fontSize: 10, color: p.muted)),
              ]),
            ),
          ),
      ]),
    );
  }
}

/// Barras empilhadas por idioma: cada coluna = rótulo; segmentos = idiomas.
class StackedBars extends StatelessWidget {
  final List<String> labels;
  final List<Map<String?, double>> columns;
  final double height;
  const StackedBars({super.key, required this.labels, required this.columns, this.height = 160});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final totals = [for (final c in columns) c.values.fold<double>(0, (a, b) => a + b)];
    final max = totals.fold<double>(0, (a, b) => b > a ? b : a);
    return SizedBox(
      height: height + 34,
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        for (var i = 0; i < columns.length; i++)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                if (totals[i] > 0)
                  Text(totals[i] % 1 == 0 ? totals[i].round().toString() : totals[i].toStringAsFixed(1).replaceAll('.', ','),
                      style: TextStyle(fontSize: 9, color: p.muted)),
                const SizedBox(height: 2),
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(5)),
                  child: SizedBox(
                    height: max == 0 ? 2 : (totals[i] / max * height).clamp(2.0, height),
                    child: totals[i] == 0
                        ? ColoredBox(color: p.muted.withValues(alpha: .2), child: const SizedBox.expand())
                        : Column(children: [
                            for (final e in columns[i].entries.where((e) => e.value > 0))
                              Expanded(flex: (e.value / totals[i] * 1000).round().clamp(1, 1000), child: ColoredBox(color: languageColor(e.key, dark: context.pal.dark), child: const SizedBox.expand())),
                          ]),
                  ),
                ),
                const SizedBox(height: 4),
                Text(labels[i], style: TextStyle(fontSize: 10, color: p.muted)),
              ]),
            ),
          ),
      ]),
    );
  }
}

/// Barra horizontal de proporções.
class ShareBar extends StatelessWidget {
  final List<(Color, double)> parts;
  const ShareBar({super.key, required this.parts});
  @override
  Widget build(BuildContext context) {
    final total = parts.fold<double>(0, (a, b) => a + b.$2);
    if (total == 0) return const SizedBox(height: 12);
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: SizedBox(
        height: 14,
        // 2 px de fundo entre os segmentos: cores vizinhas não se fundem.
        child: Row(children: [
          for (final (i, e) in parts.where((e) => e.$2 > 0).indexed) ...[
            if (i > 0) const SizedBox(width: 2),
            Expanded(flex: (e.$2 / total * 1000).round().clamp(1, 1000), child: ColoredBox(color: e.$1)),
          ],
        ]),
      ),
    );
  }
}
