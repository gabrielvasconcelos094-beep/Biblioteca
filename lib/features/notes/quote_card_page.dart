import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_logo.dart';
import '../../core/cloth.dart';
import '../../core/book_tint.dart';
import '../../core/poster.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/review.dart';
import '../shelves/spines.dart';
import 'note_tile.dart';

enum _Look { page, shelf, cover, cloth }

/// O que se escreveu no diário, em imagem.
Future<void> openCommentCard(BuildContext context, int bookId, {String? comment, String? quote, int? page}) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => QuoteCardPage.comment(bookId: bookId, comment: comment, quote: quote, page: page)));

/// Um trecho em imagem, para mandar a alguém ou guardar na galeria: o de uma nota ou o
/// de um comentário do diário, com o que se disse dele.
class QuoteCardPage extends StatefulWidget {
  final int? noteId, bookId, page;
  final String? comment, quote;
  const QuoteCardPage({super.key, required int this.noteId})
      : bookId = null,
        page = null,
        comment = null,
        quote = null;
  const QuoteCardPage.comment({super.key, required int this.bookId, this.comment, this.quote, this.page}) : noteId = null;
  @override
  State<QuoteCardPage> createState() => _QuoteCardPageState();
}

class _QuoteCardPageState extends State<QuoteCardPage> {
  final _key = GlobalKey();
  // Palavras da pessoa não estão impressas no livro: começam sobre a cor.
  late _Look _look = widget.noteId == null && widget.quote == null ? _Look.cloth : _Look.page;
  Color? _color;
  double _height = 450;
  String? _text; // versão encurtada só para a imagem
  bool _cut = false, _busy = false, _aside = true;

  Future<void> _shorten(String current) async {
    final c = TextEditingController(text: current);
    final t = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Texto da imagem'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Flexible(child: TextField(controller: c, minLines: 4, maxLines: 10, autofocus: true)),
          const SizedBox(height: 8),
          Text('O que está guardado não muda.', style: TextStyle(color: ctx.pal.muted, fontSize: 13)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: const Text('Usar na imagem')),
        ],
      ),
    );
    if (t != null && t.isNotEmpty && mounted) setState(() => _text = t);
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    await savePoster(context, _key, 'trecho');
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final p = context.pal;
    final note = widget.noteId == null ? null : s.notes.where((n) => n.id == widget.noteId).firstOrNull;
    final b = s.book(widget.bookId ?? note?.bookId ?? -1);
    if (b == null) {
      return Scaffold(appBar: ClothBar(title: const Text('Imagem')), body: const EmptyState(icon: Icons.image_outlined, text: 'Esta nota foi apagada.'));
    }
    final text = _text ?? (note == null ? widget.quote ?? widget.comment ?? '' : note.kind == 'question' ? splitQuestion(note.body).question : note.body.trim());
    final said = widget.quote == null ? null : widget.comment;
    final data = _Card(
      text: text,
      quote: note == null ? widget.quote != null : note.kind == 'quote',
      aside: _aside ? said : null,
      tint: _color ?? bookColor(b),
      book: b,
      author: s.authorsOf(b).take(2).join(', '),
      page: note == null ? widget.page : note.page,
      onCut: (v) {
        if (v != _cut && mounted) setState(() => _cut = v);
      },
    );
    final (color, child) = switch (_look) {
      _Look.page => (_color ?? _deep(b), _PageLook(data, back: _color ?? _deep(b))),
      _Look.shelf => (_color ?? _wall(b), _ShelfLook(data, wall: _color ?? _wall(b))),
      _Look.cover => (const Color(0xFF17130F), _CoverLook(data, veil: _color)),
      _Look.cloth => (data.tint, _ClothLook(data)),
    };
    return Scaffold(
      appBar: ClothBar(title: Text(data.quote ? 'Trecho em imagem' : 'Texto em imagem')),
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Center(
                child: DecoratedBox(
                  decoration: const BoxDecoration(boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 16, offset: Offset(0, 6))]),
                  child: Poster(boundary: _key, height: _height, color: color, child: child),
                ),
              ),
            ),
          ),
          if (_cut)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text('O trecho não coube inteiro. Encurte o texto ou use o formato mais alto.',
                  textAlign: TextAlign.center, style: TextStyle(color: p.muted, height: 1.3)),
            ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: Row(children: [
              for (final (l, name) in const [
                (_Look.page, 'Página'),
                (_Look.shelf, 'Estante'),
                (_Look.cover, 'Capa'),
                (_Look.cloth, 'Só a cor'),
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(label: Text(name), selected: _look == l, onSelected: (_) => setState(() => _look = l)),
                ),
              if (said != null)
                FilterChip(label: const Text('Com o comentário'), selected: _aside, onSelected: (v) => setState(() => _aside = v)),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: PosterSwatches(own: bookColor(b), value: _color, onChanged: (c) => setState(() => _color = c)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Row(mainAxisSize: MainAxisSize.min, children: [
                for (final (h, icon, name) in const [
                  (360.0, Icons.crop_square, 'Quadrado'),
                  (450.0, Icons.crop_portrait, 'Retrato'),
                  (640.0, Icons.smartphone, 'Tela cheia'),
                ])
                  IconButton(
                    tooltip: name,
                    isSelected: _height == h,
                    color: _height == h ? p.text : p.muted,
                    style: IconButton.styleFrom(backgroundColor: _height == h ? p.text.withValues(alpha: .1) : null),
                    onPressed: () => setState(() => _height = h),
                    icon: Icon(icon),
                  ),
                IconButton(tooltip: 'Encurtar o texto', color: p.muted, onPressed: () => _shorten(text), icon: const Icon(Icons.short_text)),
              ]),
              Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(tooltip: 'Guardar na galeria', color: p.text, onPressed: _busy ? null : _save, icon: const Icon(Icons.download)),
                const SizedBox(width: 6),
                FilledButton.icon(
                  onPressed: () => sharePoster(context, _key, 'trecho', text: '${b.title}${data.author.isEmpty ? '' : ', ${data.author}'}'),
                  icon: const Icon(Icons.share, size: 20),
                  label: const Text('Enviar'),
                ),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }

  /// Fundo escuro da cor do livro, onde a página branca aparece.
  static Color _deep(BookRow b) {
    final h = HSLColor.fromColor(bookColor(b));
    return h.withSaturation((h.saturation * .9).clamp(0.0, .6)).withLightness(.27).toColor();
  }

  /// Parede clara com um quê da cor do livro.
  static Color _wall(BookRow b) {
    final h = HSLColor.fromColor(bookColor(b));
    return h.withSaturation((h.saturation * .5).clamp(0.0, .34)).withLightness(.9).toColor();
  }
}

class _Card {
  final String text, author;
  final bool quote;
  final BookRow book;
  final int? page;
  final ValueChanged<bool> onCut;

  /// O que a pessoa disse do trecho.
  final String? aside;
  final Color tint;
  const _Card(
      {required this.text, required this.quote, required this.book, required this.author, required this.page, required this.onCut, required this.aside, required this.tint});
  String get shown => quote ? quoted(text) : text;
}

/// Maior letra (entre [min] e [max]) com que o texto cabe em [box]; abaixo de
/// [min] ele não cabe e volta `cut`.
({double size, bool cut}) fitText(String text, TextStyle style, Size box, {double min = 12.5, double max = 34}) =>
    fitSpan((size) => TextSpan(text: text, style: style.copyWith(fontSize: size)), box, min: min, max: max);

({double size, bool cut}) fitSpan(TextSpan Function(double size) at, Size box, {double min = 12.5, double max = 34}) {
  bool fits(double size) {
    final t = TextPainter(text: at(size), textDirection: TextDirection.ltr)
      ..layout(maxWidth: box.width);
    // Uma palavra maior que a linha seria partida ao meio.
    final ok = t.height <= box.height && t.minIntrinsicWidth <= box.width;
    t.dispose();
    return ok;
  }

  if (!fits(min)) return (size: min, cut: true);
  var lo = min, hi = max;
  if (fits(hi)) return (size: hi, cut: false);
  while (hi - lo > .25) {
    final mid = (lo + hi) / 2;
    fits(mid) ? lo = mid : hi = mid;
  }
  return (size: lo, cut: false);
}

/// Texto que ocupa o espaço dado, com a maior letra possível.
class _Fitted extends StatelessWidget {
  final _Card card;
  final Color color;
  final Alignment align;
  final double max;
  const _Fitted(this.card, {required this.color, this.align = Alignment.centerLeft, this.max = 34});
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        // Com tudo o que o Text herdaria: medir com outro estilo cortaria a última linha.
        final style = DefaultTextStyle.of(context).style.merge(context.display(TextStyle(height: 1.36, letterSpacing: 0, color: color, fontWeight: FontWeight.w500)));
        // O comentário vem depois do trecho, na letra comum e menor.
        TextSpan at(double size) => TextSpan(style: style.copyWith(fontSize: size), children: [
              TextSpan(text: card.shown),
              if (card.aside case final a?) ...[
                TextSpan(text: '\n\n', style: TextStyle(fontSize: size * .45)),
                TextSpan(text: a, style: TextStyle(fontFamily: 'Roboto', fontSize: math.max(11, size * .7), height: 1.42, fontWeight: FontWeight.w400, color: color.withValues(alpha: .88))),
              ],
            ]);
        final f = fitSpan(at, c.biggest, max: max);
        WidgetsBinding.instance.addPostFrameCallback((_) => card.onCut(f.cut));
        return Align(
          alignment: align,
          child: ClipRect(child: Text.rich(at(f.size), overflow: f.cut ? TextOverflow.fade : null)),
        );
      });
}

/// O trecho marcado com caneta amarela numa página de livro.
class _PageLook extends StatelessWidget {
  final _Card card;
  final Color back;
  const _PageLook(this.card, {required this.back});
  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF26211C), soft = Color(0xFF8D857A);
    return Padding(
      padding: const EdgeInsets.fromLTRB(30, 30, 30, 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(
          child: Transform.rotate(
            angle: -.014,
            child: Container(
              decoration: const BoxDecoration(
                color: Color(0xFFFFFDF7),
                borderRadius: BorderRadius.horizontal(right: Radius.circular(3)),
                boxShadow: [BoxShadow(color: Color(0x73000000), blurRadius: 18, offset: Offset(2, 8))],
              ),
              child: Column(children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(28, 14, 28, 0),
                  child: Text(card.book.title,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: context.display(const TextStyle(fontSize: 9.5, color: soft))),
                ),
                Expanded(child: _Highlighted(card, ink: ink)),
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(card.page == null ? '' : '${card.page}',
                      semanticsLabel: card.page == null ? '' : 'página ${card.page}',
                      style: context.display(const TextStyle(fontSize: 10.5, color: soft))),
                ),
              ]),
            ),
          ),
        ),
        if (card.aside case final a?) ...[
          const SizedBox(height: 16),
          Text(a, maxLines: 6, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: a.length > 140 ? 12.5 : 14, height: 1.42, color: inkOn(back))),
        ],
        const SizedBox(height: 18),
        _Credit(card, color: inkOn(back)),
      ]),
    );
  }
}

class _Highlighted extends StatelessWidget {
  final _Card card;
  final Color ink;
  const _Highlighted(this.card, {required this.ink});
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        const side = 28.0, gap = 14.0;
        final style = context.display(TextStyle(height: 1.5, color: ink));
        final box = Size(c.maxWidth - side * 2, c.maxHeight - gap * 2);
        final f = fitText(card.text, style, box, max: 19);
        WidgetsBinding.instance.addPostFrameCallback((_) => card.onCut(f.cut));
        return SizedBox.expand(
          child: CustomPaint(painter: _MarkerPainter(card.text, style.copyWith(fontSize: f.size), side: side, gap: gap, seed: card.book.id)),
        );
      });
}

class _MarkerPainter extends CustomPainter {
  final String text;
  final TextStyle style;
  final double side, gap;
  final int seed;
  const _MarkerPainter(this.text, this.style, {required this.side, required this.gap, required this.seed});

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width - side * 2;
    final t = TextPainter(text: TextSpan(text: text, style: style), textDirection: TextDirection.ltr)..layout(maxWidth: width);
    final lines = t.computeLineMetrics();
    final pitch = lines.first.height;
    // Um pouco acima do meio, onde o olho procura.
    final top = math.max(gap, (size.height - t.height) * .44);
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final rnd = math.Random(seed);

    // O resto da página: linhas de texto só insinuadas.
    final ghost = Paint()..color = const Color(0x17201810);
    void row(double y) {
      var x = side;
      while (x < side + width - 6) {
        final w = math.min(pitch * (.35 + rnd.nextDouble() * 1.25), side + width - x);
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, y + pitch * .4, w, pitch * .24), const Radius.circular(1.5)), ghost);
        x += w + pitch * .2;
      }
    }

    for (var y = top - pitch; y > gap * .5; y -= pitch) {
      row(y);
    }
    for (var y = top + t.height; y + pitch < size.height - gap * .5; y += pitch) {
      row(y);
    }

    // A caneta: uma passada por linha, com as pontas um pouco tortas.
    final marker = Paint()..color = const Color(0xFFFFE45C);
    for (final l in lines) {
      if (l.width <= 0) continue;
      final y = top + l.baseline - l.ascent;
      final h = l.ascent + l.descent;
      double j(double a) => (rnd.nextDouble() - .5) * a;
      final x0 = side + l.left - 5, x1 = side + l.left + l.width + 5;
      canvas.drawPath(
        Path()
          ..moveTo(x0 + j(4), y + h * .06 + j(2))
          ..lineTo(x1 + j(5), y + h * .04 + j(2))
          ..lineTo(x1 + j(5), y + h * .96 + j(2))
          ..lineTo(x0 + j(4), y + h * .98 + j(2))
          ..close(),
        marker,
      );
    }
    t.paint(canvas, Offset(side, top));
    canvas.restore();
    t.dispose();
  }

  @override
  bool shouldRepaint(_MarkerPainter old) => old.text != text || old.style != style || old.seed != seed;
}

/// A capa de pé numa prateleira, com o trecho na parede.
class _ShelfLook extends StatelessWidget {
  final _Card card;
  final Color wall;
  const _ShelfLook(this.card, {required this.wall});
  @override
  Widget build(BuildContext context) {
    final ink = inkOn(wall);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Expanded(child: Padding(padding: const EdgeInsets.fromLTRB(28, 28, 28, 18), child: _Fitted(card, color: ink, align: Alignment.centerLeft))),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 26),
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          DecoratedBox(
            decoration: const BoxDecoration(boxShadow: [BoxShadow(color: Color(0x59000000), blurRadius: 9, offset: Offset(3, 2))]),
            child: CoverImage(card.book, width: 74, radius: 3),
          ),
          const SizedBox(width: 18),
          Expanded(child: Padding(padding: const EdgeInsets.only(bottom: 12), child: _Credit(card, color: ink, cover: false, start: true))),
        ]),
      ),
      const Plank(height: 12),
      Container(height: 24, color: Colors.black.withValues(alpha: .1)),
    ]);
  }
}

/// A própria capa, desfocada, como cenário.
class _CoverLook extends StatelessWidget {
  final _Card card;

  /// A cor escolhida, por cima da capa; nula, só a sombra.
  final Color? veil;
  const _CoverLook(this.card, {this.veil});
  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, c) => Stack(fit: StackFit.expand, children: [
          ClipRect(
            child: ImageFiltered(
              imageFilter: ui.ImageFilter.blur(sigmaX: 22, sigmaY: 22, tileMode: TileMode.clamp),
              child: OverflowBox(
                maxWidth: double.infinity,
                maxHeight: double.infinity,
                child: CoverImage(card.book, width: math.max(c.maxWidth, c.maxHeight / 1.4) * 1.1, radius: 0),
              ),
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: switch (veil) {
                null => const [Color(0x8F000000), Color(0xC7000000)],
                final v => [v.withValues(alpha: .74), v.withValues(alpha: .9)],
              }),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(28, 28, 28, 22),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(child: _Fitted(card, color: veil == null ? Colors.white : inkOn(veil!))),
              const SizedBox(height: 18),
              _Credit(card, color: veil == null ? Colors.white : inkOn(veil!)),
            ]),
          ),
        ]),
      );
}

/// Só a cor da encadernação e as palavras.
class _ClothLook extends StatelessWidget {
  final _Card card;
  const _ClothLook(this.card);
  @override
  Widget build(BuildContext context) {
    final ink = inkOn(card.tint);
    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 28, 28, 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(child: _Fitted(card, color: ink, align: Alignment.topLeft, max: 40)),
        const SizedBox(height: 18),
        _Credit(card, color: ink, cover: false, start: true),
      ]),
    );
  }
}

/// De onde saiu o trecho.
class _Credit extends StatelessWidget {
  final _Card card;
  final Color color;
  final bool cover, start;
  const _Credit(this.card, {required this.color, this.cover = true, this.start = true});
  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        if (cover) ...[CoverImage(card.book, width: 30, radius: 2), const SizedBox(width: 12)],
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(card.book.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: context.display(TextStyle(fontSize: 14.5, height: 1.2, fontWeight: FontWeight.w600, color: color))),
            if (card.author.isNotEmpty)
              Text(card.author,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, height: 1.35, color: color.withValues(alpha: .8))),
          ]),
        ),
        const SizedBox(width: 12),
        BiblioMark(size: 22, color: color.withValues(alpha: .55)),
      ]);
}
