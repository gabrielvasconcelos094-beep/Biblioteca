part of 'report_pdf.dart';

/// Um livro na lista em PDF. [cover]: o arquivo da capa; nulo ou ilegível, vai uma
/// capa de pano com o título.
class ListedBook {
  final String title, author, details;
  final String? country;
  final double? rating;
  final File? cover;
  const ListedBook({required this.title, this.author = '', this.details = '', this.country, this.rating, this.cover});
}

/// Uma lista para mandar a alguém: numerada ([ranked]) ou não.
class BookList {
  final String title;
  final String? reader;
  final bool ranked;
  final List<ListedBook> books;
  const BookList({required this.title, this.reader, required this.ranked, required this.books});

  String get file => 'biblio-${fold(title).replaceAll(RegExp('[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-+|-+$'), '')}.pdf';
}

/// Desenha a lista em folhas A4. O ranking abre com um pódio e segue lugar a lugar; a
/// lista sem ordem é uma parede de capas.
Future<Uint8List> listPdf(BookList l) async => (await _Press.open()).printList(l);

const _paper = 0xFCF8F1, _gold = 0xE2C27A;
const _places = [0xE9BC4B, 0xBFC6CF, 0xD09560];

extension _ListPress on _Press {
  Future<Uint8List> printList(BookList l) async {
    _book = PdfBook(l.title);
    _sheet();
    final covers = <int, PdfImage>{};
    // Quanto cada capa mede na folha: a do pódio pede mais pontos.
    Future<PdfImage> cover(int i, double w) async => covers[i] ??= await _coverOf(l.books[i], w);
    if (l.ranked && l.books.length >= 3) {
      await _podium(l, cover);
      await _places_(l, 3, cover);
    } else if (l.ranked) {
      await _banner(l);
      await _places_(l, 0, cover);
    } else {
      await _banner(l);
      await _wall(l, cover);
    }
    await _feet();
    return _book.save();
  }

  void _sheet() {
    _newPage();
    _page.rect(0, 0, PdfSheet.width, PdfSheet.height, _paper);
    _y = 52;
  }

  /// O nome da lista e quantos livros tem, sobre a faixa roxa. Devolve onde acaba.
  Future<double> _head(BookList l, double h) async {
    _page.rect(0, 0, PdfSheet.width, h, _plum);
    _mark(PdfSheet.width - _right - 26, 42, 40, _cream);
    var size = 38.0;
    while (size > 24 && _wrap(l.title, _Press._wide - 60, size, b: true).length > 1) {
      size -= 2;
    }
    var y = 46 + size * .8;
    for (final line in _wrap(l.title, _Press._wide - 60, size, b: true, max: 2)) {
      await _write(line, _left - 1, y, size, b: true, rgb: _cream);
      y += size * 1.15;
    }
    final n = l.books.length;
    final said = [
      if ((l.reader ?? '').trim().isNotEmpty) l.reader!.trim(),
      '${n == 1 ? '1 livro' : '$n livros'}${l.ranked && n > 1 ? ', do primeiro ao último lugar' : ''}',
    ].join(', ');
    y += 2;
    await _write(_clip(said, _Press._wide - 60, 12.5, false), _left, y, 12.5, rgb: _gold);
    return y;
  }

  Future<void> _banner(BookList l) async {
    const h = 138.0;
    await _head(l, h);
    _y = h + 30;
  }

  /// O primeiro no meio e mais alto, o segundo à esquerda, o terceiro à direita.
  Future<void> _podium(BookList l, Future<PdfImage> Function(int, double) cover) async {
    const big = 138.0, small = 108.0, base = 356.0, h = 382.0;
    await _head(l, h);
    final mid = PdfSheet.width / 2;
    for (final (i, cx, w) in [(1, mid - 172, small), (2, mid + 172, small), (0, mid, big)]) {
      final img = await cover(i, w);
      final ch = w * img.height / img.width;
      _page.image(img, cx - w / 2, base - ch, w, ch);
      await _medal('${i + 1}', cx, base, i == 0 ? 19 : 16, _places[i]);
    }
    var bottom = 0.0;
    for (final (i, cx) in [(1, mid - 172), (0, mid), (2, mid + 172)]) {
      final b = l.books[i];
      var y = h + 30;
      for (final t in _wrap(b.title, 156, i == 0 ? 15 : 13, b: true, max: 3)) {
        await _center(t, cx, y, i == 0 ? 15 : 13, b: true);
        y += i == 0 ? 18 : 16;
      }
      if (b.author.isNotEmpty) {
        await _center(_clip(b.author, 156, 10.5, false), cx, y, 10.5);
        y += 16;
      }
      y = await _origin(b, cx, y, 156);
      if (b.rating case final v?) {
        final s = await _stars(v);
        _page.image(s, cx - 32, y - 8, 64, 12.8);
        y += 16;
      }
      bottom = math.max(bottom, y);
    }
    _y = bottom + 10;
    if (l.books.length > 3) _page.rect(_left, _y, _Press._wide, .8, _rule);
    _y += 8;
  }

  /// Bandeira e país, centrados.
  Future<double> _origin(ListedBook b, double cx, double y, double w) async {
    final flag = b.country == null ? null : await _flag(b.country!);
    if (flag == null && b.details.isEmpty) return y;
    final room = flag == null ? 0.0 : 22.0;
    final text = _clip(b.details, w - room, 9.5, false), tw = _width(text, 9.5, false);
    var x = cx - (tw + room) / 2;
    if (flag != null) {
      _page.image(flag, x, y - 9, 17, 17 * flag.height / flag.width);
      x += room;
    }
    await _write(text, x, y, 9.5, rgb: _soft);
    return y + 15;
  }

  Future<void> _places_(BookList l, int from, Future<PdfImage> Function(int, double) cover) async {
    const cw = 44.0, slot = 34.0;
    for (var i = from; i < l.books.length; i++) {
      final b = l.books[i];
      final x = _left + slot + cw + 16;
      final right = b.rating == null ? 0.0 : 76.0;
      final w = PdfSheet.width - _right - x - right;
      final title = _wrap(b.title, w, 13.5, b: true, max: 2);
      const h = cw * 1.46 + 18;
      if (_y + h > PdfSheet.height - _foot) _sheet();
      final n = '${i + 1}', size = n.length > 2 ? 15.0 : 20.0;
      if (i < 3) {
        await _medal(n, _left + 13, _y + h / 2, 15, _places[i]);
      } else {
        await _write(n, _left + 13 - _width(n, size, true) / 2, _y + h / 2 + size * .34, size, b: true, rgb: _plum);
      }
      _page.image(await cover(i, cw), _left + slot, _y + 9, cw, cw * 1.46);
      final lines = title.length * 17 + (b.author.isEmpty ? 0 : 15) + (b.details.isEmpty && b.country == null ? 0 : 14);
      var y = _y + (h - lines) / 2 + 12;
      for (final t in title) {
        await _write(t, x, y, 13.5, b: true);
        y += 17;
      }
      if (b.author.isNotEmpty) {
        await _write(_clip(b.author, w, 11, false), x, y - 1, 11);
        y += 15;
      }
      final flag = b.country == null ? null : await _flag(b.country!);
      if (flag != null) _page.image(flag, x, y - 9, 17, 17 * flag.height / flag.width);
      if (b.details.isNotEmpty) await _write(_clip(b.details, w - 22, 9.5, false), x + (flag == null ? 0 : 22), y, 9.5, rgb: _soft);
      if (b.rating case final v?) _page.image(await _stars(v), PdfSheet.width - _right - 64, _y + h / 2 - 6.4, 64, 12.8);
      _y += h;
      if (i < l.books.length - 1) _page.rect(x, _y, PdfSheet.width - _right - x, .5, _rule);
    }
  }

  Future<void> _wall(BookList l, Future<PdfImage> Function(int, double) cover) async {
    const cols = 4, gap = 28.0;
    final cw = (_Press._wide - gap * (cols - 1)) / cols, ch = cw * 1.46;
    for (var at = 0; at < l.books.length; at += cols) {
      final row = l.books.skip(at).take(cols).toList();
      final titles = [for (final b in row) _wrap(b.title, cw, 10.5, b: true, max: 3)];
      final h = ch + 14 + titles.map((t) => t.length).reduce(math.max) * 13 + 13 + 15 + (row.any((b) => b.rating != null) ? 14 : 0) + 14;
      if (_y + h > PdfSheet.height - _foot) _sheet();
      for (final (k, b) in row.indexed) {
        final x = _left + k * (cw + gap);
        _page.image(await cover(at + k, cw), x, _y, cw, ch);
        var y = _y + ch + 16;
        for (final t in titles[k]) {
          await _write(t, x, y, 10.5, b: true);
          y += 13;
        }
        if (b.author.isNotEmpty) {
          await _write(_clip(b.author, cw, 9.5, false), x, y, 9.5);
          y += 14;
        }
        final flag = b.country == null ? null : await _flag(b.country!);
        if (flag != null) _page.image(flag, x, y - 8, 15, 15 * flag.height / flag.width);
        if (b.details.isNotEmpty) await _write(_clip(b.details, cw - 20, 8.5, false), x + (flag == null ? 0 : 20), y, 8.5, rgb: _soft);
        if (flag != null || b.details.isNotEmpty) y += 14;
        if (b.rating case final v?) _page.image(await _stars(v), x, y - 8.5, 52, 10.4);
      }
      _y += h;
    }
  }

  Future<void> _center(String s, double cx, double y, double size, {bool b = false, int rgb = _ink}) =>
      _write(s, cx - _width(s, size, b) / 2, y, size, b: b, rgb: rgb);

  /// O número do lugar numa medalha.
  Future<void> _medal(String n, double cx, double cy, double r, int rgb) async {
    _page.image(await _draw('medalha $rgb', 80, 80, (c) {
      const o = Offset(40, 40);
      c.drawCircle(o, 39, Paint()..color = const Color(0xFFFCF8F1));
      c.drawCircle(
          o,
          35,
          Paint()
            ..shader = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [
              Color.lerp(Color(0xFF000000 | rgb), Colors.white, .45)!,
              Color(0xFF000000 | rgb),
            ]).createShader(const Rect.fromLTWH(5, 5, 70, 70)));
    }), cx - r, cy - r, r * 2, r * 2);
    await _center(n, cx, cy + r * .36, r * 1.05, b: true, rgb: 0x3A2A10);
  }

  Future<PdfImage> _stars(double v) => _draw('estrelas $v', 320, 64, (c) {
        for (var i = 0; i < 5; i++) {
          paintStar(c, Offset(i * 64 + 2, 2), 60, v >= i + 1 ? 1 : (v >= i + .5 ? .5 : 0), StarInk.onPaper);
        }
      });

  Future<PdfImage> _draw(String key, int w, int h, void Function(Canvas) paint) async => _drawn[key] ??= await () async {
        final rec = ui.PictureRecorder();
        paint(Canvas(rec));
        final pic = rec.endRecording();
        final img = await _Press._pixels(await pic.toImage(w, h));
        pic.dispose();
        return img;
      }();

  /// A capa em 2 por 3 (1,46), de cantos redondos, com o vinco da lombada.
  Future<PdfImage> _coverOf(ListedBook b, double width) async {
    final w = (width * 2.4).round(), h = (width * 1.46 * 2.4).round();
    ui.Image? art;
    try {
      if (b.cover case final f? when f.existsSync()) {
        final codec = await ui.instantiateImageCodec(f.readAsBytesSync(), targetWidth: w);
        art = (await codec.getNextFrame()).image;
      }
    } on Object {/* arquivo ilegível: vai a de pano */}
    final size = Size(w.toDouble(), h.toDouble());
    final rec = ui.PictureRecorder();
    final c = Canvas(rec)..clipRRect(RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(w * .035)));
    if (art != null) {
      paintImage(canvas: c, rect: Offset.zero & size, image: art, fit: BoxFit.cover, filterQuality: FilterQuality.medium);
    } else {
      final cloth = BookCoverArt.clothFor(b.title);
      c.drawRect(Offset.zero & size, Paint()..color = cloth);
      final gilt = Paint()..color = BookCoverArt.gilt;
      for (final y in [h * .1, h * .9]) {
        c.drawRect(Rect.fromLTWH(w * .16, y, w * .72, math.max(1, w * .008)), gilt);
      }
      var letter = w / 6.5;
      TextPainter paint() => TextPainter(
          text: TextSpan(text: b.title, style: TextStyle(fontFamily: 'Literata', fontSize: letter, height: 1.15, fontWeight: FontWeight.w600, color: const Color(0xFFF6EBD0))),
          textAlign: TextAlign.center,
          textDirection: TextDirection.ltr,
          maxLines: 6,
          ellipsis: '…')
        ..layout(maxWidth: w * .72, minWidth: w * .72);
      var t = paint();
      while (letter > w / 13 && (t.height > h * .66 || t.minIntrinsicWidth > w * .72)) {
        t.dispose();
        letter *= .9;
        t = paint();
      }
      t.paint(c, Offset(w * .16, (h - t.height) / 2));
      t.dispose();
    }
    c.drawRect(
        Rect.fromLTWH(0, 0, w * .09, h.toDouble()),
        Paint()
          ..shader = const LinearGradient(colors: [Color(0x40000000), Color(0x00000000), Color(0x33000000), Color(0x00000000)], stops: [0, .35, .7, 1])
              .createShader(Rect.fromLTWH(0, 0, w * .09, h.toDouble())));
    final pic = rec.endRecording();
    final out = await _Press._pixels(await pic.toImage(w, h));
    pic.dispose();
    art?.dispose();
    return out;
  }
}
