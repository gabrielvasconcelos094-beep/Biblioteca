import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/app_logo.dart';
import '../../core/book_tint.dart';
import '../../core/cloth.dart';
import '../../core/countries.dart';
import '../../core/country_field.dart' show Flag;
import '../../core/poster.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/when.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/days.dart';
import '../../domain/liking.dart';
import '../../domain/origins.dart' show originalYearText;
import '../../domain/possession.dart';
import '../../domain/snapshot.dart';
import 'liking.dart';

/// A leitura inteira numa imagem: capa, autor, país, datas, estrelas e o caminho do
/// Gostômetro. [readId]: qual leitura; nula = a última que terminou.
Future<void> openReadingCard(BuildContext context, int bookId, {int? readId, bool fresh = false}) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ReadingCardPage(bookId: bookId, readId: readId, fresh: fresh)));

enum _Look { color, cover, ticket }

class ReadingCardPage extends StatefulWidget {
  final int bookId;
  final int? readId;

  /// Acaba de terminar: a tela é a última parte da despedida do livro.
  final bool fresh;
  const ReadingCardPage({super.key, required this.bookId, this.readId, this.fresh = false});
  @override
  State<ReadingCardPage> createState() => _ReadingCardPageState();
}

class _ReadingCardPageState extends State<ReadingCardPage> {
  final _key = GlobalKey();
  _Look _look = _Look.color;
  Color? _color;
  bool _tall = true, _curve = true, _busy = false;

  Future<void> _do(Future<void> Function() go) async {
    setState(() => _busy = true);
    await go();
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final p = context.pal;
    final b = s.book(widget.bookId);
    final reads = b == null ? const <ReadRow>[] : s.readsOf(b.id);
    final r = reads.where((r) => widget.readId == null ? r.status == 'done' : r.id == widget.readId).lastOrNull ?? reads.lastOrNull;
    if (b == null || r == null) {
      return Scaffold(appBar: ClothBar(title: const Text('Imagem da leitura')), body: const EmptyState(icon: Icons.image_outlined, text: 'Este livro ainda não tem leitura.'));
    }
    final curve = likingCurve(s, b, r);
    final data = ReadingFacts.of(s, b, r, curve: _curve && curve.points.isNotEmpty ? curve : null);
    final own = _deep(b);
    final back = _color ?? own;
    final author = data.author;
    final text = '${b.title}${author.isEmpty ? '' : ', $author'}';
    return Scaffold(
      appBar: ClothBar(title: const Text('Imagem da leitura')),
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Center(
                child: DecoratedBox(
                  decoration: const BoxDecoration(boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 16, offset: Offset(0, 6))]),
                  child: Poster(
                    boundary: _key,
                    height: _tall ? 640 : 450,
                    color: back,
                    child: switch (_look) {
                      _Look.color => _Backdrop(color: back, child: _Story(data, tall: _tall, ink: inkOn(back))),
                      _Look.cover => _Backdrop(color: back, book: b, tinted: _color != null, child: _Story(data, tall: _tall, ink: _color == null ? Colors.white : inkOn(back))),
                      _Look.ticket => _Ticket(data, tall: _tall, back: back),
                    },
                  ),
                ),
              ),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Row(children: [
              for (final (l, name) in const [(_Look.color, 'Cor'), (_Look.cover, 'Capa'), (_Look.ticket, 'Ficha')])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(label: Text(name), selected: _look == l, onSelected: (_) => setState(() => _look = l)),
                ),
              if (curve.points.isNotEmpty) FilterChip(label: const Text('Gostômetro'), selected: _curve, onSelected: (v) => setState(() => _curve = v)),
            ]),
          ),
          Padding(padding: const EdgeInsets.only(top: 6), child: PosterSwatches(own: own, value: _color, onChanged: (c) => setState(() => _color = c))),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
            child: Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Row(mainAxisSize: MainAxisSize.min, children: [
                for (final (tall, icon, name) in const [(true, Icons.smartphone, 'Tela cheia'), (false, Icons.crop_portrait, 'Retrato')])
                  IconButton(
                    tooltip: name,
                    isSelected: _tall == tall,
                    color: _tall == tall ? p.text : p.muted,
                    style: IconButton.styleFrom(backgroundColor: _tall == tall ? p.text.withValues(alpha: .1) : null),
                    onPressed: () => setState(() => _tall = tall),
                    icon: Icon(icon),
                  ),
              ]),
              Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(tooltip: 'Guardar na galeria', color: p.text, onPressed: _busy ? null : () => _do(() => savePoster(context, _key, 'leitura')), icon: const Icon(Icons.download)),
                const SizedBox(width: 6),
                FilledButton.icon(
                  onPressed: _busy ? null : () => _do(() => sharePoster(context, _key, 'leitura', text: text)),
                  icon: const Icon(Icons.share, size: 20),
                  label: const Text('Compartilhar'),
                ),
              ]),
            ]),
          ),
          if (widget.fresh) Padding(padding: const EdgeInsets.only(bottom: 6), child: TextButton(onPressed: () => Navigator.pop(context), child: const Text('Agora não'))),
        ]),
      ),
    );
  }

  static Color _deep(BookRow b) {
    final h = HSLColor.fromColor(bookColor(b));
    return h.withSaturation((h.saturation * .95).clamp(0.0, .62)).withLightness(h.lightness.clamp(.2, .32)).toColor();
  }
}

/// O que vai na imagem, já em palavras.
class ReadingFacts {
  final BookRow book;
  final String author;
  final String? country, countryLine, dates, details, from, to;
  final double? rating;
  final LikingCurve? curve;
  const ReadingFacts._(this.book, this.author, this.country, this.countryLine, this.dates, this.details, this.from, this.to, this.rating, this.curve);

  factory ReadingFacts.of(Snapshot s, BookRow b, ReadRow r, {LikingCurve? curve}) {
    final from = startKnown(r) ? r.startedAt : null, to = r.finishedAt;
    const day = fullDate;
    final days = from == null || to == null || r.yearOnly ? 0 : daysBetween(from, to) + 1;
    final medium = mediumOf(b, r);
    return ReadingFacts._(
      b,
      s.authorsOf(b).take(2).join(' e '),
      b.originCountry,
      [if (b.originCountry case final c?) countryName(c), if (b.originalYear case final y?) originalYearText(y)].join(', '),
      to == null
          ? (from == null ? null : 'Desde ${day(from)}')
          : r.yearOnly
          ? 'Lido em ${to.year}'
          : from == null
          ? 'Terminado em ${day(to)}'
          : days == 1
          ? day(to)
          : _span(from, to),
      [
        if (days == 1) 'em um dia' else if (days > 1) 'em $days dias',
        if (b.pageCount case final n?) plural(n, 'página', 'páginas'),
        if (medium != null && hasDigital(b)) mediumLabel(b, medium).toLowerCase().replaceFirst('kindle', 'Kindle'),
      ].join(', '),
      from == null ? null : DateFormat('dd MMM y', 'pt_BR').format(from).replaceAll('.', ''),
      to == null ? null : (r.yearOnly ? '${to.year}' : DateFormat('dd MMM y', 'pt_BR').format(to).replaceAll('.', '')),
      r.rating ?? (reads(s, b) == 1 ? b.rating : null),
      curve,
    );
  }
  static int reads(Snapshot s, BookRow b) => s.readsOf(b.id).length;
}

/// "22 a 27 de dezembro de 2026", dizendo só uma vez o que se repete.
String _span(DateTime a, DateTime b) => a.year != b.year
    ? '${fullDate(a)} a ${fullDate(b)}'
    : a.month != b.month
    ? '${dayMonth(a)} a ${fullDate(b)}'
    : '${a.day == 1 ? '1º' : a.day} a ${fullDate(b)}';

/// O fundo: a cor em degradê ou a própria capa, desfocada, sob a cor.
class _Backdrop extends StatelessWidget {
  final Color color;
  final BookRow? book;
  final bool tinted;
  final Widget child;
  const _Backdrop({required this.color, this.book, this.tinted = false, required this.child});
  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        if (book case final b?)
          LayoutBuilder(
            builder: (_, c) => ClipRect(
              child: ImageFiltered(
                imageFilter: ui.ImageFilter.blur(sigmaX: 24, sigmaY: 24, tileMode: TileMode.clamp),
                child: OverflowBox(maxWidth: double.infinity, maxHeight: double.infinity, child: CoverImage(b, width: c.maxHeight / 1.35, radius: 0)),
              ),
            ),
          ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: book == null
                  ? [Color.lerp(color, Colors.white, .13)!, color, Color.lerp(color, Colors.black, .2)!]
                  : tinted
                  ? [color.withValues(alpha: .62), color.withValues(alpha: .88)]
                  : const [Color(0x73000000), Color(0xC2000000)],
              stops: book == null ? const [0, .5, 1] : null,
            ),
          ),
        ),
        child,
      ]);
}

TextStyle _ink(Color c, double size, {FontWeight w = FontWeight.w400, double a = 1, double h = 1.35}) =>
    TextStyle(fontFamily: 'Roboto', fontSize: size, height: h, fontWeight: w, letterSpacing: 0, color: c.withValues(alpha: a));

Widget _stars(double v, double size, Color on) {
  final light = ThemeData.estimateBrightnessForColor(on) == Brightness.light;
  return CustomPaint(size: Size(size * 5.5, size), painter: _StarsPainter(v, light ? StarInk.onDark : StarInk.onPaper));
}

class _StarsPainter extends CustomPainter {
  final double value;
  final StarInk ink;
  const _StarsPainter(this.value, this.ink);
  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < 5; i++) {
      paintStar(canvas, Offset(i * size.height * 1.125, 0), size.height, (value - i).clamp(0.0, 1.0), ink);
    }
  }

  @override
  bool shouldRepaint(_StarsPainter old) => old.value != value || old.ink != ink;
}

/// Capa, livro, país, estrelas, a curva e as datas, de cima para baixo; no formato
/// menor, a capa vai ao lado.
class _Story extends StatelessWidget {
  final ReadingFacts d;
  final bool tall;
  final Color ink;
  const _Story(this.d, {required this.tall, required this.ink});

  @override
  Widget build(BuildContext context) {
    final b = d.book;
    final curve = d.curve;
    // Sem a curva, a capa ocupa o lugar dela.
    final w = tall ? (curve == null ? 214.0 : 158.0) : (curve == null ? 148.0 : 118.0);
    final cover = DecoratedBox(
      decoration: const BoxDecoration(boxShadow: [BoxShadow(color: Color(0x8A000000), blurRadius: 24, offset: Offset(0, 12))]),
      child: CoverImage(b, width: w, radius: 6),
    );
    final align = tall ? CrossAxisAlignment.center : CrossAxisAlignment.start;
    final center = tall ? TextAlign.center : TextAlign.start;
    final long = b.title.length > 42;
    final words = Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: align, children: [
      Text(b.title,
          maxLines: tall ? 3 : 4,
          overflow: TextOverflow.ellipsis,
          textAlign: center,
          style: context.display(TextStyle(fontSize: long ? 19 : (tall ? 26 : 22), height: 1.14, fontWeight: FontWeight.w600, color: ink))),
      if (d.author.isNotEmpty)
        Padding(padding: const EdgeInsets.only(top: 5), child: Text(d.author, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: center, style: _ink(ink, 14.5, a: .92))),
      if (d.countryLine!.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (d.country case final c?) ...[Flag(c, size: 21), const SizedBox(width: 8)],
            Flexible(child: Text(d.countryLine!, maxLines: 1, overflow: TextOverflow.ellipsis, style: _ink(ink, 13, a: .84))),
          ]),
        ),
      if (d.rating case final v?) Padding(padding: EdgeInsets.only(top: tall ? 14 : 12), child: _stars(v, tall ? 27 : 22, ink)),
    ]);
    return Padding(
      padding: EdgeInsets.fromLTRB(26, tall ? 34 : 26, 26, 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: SizedBox(
                width: 308,
                child: tall
                    ? Column(mainAxisSize: MainAxisSize.min, children: [cover, const SizedBox(height: 20), words])
                    : Row(crossAxisAlignment: CrossAxisAlignment.center, children: [cover, const SizedBox(width: 20), Expanded(child: words)]),
              ),
            ),
          ),
        ),
        if (curve != null) ...[SizedBox(height: tall ? 18 : 16), LikingArt(curve, ink: ink, height: tall ? 112 : 92)],
        SizedBox(height: tall ? 18 : 14),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (d.dates case final x?) Text(x, maxLines: 2, overflow: TextOverflow.ellipsis, style: _ink(ink, 13.5, w: FontWeight.w600)),
              if (d.details!.isNotEmpty) Text(_cap(d.details!), maxLines: 1, overflow: TextOverflow.ellipsis, style: _ink(ink, 12.5, a: .82)),
            ]),
          ),
          const SizedBox(width: 12),
          BiblioMark(size: 24, color: ink.withValues(alpha: .7)),
        ]),
      ]),
    );
  }
}

String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// A ficha de empréstimo de uma biblioteca, com as datas carimbadas.
class _Ticket extends StatelessWidget {
  final ReadingFacts d;
  final bool tall;
  final Color back;
  const _Ticket(this.d, {required this.tall, required this.back});

  static const _paper = Color(0xFFFBF4E4), _pen = Color(0xFF2E2620), _rule = Color(0xFFD8C9AE), _stamp = Color(0xFFA3322C);

  @override
  Widget build(BuildContext context) {
    final b = d.book;
    final curve = d.curve;
    Widget row(String label, Widget child) => Container(
          constraints: const BoxConstraints(minHeight: 34),
          padding: const EdgeInsets.symmetric(vertical: 6),
          decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: _rule))),
          child: Row(children: [
            SizedBox(width: 62, child: Text(label, style: _ink(_pen, 11.5, a: .62))),
            Expanded(child: child),
          ]),
        );
    Widget stamp(String label, String? date, double turn) => date == null
        ? const SizedBox.shrink()
        : Transform.rotate(
            angle: turn,
            child: Container(
              padding: const EdgeInsets.fromLTRB(11, 5, 11, 6),
              decoration: BoxDecoration(border: Border.all(color: _stamp.withValues(alpha: .8), width: 2), borderRadius: BorderRadius.circular(6)),
              child: Column(children: [
                Text(label, style: _ink(_stamp, 10, a: .85, h: 1.2)),
                Text(date, style: _ink(_stamp, 15.5, w: FontWeight.w800, a: .88, h: 1.2)),
              ]),
            ),
          );
    return _Backdrop(
      color: back,
      child: Padding(
        padding: EdgeInsets.fromLTRB(24, tall ? 30 : 22, 24, tall ? 30 : 22),
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Container(
              width: 312,
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
              decoration: BoxDecoration(
                color: _paper,
                borderRadius: BorderRadius.circular(6),
                boxShadow: const [BoxShadow(color: Color(0x73000000), blurRadius: 22, offset: Offset(0, 10))],
              ),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  CoverImage(b, width: 84, radius: 4),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(b.title,
                          maxLines: 4,
                          overflow: TextOverflow.ellipsis,
                          style: context.display(TextStyle(fontSize: b.title.length > 42 ? 16 : 19.5, height: 1.16, fontWeight: FontWeight.w600, color: _pen))),
                      if (d.rating case final v?) Padding(padding: const EdgeInsets.only(top: 10), child: _stars(v, 19, _pen)),
                    ]),
                  ),
                ]),
                const SizedBox(height: 12),
                if (d.author.isNotEmpty) row('Autor', Text(d.author, maxLines: 2, overflow: TextOverflow.ellipsis, style: _ink(_pen, 13.5, w: FontWeight.w600))),
                if (d.countryLine!.isNotEmpty)
                  row(
                      'Origem',
                      Row(children: [
                        if (d.country case final c?) ...[Flag(c, size: 20), const SizedBox(width: 8)],
                        Flexible(child: Text(d.countryLine!, maxLines: 1, overflow: TextOverflow.ellipsis, style: _ink(_pen, 13.5))),
                      ])),
                if (d.details!.isNotEmpty) row('Leitura', Text(_cap(d.details!), maxLines: 1, overflow: TextOverflow.ellipsis, style: _ink(_pen, 13.5))),
                if (curve != null && tall) ...[const SizedBox(height: 14), LikingArt(curve, ink: _pen, line: _stamp, height: 98)],
                if (d.from != null || d.to != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 18, bottom: 4),
                    child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                      for (final x in [stamp('Começou', d.from, -.05), stamp('Terminou', d.to, .035)]) Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: x)),
                    ]),
                  ),
                const SizedBox(height: 10),
                Row(children: [
                  Text('Biblio', style: context.display(TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: _pen.withValues(alpha: .6)))),
                  const Spacer(),
                  BiblioMark(size: 19, color: _pen.withValues(alpha: .5)),
                ]),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
