import 'package:flutter/material.dart';

/// O logotipo do Biblio, a letra fenícia Beth: os pontos, a grossura e as cores
/// são os de `marca/biblio-icone.svg` (quadro de 108), sem redesenho.
abstract final class Beth {
  static const ground = Color(0xFF451A38), ink = Color(0xFFF1E6D2);
  static const points = [Offset(67.14, 55), Offset(36, 41), Offset(63, 26), Offset(69, 68), Offset(47, 80)];
  static const width = 7.0;

  /// A caixa do traço, com a grossura.
  static const box = Rect.fromLTRB(32.5, 22.5, 72.5, 83.5);

  static Path get path => Path()..addPolygon(points, false);

  static Paint pen(Color color) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
}

/// O ícone do app: a letra sobre o roxo, em cantos redondos.
class AppLogo extends StatelessWidget {
  final double size;
  const AppLogo({super.key, this.size = 56});
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(size * .24),
          child: ColoredBox(
            color: Beth.ground,
            // sem a margem que o Android corta do ícone adaptável
            child: CustomPaint(size: Size.square(size), painter: const _BethPainter(Beth.ink, Rect.fromLTRB(18, 18, 90, 90))),
          ),
        ),
      );
}

/// Só o traço da letra, da altura [size] e na cor do que está em volta.
class BiblioMark extends StatelessWidget {
  final double size;
  final Color? color;
  const BiblioMark({super.key, this.size = 18, this.color});
  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size(size * Beth.box.width / Beth.box.height, size),
        painter: _BethPainter(color ?? DefaultTextStyle.of(context).style.color ?? Beth.ground, Beth.box),
      );
}

/// A assinatura das imagens que saem do app: o traço e o nome, pequenos, na tinta
/// da própria imagem.
class BiblioSignature extends StatelessWidget {
  final double size;
  const BiblioSignature({super.key, this.size = 13});
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        BiblioMark(size: size * 1.25),
        SizedBox(width: size * .45),
        Text('Biblio', style: TextStyle(fontSize: size, letterSpacing: .2)),
      ]);
}

class _BethPainter extends CustomPainter {
  final Color color;
  final Rect view;
  const _BethPainter(this.color, this.view);

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..scale(size.width / view.width, size.height / view.height)
      ..translate(-view.left, -view.top)
      ..drawPath(Beth.path, Beth.pen(color));
  }

  @override
  bool shouldRepaint(_BethPainter old) => old.color != color || old.view != view;
}
