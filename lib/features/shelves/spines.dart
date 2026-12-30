import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/book_tint.dart';
import '../../core/theme.dart';
import '../../core/undo.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/shelf_pose.dart';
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

  /// Quanto do vão a lombada ocupa.
  static double tallOf(BookRow b) {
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
    final h = height * tallOf(book);
    final base = spineOf(book);
    final ink = inkOn(base);
    if (height < 76) return _Miniature(width: w, height: h, base: base, ink: ink, dim: dim);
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

/// Um livro deitado: a lombada na horizontal, com o título de lado a lado.
class LyingSpine extends StatelessWidget {
  final BookRow book;
  final double width, height;
  final bool raised, dim;
  const LyingSpine(this.book, {super.key, required this.width, required this.height, this.raised = false, this.dim = false});

  @override
  Widget build(BuildContext context) {
    final base = spineOf(book), ink = inkOn(base);
    // A letra encolhe até o título caber de lado a lado.
    final style = context.display(TextStyle(height: 1.1, fontWeight: FontWeight.w600, color: ink));
    final fit = (width * .9 - 14) / BookSpine._measure(book.title, style);
    final double size = math.min(height * .62, fit.clamp(math.min(7.0, height * .62), 13.0).toDouble());
    return Opacity(
      opacity: dim ? .42 : 1,
      child: Container(
        width: width,
        height: height,
        padding: EdgeInsets.symmetric(horizontal: width * .05),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(math.min(2.5, height / 5)),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color.lerp(base, Colors.white, .16)!, base, Color.lerp(base, Colors.black, .28)!],
            stops: const [0, .45, 1],
          ),
          boxShadow: raised ? const [BoxShadow(color: Colors.black45, blurRadius: 8, offset: Offset(0, 3))] : null,
        ),
        foregroundDecoration: raised
            ? BoxDecoration(borderRadius: BorderRadius.circular(2.5), border: Border.all(color: BibliotecaColors.secondary, width: 2))
            : null,
        child: Row(children: [
          Container(width: 1.4, color: ink.withValues(alpha: .45)),
          Expanded(
            child: size < 6
                ? const SizedBox()
                : Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    child: Text(book.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        textScaler: TextScaler.noScaling,
                        style: style.copyWith(fontSize: size)),
                  ),
          ),
          Container(width: 1.4, color: ink.withValues(alpha: .45)),
        ]),
      ),
    );
  }
}

/// Onde cai o que se larga: antes do livro [index] (contando o que se arrasta), do jeito
/// [pose]; [mark] é o traço que mostra o lugar.
typedef _Drop = ({int index, Pose pose, Rect mark});

/// A prateleira medida: o retângulo de cada livro, a partir do canto de cima à esquerda.
class _Layout {
  static const _air = 1.5, _side = 14.0;
  final List<BookRow> books;
  final double height;
  final List<ShelfBlock> blocks;
  final List<Rect> rects;

  /// Trechos que se desenham de uma vez: (primeiro x, largura, livros).
  final List<(double, double, List<int>)> items;
  final double end;

  /// Altura do vão dos que estão em pé: menor quando há livro em cima deles.
  final double room;
  const _Layout._(this.books, this.height, this.blocks, this.rects, this.items, this.end, this.room);

  factory _Layout(List<BookRow> books, List<Pose> poses, double height) {
    final blocks = shelfBlocks(poses);
    // Quanto mais livros em cima, mais baixos ficam os de baixo.
    double thick(int i, double h) => BookSpine.widthOf(books[i], h) * .72;
    var needed = 0.0;
    for (final b in blocks) {
      if (!b.lying) needed = math.max(needed, b.pile.fold(0.0, (a, i) => a + thick(i, height)));
    }
    final room = needed == 0 ? height : height * (1 - (needed / height + .04).clamp(.2, .4));
    final rects = List.filled(books.length, Rect.zero);
    final standing = [for (final (i, x) in poses.indexed) if (x == Pose.v) i];
    double long(int i) => height * (needed == 0 ? .86 : .78) * BookSpine.tallOf(books[i]);
    // Primeiro a tábua: os em pé e as pilhas ao lado deles. O que fica em cima vai até
    // onde precisar, também sobre os vizinhos da direita; só não passa por cima de uma
    // pilha nem de outra que já esteja em cima.
    var x = _side, reach = 0.0;
    final spans = <ShelfBlock, (double, double)>{};
    for (final b in blocks) {
      if (b.lying) {
        x = math.max(x, reach);
        final width = b.pile.map(long).reduce(math.max);
        spans[b] = (x, x + width);
        x += width + _air;
        reach = 0;
        continue;
      }
      if (b.pile.isNotEmpty && reach > x) x = reach;
      final from = x;
      for (final i in b.standing) {
        final w = BookSpine.widthOf(books[i], room), h = room * BookSpine.tallOf(books[i]);
        rects[i] = Rect.fromLTWH(x, height - h, w, h);
        x += w + _air;
      }
      if (b.pile.isNotEmpty) {
        final width = b.pile.map(long).reduce(math.max);
        final left = math.max(from, x - _air - width);
        spans[b] = (left, left + width);
        reach = left + width + _air;
      }
    }
    x = math.max(x, reach);
    for (final b in blocks) {
      if (b.pile.isEmpty) continue;
      final (left, right) = spans[b]!;
      final base = b.lying
          ? height
          : [for (final i in standing) if (rects[i].right > left && rects[i].left < right) rects[i].top].reduce(math.min);
      final squeeze = math.min(1.0, base / b.pile.fold(0.0, (a, i) => a + thick(i, height)));
      var y = base;
      for (final i in b.pile) {
        final t = thick(i, height) * squeeze, w = long(i);
        y -= t;
        rects[i] = Rect.fromLTWH(b.lying ? (left + right - w) / 2 : right - w, y, w, math.max(1, t - .8));
      }
    }
    // Um trecho por livro em pé; os que têm algo em cima se desenham juntos.
    final items = <(double, double, List<int>)>[];
    for (final i in [for (var i = 0; i < books.length; i++) i]..sort((a, b) => rects[a].left.compareTo(rects[b].left))) {
      final r = rects[i];
      if (items.isNotEmpty && r.left < items.last.$1 + items.last.$2 - _air - .01) {
        final (from, width, inside) = items.removeLast();
        items.add((from, math.max(width, r.right + _air - from), [...inside, i]));
      } else {
        items.add((r.left, r.width + _air, [i]));
      }
    }
    return _Layout._(books, height, blocks, rects, items, x, room);
  }

  /// O lugar para quem é largado em [at].
  _Drop dropAt(Offset at) {
    Rect bar(double x, double top) => Rect.fromLTRB(x - 2, top, x + 1, height);
    Rect flat(Rect r, double y) => Rect.fromLTRB(r.left, y - 1.5, r.right, y + 1.5);
    final stand = height - room * .96;
    for (final b in blocks) {
      if (b.pile.isNotEmpty) {
        final box = b.pile.map((i) => rects[i]).reduce((a, r) => a.expandToInclude(r));
        final edge = b.lying ? box.width * .2 : 0;
        final over = at.dx >= box.left + edge && at.dx <= box.right - edge && (b.lying || at.dy < rects[b.pile.first].bottom + 4);
        if (over) {
          final under = b.pile.where((i) => rects[i].center.dy > at.dy).length;
          final k = under == b.pile.length ? b.pile.last + 1 : b.pile[under];
          return (index: k, pose: b.lying ? Pose.h : Pose.hv, mark: flat(box, under == 0 ? box.bottom : rects[b.pile[under - 1]].top));
        }
        if (b.lying && at.dx < box.center.dx) return (index: b.pile.first, pose: Pose.v, mark: bar(box.left - .5, stand));
        if (b.lying) {
          if (at.dx <= box.right) return (index: b.pile.last + 1, pose: Pose.v, mark: bar(box.right + 1, stand));
          continue;
        }
      }
      for (final i in b.standing) {
        if (at.dx < rects[i].center.dx) return (index: i, pose: Pose.v, mark: bar(rects[i].left - .5, stand));
      }
    }
    return (index: books.length, pose: Pose.v, mark: bar(math.max(_side + 1, end), stand));
  }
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

  /// Deixa arrastar os livros, daqui para outro lugar e de outra prateleira para cá.
  final BookDrag drag;
  const ShelfStrip(
      {super.key, required this.shelfId, this.highlight, this.height = 124, this.onTap, this.plate = true, this.onAdd, this.drag = BookDrag.off});

  @override
  State<ShelfStrip> createState() => _ShelfStripState();
}

/// Arrastar livros: nunca, segurando (para não acontecer sem querer) ou logo ao tocar.
enum BookDrag {
  off(Duration.zero),
  hold(Duration(milliseconds: 420)),
  ready(Duration(milliseconds: 110));

  final Duration wait;
  const BookDrag(this.wait);
}

class _ShelfStripState extends State<ShelfStrip> {
  ScrollController? _c;
  final _area = GlobalKey();
  _Drop? _drop;
  List<EdgeDraggingAutoScroller>? _movers;
  static const _plank = 11.0;
  double get _lift => widget.highlight == null ? 0 : 12;

  @override
  void didUpdateWidget(covariant ShelfStrip old) {
    super.didUpdateWidget(old);
    if (old.shelfId != widget.shelfId || old.highlight != widget.highlight) {
      _c?.dispose();
      _c = null;
      _movers = null;
    }
  }

  @override
  void dispose() {
    _still();
    _c?.dispose();
    super.dispose();
  }

  /// Perto da borda, a fileira, a estante e a página andam sozinhas.
  void _follow(Offset at) {
    final outer = Scrollable.maybeOf(context), page = Scrollable.maybeOf(context, axis: Axis.vertical);
    final own = _c?.positions.firstOrNull?.context;
    _movers ??= [
      for (final x in {if (own is ScrollableState) own, ?outer, ?page}) EdgeDraggingAutoScroller(x, velocityScalar: 22),
    ];
    for (final m in _movers!) {
      m.startAutoScrollIfNecessary(Rect.fromCenter(center: at, width: 90, height: 90));
    }
  }

  void _still() {
    for (final m in _movers ?? const <EdgeDraggingAutoScroller>[]) {
      m.stopAutoScroll();
    }
  }

  Offset _local(Offset global) {
    final box = _area.currentContext!.findRenderObject()! as RenderBox;
    return box.globalToLocal(global) + Offset(_c!.offset, 0);
  }

  Future<void> _place(int bookId, _Drop to) async {
    final store = context.read<LibraryStore>();
    final messenger = ScaffoldMessenger.of(context);
    final s = store.snap;
    final here = [for (final b in s.booksOnShelf(widget.shelfId)) b.id];
    final was = here.indexOf(bookId);
    final index = was >= 0 && was < to.index ? to.index - 1 : to.index;
    if (was == index && Pose.of(s.locationOf(bookId)?.pose) == to.pose) return;
    final title = s.book(bookId)?.title ?? 'Livro';
    final undo = await store.undoableAll([bookId], () => store.assignLocation(bookId, widget.shelfId, position: index + 1, pose: to.pose.stored));
    await store.reload();
    undoSnack(messenger, '$title agora fica em ${store.snap.locationCode(bookId)}.', undo);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final books = s.booksOnShelf(widget.shelfId);
    final poses = [for (final l in s.locationsOn(widget.shelfId)) if (s.book(l.bookId) != null) Pose.of(l.pose)];
    final label = s.shelf(widget.shelfId)?.label;
    final plan = _Layout(books, poses, widget.height);
    return LayoutBuilder(builder: (context, box) {
      if (_c == null) {
        final at = books.indexWhere((b) => b.id == widget.highlight);
        final target = at < 0 ? 0.0 : plan.rects[at].center.dx - box.maxWidth / 2;
        _c = ScrollController(initialScrollOffset: target.clamp(0, math.max(0, plan.end + _Layout._side - box.maxWidth)).toDouble());
      }
      Widget one(int i, double from) {
        final b = books[i], r = plan.rects[i];
        final on = b.id == widget.highlight, lying = poses[i] != Pose.v;
        final dim = widget.highlight != null && !on;
        final face = lying
            ? LyingSpine(b, width: r.width, height: r.height, raised: on, dim: dim)
            : BookSpine(b, height: plan.room, raised: on, dim: dim);
        return Positioned(
          left: r.left - from,
          top: r.top + (on && !lying ? 0 : _lift),
          width: r.width + (lying ? 0 : _Layout._air),
          height: r.height,
          child: Semantics(
            button: widget.onTap != null,
            label: '${b.title}, posição ${plan.blocks.length > 1 || lying ? s.spotName(b.id) : i + 1}',
            excludeSemantics: true,
            onTap: widget.onTap == null ? null : () => widget.onTap!(b),
            // Na miniatura não se toca nem se arrasta livro.
            child: widget.onTap == null && widget.drag == BookDrag.off
                ? Align(alignment: Alignment.bottomLeft, child: face)
                : _Held(
              drag: widget.drag,
              bookId: b.id,
              onMove: _follow,
              onEnd: _still,
              ghost: lying ? face : BookSpine(b, height: plan.room, raised: true),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: widget.onTap == null ? null : () => widget.onTap!(b),
                child: Align(alignment: Alignment.bottomLeft, child: face),
              ),
            ),
          ),
        );
      }

      Widget row = ListView.builder(
        controller: _c,
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: _Layout._side),
        itemCount: plan.items.length + (widget.onAdd == null ? 0 : 1),
        itemBuilder: (_, i) {
          if (i == plan.items.length) {
            return _Gap(height: widget.height * .86, room: box.maxWidth - _Layout._side * 2 - 8, empty: books.isEmpty, onTap: widget.onAdd!);
          }
          final (from, width, inside) = plan.items[i];
          return SizedBox(key: ValueKey(books[inside.first].id), width: width, child: Stack(clipBehavior: Clip.none, children: [for (final k in inside) one(k, from)]));
        },
      );
      if (widget.drag != BookDrag.off) {
        final held = row;
        row = DragTarget<int>(
          key: _area,
          onMove: (d) {
            final to = plan.dropAt(_local(d.offset));
            if (to != _drop) setState(() => _drop = to);
          },
          onLeave: (_) => setState(() => _drop = null),
          onAcceptWithDetails: (d) {
            final to = plan.dropAt(_local(d.offset));
            setState(() => _drop = null);
            _place(d.data, to);
          },
          builder: (context, over, _) => Stack(children: [
            Positioned.fill(child: held),
            if (over.isNotEmpty && _drop != null)
              AnimatedBuilder(
                animation: _c!,
                builder: (context, _) => Positioned.fromRect(
                  rect: _drop!.mark.shift(Offset(-_c!.offset, 0)),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: BibliotecaColors.secondary,
                      borderRadius: BorderRadius.circular(2),
                      boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 5)],
                    ),
                  ),
                ),
              ),
          ]),
        );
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
          Positioned.fill(bottom: _plank, child: row),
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

/// Um livro que se pode segurar e levar. Continua vivo enquanto está na mão, também
/// se a fileira de onde saiu rolar para fora da tela.
class _Held extends StatefulWidget {
  final BookDrag drag;
  final int bookId;
  final void Function(Offset) onMove;
  final VoidCallback onEnd;
  final Widget ghost, child;
  const _Held({required this.drag, required this.bookId, required this.onMove, required this.onEnd, required this.ghost, required this.child});
  @override
  State<_Held> createState() => _HeldState();
}

class _HeldState extends State<_Held> with AutomaticKeepAliveClientMixin {
  bool _on = false;
  @override
  bool get wantKeepAlive => _on;

  void _set(bool v) {
    if (!mounted) return;
    setState(() => _on = v);
    updateKeepAlive();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (widget.drag == BookDrag.off) return widget.child;
    return LongPressDraggable<int>(
      data: widget.bookId,
      delay: widget.drag.wait,
      dragAnchorStrategy: pointerDragAnchorStrategy,
      onDragStarted: () => _set(true),
      onDragUpdate: (d) => widget.onMove(d.globalPosition),
      onDragEnd: (_) {
        widget.onEnd();
        _set(false);
      },
      // Acima do dedo, para se ver o que está na mão.
      feedback: FractionalTranslation(translation: const Offset(-.5, -.92), child: Transform.rotate(angle: .06, child: widget.ghost)),
      childWhenDragging: Opacity(opacity: .28, child: widget.child),
      child: widget.child,
    );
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
                return Semantics(
                  button: onTap != null,
                  label: books[i].title,
                  excludeSemantics: true,
                  onTap: onTap == null ? null : () => onTap!(books[i]),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onTap == null ? null : () => onTap!(books[i]),
                    child: Padding(
                      padding: const EdgeInsets.only(right: 1.5),
                      child: Align(alignment: Alignment.bottomCenter, child: BookSpine(books[i], height: height)),
                    ),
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

/// "entre X e Y", "deitado em cima de X" ou "antes de Y": ajuda a achar com os olhos.
String? shelfNeighbors(Snapshot s, int bookId) {
  final l = s.locationOf(bookId);
  if (l == null) return null;
  final row = s.booksOnShelf(l.shelfId);
  final i = row.indexWhere((b) => b.id == bookId);
  if (i < 0) return null;
  final poses = [for (final x in s.locationsOn(l.shelfId)) if (s.book(x.bookId) != null) Pose.of(x.pose)];
  if (poses[i] != Pose.v) {
    final block = shelfBlocks(poses).firstWhere((b) => b.pile.contains(i));
    final under = block.pile.indexOf(i) > 0 ? block.pile[block.pile.indexOf(i) - 1] : block.standing.lastOrNull;
    return under != null ? 'deitado em cima de ${row[under].title}' : 'deitado, o de baixo da pilha';
  }
  final left = i > 0 ? row[i - 1].title : null;
  final right = i < row.length - 1 ? row[i + 1].title : null;
  if (left != null && right != null) return 'entre $left e $right';
  if (left != null) return 'o último, depois de $left';
  if (right != null) return 'o primeiro, antes de $right';
  return 'único livro da prateleira';
}
