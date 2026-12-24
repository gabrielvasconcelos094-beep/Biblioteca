import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/book_tint.dart' show inkOn;
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/library_store.dart';

/// O fim do cadastro: o livro cai na estante, recebe um visto e dois foguetes
/// sobem de trás dela. Uma vez só, e parado para quem desliga as animações.
class AddDone extends StatefulWidget {
  final int bookId;

  /// O que aconteceu com ele, uma frase por linha.
  final List<String> facts;

  /// Algo que não deu certo (o livro foi salvo mesmo assim).
  final String? trouble;

  /// Rótulo do botão de emendar em outro livro; nulo = não oferece.
  final String? another;
  final VoidCallback onOpen, onAnother, onClose;

  /// O cadastro faz parte de outra tarefa (montar a lista da meta, por exemplo):
  /// mostra o visto e segue sozinho.
  final bool passing;
  const AddDone({
    super.key,
    required this.bookId,
    required this.facts,
    this.trouble,
    this.another,
    required this.onOpen,
    required this.onAnother,
    required this.onClose,
    this.passing = false,
  });

  @override
  State<AddDone> createState() => _AddDoneState();
}

class _AddDoneState extends State<AddDone> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1900));
  Timer? _leave;

  @override
  void initState() {
    super.initState();
    if (widget.passing) _leave = Timer(const Duration(milliseconds: 1500), widget.onClose);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      MediaQuery.disableAnimationsOf(context) ? _c.value = 1 : _c.forward();
    });
  }

  @override
  void dispose() {
    _leave?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final b = context.watch<LibraryStore>().snap.book(widget.bookId);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ExcludeSemantics(
        child: SizedBox(
          height: 214,
          child: AnimatedBuilder(
            animation: _c,
            builder: (_, _) {
              final t = _c.value;
              final fall = Curves.bounceOut.transform((t / .42).clamp(0.0, 1.0));
              final stamp = Curves.elasticOut.transform(((t - .34) / .4).clamp(0.0, 1.0));
              return CustomPaint(
                painter: _Rockets(t, [p.secondary, p.mark, p.danger, p.ok], p.text),
                child: Stack(alignment: Alignment.bottomCenter, children: [
                  Positioned(
                    bottom: 16,
                    child: Transform.translate(
                      offset: Offset(0, -150 * (1 - fall)),
                      child: Opacity(
                        opacity: (t / .08).clamp(0.0, 1.0),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 14, offset: Offset(0, 6))],
                          ),
                          child: b == null ? const SizedBox(width: 92, height: 136) : CoverImage(b, width: 92, radius: 8),
                        ),
                      ),
                    ),
                  ),
                  // A prateleira em que ele cai.
                  Container(
                    width: 210,
                    height: 12,
                    margin: const EdgeInsets.only(bottom: 4),
                    decoration: BoxDecoration(color: p.primary, borderRadius: BorderRadius.circular(3)),
                  ),
                  Positioned(
                    bottom: 2,
                    child: Transform.translate(
                      offset: const Offset(48, -10),
                      child: Transform.scale(
                        scale: stamp,
                        child: Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            color: p.ok,
                            shape: BoxShape.circle,
                            border: Border.all(color: p.background, width: 3),
                          ),
                          child: Icon(Icons.check_rounded, color: inkOn(p.ok), size: 28),
                        ),
                      ),
                    ),
                  ),
                ]),
              );
            },
          ),
        ),
      ),
      const SizedBox(height: 14),
      Semantics(
        liveRegion: true,
        child: Text('Livro adicionado',
            textAlign: TextAlign.center, style: context.display(TextStyle(fontSize: 25, fontWeight: FontWeight.w600, color: p.text))),
      ),
      if (b != null)
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Text(b.title,
              textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.text, fontSize: 15.5)),
        ),
      for (final f in widget.facts)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(f, textAlign: TextAlign.center, style: TextStyle(color: p.muted, height: 1.35)),
        ),
      if (widget.trouble case final x?)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(x, textAlign: TextAlign.center, style: TextStyle(color: p.warn, height: 1.35)),
        ),
      const SizedBox(height: 18),
      if (!widget.passing) ...[
        FilledButton(onPressed: widget.onOpen, child: const Text('Abrir a ficha')),
        if (widget.another case final label?) ...[
          const SizedBox(height: 8),
          OutlinedButton(onPressed: widget.onAnother, child: Text(label)),
        ],
        TextButton(onPressed: widget.onClose, child: const Text('Fechar')),
      ],
    ]);
  }
}

/// Dois foguetes de papel que sobem dos lados do livro e estouram em faíscas.
class _Rockets extends CustomPainter {
  final double t;
  final List<Color> colors;
  final Color line;
  _Rockets(this.t, this.colors, this.line);

  @override
  void paint(Canvas canvas, Size size) {
    _rocket(canvas, size, side: -1, start: .36, seed: 3, height: .80);
    _rocket(canvas, size, side: 1, start: .46, seed: 9, height: .92);
  }

  void _rocket(Canvas canvas, Size size, {required int side, required double start, required int seed, required double height}) {
    final x0 = size.width / 2 + side * 58, y0 = size.height - 20;
    final top = Offset(size.width / 2 + side * math.min(118, size.width * .34), size.height * (1 - height));
    final up = ((t - start) / .24).clamp(0.0, 1.0);
    if (up <= 0) return;
    Offset at(double u) => Offset(x0 + (top.dx - x0) * u * u, y0 + (top.dy - y0) * (1 - math.pow(1 - u, 2)));
    if (up < 1) {
      // O rastro é curto e some junto com o foguete.
      final trail = Path()..moveTo(at(math.max(0, up - .35)).dx, at(math.max(0, up - .35)).dy);
      for (var u = math.max(0.0, up - .35); u <= up; u += .05) {
        trail.lineTo(at(u).dx, at(u).dy);
      }
      canvas.drawPath(
          trail,
          Paint()
            ..color = colors[0].withValues(alpha: .8)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..strokeCap = StrokeCap.round);
      final a = at(up), b = at(math.min(1, up + .03));
      canvas
        ..save()
        ..translate(a.dx, a.dy)
        ..rotate(math.atan2(b.dy - a.dy, b.dx - a.dx) + math.pi / 2);
      final body = colors[side < 0 ? 2 : 1];
      canvas
        ..drawPath(Path()..moveTo(-9, 9)..lineTo(0, 0)..lineTo(9, 9)..lineTo(0, 5)..close(), Paint()..color = colors[0])
        ..drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-4.5, -13, 9, 19), const Radius.circular(3)), Paint()..color = body)
        ..drawPath(Path()..moveTo(-4.5, -11)..quadraticBezierTo(0, -24, 4.5, -11)..close(), Paint()..color = colors[0])
        ..restore();
      return;
    }
    final burst = ((t - start - .24) / .36).clamp(0.0, 1.0);
    if (burst >= 1) return;
    final r = math.Random(seed);
    final out = Curves.easeOutCubic.transform(burst), fade = 1 - Curves.easeInQuad.transform(burst);
    for (var i = 0; i < 16; i++) {
      final a = i * math.pi / 8 + r.nextDouble() * .25, reach = 26 + r.nextDouble() * 24;
      final d = Offset(math.cos(a), math.sin(a));
      final tip = top + d * reach * out + Offset(0, 16 * burst * burst);
      final paint = Paint()
        ..color = colors[i % colors.length].withValues(alpha: fade)
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(tip - d * 9 * fade, tip, paint);
      if (i.isEven) canvas.drawCircle(top + d * reach * .55 * out, 1.8, paint);
    }
  }

  @override
  bool shouldRepaint(_Rockets old) => old.t != t;
}
