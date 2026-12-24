import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../../core/book_tint.dart';
import '../../core/languages.dart';
import '../../core/theme.dart';
import '../../data/app_database.dart';
import '../../domain/days.dart';
import '../../domain/insights.dart';
import '../shelves/spines.dart';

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

/// "7.240", arredondado.
String number(num v) => NumberFormat.decimalPattern('pt_BR').format(v.round());

/// "4,1".
String decimal(double v, [int places = 1]) {
  final t = v.toStringAsFixed(places);
  return (t.endsWith('.0') ? t.substring(0, t.length - 2) : t).replaceAll('.', ',');
}

/// Cor dos dados sem categoria: a do tema, clara o bastante no escuro.
Color dataColor(AppPalette p) => p.mark;

/// Barras verticais finas. Só o maior valor traz o número; os outros aparecem ao
/// tocar.
class Bars extends StatefulWidget {
  final List<double> values;

  /// Rótulo do eixo; vazio = sem rótulo naquela barra.
  final List<String> labels;

  /// Nome por extenso de cada barra, para o toque e o leitor de tela.
  final List<String> names;
  final Color? color;
  final double height;
  final String Function(double)? format;

  /// Só a barra mais alta em cor cheia.
  final bool peak;
  const Bars({super.key, required this.values, required this.labels, this.names = const [], this.color, this.height = 110, this.format, this.peak = false});
  @override
  State<Bars> createState() => _BarsState();
}

class _BarsState extends State<Bars> {
  int? _at;
  @override
  void didUpdateWidget(Bars old) {
    super.didUpdateWidget(old);
    if (old.values.length != widget.values.length) _at = null;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final v = widget.values;
    final top = v.fold<double>(0, math.max);
    final peak = v.indexOf(top);
    final at = _at ?? (top == 0 ? null : peak);
    final color = widget.color ?? dataColor(p);
    String text(double x) => widget.format?.call(x) ?? number(x);
    return SizedBox(
      height: widget.height + 40,
      child: LayoutBuilder(
        builder: (_, box) {
          final slot = box.maxWidth / v.length;
          final gap = v.length > 20 ? 2.0 : math.min(10.0, slot * .28);
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true, // cada barra já diz o seu número
            onTapDown: (d) => setState(() => _at = (d.localPosition.dx / slot).floor().clamp(0, v.length - 1)),
            child: Stack(clipBehavior: Clip.none, children: [
              Positioned(left: 0, right: 0, bottom: 20, child: Container(height: 1, color: p.muted.withValues(alpha: .35))),
              for (var i = 0; i < v.length; i++)
                Positioned(
                  left: slot * i + gap / 2,
                  width: slot - gap,
                  bottom: 21,
                  height: v[i] <= 0 || top == 0 ? 0 : math.max(3, v[i] / top * widget.height),
                  child: Semantics(
                    label: '${widget.names.length > i ? widget.names[i] : widget.labels[i]}: ${text(v[i])}',
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: widget.peak && i != at ? color.withValues(alpha: .38) : (i == at || _at == null ? color : color.withValues(alpha: .55)),
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                      ),
                    ),
                  ),
                ),
              for (var i = 0; i < v.length; i++)
                if (widget.labels[i].isNotEmpty)
                  Positioned(
                    left: slot * i - 14,
                    width: slot + 28,
                    bottom: 0,
                    child: ExcludeSemantics(
                      child: Text(widget.labels[i],
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.visible,
                          textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2),
                          style: TextStyle(fontSize: 11, color: i == at ? p.text : p.muted, fontWeight: i == at ? FontWeight.w700 : null)),
                    ),
                  ),
              if (at != null)
                Positioned.fill(
                  child: IgnorePointer(
                    child: ExcludeSemantics(
                      child: CustomSingleChildLayout(
                        delegate: OverBar(slot * (at + .5), 24 + (top == 0 ? 0 : v[at] / top * widget.height)),
                        child: Text(text(v[at]),
                            maxLines: 1,
                            textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2),
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.text)),
                      ),
                    ),
                  ),
                ),
            ]),
          );
        },
      ),
    );
  }
}

/// Põe o número bem em cima da sua barra. Só se afasta do centro o bastante para
/// não sair do gráfico, e nunca parece ser da barra ao lado.
class OverBar extends SingleChildLayoutDelegate {
  final double center, bottom;
  const OverBar(this.center, this.bottom);
  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) => constraints.loosen();
  @override
  Offset getPositionForChild(Size size, Size childSize) => Offset(
      (center - childSize.width / 2).clamp(0.0, math.max(0.0, size.width - childSize.width)), size.height - bottom - childSize.height);
  @override
  bool shouldRelayout(OverBar old) => old.center != center || old.bottom != bottom;
}

/// Linha com nome, valor e barra proporcional ao maior da lista.
class BarRow extends StatelessWidget {
  final String label, value;
  final String? detail;

  /// 0 a 1.
  final double fraction;

  /// Até onde vai a barra clara, atrás da cheia: 12 livros, 7 lidos.
  final double? whole;
  final Color? color;
  final Widget? leading;
  final VoidCallback? onTap;
  const BarRow({super.key, required this.label, required this.value, required this.fraction, this.whole, this.detail, this.color, this.leading, this.onTap});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(children: [
          if (leading != null) ...[leading!, const SizedBox(width: 12)],
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Expanded(child: Text(label, style: TextStyle(color: p.text, fontWeight: FontWeight.w600))),
                const SizedBox(width: 8),
                Text(value, style: TextStyle(color: p.text, fontWeight: FontWeight.w700)),
              ]),
              const SizedBox(height: 5),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                // O valor já está escrito em cima: o leitor de tela não precisa da porcentagem da barra.
                child: ExcludeSemantics(
                  child: whole == null
                      ? LinearProgressIndicator(
                          value: fraction.clamp(0.0, 1.0),
                          minHeight: 7,
                          backgroundColor: p.muted.withValues(alpha: .16),
                          color: color ?? dataColor(p),
                        )
                      : FractionallySizedBox(
                          widthFactor: whole!.clamp(.02, 1.0),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: (fraction / whole!).clamp(0.0, 1.0),
                              minHeight: 7,
                              backgroundColor: (color ?? dataColor(p)).withValues(alpha: .26),
                              color: color ?? dataColor(p),
                            ),
                          ),
                        ),
                ),
              ),
              if (detail != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(detail!, style: TextStyle(color: p.muted, fontSize: 12.5))),
            ]),
          ),
          if (onTap != null) Padding(padding: const EdgeInsets.only(left: 6), child: Icon(Icons.chevron_right, size: 20, color: p.muted)),
        ]),
      ),
    );
  }
}

/// Uma coluna de [BookPiles].
class Pile {
  final String label, name;
  final List<BookRow> books;
  const Pile(this.label, this.name, this.books);
  int get pages => books.fold(0, (a, b) => a + (b.pageCount ?? 0));
}

/// Os livros lidos, empilhados por mês ou por ano sobre a tábua: cada fatia é um
/// livro, com a cor da capa e a grossura das páginas dele.
class BookPiles extends StatelessWidget {
  final List<Pile> piles;
  final int? selected;
  final ValueChanged<int> onSelect;
  final double height;
  const BookPiles({super.key, required this.piles, required this.selected, required this.onSelect, this.height = 150});

  /// Sem número de páginas, o livro entra com uma grossura média.
  static int _thick(BookRow b) => b.pageCount ?? 200;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final sizes = [for (final x in piles) x.books.fold(0, (a, b) => a + _thick(b))];
    final top = math.max(1, sizes.fold(0, math.max));
    final most = piles.fold(0, (a, x) => math.max(a, x.books.length));
    // a pilha com mais livros também precisa caber com as frestas; com poucos
    // livros, a fatia não engrossa além do que parece um livro
    final scale = math.min(math.max(24.0, height - most) / top, .09);
    final tallest = piles.fold(0.0, (a, x) => math.max(a, x.books.fold(0.0, (t, b) => t + math.max(2.0, _thick(b) * scale) + 1)));
    return Column(children: [
      SizedBox(
        height: tallest + 20,
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (final (i, x) in piles.indexed)
            Expanded(
              child: Semantics(
                button: true,
                selected: i == selected,
                label: '${x.name}: ${x.books.length == 1 ? '1 livro' : '${x.books.length} livros'}, ${number(x.pages)} páginas',
                excludeSemantics: true,
                onTap: () => onSelect(i),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onSelect(i),
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: piles.length > 8 ? 1.5 : 7),
                    child: Column(mainAxisAlignment: MainAxisAlignment.end, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      if (x.books.isNotEmpty)
                        Text('${x.books.length}',
                            textAlign: TextAlign.center,
                            textScaler: TextScaler.noScaling,
                            style: TextStyle(fontSize: 11.5, height: 1.5, fontWeight: i == selected ? FontWeight.w800 : FontWeight.w500, color: i == selected ? p.text : p.muted)),
                      for (final b in x.books.reversed)
                        Container(
                          height: math.max(2.0, _thick(b) * scale),
                          margin: EdgeInsets.only(top: 1, left: (b.id % 3).toDouble(), right: (b.id * 7 % 3).toDouble()),
                          decoration: BoxDecoration(
                            color: bookColor(b),
                            borderRadius: BorderRadius.circular(1.5),
                            border: Border.all(color: Colors.black.withValues(alpha: .18), width: .5),
                          ),
                        ),
                    ]),
                  ),
                ),
              ),
            ),
        ]),
      ),
      const Plank(height: 8),
      const SizedBox(height: 5),
      Row(children: [
        for (final (i, x) in piles.indexed)
          Expanded(
            child: ExcludeSemantics(
              child: Column(children: [
                Text(x.label,
                    textAlign: TextAlign.center,
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(fontSize: 11.5, color: i == selected ? p.text : p.muted, fontWeight: i == selected ? FontWeight.w800 : null)),
                Container(
                  width: 14,
                  height: 3,
                  margin: const EdgeInsets.only(top: 2),
                  decoration: BoxDecoration(color: i == selected ? dataColor(p) : Colors.transparent, borderRadius: BorderRadius.circular(2)),
                ),
              ]),
            ),
          ),
      ]),
    ]);
  }
}

/// O ano dia a dia, uma coluna por semana (segunda em cima). Quanto mais forte a
/// cor, mais se leu naquele dia.
class YearMap extends StatefulWidget {
  final YearHeat heat;
  final DateTime today;
  final DateTime? selected;
  final ValueChanged<DateTime> onSelect;
  const YearMap({super.key, required this.heat, required this.today, required this.selected, required this.onSelect});
  static const cell = 14.0, gap = 3.0, top = 18.0;

  static Color shade(AppPalette p, int level) => level == 0
      ? p.muted.withValues(alpha: .15)
      : Color.lerp(p.card, dataColor(p), const [0.0, .32, .54, .77, 1.0][level])!;

  @override
  State<YearMap> createState() => _YearMapState();
}

class _YearMapState extends State<YearMap> {
  late final DateTime _first = mondayOf(DateTime(widget.heat.year));
  late final int _weeks = daysBetween(_first, DateTime(widget.heat.year, 12, 31)) ~/ 7 + 1;
  late final ScrollController _scroll;

  @override
  void initState() {
    super.initState();
    // Abre mostrando hoje (ou o começo de um ano passado).
    final now = widget.today;
    final week = now.year == widget.heat.year ? daysBetween(_first, now) ~/ 7 : 0;
    _scroll = ScrollController(initialScrollOffset: math.max(0, (week - 17) * (YearMap.cell + YearMap.gap)));
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  DateTime? _dayAt(Offset o) {
    const step = YearMap.cell + YearMap.gap;
    final row = ((o.dy - YearMap.top) / step).floor();
    if (row < 0 || row > 6) return null;
    final d = addDays(_first, (o.dx / step).floor() * 7 + row);
    return d.year != widget.heat.year || d.isAfter(widget.today) ? null : d;
  }

  @override
  Widget build(BuildContext context) {
    const step = YearMap.cell + YearMap.gap;
    return Semantics(
      label: 'Mapa de ${widget.heat.year}: ${widget.heat.activeDays} dias com leitura',
      child: SingleChildScrollView(
        controller: _scroll,
        scrollDirection: Axis.horizontal,
        child: GestureDetector(
          excludeFromSemantics: true,
          onTapUp: (d) {
            if (_dayAt(d.localPosition) case final day?) widget.onSelect(day);
          },
          child: CustomPaint(
            size: Size(_weeks * step, YearMap.top + 7 * step),
            painter: _MapPainter(widget.heat, _first, dayOf(widget.today), widget.selected, context.pal, DefaultTextStyle.of(context).style.fontFamily),
          ),
        ),
      ),
    );
  }
}

class _MapPainter extends CustomPainter {
  final YearHeat heat;
  final DateTime first, today;
  final DateTime? selected;
  final AppPalette p;
  final String? font;
  const _MapPainter(this.heat, this.first, this.today, this.selected, this.p, this.font);

  @override
  void paint(Canvas canvas, Size size) {
    const step = YearMap.cell + YearMap.gap;
    final fill = Paint();
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = p.text;
    for (var d = DateTime(heat.year); d.year == heat.year; d = addDays(d, 1)) {
      final n = daysBetween(first, d);
      final at = Offset(n ~/ 7 * step, YearMap.top + n % 7 * step);
      final r = RRect.fromRectAndRadius(at & const Size.square(YearMap.cell), const Radius.circular(3.5));
      final future = d.isAfter(today);
      fill.color = future ? p.muted.withValues(alpha: .06) : YearMap.shade(p, heat.level(d));
      canvas.drawRRect(r, fill);
      if (d == selected || (selected == null && d == today)) canvas.drawRRect(r.inflate(1), ring);
      if (d.day == 1) {
        final t = TextPainter(
          text: TextSpan(text: DateFormat.MMM('pt_BR').format(d).replaceAll('.', ''), style: TextStyle(fontFamily: font, fontSize: 11, color: p.muted)),
          textDirection: TextDirection.ltr,
        )..layout();
        // o mês que começa no meio da semana é rotulado na semana seguinte
        t.paint(canvas, Offset((n % 7 == 0 ? n ~/ 7 : n ~/ 7 + 1) * step, 0));
        t.dispose();
      }
    }
  }

  @override
  bool shouldRepaint(_MapPainter o) => o.heat != heat || o.selected != selected || o.p != p || o.today != today;
}

/// Barras empilhadas por idioma: cada coluna = rótulo; segmentos = idiomas.
class StackedBars extends StatelessWidget {
  final List<String> labels;
  final List<Map<String?, double>> columns;
  final double height;
  const StackedBars({super.key, required this.labels, required this.columns, this.height = 150});

  static List<MapEntry<String?, double>> _ordered(Map<String?, double> m) {
    int slot(String? c) => c == null ? 99 : (kLanguageSlots.contains(c) ? kLanguageSlots.indexOf(c) : 50);
    return m.entries.where((e) => e.value > 0).toList()..sort((a, b) => slot(a.key).compareTo(slot(b.key)));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final totals = [for (final c in columns) c.values.fold<double>(0, (a, b) => a + b)];
    final max = totals.fold<double>(0, (a, b) => b > a ? b : a);
    return SizedBox(
      height: height + 40,
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        for (var i = 0; i < columns.length; i++)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                if (totals[i] > 0)
                  Text(totals[i] >= 1000 ? '${decimal(totals[i] / 1000)}k' : decimal(totals[i], totals[i] < 10 ? 1 : 0),
                      textScaler: TextScaler.noScaling, softWrap: false, overflow: TextOverflow.visible, style: TextStyle(fontSize: 10, color: p.muted)),
                const SizedBox(height: 2),
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                  child: SizedBox(
                    height: max == 0 ? 2 : (totals[i] / max * height).clamp(2.0, height),
                    child: totals[i] == 0
                        ? ColoredBox(color: p.muted.withValues(alpha: .2), child: const SizedBox.expand())
                        : Column(children: [
                            // sempre na ordem da legenda, com 1 px do cartão entre as fatias
                            for (final (j, e) in _ordered(columns[i]).indexed) ...[
                              if (j > 0) const SizedBox(height: 1),
                              Expanded(
                                flex: (e.value / totals[i] * 1000).round().clamp(1, 1000),
                                child: ColoredBox(color: languageColor(e.key, dark: p.dark), child: const SizedBox.expand()),
                              ),
                            ],
                          ]),
                  ),
                ),
                const SizedBox(height: 4),
                Text(labels[i], textScaler: TextScaler.noScaling, softWrap: false, overflow: TextOverflow.visible, style: TextStyle(fontSize: 11, color: p.muted)),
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
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (i, e) in parts.where((e) => e.$2 > 0).indexed) ...[
            if (i > 0) const SizedBox(width: 2),
            Expanded(flex: (e.$2 / total * 1000).round().clamp(1, 1000), child: ColoredBox(color: e.$1)),
          ],
        ]),
      ),
    );
  }
}

/// Nome do idioma com a cor dele ao lado.
class LanguageDot extends StatelessWidget {
  final String? code;
  final double size;
  const LanguageDot(this.code, {super.key, this.size = 12});
  @override
  Widget build(BuildContext context) =>
      Container(width: size, height: size, decoration: BoxDecoration(color: languageColor(code, dark: context.pal.dark), shape: BoxShape.circle));
}

class LanguageLegend extends StatelessWidget {
  final Iterable<String?> codes;
  const LanguageLegend(this.codes, {super.key});
  @override
  Widget build(BuildContext context) => Wrap(spacing: 14, runSpacing: 6, children: [
        for (final c in codes)
          Row(mainAxisSize: MainAxisSize.min, children: [
            LanguageDot(c, size: 10),
            const SizedBox(width: 5),
            Text(languageLabel(c), style: TextStyle(fontSize: 12.5, color: context.pal.text)),
          ]),
      ]);
}
