import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'countries.dart';
import 'theme.dart';

/// Contorno de um país no mapa ([path] vazio = pequeno demais: só o ponto).
class MapCountry {
  final Offset center;
  final Path path;
  final Rect bounds;
  const MapCountry(this.center, this.path, this.bounds);
}

/// O mapa-múndi do app: contornos de domínio público (Natural Earth), já na
/// projeção Equal Earth, em que o tamanho dos países é honesto.
class WorldMap {
  final Size size;
  final Map<String, MapCountry> countries;
  const WorldMap(this.size, this.countries);

  static Future<WorldMap>? _once;
  static WorldMap? _ready;

  /// Já lido nesta execução; nulo enquanto carrega.
  static WorldMap? get ready => _ready;
  static Future<WorldMap> load() => _once ??= rootBundle
      .load('assets/world.txt')
      .then((b) => _ready = parse(utf8.decode(Uint8List.sublistView(b))));

  static WorldMap parse(String text) {
    final lines = text.split('\n');
    Offset at(String s) {
      final i = s.indexOf(',');
      return Offset(double.parse(s.substring(0, i)), double.parse(s.substring(i + 1)));
    }

    final [w, h] = lines.first.split(' ').map(double.parse).toList();
    final out = <String, MapCountry>{};
    for (final l in lines.skip(1)) {
      if (l.trim().isEmpty) continue;
      final [head, ...rings] = l.split('|');
      final [code, cx, cy] = head.trim().split(' ');
      final path = Path()..fillType = PathFillType.evenOdd;
      for (final r in rings) {
        var p = Offset.zero;
        final pts = <Offset>[for (final x in r.trim().split(' ')) p += at(x)];
        path.addPolygon(pts, true);
      }
      out[code] = MapCountry(Offset(double.parse(cx), double.parse(cy)), path, path.getBounds());
    }
    return WorldMap(Size(w, h), out);
  }
}

/// Mapa com os países de [counts] acesos, tanto mais fortes quanto maior o número.
/// Tocar escolhe o país mais perto do dedo.
class WorldMapView extends StatefulWidget {
  final Map<String, int> counts;
  final String? selected;
  final ValueChanged<String?>? onSelect;

  /// Cores da terra, dos acesos e do contorno (as do tema, se nulas).
  final Color? land, lit, edge;

  /// Países que se destacam dos outros acesos, numa cor só deles.
  final Set<String> fresh;
  final Color? freshColor;

  /// Quanto já apareceu dos acesos, de 0 a 1 (retrospectiva).
  final double reveal;

  /// Força do país com menos livros, de 0 a 1.
  final double least;

  /// O mapa inteiro, com o Pacífico vazio dos lados (para a tela que aproxima).
  final bool whole;
  const WorldMapView({super.key, required this.counts, this.selected, this.onSelect, this.land, this.lit, this.edge, this.fresh = const {}, this.freshColor, this.reveal = 1, this.least = .42, this.whole = false});

  /// Das Aleutas à Nova Zelândia: o mapa sem as beiradas de mar.
  static const core = Rect.fromLTRB(500, 0, 3700, 1729);

  /// Intensidade de um país: 1 livro já se vê bem; o que mais tem é cor cheia.
  static double strength(int n, int most, [double least = .42]) => most <= 1 ? 1 : least + (1 - least) * (n - 1) / (most - 1);

  /// O recorte do mundo que se mostra: sem as beiradas de mar, se nenhum país fica nelas.
  static Rect windowOf(WorldMap m, Iterable<String> codes) =>
      codes.every((c) => m.countries[c] == null || core.contains(m.countries[c]!.center)) ? core : Offset.zero & m.size;

  /// O mesmo desenho fora da tela (o PDF), com [size] na proporção de [windowOf].
  static void paint(Canvas canvas, Size size, WorldMap m,
          {required Map<String, int> counts, Set<String> fresh = const {}, required Color land, required Color lit, required Color edge, required Color freshColor}) =>
      _MapPainter(m,
              counts: counts, selected: null, window: windowOf(m, counts.keys), land: land, lit: lit, edge: edge, ring: lit, fresh: fresh, freshColor: freshColor, reveal: 1, least: .42)
          .paint(canvas, size);

  @override
  State<WorldMapView> createState() => _WorldMapViewState();
}

class _WorldMapViewState extends State<WorldMapView> {
  WorldMap? _map = WorldMap.ready;

  @override
  void initState() {
    super.initState();
    if (_map == null) {
      WorldMap.load().then((m) {
        if (mounted) setState(() => _map = m);
      });
    }
  }

  Rect _window(WorldMap m) => widget.whole ? Offset.zero & m.size : WorldMapView.windowOf(m, widget.counts.keys);

  String? _near(WorldMap m, Offset at, double scale) {
    // Primeiro os que têm livro: são os que se querem tocar, até os pequenos.
    String? best;
    var d = 26 / scale;
    for (final c in widget.counts.keys) {
      final k = m.countries[c];
      if (k == null) continue;
      if (k.path.contains(at)) return c;
      final x = (k.center - at).distance;
      if (x < d) (best, d) = (c, x);
    }
    for (final e in m.countries.entries) {
      if (e.value.path.contains(at)) return best != null && (m.countries[best]!.bounds.longestSide * scale < 16) ? best : e.key;
    }
    return best;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final m = _map;
    final win = m == null ? WorldMapView.core : _window(m);
    final ratio = win.width / win.height;
    final said = [for (final e in widget.counts.entries) '${countryName(e.key)}, ${e.value}${widget.fresh.contains(e.key) ? ', país novo' : ''}'];
    return AspectRatio(
      aspectRatio: ratio,
      child: m == null
          ? const SizedBox()
          : Semantics(
              image: true,
              label: said.isEmpty ? 'Mapa-múndi, ainda sem países marcados' : 'Mapa-múndi com ${said.join('; ')}',
              child: LayoutBuilder(builder: (context, box) {
                final scale = box.maxWidth / win.width;
                final paint = CustomPaint(
                  size: Size(box.maxWidth, box.maxWidth / ratio),
                  painter: _MapPainter(
                    m,
                    counts: widget.counts,
                    selected: widget.selected,
                    window: win,
                    land: widget.land ?? Color.lerp(p.card, p.muted, p.dark ? .34 : .28)!,
                    lit: widget.lit ?? p.mark,
                    edge: widget.edge ?? p.card,
                    ring: p.text,
                    fresh: widget.fresh,
                    freshColor: widget.freshColor ?? p.mark,
                    reveal: widget.reveal,
                    least: widget.least,
                  ),
                );
                if (widget.onSelect == null) return ClipRect(child: paint);
                return GestureDetector(
                  excludeFromSemantics: true, // a lista de países logo abaixo faz o mesmo papel
                  onTapUp: (d) => widget.onSelect!(_near(m, d.localPosition / scale + win.topLeft, scale)),
                  child: ClipRect(child: paint),
                );
              }),
            ),
    );
  }
}

class _MapPainter extends CustomPainter {
  final WorldMap map;
  final Map<String, int> counts;
  final String? selected;
  final Rect window;
  final Set<String> fresh;
  final Color land, lit, edge, ring, freshColor;
  final double reveal, least;
  _MapPainter(this.map,
      {required this.counts, required this.selected, required this.window, required this.land, required this.lit, required this.edge, required this.ring, required this.fresh, required this.freshColor, required this.reveal, required this.least});

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / window.width;
    canvas
      ..save()
      ..scale(scale)
      ..translate(-window.left, -window.top);
    final fill = Paint()..color = land;
    final line = Paint()
      ..color = edge
      ..style = PaintingStyle.stroke
      ..strokeWidth = .5 / scale
      ..strokeJoin = StrokeJoin.round;
    for (final e in map.countries.entries) {
      if (!e.value.bounds.overlaps(window)) continue;
      canvas
        ..drawPath(e.value.path, fill)
        ..drawPath(e.value.path, line);
    }
    final most = counts.values.fold(1, math.max);
    final order = counts.keys.where(map.countries.containsKey).toList()..sort((a, b) => counts[b]!.compareTo(counts[a]!));
    for (final (i, c) in order.indexed) {
      final k = map.countries[c]!;
      final t = ((reveal * (order.length + 2) - i) / 3).clamp(0.0, 1.0);
      if (t == 0) continue;
      // Um país novo é cor cheia: importa que é novo, e não quantos livros tem.
      final color = fresh.contains(c) ? Color.lerp(land, freshColor, t)! : Color.lerp(land, lit, WorldMapView.strength(counts[c]!, most, least) * t)!;
      canvas
        ..drawPath(k.path, Paint()..color = color)
        ..drawPath(k.path, line);
      // Portugal e companhia: pequenos demais para se ver, ganham um ponto.
      if (k.bounds.longestSide * scale < 9) {
        canvas
          ..drawCircle(k.center, 5 / scale * t, Paint()..color = edge)
          ..drawCircle(k.center, 3.8 / scale * t, Paint()..color = color);
      }
    }
    final s = map.countries[selected];
    if (s != null) {
      final around = Paint()
        ..color = ring
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 1.5 / scale;
      if (s.bounds.longestSide * scale < 9) {
        canvas.drawCircle(s.center, 6.5 / scale, around);
      } else {
        canvas.drawPath(s.path, around);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MapPainter o) =>
      o.counts != counts || o.selected != selected || o.window != window || o.land != land || o.lit != lit || o.edge != edge || o.freshColor != freshColor || !setEquals(o.fresh, fresh) || o.reveal != reveal;
}
