import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/book_tint.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/liking.dart';
import '../goals/goal_widgets.dart' show ConfettiBurst;
import 'liking.dart';

/// A festa de quem chegou ao fim: a capa sobe, o confete cai, e a tela segue sozinha
/// para a nota. Um toque a adianta. Com as animações do celular desligadas, não há.
Future<void> showFinishParty(BuildContext context, BookRow book, List<String> facts) async {
  if (MediaQuery.disableAnimationsOf(context)) return;
  await showGeneralDialog<void>(
    context: context,
    barrierLabel: 'Continuar',
    barrierDismissible: true,
    barrierColor: Colors.transparent,
    transitionDuration: const Duration(milliseconds: 260),
    transitionBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
    pageBuilder: (_, _, _) => FinishParty(book: book, facts: facts),
  );
}

class FinishParty extends StatefulWidget {
  final BookRow book;
  final List<String> facts;
  const FinishParty({super.key, required this.book, required this.facts});
  @override
  State<FinishParty> createState() => _FinishPartyState();
}

class _FinishPartyState extends State<FinishParty> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 3300))
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) _go();
    });
  bool _left = false;

  @override
  void initState() {
    super.initState();
    HapticFeedback.mediumImpact();
    _c.forward();
  }

  void _go() {
    if (_left || !mounted) return;
    _left = true;
    Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final ink = bookInk(widget.book, p);
    double part(double a, double b, Curve curve) => curve.transform(((_c.value - a) / (b - a)).clamp(0.0, 1.0));
    return Semantics(
      container: true,
      explicitChildNodes: true,
      button: true,
      label: 'Continuar',
      onTap: _go,
      child: GestureDetector(
      excludeFromSemantics: true,
      onTap: _go,
      child: Material(
        color: ink,
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final rise = part(0, .24, Curves.easeOutBack), glow = part(.06, .4, Curves.easeOut), words = part(.18, .36, Curves.easeOutCubic);
            return Stack(fit: StackFit.expand, children: [
              CustomPaint(painter: _Rays(turn: _c.value * .35, power: glow)),
              SafeArea(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Transform.translate(
                        offset: Offset(0, 90 * (1 - rise)),
                        child: Transform.rotate(
                          angle: -.05 * (1 - rise),
                          child: Opacity(
                            opacity: part(0, .1, Curves.linear),
                            child: Transform.scale(
                              scale: .7 + .3 * rise,
                              child: DecoratedBox(
                                decoration: const BoxDecoration(boxShadow: [BoxShadow(color: Colors.black54, blurRadius: 34, offset: Offset(0, 16))]),
                                child: CoverImage(widget.book, width: 164, radius: 9),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 30),
                      Opacity(
                        opacity: words,
                        child: Transform.translate(
                          offset: Offset(0, 14 * (1 - words)),
                          child: Column(children: [
                            Text('Você terminou', style: TextStyle(color: Colors.white.withValues(alpha: .8), fontSize: 16)),
                            const SizedBox(height: 4),
                            Text(widget.book.title,
                                textAlign: TextAlign.center,
                                maxLines: 4,
                                overflow: TextOverflow.ellipsis,
                                style: context.display(const TextStyle(color: Colors.white, fontSize: 28, height: 1.16, fontWeight: FontWeight.w600))),
                            const SizedBox(height: 12),
                            Text(widget.facts.join(' '), textAlign: TextAlign.center, style: TextStyle(color: Colors.white.withValues(alpha: .86), fontSize: 15, height: 1.4)),
                          ]),
                        ),
                      ),
                    ]),
                  ),
                ),
              ),
              const Positioned.fill(child: ConfettiBurst(duration: Duration(milliseconds: 3200))),
            ]);
          },
        ),
      ),
      ),
    );
  }
}

/// Raios de luz por trás da capa, girando devagar.
class _Rays extends CustomPainter {
  final double turn, power;
  const _Rays({required this.turn, required this.power});
  @override
  void paint(Canvas canvas, Size size) {
    if (power <= 0) return;
    final c = Offset(size.width / 2, size.height * .4), r = size.longestSide * .85 * power;
    final paint = Paint()
      ..shader = RadialGradient(colors: [Colors.white.withValues(alpha: .17 * power), Colors.white.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: c, radius: r));
    const n = 14;
    for (var i = 0; i < n; i++) {
      final a = turn + i * 2 * math.pi / n, w = math.pi / n * .92;
      canvas.drawPath(
          Path()
            ..moveTo(c.dx, c.dy)
            ..lineTo(c.dx + math.cos(a) * r, c.dy + math.sin(a) * r)
            ..lineTo(c.dx + math.cos(a + w) * r, c.dy + math.sin(a + w) * r)
            ..close(),
          paint);
    }
  }

  @override
  bool shouldRepaint(_Rays old) => old.turn != turn || old.power != power;
}

/// A leitura tem o caminho do Gostômetro começado, e o fim do livro ainda não está nele?
bool needsLastLiking(LibraryStore store, int bookId) {
  final s = store.snap, b = s.book(bookId), r = s.latestRead(bookId);
  if (b == null || r == null) return false;
  final c = likingCurve(s, b, r);
  if (c.points.isEmpty) return false;
  final last = c.points.last;
  return !(last.percent == 100 || (b.pageCount != null && last.page >= b.pageCount!));
}

/// O último ponto do Gostômetro, para a curva chegar até o fim. Dá para pular.
Future<int?> askLastLiking(BuildContext context, int bookId) => showSheet<int>(
      context: context,
      builder: (ctx) {
        int? v;
        final p = ctx.pal;
        final b = ctx.read<LibraryStore>().snap.book(bookId)!;
        return StatefulBuilder(
          builder: (ctx, set) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 22, 22, 14),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                CoverImage(b, width: 46),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('E o final?', style: ctx.display(TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: p.text, height: 1.2))),
                    const SizedBox(height: 3),
                    Text('O último ponto do Gostômetro completa o caminho desta leitura.', style: TextStyle(color: p.muted, height: 1.35)),
                  ]),
                ),
              ]),
              const SizedBox(height: 20),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                for (final l in Liking.values)
                  Expanded(
                    child: Semantics(
                      button: true,
                      selected: v == l.level,
                      label: l.label,
                      excludeSemantics: true,
                      onTap: () => set(() => v = v == l.level ? null : l.level),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => set(() => v = v == l.level ? null : l.level),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
                          child: Column(children: [
                            AnimatedScale(
                              duration: const Duration(milliseconds: 160),
                              scale: v == l.level ? 1.18 : 1,
                              child: AnimatedOpacity(duration: const Duration(milliseconds: 160), opacity: v == null || v == l.level ? 1 : .4, child: LikingFace(l, size: 44)),
                            ),
                            const SizedBox(height: 9),
                            // Uma palavra por linha no fim, menor se faltar largura: nenhuma se parte.
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(l.label.replaceFirst(RegExp(r' (?=\S+$)'), '\n'),
                                  textAlign: TextAlign.center,
                                  style: TextStyle(fontSize: 12, height: 1.2, color: v == l.level ? p.text : p.muted, fontWeight: v == l.level ? FontWeight.w700 : FontWeight.w400)),
                            ),
                          ]),
                        ),
                      ),
                    ),
                  ),
              ]),
              const SizedBox(height: 14),
              FilledButton(onPressed: v == null ? null : () => Navigator.pop(ctx, v), child: const Text('Continuar')),
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Pular')),
            ]),
          ),
        );
      },
    );
