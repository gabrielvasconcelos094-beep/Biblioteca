import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' show Colors;
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../core/app_logo.dart';
import '../core/countries.dart';
import '../core/pdf_book.dart';
import '../core/stars.dart';
import '../core/text.dart' show fold, plural;
import '../core/widgets.dart' show BookCoverArt;
import '../core/world_map.dart';
import '../domain/origins.dart' show centuryLabel, centuryOf, originalYearText;
import '../domain/report.dart';

part 'list_pdf.dart';

const _plum = 0x451A38, _cream = 0xF1E6D2, _ink = 0x2B1A26, _soft = 0x69565F, _rule = 0xDDD0C4, _land = 0xE8DDD0, _new = 0xDD7F14;
const _left = 48.0, _right = 48.0, _foot = 52.0;

/// Desenha o [Report] em folhas A4: a faixa roxa do logotipo no alto da
/// primeira, o resumo, e os livros um a um com a bandeira do país.
Future<Uint8List> reportPdf(Report r) async => (await _Press.open()).print(r);

class _Press {
  final PdfFont regular, bold;
  _Press(this.regular, this.bold);
  static Future<_Press> open() async {
    Future<PdfFont> font(String n) async {
      final d = await rootBundle.load('assets/fonts/Literata-$n.ttf');
      return PdfFont(d.buffer.asUint8List(d.offsetInBytes, d.lengthInBytes));
    }

    return _Press(await font('Regular'), await font('SemiBold'));
  }

  late PdfBook _book;
  late PdfSheet _page;
  double _y = 0;
  final _flags = <String, PdfImage?>{};
  final _pictures = <(String, bool, double, int), PdfImage>{};
  final _drawn = <String, PdfImage>{};
  static double get _wide => PdfSheet.width - _left - _right;

  Future<PdfImage?> _flag(String cc) async {
    if (_flags.containsKey(cc)) return _flags[cc];
    try {
      final d = await rootBundle.load('assets/flags/${cc.toLowerCase()}.webp');
      final codec = await ui.instantiateImageCodec(d.buffer.asUint8List(d.offsetInBytes, d.lengthInBytes));
      return _flags[cc] = await _pixels((await codec.getNextFrame()).image);
    } on Object {
      return _flags[cc] = null;
    }
  }

  static Future<PdfImage> _pixels(ui.Image i) async {
    final d = await i.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
    final out = PdfImage(i.width, i.height, d!.buffer.asUint8List());
    i.dispose();
    return out;
  }

  PdfFont _f(bool b) => b ? bold : regular;

  /// Largura do texto, na fonte do app ou, para outras escritas, na do aparelho.
  double _width(String s, double size, bool b) {
    if (_f(b).has(s)) return _f(b).width(s, size);
    final t = _painter(s, size, b, 0);
    final w = t.width;
    t.dispose();
    return w;
  }

  TextPainter _painter(String s, double size, bool b, int rgb) => TextPainter(
        text: TextSpan(text: s, style: TextStyle(fontFamily: 'Literata', fontSize: size, fontWeight: b ? FontWeight.w600 : FontWeight.w400, color: Color(0xFF000000 | rgb))),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();

  /// Escreve; o que a Literata não tem (japonês, cirílico, grego) o aparelho
  /// desenha, e vai como imagem nítida o bastante para imprimir.
  Future<void> _write(String s, double x, double y, double size, {bool b = false, int rgb = _ink}) async {
    if (_f(b).has(s)) return _page.text(s, x, y, size, _f(b), rgb);
    const k = 4.0;
    final t = _painter(s, size, b, rgb);
    final base = t.computeDistanceToActualBaseline(TextBaseline.alphabetic), w = t.width, h = t.height;
    if (w <= 0) return t.dispose();
    final key = (s, b, size, rgb);
    if (!_pictures.containsKey(key)) {
      final rec = ui.PictureRecorder();
      t.paint(Canvas(rec)..scale(k), Offset.zero);
      final pic = rec.endRecording();
      _pictures[key] = await _pixels(await pic.toImage((w * k).ceil(), (h * k).ceil()));
      pic.dispose();
    }
    t.dispose();
    final i = _pictures[key]!;
    _page.image(i, x, y - base, i.width / k, i.height / k);
  }

  String _clip(String s, double w, double size, bool b) {
    if (_width(s, size, b) <= w) return s;
    var l = s.runes.toList();
    while (l.isNotEmpty && _width('${String.fromCharCodes(l)}…', size, b) > w) {
      l = l.sublist(0, l.length - 1);
    }
    return '${String.fromCharCodes(l).trimRight()}…';
  }

  /// Quebra em até [max] linhas; a última é cortada com reticências.
  List<String> _wrap(String s, double w, double size, {bool b = false, int max = 99}) {
    final out = <String>[];
    var line = '';
    final words = s.split(RegExp(r'\s+'));
    for (final (i, x) in words.indexed) {
      final next = line.isEmpty ? x : '$line $x';
      if (line.isNotEmpty && _width(next, size, b) > w) {
        if (out.length == max - 1) {
          out.add(_clip([line, ...words.skip(i)].join(' '), w, size, b));
          return out;
        }
        out.add(line);
        line = x;
      } else {
        line = next;
      }
    }
    if (line.isNotEmpty) out.add(_clip(line, w, size, b));
    return out;
  }

  void _mark(double x, double y, double h, int rgb) {
    final k = h / Beth.box.height;
    _page.stroke([for (final p in Beth.points) (x + (p.dx - Beth.box.left) * k, y + (p.dy - Beth.box.top) * k)], Beth.width * k, rgb);
  }

  void _newPage() {
    _page = _book.add();
    _y = 56;
  }

  void _room(double h) {
    if (_y + h > PdfSheet.height - _foot) _newPage();
  }

  Future<Uint8List> print(Report r) async {
    _book = PdfBook('${r.title} ${r.big}'.trim());
    _page = _book.add();
    await _cover(r);
    if (r.map case final m?) await _map(m);
    await _timeline(r.written, r.undated);
    for (final s in r.sections) {
      await _section(s);
    }
    await _portrait(r);
    await _feet();
    return _book.save();
  }

  /// O pé vai por último: só no fim se sabe quantas folhas são.
  Future<void> _feet() async {
    for (final (i, p) in _book.sheets.indexed) {
      _page = p;
      final y = PdfSheet.height - 28;
      _mark(_left, y - 9, 11, _plum);
      await _write('Biblio', _left + 12, y, 9, rgb: _soft);
      final n = '${i + 1} de ${_book.sheets.length}';
      await _write(n, PdfSheet.width - _right - _width(n, 9, false), y, 9, rgb: _soft);
    }
  }

  Future<void> _cover(Report r) async {
    final motto = r.motto == null ? const <String>[] : _wrap('“${r.motto}”', _wide - 120, 12, max: 3);
    final h = 150.0 + (motto.isEmpty ? 0 : 6 + motto.length * 17);
    _page.rect(0, 0, PdfSheet.width, h, _plum);
    _mark(PdfSheet.width - _right - 44, 40, 68, _cream);
    await _write(r.title, _left, 56, 15, rgb: _cream);
    await _write(r.big, _left - 2, 104, 50, b: true, rgb: _cream);
    await _write(_clip(r.opening.join(', '), _wide - 70, 12.5, false), _left, 128, 12.5, rgb: _cream);
    var y = 154.0;
    for (final l in motto) {
      await _write(l, _left, y, 12, rgb: _cream);
      y += 17;
    }
    _y = h + 30;
  }

  Future<void> _heading(String s) async {
    await _write(s, _left, _y, 15, b: true, rgb: _plum);
    _y += 12;
  }

  /// O mapa na largura da folha, com os países novos em outra cor.
  Future<void> _map(ReportMap m) async {
    final world = await WorldMap.load();
    final win = WorldMapView.windowOf(world, m.counts.keys);
    final w = _wide * .9, h = w * win.height / win.width;
    await _heading('De onde vêm os livros');
    final image = await _draw('mapa', (w * 4).round(), (h * 4).round(), (c) {
      c.scale(4);
      WorldMapView.paint(c, Size(w, h), world,
          counts: m.counts, fresh: m.fresh, land: const Color(0xFF000000 | _land), lit: const Color(0xFF000000 | _plum), edge: Colors.white, freshColor: const Color(0xFF000000 | _new));
    });
    _page.image(image, _left + (_wide - w) / 2, _y, w, h);
    _y += h + 16;

    // O que cada cor quer dizer.
    var x = _left;
    Future<void> key(int rgb, String text) async {
      _dot(x + 4, _y - 3.5, 4, rgb);
      await _write(text, x + 13, _y, 9.5, rgb: _soft);
      x += 13 + _width(text, 9.5, false) + 20;
    }

    if (m.counts.keys.any((c) => !m.fresh.contains(c))) await key(_plum, m.counts.values.toSet().length > 1 ? 'Quanto mais escuro, mais livros' : 'Países dos livros');
    if (m.fresh.isNotEmpty) {
      await key(_new, m.fresh.length == 1 ? 'País novo: nada lido dele antes de ${m.year}' : '${m.fresh.length} países novos: nada lido deles antes de ${m.year}');
    }
    _y += 32;
  }

  /// Os países por extenso, com os novos assinalados.
  Future<void> _countries(ReportMap m) async {
    _room(60);
    await _write('Países', _left, _y, 11.5, b: true, rgb: _plum);
    if (m.fresh.isNotEmpty) {
      final x = _left + _width('Países', 11.5, true) + 16;
      _dot(x, _y - 3.5, 3, _new);
      await _write(m.fresh.length == 1 ? 'país novo: nada lido dele antes de ${m.year}' : 'países novos: nada lido deles antes de ${m.year}', x + 8, _y, 9.5, rgb: _soft);
    }
    _y += 19;
    const cols = 3, gap = 15.0, line = 17.0;
    final cw = (_wide - gap * (cols - 1)) / cols;
    final list = m.counts.entries.toList();
    // De cima para baixo, coluna a coluna; muitos países seguem na folha seguinte.
    for (var at = 0; at < list.length;) {
      final fit = math.max(1, ((PdfSheet.height - _foot - _y) / line).floor());
      final rows = math.min(fit, ((list.length - at) / cols).ceil());
      for (var i = 0; i < rows * cols && at + i < list.length; i++) {
        final e = list[at + i], cx = _left + (i ~/ rows) * (cw + gap), y = _y + (i % rows) * line;
        final flag = await _flag(e.key);
        if (flag != null) _page.image(flag, cx, y - 8.5, 16, 16 * flag.height / flag.width);
        final n = plural(e.value, 'livro', 'livros'), nw = _width(n, 9.5, false);
        await _write(n, cx + cw - nw, y, 9.5, rgb: _soft);
        final fresh = m.fresh.contains(e.key);
        final name = _clip(countryName(e.key), cw - 22 - nw - (fresh ? 14 : 8), 10, false);
        await _write(name, cx + 22, y, 10);
        if (fresh) _dot(cx + 22 + _width(name, 10, false) + 7, y - 3.5, 3, _new);
      }
      at += rows * cols;
      _y += rows * line;
      if (at < list.length) _newPage();
    }
    if (m.missing > 0) {
      _y += 3;
      await _write(m.missing == 1 ? 'Um livro não tem o país na ficha e fica fora do mapa.' : '${m.missing} livros não têm o país na ficha e ficam fora do mapa.', _left, _y, 9.5, rgb: _soft);
      _y += line;
    }
    _y += 16;
  }

  void _dot(double x, double y, double r, int rgb) => _page.stroke([(x, y), (x + .01, y)], r * 2, rgb);

  /// Do que os livros são feitos: umas frases, os países, os assuntos em duas colunas,
  /// cada quantidade por extenso ("7 livros") com a sua barra, e a linha do tempo.
  Future<void> _portrait(Report r) async {
    if (r.summary.isEmpty && r.groups.isEmpty) return;
    final said = _wrap(r.summary.join(' '), _wide, 12.5);
    _room(48 + said.length * 19 + (r.groups.isEmpty ? 0 : 90));
    if (_y > 60) _y += 14;
    await _heading('O retrato em números');
    _y += 8;
    for (final l in said) {
      await _write(l, _left, _y, 12.5);
      _y += 19;
    }
    _y += 14;
    if (r.places case final m?) await _countries(m);
    const gap = 34.0;
    final cw = (_wide - gap) / 2;
    final ends = [_y, _y];
    for (final g in r.groups) {
      final note = g.note == null ? const <String>[] : _wrap(g.note!, cw, 9.5);
      final h = 20.0 + note.length * 13 + g.rows.length * 23 + (g.more > 0 ? 15 : 0) + 14;
      var k = ends[0] <= ends[1] ? 0 : 1;
      if (ends[k] + h > PdfSheet.height - _foot && ends[k] > 60) {
        _newPage();
        ends.fillRange(0, 2, _y);
        k = 0;
      }
      final x = _left + k * (cw + gap);
      var y = ends[k];
      await _write(g.title, x, y, 11.5, b: true, rgb: _plum);
      y += 15;
      for (final l in note) {
        await _write(l, x, y, 9.5, rgb: _soft);
        y += 13;
      }
      y += 5;
      final most = g.rows.map((e) => e.$2).reduce(math.max);
      for (final (name, n) in g.rows) {
        final many = plural(n, 'livro', 'livros'), nw = _width(many, 9.5, false);
        await _write(_clip(name, cw - nw - 10, 10.5, false), x, y, 10.5);
        await _write(many, x + cw - nw, y, 9.5, rgb: _soft);
        _bar(x, y + 6.5, cw, 1, _land);
        _bar(x, y + 6.5, cw, n / most, _plum);
        y += 23;
      }
      if (g.more > 0) {
        await _write('e mais ${g.more}', x, y - 2, 9.5, rgb: _soft);
      }
      ends[k] += h;
    }
    _y = math.max(ends[0], ends[1]) + 8;
    // Um catálogo inteiro não cabe aqui: ele já é a lista.
    if (r.works.isNotEmpty && r.works.length <= 150) await _works(r.works);
  }

  /// A linha do tempo por miúdo: século a século, o ano e a obra.
  Future<void> _works(List<ReportWork> dates) async {
    const line = 14.5, gap = 26.0, at = 42.0;
    final cw = (_wide - gap) / 2;
    final by = <int, List<ReportWork>>{};
    for (final d in dates) {
      (by[centuryOf(d.year)] ??= []).add(d);
    }
    _room(56 + line * 2);
    await _write('Linha do tempo', _left, _y, 11.5, b: true, rgb: _plum);
    _y += 19;
    for (final e in by.entries) {
      _room(18 + line * 2);
      await _write(centuryLabel(e.key), _left, _y, 10.5, b: true, rgb: _plum);
      _y += 16;
      for (var from = 0; from < e.value.length;) {
        final fit = math.max(1, ((PdfSheet.height - _foot - _y) / line).floor());
        final rows = math.min(fit, ((e.value.length - from) / 2).ceil());
        for (var i = 0; i < rows * 2 && from + i < e.value.length; i++) {
          final d = e.value[from + i], x = _left + (i ~/ rows) * (cw + gap), y = _y + (i % rows) * line;
          await _write(originalYearText(d.year), x, y, 9.5, rgb: _soft);
          final title = _clip(d.title, cw - at, 10, false);
          await _write(title, x + at, y, 10);
          final left = cw - at - _width(title, 10, false) - 6;
          if (d.author.isNotEmpty && left > 34) await _write(_clip(d.author, left, 9, false), x + at + cw - at - left, y, 9, rgb: _soft);
        }
        from += rows * 2;
        _y += rows * line;
        if (from < e.value.length) _newPage();
      }
      _y += 12;
    }
  }

  /// Uma barra de pontas redondas, de [part] da largura.
  void _bar(double x, double y, double w, double part, int rgb) {
    const thick = 3.2;
    _page.stroke([(x + thick / 2, y), (x + thick / 2 + math.max(.01, (w - thick) * part), y)], thick, rgb);
  }

  /// Quando cada obra foi escrita: um ponto por livro, no seu ano, e os do mesmo tempo
  /// empilhados. Cada século ocupa o mesmo espaço; os vazios são saltados.
  Future<void> _timeline(List<int> years, int undated) async {
    if (years.isEmpty) return;
    final by = <int, List<int>>{};
    for (final y in [...years]..sort()) {
      (by[centuryOf(y)] ??= []).add(y);
    }
    final centuries = by.keys.toList();
    // Não houve século zero: o I a.C. (-1) encosta no I (1).
    bool jumps(int i) => i > 0 && centuries[i] - centuries[i - 1] > (centuries[i - 1] == -1 ? 2 : 1);
    const skip = 16.0, tallest = 62.0;
    final breaks = [for (var i = 0; i < centuries.length; i++) if (jumps(i)) i].length;
    final slot = (_wide - breaks * skip) / centuries.length;
    double at(int c, int y) => (c > 0 ? y - 1 - (c - 1) * 100 : y + -c * 100) / 100;

    // O maior ponto com que a pilha mais alta ainda cabe.
    late Map<(int, int), int> piles;
    late int highest;
    var dot = 8.0;
    for (;; dot -= .5) {
      piles = {};
      final bins = math.max(1, (slot / dot).floor());
      for (final c in centuries) {
        for (final y in by[c]!) {
          final k = (c, math.min(bins - 1, (at(c, y) * bins).floor()));
          piles[k] = (piles[k] ?? 0) + 1;
        }
      }
      highest = piles.values.reduce(math.max);
      if (highest * dot <= tallest || dot <= 2.5) break;
    }
    // Muitos livros num ano só: os pontos se encostam mais.
    final step = math.min(dot, tallest / highest), high = highest * step, bins = math.max(1, (slot / dot).floor());
    _room(15 + 18 + high + 34);
    await _heading('Quando foram escritos');
    _y += 5;
    await _write(
        'Cada ponto é um livro, no ano da obra.${undated == 0 ? '' : ' ${undated == 1 ? 'Um livro não tem' : '$undated livros não têm'} o ano na ficha.'}', _left, _y, 9.5, rgb: _soft);
    final foot = _y + 14 + high;
    var x = _left;
    for (final (i, c) in centuries.indexed) {
      if (jumps(i)) {
        for (var k = 1; k <= 3; k++) {
          _dot(x + skip * k / 4, foot, .7, _soft);
        }
        x += skip;
      }
      _page.rect(x, foot - .5, slot, 1, _plum);
      for (final edge in [x, x + slot - .8]) {
        _page.rect(edge, foot - .5, .8, 6, _plum);
      }
      for (final e in piles.entries.where((e) => e.key.$1 == c)) {
        final cx = x + (e.key.$2 + .5) * slot / bins;
        for (var n = 0; n < e.value; n++) {
          _dot(cx, foot - 3 - dot / 2 - n * step, dot * .43, _plum);
        }
      }
      final name = centuryLabel(c), n = plural(by[c]!.length, 'livro', 'livros');
      final fits = _width(name, 10, false) < slot - 4;
      await _center(fits ? name : name.substring(7), x + slot / 2, foot + 15, fits ? 10 : 9);
      await _center(_width(n, 9, false) < slot - 2 ? n : '${by[c]!.length}', x + slot / 2, foot + 27, 9, rgb: _soft);
      x += slot;
    }
    _y = foot + 27 + 22;
  }

  Future<void> _section(ReportSection s) async {
    if (s.books.isEmpty) {
      _room(30);
      await _write('${s.title}.', _left, _y + 14, 10.5, rgb: _soft);
      _y += 30;
      return;
    }
    final first = _shape(s.books.first, _half).$4;
    _room(40 + first);
    _y += 14;
    await _write(s.title, _left, _y, 15, b: true, rgb: _plum);
    final n = plural(s.books.length, 'livro', 'livros');
    await _write(n, PdfSheet.width - _right - _width(n, 10, false), _y, 10, rgb: _soft);
    _y += 9;
    _page.rect(_left, _y, _wide, .8, _plum);
    _y += 2;
    // Dois a dois, da esquerda para a direita.
    for (var i = 0; i < s.books.length; i += 2) {
      final pair = s.books.skip(i).take(2).toList();
      final h = pair.map((b) => _shape(b, _half).$4).reduce(math.max);
      _room(h);
      for (final (k, b) in pair.indexed) {
        await _book_(b, _left + k * (_half + _gutter), _half);
      }
      _y += h;
      if (i + 2 < s.books.length) _page.rect(_left, _y, _wide, .5, _rule);
    }
    _y += 18;
  }

  static const _gutter = 26.0, _flagW = 24.0;
  static double get _half => (_wide - _gutter) / 2;

  /// Título, detalhes, onde começa o texto e a altura do livro numa coluna de [w].
  (List<String>, List<String>, double, double) _shape(ReportBook b, double w) {
    final at = (b.place == null ? 0.0 : 20.0) + _flagW + 9;
    final title = _wrap(b.title, w - at, 11, b: true, max: 2), details = _wrap(b.details, w - at, 9, max: 2);
    return (title, details, at, 9 + title.length * 14 + (b.author.isEmpty ? 0 : 13.5) + details.length * 12 + (b.mark.isEmpty ? 0 : 12.5) + 5);
  }

  Future<void> _book_(ReportBook b, double left, double w) async {
    final (title, details, at, _) = _shape(b, w);
    final x = left + at;
    var y = _y + 19;
    if (b.place != null) await _write('${b.place}', left, y, 10, rgb: _soft);
    final flag = b.country == null ? null : await _flag(b.country!);
    if (flag != null) _page.image(flag, x - 9 - _flagW, y - 9.5, _flagW, _flagW * flag.height / flag.width);
    for (final l in title) {
      await _write(l, x, y, 11, b: true);
      y += 14;
    }
    if (b.author.isNotEmpty) {
      await _write(_clip(b.author, w - at, 10, false), x, y, 10);
      y += 13.5;
    }
    for (final l in details) {
      await _write(l, x, y, 9, rgb: _soft);
      y += 12;
    }
    if (b.mark.isNotEmpty) await _write(b.mark, x, y + .5, 9, b: true, rgb: _plum);
  }
}
