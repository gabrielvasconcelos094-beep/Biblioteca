import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/undo.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/shelf_grid.dart';
import 'shelf_page.dart';
import 'shelves_page.dart' show BookcaseFrame, CodePlate;
import 'spines.dart';

const _post = 7.0;

/// Pôr livros e arrumar são a mesma janela: ler com a câmera, escolher, ordenar e mover.
void _openShelf(BuildContext context, int id) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ShelfPage(shelfId: id)));

/// O vão, a tábua e a frente dela, que cresce com a letra do celular.
double _cellHeight(BuildContext context, double strip) => strip + 11 + 18 + math.max(22, MediaQuery.textScalerOf(context).scale(15) * 1.5);

/// Os postes de madeira entre as colunas.
List<Widget> _between(BuildContext context, List<Widget> columns) => [
      for (final (i, c) in columns.indexed) ...[
        if (i > 0) Container(width: _post, color: woodOf(context.pal)),
        c,
      ],
    ];

/// A estante de frente, para arrumar: cada letra é uma coluna, lado a lado, e cada
/// número, uma fileira. Com mais colunas do que cabem, o móvel rola para o lado.
class BookcaseView extends StatelessWidget {
  final int bookcaseId;
  const BookcaseView({super.key, required this.bookcaseId});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final p = context.pal;
    final g = gridOf(s, bookcaseId);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (!g.isEmpty)
        LayoutBuilder(builder: (context, box) {
          final n = g.columns.length;
          final room = box.maxWidth - 18 - _post * (n - 1);
          final w = math.max(room / n, n == 1 ? 0.0 : 146.0);
          final wide = w * n > room + .5;
          final height = n == 1 ? 122.0 : 106.0;
          final body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (n > 1)
              Padding(
                padding: const EdgeInsets.fromLTRB(9, 0, 9, 6),
                child: Row(children: [
                  for (final (i, c) in g.columns.indexed) ...[
                    if (i > 0) const SizedBox(width: _post),
                    SizedBox(
                      width: w,
                      child: Text(c.isEmpty ? 'Sem letra' : c,
                          textAlign: TextAlign.center,
                          semanticsLabel: c.isEmpty ? 'Coluna sem letra' : 'Coluna $c',
                          style: context.display(TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: p.text))),
                    ),
                  ],
                ]),
              ),
            BookcaseFrame(children: [
              for (final r in g.rows)
                SizedBox(
                  height: _cellHeight(context, height),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: _between(context, [
                    for (final c in g.columns)
                      SizedBox(
                        width: w,
                        child: switch (g.shelf(c, r)) {
                          final sh? => _Cell(shelf: sh, height: height, narrow: n > 1),
                          null => _Missing(bookcaseId: bookcaseId, label: '$c$r', up: g.up),
                        },
                      ),
                  ])),
                ),
            ]),
          ]);
          if (!wide) return body;
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            child: SizedBox(width: w * n + _post * (n - 1) + 18, child: body),
          );
        }),
      if (g.others.isNotEmpty) ...[
        if (!g.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
            child: Text('Com nome próprio', style: context.display(TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: p.text))),
          ),
        BookcaseFrame(children: [for (final sh in g.others) SizedBox(height: _cellHeight(context, 122), child: _Cell(shelf: sh, height: 122, narrow: false))]),
      ],
      if (s.shelvesOf(bookcaseId).any((x) => s.locationsOn(x.id).isNotEmpty))
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 14, 4, 0),
          child: Text('Segure um livro para levá-lo a outro lugar, também de outra prateleira.', style: TextStyle(color: p.muted, fontSize: 13, height: 1.35)),
        ),
    ]);
  }
}

class _Cell extends StatelessWidget {
  final ShelfRow shelf;
  final double height;
  final bool narrow;
  const _Cell({required this.shelf, required this.height, required this.narrow});
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ShelfStrip(
          shelfId: shelf.id,
          height: height,
          plate: false,
          onTap: (b) => showShelfBook(context, b.id),
          onAdd: () => _openShelf(context, shelf.id),
          drag: BookDrag.hold,
        ),
        Expanded(child: _Edge(shelf: shelf, narrow: narrow)),
      ]);
}

/// A frente da tábua: diz qual é a prateleira e leva a ela.
class _Edge extends StatelessWidget {
  final ShelfRow shelf;
  final bool narrow;
  const _Edge({required this.shelf, required this.narrow});
  @override
  Widget build(BuildContext context) {
    final count = context.watch<LibraryStore>().snap.locationsOn(shelf.id).length;
    return Material(
      color: Color.lerp(woodOf(context.pal), Colors.black, .22),
      child: InkWell(
        onTap: () => _openShelf(context, shelf.id),
        child: Semantics(
          button: true,
          label: 'Prateleira ${shelf.label}, ${plural(count, 'livro', 'livros')}',
          excludeSemantics: true,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: narrow ? 8 : 12),
            child: Row(children: [
              CodePlate(shelf.label),
              SizedBox(width: narrow ? 8 : 12),
              Expanded(
                child: Text(count == 0 ? 'Vazia' : plural(count, 'livro', 'livros'),
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white, fontSize: narrow ? 13 : 14)),
              ),
              const Icon(Icons.chevron_right, color: Colors.white, size: 20),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Onde a coluna não tem prateleira naquela fileira: um toque a cria.
class _Missing extends StatelessWidget {
  final int bookcaseId;
  final String label;
  final bool up;
  const _Missing({required this.bookcaseId, required this.label, required this.up});
  @override
  Widget build(BuildContext context) {
    final wood = woodOf(context.pal);
    return Material(
      color: Color.lerp(wood, Colors.black, .1)!.withValues(alpha: .55),
      child: InkWell(
        onTap: () async {
          final store = context.read<LibraryStore>(), messenger = ScaffoldMessenger.of(context);
          final undo = await store.shapeBookcase(bookcaseId, add: [label], up: up);
          undoSnack(messenger, 'Prateleira $label criada.', undo);
        },
        child: Semantics(
          button: true,
          label: 'Criar a prateleira $label',
          excludeSemantics: true,
          child: Center(
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.add, color: Colors.white, size: 20),
              const SizedBox(width: 4),
              Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// A mesma estante em miniatura, com as colunas no lugar: para os cartões.
class BookcaseThumb extends StatelessWidget {
  final int bookcaseId;
  const BookcaseThumb({super.key, required this.bookcaseId});
  static const _rows = 5;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final p = context.pal;
    final g = gridOf(s, bookcaseId);
    final height = switch (g.columns.length) { <= 2 => 56.0, 3 => 48.0, _ => 40.0 };
    // De baixo para cima, o que sobra são as de cima: a fileira 1 está sempre à vista.
    final rows = g.rows.length <= _rows ? g.rows : (g.up ? g.rows.sublist(g.rows.length - _rows) : g.rows.sublist(0, _rows));
    final others = g.others.take(math.max(0, _rows - rows.length)).toList();
    final shown = {for (final r in rows) for (final c in g.columns) ?g.shelf(c, r)?.id, for (final x in others) x.id};
    final more = s.shelvesOf(bookcaseId).length - shown.length;
    Widget strip(ShelfRow sh) => IgnorePointer(child: ShelfStrip(shelfId: sh.id, height: height, plate: false));
    return BookcaseFrame(children: [
      for (final r in rows)
        SizedBox(
          height: height + 11,
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: _between(context, [
            for (final c in g.columns)
              Expanded(child: switch (g.shelf(c, r)) { final sh? => strip(sh), null => ColoredBox(color: woodOf(p).withValues(alpha: .45)) }),
          ])),
        ),
      for (final sh in others) strip(sh),
      if (shown.isEmpty)
        Padding(
          padding: const EdgeInsets.all(18),
          child: Text('Nenhuma prateleira ainda', textAlign: TextAlign.center, style: TextStyle(color: p.muted)),
        ),
      if (more > 0)
        Padding(
          padding: const EdgeInsets.all(8),
          child: Text('e mais ${plural(more, 'prateleira', 'prateleiras')}', textAlign: TextAlign.center, style: TextStyle(color: p.muted, fontSize: 13)),
        ),
    ]);
  }
}
