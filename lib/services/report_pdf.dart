import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' show Colors;
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../core/app_logo.dart';
import '../core/pdf_book.dart';
import '../core/stars.dart';
import '../core/text.dart' show fold;
import '../core/widgets.dart' show BookCoverArt;
import '../domain/report.dart';

part 'list_pdf.dart';

const _plum = 0x451A38, _cream = 0xF1E6D2, _ink = 0x2B1A26, _soft = 0x69565F, _rule = 0xDDD0C4;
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
    await _facts(r.facts);
    for (final s in r.sections) {
      await _section(s);
    }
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

  Future<void> _facts(List<(String, String)> facts) async {
    if (facts.isEmpty) return;
    const col = 108.0;
    for (final (what, value) in facts) {
      final lines = _wrap(value, _wide - col, 10.5, max: 4);
      await _write(what, _left, _y, 10.5, rgb: _soft);
      for (final (i, l) in lines.indexed) {
        await _write(l, _left + col, _y + i * 15, 10.5);
      }
      _y += lines.length * 15 + 4;
    }
    _y += 10;
  }

  Future<void> _section(ReportSection s) async {
    if (s.books.isEmpty) {
      _room(30);
      await _write('${s.title}.', _left, _y + 14, 10.5, rgb: _soft);
      _y += 30;
      return;
    }
    _room(82);
    _y += 14;
    await _write(s.title, _left, _y, 15, b: true, rgb: _plum);
    final n = '${s.books.length}';
    await _write(n, PdfSheet.width - _right - _width(n, 11, false), _y, 11, rgb: _soft);
    _y += 9;
    _page.rect(_left, _y, _wide, .8, _plum);
    _y += 4;
    for (final b in s.books) {
      await _row(b);
    }
    _y += 18;
  }

  Future<void> _row(ReportBook b) async {
    const flagW = 26.0, gap = 12.0;
    final x = _left + (b.place == null ? 0 : 24) + flagW + gap;
    final markW = b.mark.isEmpty ? 0.0 : math.max(92.0, _width(b.mark, 9.5, false) + 12);
    final w = PdfSheet.width - _right - x - markW;
    final title = _wrap(b.title, w, 12, b: true, max: 2);
    final details = _wrap(b.details, w, 9.5, max: 2);
    final h = 9 + title.length * 15.5 + (b.author.isEmpty ? 0 : 14) + details.length * 12.5 + 6;
    _room(h);
    final top = _y + 9;
    if (b.place != null) await _write('${b.place}', _left, top + 11, 11, rgb: _soft);
    final flag = b.country == null ? null : await _flag(b.country!);
    if (flag != null) {
      final fh = flagW * flag.height / flag.width;
      _page.image(flag, x - gap - flagW, top + 1, flagW, fh);
    }
    var y = top + 11;
    for (final l in title) {
      await _write(l, x, y, 12, b: true);
      y += 15.5;
    }
    if (b.author.isNotEmpty) {
      await _write(_clip(b.author, w, 10.5, false), x, y - 1, 10.5);
      y += 14;
    }
    for (final l in details) {
      await _write(l, x, y - 1, 9.5, rgb: _soft);
      y += 12.5;
    }
    if (b.mark.isNotEmpty) await _write(b.mark, PdfSheet.width - _right - _width(b.mark, 9.5, false), top + 11, 9.5, rgb: _soft);
    _y += h;
    _page.rect(_left, _y, _wide, .5, _rule);
  }
}
