import 'package:flutter/material.dart';

import '../../core/theme.dart';

/// Cor estável por idioma (mesma cor em todos os gráficos).
Color languageColor(String? code) {
  const palette = [
    Color(0xFF3B739F), Color(0xFFE07A5F), Color(0xFF3E8E5A), Color(0xFFF3C11D),
    Color(0xFF8B5FBF), Color(0xFF2A9D8F), Color(0xFFD1495B), Color(0xFF6C757D),
    Color(0xFFEDAE49), Color(0xFF00798C), Color(0xFFA1C181), Color(0xFFB5838D),
  ];
  if (code == null) return const Color(0xFF9E9E9E);
  return palette[code.codeUnits.fold<int>(0, (a, c) => a * 31 + c) % palette.length];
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
                if (values[i] > 0)
                  Text(format?.call(values[i]) ?? values[i].round().toString(), style: TextStyle(fontSize: 9, color: p.muted)),
                const SizedBox(height: 2),
                Container(
                  height: max == 0 ? 2 : (values[i] / max * height).clamp(2.0, height),
                  decoration: BoxDecoration(
                    color: values[i] == 0 ? p.muted.withValues(alpha: .2) : (color ?? p.primary),
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(5)),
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
                  Text(totals[i] % 1 == 0 ? totals[i].round().toString() : totals[i].toStringAsFixed(1),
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
                              Expanded(flex: (e.value / totals[i] * 1000).round().clamp(1, 1000), child: ColoredBox(color: languageColor(e.key), child: const SizedBox.expand())),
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
        child: Row(children: [
          for (final e in parts.where((e) => e.$2 > 0)) Expanded(flex: (e.$2 / total * 1000).round().clamp(1, 1000), child: ColoredBox(color: e.$1)),
        ]),
      ),
    );
  }
}
