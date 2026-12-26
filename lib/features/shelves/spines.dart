import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/book_tint.dart';
import '../../core/theme.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/snapshot.dart';

/// Lombada de um livro: largura pelas páginas, altura pelo formato, cor da capa.
/// O título corre como nas lombadas de verdade: de baixo para cima em português,
/// francês e alemão; de cima para baixo em inglês.
class BookSpine extends StatelessWidget {
  final BookRow book;

  /// Altura do vão da prateleira (a lombada ocupa de 80% a 100%).
  final double height;

  /// Puxado para fora da fileira (é o livro que se procura).
  final bool raised;
  final bool dim;
  const BookSpine(this.book, {super.key, required this.height, this.raised = false, this.dim = false});

  static double widthOf(BookRow b, [double height = 124]) =>
      (b.pageCount == null ? 22 : 13 + b.pageCount!.clamp(40, 1000) / 1000 * 33) * height / 124;

  static double _tall(BookRow b) {
    final f = (b.format ?? '').toLowerCase();
    if (f.contains('bolso') || f.contains('pocket') || f.contains('poche') || f.contains('taschenbuch')) return .82;
    return const [.9, .95, 1.0, .87, .97][(b.id * 7 + (b.publishedYear ?? 0)) % 5];
  }

  static final _widths = <String, double>{};
  static double _measure(String title, TextStyle style) => _widths['${style.fontFamily}|$title'] ??= () {
        final t = TextPainter(
            text: TextSpan(text: title, style: style.copyWith(fontSize: 10)), textDirection: TextDirection.ltr, maxLines: 1)
          ..layout();
        final w = t.width / 10 + .15;
        t.dispose();
        return w;
      }();

  @override
  Widget build(BuildContext context) {
    final w = widthOf(book, height);
    final h = height * _tall(book);
    final base = bookColor(book);
    final ink = inkOn(base);
    if (height < 90) return _Miniature(width: w, height: h, base: base, ink: ink, dim: dim);
    // A letra encolhe até o título caber inteiro; só então quebra em duas linhas.
    final style = context.display(TextStyle(fontWeight: FontWeight.w600, height: 1.08, color: ink));
    final natural = _measure(book.title, style); // largura com letra de tamanho 1
    final room = h * .87 - 16;
    final big = (w * .52).clamp(9.0, 14.0);
    var lines = 1;
    var size = room / natural;
    if (size < 8.6 && w >= 23) {
      final two = math.min(room * 1.7 / natural, (w - 4) / 2 / 1.1);
      if (two > size) {
        lines = 2;
        size = two;
      }
    }
    size = size.clamp(7.0, big);
    return Opacity(
      opacity: dim ? .42 : 1,
      child: Container(
        width: w,
        height: h,
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(3), bottom: Radius.circular(1)),
          gradient: LinearGradient(colors: [
            Color.lerp(base, Colors.black, .28)!,
            Color.lerp(base, Colors.white, .12)!,
            base,
            Color.lerp(base, Colors.black, .22)!,
          ], stops: const [0, .22, .6, 1]),
          boxShadow: raised ? const [BoxShadow(color: Colors.black45, blurRadius: 8, offset: Offset(0, 3))] : null,
        ),
        foregroundDecoration: raised
            ? BoxDecoration(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
                border: Border.all(color: BibliotecaColors.secondary, width: 2),
              )
            : null,
        child: Column(children: [
          SizedBox(height: h * .07),
          Container(height: 1.4, color: ink.withValues(alpha: .45)),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: RotatedBox(
                quarterTurns: book.languageCode == 'en' ? 1 : 3,
                child: Center(
                  child: Text(
                    book.title,
                    maxLines: lines,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    textScaler: TextScaler.noScaling,
                    style: style.copyWith(fontSize: size),
                  ),
                ),
              ),
            ),
          ),
          Container(height: 1.4, color: ink.withValues(alpha: .45)),
          SizedBox(height: h * .06),
        ]),
      ),
    );
  }
}

/// Lombada pequena demais para o título: só a cor e os filetes.
class _Miniature extends StatelessWidget {
  final double width, height;
  final Color base, ink;
  final bool dim;
  const _Miniature({required this.width, required this.height, required this.base, required this.ink, required this.dim});
  @override
  Widget build(BuildContext context) => Opacity(
        opacity: dim ? .42 : 1,
        child: Container(
          width: width,
          height: height,
          padding: EdgeInsets.symmetric(vertical: height * .12),
          decoration: BoxDecoration(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(1.5)),
            gradient: LinearGradient(colors: [Color.lerp(base, Colors.white, .14)!, base, Color.lerp(base, Colors.black, .25)!]),
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            for (var i = 0; i < 2; i++) Container(height: 1, color: ink.withValues(alpha: .4)),
          ]),
        ),
      );
}

/// Uma prateleira de verdade: as lombadas na ordem em que estão, sobre a tábua.
/// Com [highlight], abre já no livro e o puxa para fora da fileira.
class ShelfStrip extends StatefulWidget {
  final int shelfId;
  final int? highlight;
  final double height;
  final void Function(BookRow book)? onTap;

  /// Plaquinha com o rótulo na borda da tábua.
  final bool plate;

  /// Mostra, depois do último livro, o espaço vago que recebe outros.
  final VoidCallback? onAdd;
  const ShelfStrip(
      {super.key, required this.shelfId, this.highlight, this.height = 124, this.onTap, this.plate = true, this.onAdd});

  @override
  State<ShelfStrip> createState() => _ShelfStripState();
}

class _ShelfStripState extends State<ShelfStrip> {
  ScrollController? _c;
  static const _plank = 11.0, _side = 14.0;
  double get _lift => widget.highlight == null ? 0 : 12;

  @override
  void didUpdateWidget(covariant ShelfStrip old) {
    super.didUpdateWidget(old);
    if (old.shelfId != widget.shelfId || old.highlight != widget.highlight) {
      _c?.dispose();
      _c = null;
    }
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final books = s.booksOnShelf(widget.shelfId);
    final label = s.shelf(widget.shelfId)?.label;
    return LayoutBuilder(builder: (context, box) {
      if (_c == null) {
        var at = _side, target = 0.0, total = _side * 2;
        for (final b in books) {
          final w = BookSpine.widthOf(b, widget.height) + 1.5;
          if (b.id == widget.highlight) target = at + w / 2 - box.maxWidth / 2;
          at += w;
          total += w;
        }
        _c = ScrollController(initialScrollOffset: target.clamp(0, math.max(0, total - box.maxWidth)).toDouble());
      }
      return SizedBox(
        height: widget.height + _lift + _plank,
        child: Stack(children: [
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: _plank,
            child: const Plank(height: _plank),
          ),
          Positioned.fill(
            bottom: _plank,
            child: ListView.builder(
              controller: _c,
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: _side),
              itemCount: books.length + (widget.onAdd == null ? 0 : 1),
              itemBuilder: (_, i) {
                if (i == books.length) return _Gap(height: widget.height * .86, room: box.maxWidth - _side * 2 - 8, empty: books.isEmpty, onTap: widget.onAdd!);
                final b = books[i];
                final on = b.id == widget.highlight;
                return Semantics(
                  button: widget.onTap != null,
                  label: '${b.title}, posição ${i + 1}',
                  excludeSemantics: true,
                  onTap: widget.onTap == null ? null : () => widget.onTap!(b),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: widget.onTap == null ? null : () => widget.onTap!(b),
                    child: Padding(
                      padding: const EdgeInsets.only(right: 1.5),
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: Padding(
                          padding: EdgeInsets.only(bottom: on ? _lift : 0),
                          child: BookSpine(b, height: widget.height, raised: on, dim: widget.highlight != null && !on),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          if (widget.plate && label != null)
            Positioned(
              left: 14,
              bottom: 0.5,
              child: Container(
                height: _plank - 1,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                alignment: Alignment.center,
                decoration: BoxDecoration(color: const Color(0xFFE2C27A), borderRadius: BorderRadius.circular(2)),
                child: Text(label,
                    semanticsLabel: 'Prateleira $label',
                    textScaler: TextScaler.noScaling,
                    style: const TextStyle(fontSize: 8.5, height: 1, fontWeight: FontWeight.w800, color: Color(0xFF3B2A17))),
              ),
            ),
        ]),
      );
    });
  }
}

/// Lombadas quaisquer sobre uma tábua, em fila que rola para o lado, sem
/// prateleira cadastrada (a conferência de uma importação, por exemplo).
class SpineStrip extends StatelessWidget {
  final List<BookRow> books;
  final double height;

  /// Quantos ficaram de fora da fileira.
  final int more;
  final void Function(BookRow book)? onTap;
  const SpineStrip(this.books, {super.key, this.height = 132, this.more = 0, this.onTap});

  @override
  Widget build(BuildContext context) => SizedBox(
        height: height + 11,
        child: Stack(children: [
          const Positioned(left: 0, right: 0, bottom: 0, height: 11, child: Plank(height: 11)),
          Positioned.fill(
            bottom: 11,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 18),
              itemCount: books.length + (more > 0 ? 1 : 0),
              itemBuilder: (_, i) {
                if (i == books.length) {
                  return Padding(
                    padding: const EdgeInsets.only(left: 12, bottom: 14),
                    child: Align(
                      alignment: Alignment.bottomLeft,
                      child: Text('e mais $more', style: context.display(TextStyle(fontSize: 16, color: context.pal.muted))),
                    ),
                  );
                }
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onTap == null ? null : () => onTap!(books[i]),
                  child: Padding(
                    padding: const EdgeInsets.only(right: 1.5),
                    child: Align(alignment: Alignment.bottomCenter, child: BookSpine(books[i], height: height)),
                  ),
                );
              },
            ),
          ),
        ]),
      );
}

/// O vão livre da prateleira.
class _Gap extends StatelessWidget {
  final double height, room;
  final bool empty;
  final VoidCallback onTap;
  const _Gap({required this.height, required this.room, required this.empty, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final ink = context.pal.text.withValues(alpha: .78);
    return Align(
      alignment: Alignment.bottomCenter,
      child: Semantics(
        button: true,
        label: 'Pôr livros nesta prateleira',
        excludeSemantics: true,
        onTap: onTap,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(4),
          child: Container(
            height: height,
            width: empty ? room.clamp(48.0, 150.0) : 48,
            margin: const EdgeInsets.only(left: 4),
            decoration: BoxDecoration(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(4)), border: Border.all(color: ink.withValues(alpha: .4))),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(Icons.add, color: ink),
              if (empty) Text('Pôr livros aqui', textAlign: TextAlign.center, style: TextStyle(color: ink, fontSize: 13)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Uma fileira de lombadas sobre a tábua, sem rolagem (modo "Lombadas" da
/// biblioteca e fotos da estante).
class SpineRow extends StatelessWidget {
  final List<BookRow> books;
  final Set<int> selected;
  final double height;
  final void Function(BookRow)? onTap, onLongPress;
  const SpineRow({super.key, required this.books, this.selected = const {}, this.height = 128, this.onTap, this.onLongPress});

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (final b in books)
              Semantics(
                button: true,
                selected: selected.contains(b.id),
                label: b.title,
                excludeSemantics: true,
                onTap: onTap == null ? null : () => onTap!(b),
                onLongPress: onLongPress == null ? null : () => onLongPress!(b),
                child: GestureDetector(
                  onTap: onTap == null ? null : () => onTap!(b),
                  onLongPress: onLongPress == null ? null : () => onLongPress!(b),
                  child: Padding(
                    padding: EdgeInsets.only(right: 1.5, bottom: selected.contains(b.id) ? 8 : 0),
                    child: BookSpine(b, height: height, raised: selected.contains(b.id)),
                  ),
                ),
              ),
          ]),
        ),
        const Plank(),
      ]);
}

/// Madeira das estantes, mais escura nos temas escuros.
Color woodOf(AppPalette p) => p.dark ? const Color(0xFF5B4433) : const Color(0xFF9A7350);

/// A tábua da prateleira.
class Plank extends StatelessWidget {
  final double height;
  const Plank({super.key, this.height = 11});
  @override
  Widget build(BuildContext context) {
    final wood = woodOf(context.pal);
    return Container(
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(2),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color.lerp(wood, Colors.white, .22)!, wood, Color.lerp(wood, Colors.black, .3)!],
          stops: const [0, .25, 1],
        ),
      ),
    );
  }
}

/// "entre X e Y", "depois de X" ou "antes de Y": ajuda a achar com os olhos.
String? shelfNeighbors(Snapshot s, int bookId) {
  final l = s.locationOf(bookId);
  if (l == null) return null;
  final row = s.booksOnShelf(l.shelfId);
  final i = row.indexWhere((b) => b.id == bookId);
  if (i < 0) return null;
  final left = i > 0 ? row[i - 1].title : null;
  final right = i < row.length - 1 ? row[i + 1].title : null;
  if (left != null && right != null) return 'entre $left e $right';
  if (left != null) return 'o último, depois de $left';
  if (right != null) return 'o primeiro, antes de $right';
  return 'único livro da prateleira';
}
