import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../core/app_logo.dart';
import '../../core/prefs.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../data/library_store.dart';
import '../../domain/goals.dart';
import '../../domain/reading_plan.dart';

/// Cores da cerimônia (derivadas do tema verde-azulado e do amarelo do marcador).
abstract final class GoalColors {
  static const ink = Color(0xFF0E3B3C); // texto datilografado
  static const paper = Color(0xFFFBF6EA); // ficha
  static const rule = Color(0xFFB9D7D7); // pauta azul-esverdeada
  static const margin = Color(0xFFE59A8C); // margem vermelha da ficha
  static const stamp = Color(0xFFB8432F); // tinta do carimbo
  static const gold = BibliotecaColors.secondary;
}

/// Verde na frente do plano, vermelho atrás: nunca sozinho, sempre com o texto.
Color paceColor(AppPalette p, int days) => days == 0
    ? p.text
    : days > 0
    ? (p.dark ? const Color(0xFF7FD1A6) : const Color(0xFF257A54))
    : (p.dark ? const Color(0xFFF0927F) : const Color(0xFFB8432F));

/// Confete desenhado à mão (sem pacote). Dispara ao montar e some sozinho.
/// Respeita "remover animações" do sistema.
class ConfettiBurst extends StatefulWidget {
  final int count;
  final Duration duration;
  const ConfettiBurst({super.key, this.count = 160, this.duration = const Duration(milliseconds: 3400)});
  @override
  State<ConfettiBurst> createState() => _ConfettiBurstState();
}

class _Bit {
  final double x, vx, vy, spin, size, phase;
  final Color color;
  final int shape; // 0 retângulo, 1 círculo, 2 fita
  _Bit(this.x, this.vx, this.vy, this.spin, this.size, this.phase, this.color, this.shape);
}

class _ConfettiBurstState extends State<ConfettiBurst> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.duration);
  late final List<_Bit> _bits;

  @override
  void initState() {
    super.initState();
    final r = math.Random(7);
    const colors = [
      Color(0xFFF3C11D),
      Color(0xFFFFFFFF),
      Color(0xFF7FD1CF),
      Color(0xFFE8826E),
      Color(0xFFFFE08A),
      Color(0xFF33999A),
    ];
    _bits = [
      for (var i = 0; i < widget.count; i++)
        _Bit(
          r.nextDouble(),
          (r.nextDouble() - .5) * .9,
          -(.9 + r.nextDouble() * 1.1),
          (r.nextDouble() - .5) * 18,
          5 + r.nextDouble() * 7,
          r.nextDouble() * math.pi * 2,
          colors[r.nextInt(colors.length)],
          r.nextInt(3),
        ),
    ];
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (MediaQuery.of(context).disableAnimations) return;
      _c.forward();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: AnimatedBuilder(
      animation: _c,
      builder: (_, _) => _c.value == 0 || _c.isCompleted
          ? const SizedBox.expand()
          : CustomPaint(size: Size.infinite, painter: _ConfettiPainter(_bits, _c.value)),
    ),
  );
}

class _ConfettiPainter extends CustomPainter {
  final List<_Bit> bits;
  final double t;
  _ConfettiPainter(this.bits, this.t);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    const g = 2.6; // gravidade (em alturas de tela / s²)
    final secs = t * 3.4;
    final fade = t > .8 ? (1 - t) / .2 : 1.0;
    for (final b in bits) {
      // Lançados de baixo, abrem em leque, caem com balanço.
      final x = (b.x + b.vx * secs * .55 + math.sin(secs * 3 + b.phase) * .015) * size.width;
      final y = size.height * (1.02 + b.vy * secs + .5 * g * secs * secs * .32);
      if (y > size.height + 20 && secs > .5) continue;
      paint.color = b.color.withValues(alpha: fade.clamp(0, 1));
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(b.spin * secs + b.phase);
      switch (b.shape) {
        case 0:
          canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: b.size, height: b.size * .55), paint);
        case 1:
          canvas.drawCircle(Offset.zero, b.size * .38, paint);
        default:
          final w = b.size * .35 * (math.cos(secs * 9 + b.phase)).abs() + 1;
          canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: w, height: b.size * 1.4), paint);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter old) => old.t != t;
}

/// Botão de "segurar para confirmar": enche enquanto o dedo fica pressionado.
/// Leitores de tela confirmam com um toque (ação semântica).
class HoldToConfirm extends StatefulWidget {
  final String label;
  final String holdingLabel;
  final VoidCallback onConfirmed;
  final Duration hold;
  const HoldToConfirm({
    super.key,
    required this.label,
    required this.onConfirmed,
    this.holdingLabel = 'Continue segurando…',
    this.hold = const Duration(milliseconds: 1100),
  });
  @override
  State<HoldToConfirm> createState() => _HoldToConfirmState();
}

class _HoldToConfirmState extends State<HoldToConfirm> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.hold)
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed && !_done) {
        _done = true;
        HapticFeedback.heavyImpact();
        widget.onConfirmed();
      }
    });
  bool _done = false;
  bool _hint = false;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _down() {
    if (_done) return;
    HapticFeedback.selectionClick();
    setState(() => _hint = false);
    _c.forward();
  }

  void _up() {
    if (_done) return;
    if (_c.value < .98) {
      if (_c.value < .25) setState(() => _hint = true);
      _c.reverse();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          button: true,
          label: widget.label,
          onTap: () {
            if (_done) return;
            _done = true;
            widget.onConfirmed();
          },
          child: GestureDetector(
            onTapDown: (_) => _down(),
            onTapUp: (_) => _up(),
            onTapCancel: _up,
            child: AnimatedBuilder(
              animation: _c,
              builder: (_, _) => Container(
                height: 60,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(30),
                  color: Colors.white.withValues(alpha: .16),
                  border: Border.all(color: GoalColors.gold, width: 2),
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  children: [
                    FractionallySizedBox(
                      widthFactor: _c.value,
                      child: Container(color: GoalColors.gold),
                    ),
                    Center(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.approval, color: _c.value > .5 ? GoalColors.ink : Colors.white),
                          const SizedBox(width: 10),
                          Flexible(
                            child: Text(
                              _c.value > 0 && !_c.isCompleted ? widget.holdingLabel : widget.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: _c.value > .5 ? GoalColors.ink : Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        AnimatedOpacity(
          opacity: _hint ? 1 : 0,
          duration: const Duration(milliseconds: 200),
          child: Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('Segure o botão por um segundo para selar.', style: TextStyle(color: context.pal.soft, fontSize: 13)),
          ),
        ),
      ],
    );
  }
}

/// Botão redondo de + / − com repetição ao segurar.
class RepeatButton extends StatefulWidget {
  final IconData icon;
  final VoidCallback? onStep;
  final String tooltip;
  const RepeatButton({super.key, required this.icon, required this.onStep, required this.tooltip});
  @override
  State<RepeatButton> createState() => _RepeatButtonState();
}

class _RepeatButtonState extends State<RepeatButton> {
  Timer? _t;
  void _stop() {
    _t?.cancel();
    _t = null;
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onStep != null;
    return Tooltip(
      message: widget.tooltip,
      child: GestureDetector(
        onLongPressStart: enabled
            ? (_) {
                var n = 0;
                _t = Timer.periodic(const Duration(milliseconds: 90), (_) {
                  n++;
                  widget.onStep?.call();
                  if (n % 6 == 0) HapticFeedback.selectionClick();
                });
              }
            : null,
        onLongPressEnd: (_) => _stop(),
        child: Material(
          color: Colors.white.withValues(alpha: enabled ? .14 : .05),
          shape: const CircleBorder(side: BorderSide(color: Colors.white38)),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: enabled
                ? () {
                    HapticFeedback.selectionClick();
                    widget.onStep!();
                  }
                : null,
            child: SizedBox(
              width: 58,
              height: 58,
              child: Icon(widget.icon, color: enabled ? Colors.white : Colors.white30, size: 30),
            ),
          ),
        ),
      ),
    );
  }
}

/// Número que rola de um valor para outro (contador).
class CountUp extends StatelessWidget {
  final int value;
  final TextStyle style;
  final Duration duration;
  const CountUp(this.value, {super.key, required this.style, this.duration = const Duration(milliseconds: 1400)});
  @override
  Widget build(BuildContext context) {
    if (MediaQuery.of(context).disableAnimations) return Text('$value', style: style);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.toDouble()),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (_, v, _) => Text('${v.round()}', style: style),
    );
  }
}

/// A ficha de compromisso: uma ficha de biblioteca pautada, datilografada, com
/// os primeiros livros da lista. [stamped] mostra o carimbo "META ano".
class GoalTicket extends StatelessWidget {
  final int year;
  final int books;
  final List<String> lines; // compromissos extras e ritmo
  final List<String> titles; // os livros escolhidos, em ordem
  final String? motto;
  final String? reader;
  final String? sealedOn;
  final bool stamped;
  const GoalTicket({
    super.key,
    required this.year,
    required this.books,
    this.lines = const [],
    this.titles = const [],
    this.motto,
    this.reader,
    this.sealedOn,
    this.stamped = false,
  });

  static const _mono = TextStyle(fontFamily: 'monospace', color: GoalColors.ink, height: 1.0);
  static const _shown = 5;

  @override
  Widget build(BuildContext context) {
    const lineH = 30.0, top = 92.0;
    final hasMotto = motto != null && motto!.trim().isNotEmpty;
    final list = titles.take(titles.length > _shown ? _shown - 1 : _shown).toList();
    final more = titles.length - list.length;
    final rows = <Widget>[
      _row('Nome', reader?.trim().isNotEmpty == true ? reader!.trim() : '____________'),
      _row('Período', '01/01/$year a 31/12/$year'),
      for (final l in lines) _row('', l),
      for (final (i, t) in list.indexed) _row('${i + 1}', t, dot: true),
      if (more > 0) _row('', 'e mais ${more == 1 ? '1 livro' : '$more livros'}'),
    ];
    // A frase ocupa duas linhas; a ficha nunca tem menos de cinco.
    final used = math.max(5, rows.length + (hasMotto ? 2 : 0));
    final height = top + used * lineH + 58;
    final mottoRow = hasMotto
        ? SizedBox(
            height: lineH * 2,
            child: Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: 'Porque: ',
                      style: _mono.copyWith(fontSize: 10, color: GoalColors.ink.withValues(alpha: .6)),
                    ),
                    TextSpan(text: '“${motto!.trim()}”'),
                  ],
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: _mono.copyWith(fontSize: 13, height: lineH / 13, leadingDistribution: TextLeadingDistribution.even),
              ),
            ),
          )
        : null;
    return AspectRatio(
      aspectRatio: 340 / height,
      child: Container(
        decoration: BoxDecoration(
          color: GoalColors.paper,
          borderRadius: BorderRadius.circular(6),
          boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 18, offset: Offset(0, 8))],
        ),
        clipBehavior: Clip.antiAlias,
        child: FittedBox(
          fit: BoxFit.contain,
          alignment: Alignment.topLeft,
          child: MediaQuery.withNoTextScaling(
            child: SizedBox(
              width: 340,
              height: height,
              child: Stack(
                children: [
                  // pauta
                  Positioned.fill(child: CustomPaint(painter: _RulePainter(lineH: lineH, top: top))),
                  // furo da ficha
                  Positioned(
                    bottom: 12,
                    left: 160,
                    child: Container(
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.black.withValues(alpha: .55)),
                    ),
                  ),
                  Positioned(
                    right: 16,
                    bottom: 12,
                    child: DefaultTextStyle.merge(
                      style: TextStyle(color: GoalColors.ink.withValues(alpha: .6)),
                      child: const BiblioSignature(size: 12),
                    ),
                  ),
                  Positioned(
                    left: 46,
                    right: 16,
                    top: 14,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text('META DE LEITURA', style: _mono.copyWith(fontSize: 11, letterSpacing: 1.5, fontWeight: FontWeight.w700)),
                            const Spacer(),
                            Text('$year', style: _mono.copyWith(fontSize: 13, fontWeight: FontWeight.w700)),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(
                              '$books',
                              style: context.display(const TextStyle(fontSize: 54, height: 1, fontWeight: FontWeight.w700, color: GoalColors.ink)),
                            ),
                            const SizedBox(width: 10),
                            Text(books == 1 ? 'livro' : 'livros', style: _mono.copyWith(fontSize: 18)),
                          ],
                        ),
                      ],
                    ),
                  ),
                  // Cada linha se apoia na pauta logo abaixo dela.
                  Positioned(
                    left: 46,
                    right: 16,
                    top: top,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final r in rows)
                          SizedBox(
                            height: lineH,
                            child: Align(alignment: Alignment.bottomLeft, child: r),
                          ),
                        ?mottoRow,
                      ],
                    ),
                  ),
                  if (stamped)
                    Positioned(
                      right: 14,
                      top: 42,
                      child: _Stamp(year: year, date: sealedOn),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _row(String label, String value, {bool dot = false}) => Padding(
    padding: const EdgeInsets.only(bottom: 5),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (label.isNotEmpty) ...[
          Text(dot ? '$label.' : '$label:', style: _mono.copyWith(fontSize: dot ? 13 : 10, color: GoalColors.ink.withValues(alpha: .6))),
          const SizedBox(width: 6),
        ],
        Expanded(
          child: dot
              ? Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: _mono.copyWith(fontSize: 13))
              : FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.bottomLeft,
                  child: Text(value, maxLines: 1, style: _mono.copyWith(fontSize: 13)),
                ),
        ),
      ],
    ),
  );
}

class _RulePainter extends CustomPainter {
  final double lineH, top;
  _RulePainter({required this.lineH, required this.top});
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = GoalColors.rule
      ..strokeWidth = 1;
    for (var y = top; y < size.height - 30; y += lineH) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
    }
    canvas.drawLine(
      const Offset(36, 0),
      Offset(36, size.height),
      Paint()
        ..color = GoalColors.margin
        ..strokeWidth = 1.2,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

/// Carimbo "META ano, SELADA" que cai sobre a ficha.
class _Stamp extends StatelessWidget {
  final int year;
  final String? date;
  const _Stamp({required this.year, this.date});
  @override
  Widget build(BuildContext context) {
    final body = Transform.rotate(
      angle: -.22,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          border: Border.all(color: GoalColors.stamp.withValues(alpha: .85), width: 3),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'META $year',
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 18,
                fontWeight: FontWeight.w900,
                letterSpacing: 2,
                color: GoalColors.stamp.withValues(alpha: .85),
              ),
            ),
            Text(
              date == null ? 'SELADA' : 'SELADA $date',
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 9,
                letterSpacing: 1.5,
                color: GoalColors.stamp.withValues(alpha: .85),
              ),
            ),
          ],
        ),
      ),
    );
    if (MediaQuery.of(context).disableAnimations) return body;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 520),
      curve: Curves.easeOutBack,
      builder: (_, v, child) => Opacity(
        opacity: v.clamp(0, 1),
        child: Transform.scale(scale: 2.4 - 1.4 * v, child: child),
      ),
      child: body,
    );
  }
}

/// Extras em forma curta para caber numa linha da ficha.
String ticketExtras({int? pages, int? hours, String? langLabel, int? langBooks}) => [
  if (pages != null) '${NumberFormat.decimalPattern('pt_BR').format(pages)} páginas',
  if (hours != null) '$hours horas',
  if (langLabel != null && langBooks != null) '$langBooks em ${langLabel.toLowerCase()}',
].join(', ');

/// O ritmo e os extras da ficha.
List<String> ticketLines(LibraryStore store, List<int> list, int books, int year, ReadingDays days, String extras, {DateTime? now}) {
  // Com o ano correndo, o ritmo é o que o plano vai pedir a partir de hoje.
  final perDay = now != null && now.year == year
      ? buildPlan(store.snap, YearGoal(year: year, books: books, bookIds: list, days: days), now, pagesPerHour: store.pagesPerHour).neededPerDay
      : summarizeSelection(store.snap, list, books, year, store.pagesPerHour, days).perDay;
  return [
    '${plural(perDay, 'página', 'páginas')} por dia${days.everyDay ? '' : ', ${plural(days.perWeek, 'dia', 'dias')} por semana'}',
    if (extras.isNotEmpty) 'Além: $extras',
  ];
}
