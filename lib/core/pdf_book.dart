/// PDF com a tipografia do app: letra embutida (Literata), cores, imagens e o
/// logotipo. Medidas em pontos, a partir do canto superior esquerdo da folha.
///
/// O das etiquetas (`pdf.dart`) continua à parte: só usa as fontes que todo
/// leitor já tem.
library;

import 'dart:convert';
import 'dart:io' show ZLibCodec;
import 'dart:typed_data';

/// Uma fonte TrueType: o bastante para medir e para embutir.
class PdfFont {
  final Uint8List bytes;
  final ByteData _d;
  final _tables = <String, int>{};
  late final int _units, _metrics;
  final _cmap = <int, int>{};

  /// Letras usadas: glifo → código, para o arquivo levar as larguras e o texto
  /// continuar pesquisável.
  final _used = <int, int>{};

  PdfFont(this.bytes) : _d = ByteData.sublistView(bytes) {
    final n = _d.getUint16(4);
    for (var i = 0; i < n; i++) {
      final at = 12 + i * 16;
      _tables[latin1.decode(bytes.sublist(at, at + 4))] = _d.getUint32(at + 8);
    }
    _units = _d.getUint16(_tables['head']! + 18);
    _metrics = _d.getUint16(_tables['hhea']! + 34);
    _readCmap();
  }

  void _readCmap() {
    final base = _tables['cmap']!;
    for (var i = 0; i < _d.getUint16(base + 2); i++) {
      final t = base + _d.getUint32(base + 4 + i * 8 + 4);
      if (_d.getUint16(t) == 4) {
        final seg = _d.getUint16(t + 6) ~/ 2;
        final ends = t + 14, starts = ends + seg * 2 + 2, deltas = starts + seg * 2, offsets = deltas + seg * 2;
        for (var k = 0; k < seg; k++) {
          final a = _d.getUint16(starts + k * 2), b = _d.getUint16(ends + k * 2);
          final delta = _d.getUint16(deltas + k * 2), off = _d.getUint16(offsets + k * 2);
          for (var c = a; c <= b && c != 0xFFFF; c++) {
            var g = c;
            if (off != 0) {
              g = _d.getUint16(offsets + k * 2 + off + (c - a) * 2);
              if (g == 0) continue;
            }
            g = (g + delta) & 0xFFFF;
            if (g != 0) _cmap[c] = g;
          }
        }
      } else if (_d.getUint16(t) == 12) {
        for (var k = 0; k < _d.getUint32(t + 12); k++) {
          final g = t + 16 + k * 12, a = _d.getUint32(g), b = _d.getUint32(g + 4), first = _d.getUint32(g + 8);
          for (var c = a; c <= b; c++) {
            _cmap[c] = first + c - a;
          }
        }
      }
    }
  }

  /// Todas as letras de [s] existem nesta fonte?
  bool has(String s) => s.runes.every((r) => r == 0x20 || _cmap.containsKey(r));

  int _advance(int glyph) => _d.getUint16(_tables['hmtx']! + (glyph < _metrics ? glyph : _metrics - 1) * 4);

  double width(String s, double size) => s.runes.fold(0, (a, r) => a + _advance(_cmap[r] ?? 0)) * size / _units;

  String _hex(String s) => s.runes.map((r) {
        final g = _cmap[r] ?? 0;
        _used[g] = r;
        return _h4(g);
      }).join();

  int _k(int v) => (v * 1000 / _units).round();
  List<int> get _box => [for (var i = 0; i < 4; i++) _k(_d.getInt16(_tables['head']! + 36 + i * 2))];
  int get _ascent => _k(_d.getInt16(_tables['hhea']! + 4));
  int get _descent => _k(_d.getInt16(_tables['hhea']! + 6));
}

String _h4(int v) => v.toRadixString(16).padLeft(4, '0');
String _utf16(String s) => s.codeUnits.map(_h4).join();
String _n(double v) => v.toStringAsFixed(2);

/// Pontos em RGBA.
class PdfImage {
  final int width, height;
  final Uint8List rgba;
  const PdfImage(this.width, this.height, this.rgba);
}

class PdfSheet {
  final PdfBook _book;
  final _ops = StringBuffer();
  final _images = <int>{};
  PdfSheet._(this._book);

  static double get width => 595.28;
  static double get height => 841.89;

  String _color(int rgb) => [for (final s in [16, 8, 0]) ((rgb >> s & 255) / 255).toStringAsFixed(3)].join(' ');
  String _at(double x, double y) => '${_n(x)} ${_n(height - y)}';

  void rect(double x, double y, double w, double h, int rgb) => _ops.writeln('${_color(rgb)} rg ${_at(x, y + h)} ${_n(w)} ${_n(h)} re f');

  /// Traço de cantos redondos.
  void stroke(List<(double, double)> points, double thick, int rgb) {
    _ops.write('${_color(rgb)} RG ${_n(thick)} w 1 J 1 j ');
    for (final (i, (x, y)) in points.indexed) {
      _ops.write('${_at(x, y)} ${i == 0 ? 'm' : 'l'} ');
    }
    _ops.writeln('S 0 J 0 j');
  }

  /// [y] é a linha de base. O que a fonte não tem precisa ir como [image].
  void text(String s, double x, double y, double size, PdfFont font, int rgb) {
    if (s.isEmpty) return;
    _ops.writeln('BT ${_color(rgb)} rg /F${_book._font(font)} ${_n(size)} Tf ${_at(x, y)} Td <${font._hex(s)}> Tj ET');
  }

  void image(PdfImage i, double x, double y, double w, double h) {
    final k = _book._image(i);
    _images.add(k);
    _ops.writeln('q ${_n(w)} 0 0 ${_n(h)} ${_at(x, y + h)} cm /I$k Do Q');
  }
}

class PdfBook {
  final String title;
  final sheets = <PdfSheet>[];
  final _fonts = <PdfFont>[];
  final _pictures = <PdfImage>[];
  PdfBook(this.title);

  PdfSheet add() {
    sheets.add(PdfSheet._(this));
    return sheets.last;
  }

  int _font(PdfFont f) {
    if (!_fonts.contains(f)) _fonts.add(f);
    return _fonts.indexOf(f);
  }

  int _image(PdfImage i) {
    final at = _pictures.indexWhere((x) => identical(x, i));
    if (at >= 0) return at;
    _pictures.add(i);
    return _pictures.length - 1;
  }

  Uint8List save() {
    final out = BytesBuilder(copy: false);
    final at = <int>[0];
    final zip = ZLibCodec();
    void raw(String s) => out.add(latin1.encode(s));
    // os números são dados antes, porque os objetos se citam
    int reserve() {
      at.add(0);
      return at.length - 1;
    }

    void object(int id, String body, [List<int>? stream]) {
      at[id] = out.length;
      if (stream == null) {
        raw('$id 0 obj\n<< $body >>\nendobj\n');
      } else {
        final z = zip.encode(stream);
        raw('$id 0 obj\n<< $body /Filter /FlateDecode /Length ${z.length} >>\nstream\n');
        out.add(z);
        raw('\nendstream\nendobj\n');
      }
    }

    raw('%PDF-1.5\n');
    out.add([0x25, 0xE2, 0xE3, 0xCF, 0xD3, 0x0A]);
    final catalog = reserve(), tree = reserve(), info = reserve();

    final fontIds = <int>[];
    for (final f in _fonts) {
      final id = reserve(), cid = reserve(), about = reserve(), file = reserve(), map = reserve();
      fontIds.add(id);
      final name = 'Biblio${_fonts.indexOf(f)}';
      object(id, '/Type /Font /Subtype /Type0 /BaseFont /$name /Encoding /Identity-H /DescendantFonts [$cid 0 R] /ToUnicode $map 0 R');
      final widths = [for (final g in f._used.keys) '$g [${f._k(f._advance(g))}]'].join(' ');
      object(cid,
          '/Type /Font /Subtype /CIDFontType2 /BaseFont /$name /CIDSystemInfo << /Registry (Adobe) /Ordering (Identity) /Supplement 0 >> /FontDescriptor $about 0 R /CIDToGIDMap /Identity /DW 500 /W [$widths]');
      object(about,
          '/Type /FontDescriptor /FontName /$name /Flags 4 /FontBBox [${f._box.join(' ')}] /ItalicAngle 0 /Ascent ${f._ascent} /Descent ${f._descent} /CapHeight 700 /StemV 80 /FontFile2 $file 0 R');
      object(file, '/Length1 ${f.bytes.length}', f.bytes);
      final chars = [for (final e in f._used.entries) '<${_h4(e.key)}> <${_utf16(String.fromCharCode(e.value))}>'];
      final cmap = StringBuffer('/CIDInit /ProcSet findresource begin 12 dict begin begincmap /CMapType 2 def /CMapName /U def\n'
          '1 begincodespacerange <0000> <FFFF> endcodespacerange\n');
      for (var i = 0; i < chars.length; i += 100) {
        final part = chars.skip(i).take(100).toList();
        cmap.write('${part.length} beginbfchar\n${part.join('\n')}\nendbfchar\n');
      }
      cmap.write('endcmap CMapName currentdict /CMap defineresource pop end end');
      object(map, '', latin1.encode('$cmap'));
    }

    final imageIds = <int>[];
    for (final i in _pictures) {
      final id = reserve(), mask = reserve(), n = i.width * i.height;
      imageIds.add(id);
      final rgb = Uint8List(n * 3), alpha = Uint8List(n);
      for (var k = 0; k < n; k++) {
        rgb[k * 3] = i.rgba[k * 4];
        rgb[k * 3 + 1] = i.rgba[k * 4 + 1];
        rgb[k * 3 + 2] = i.rgba[k * 4 + 2];
        alpha[k] = i.rgba[k * 4 + 3];
      }
      final size = '/Type /XObject /Subtype /Image /Width ${i.width} /Height ${i.height} /BitsPerComponent 8';
      object(id, '$size /ColorSpace /DeviceRGB /SMask $mask 0 R', rgb);
      object(mask, '$size /ColorSpace /DeviceGray', alpha);
    }

    final fonts = [for (final (i, id) in fontIds.indexed) '/F$i $id 0 R'].join(' ');
    final kids = <int>[];
    for (final s in sheets) {
      final id = reserve(), body = reserve();
      kids.add(id);
      final images = [for (final i in s._images) '/I$i ${imageIds[i]} 0 R'].join(' ');
      object(id,
          '/Type /Page /Parent $tree 0 R /MediaBox [0 0 ${_n(PdfSheet.width)} ${_n(PdfSheet.height)}] /Resources << /Font << $fonts >> /XObject << $images >> >> /Contents $body 0 R');
      object(body, '', latin1.encode('${s._ops}'));
    }
    object(catalog, '/Type /Catalog /Pages $tree 0 R /Lang (pt-BR) /ViewerPreferences << /DisplayDocTitle true >>');
    object(tree, '/Type /Pages /Count ${kids.length} /Kids [${kids.map((k) => '$k 0 R').join(' ')}]');
    object(info, '/Title <FEFF${_utf16(title)}> /Creator <FEFF${_utf16('Biblio')}>');

    final xref = out.length;
    raw('xref\n0 ${at.length}\n0000000000 65535 f \n');
    for (final o in at.skip(1)) {
      raw('${o.toString().padLeft(10, '0')} 00000 n \n');
    }
    raw('trailer\n<< /Size ${at.length} /Root $catalog 0 R /Info $info 0 R >>\nstartxref\n$xref\n%%EOF\n');
    return out.toBytes();
  }
}
