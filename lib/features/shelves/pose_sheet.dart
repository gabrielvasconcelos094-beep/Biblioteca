import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/undo.dart';
import '../../core/widgets.dart';
import '../../data/library_store.dart';
import '../../domain/shelf_pose.dart';

/// Diz quais livros da prateleira estão deitados. É um ajuste à parte: a ordem em que
/// eles estão não muda.
Future<void> showPoses(BuildContext context, int shelfId) async {
  final store = context.read<LibraryStore>();
  final messenger = ScaffoldMessenger.of(context);
  final got = await showSheet<Map<int, Pose>>(context: context, builder: (_) => _Poses(shelfId));
  if (got == null || got.isEmpty) return;
  final undo = await store.setPoses({for (final e in got.entries) e.key: e.value.stored});
  await store.reload();
  final lying = [for (final l in store.snap.locationsOn(shelfId)) if (Pose.of(l.pose) != Pose.v) l].length;
  undoSnack(messenger, lying == 0 ? 'Todos em pé.' : '${plural(lying, 'livro deitado', 'livros deitados')} nesta prateleira.', undo);
}

class _Poses extends StatefulWidget {
  final int shelfId;
  const _Poses(this.shelfId);
  @override
  State<_Poses> createState() => _PosesState();
}

class _PosesState extends State<_Poses> {
  late final _was = {for (final l in context.read<LibraryStore>().snap.locationsOn(widget.shelfId)) l.bookId: Pose.of(l.pose)};
  late final _now = {..._was};

  @override
  Widget build(BuildContext context) {
    final s = context.read<LibraryStore>().snap;
    final p = context.pal;
    final books = s.booksOnShelf(widget.shelfId);
    final names = spotNames([for (final b in books) _now[b.id] ?? Pose.v]);
    final changed = {for (final e in _now.entries) if (_was[e.key] != e.value) e.key: e.value};
    final any = _now.values.any((x) => x != Pose.v);
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .86),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
            child: Text('Livros deitados', style: context.display(TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: p.text))),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final (x, says) in const [(Pose.v, 'em pé'), (Pose.h, 'deitado ao lado'), (Pose.hv, 'deitado em cima')])
                Expanded(
                  child: Column(children: [
                    SizedBox(width: 58, height: 38, child: CustomPaint(painter: _Drawing(x, ink: p.text, on: p.mark))),
                    const SizedBox(height: 5),
                    Text.rich(TextSpan(children: [TextSpan(text: x.sign, style: const TextStyle(fontWeight: FontWeight.w800)), TextSpan(text: ', $says')]),
                        textAlign: TextAlign.center, style: TextStyle(color: p.text, fontSize: 13, height: 1.3)),
                  ]),
                ),
            ]),
          ),
          Divider(height: 1, color: p.hairline),
          Flexible(
            child: ListView.builder(
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(vertical: 4),
              itemCount: books.length,
              itemBuilder: (_, i) {
                final b = books[i];
                return Padding(
                  padding: const EdgeInsets.fromLTRB(20, 5, 14, 5),
                  child: Row(children: [
                    SizedBox(
                      width: 46,
                      child: Text(names[i], textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2), style: TextStyle(color: p.muted, fontWeight: FontWeight.w700, fontSize: 13)),
                    ),
                    Expanded(child: Text(b.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.text, height: 1.25))),
                    const SizedBox(width: 8),
                    for (final x in Pose.values)
                      Semantics(
                        inMutuallyExclusiveGroup: true,
                        selected: _now[b.id] == x,
                        button: true,
                        label: '${b.title}: ${x.label}',
                        excludeSemantics: true,
                        onTap: () => setState(() => _now[b.id] = x),
                        child: InkResponse(
                          radius: 26,
                          onTap: () => setState(() => _now[b.id] = x),
                          child: Container(
                            width: 40,
                            height: 48,
                            alignment: Alignment.center,
                            child: Container(
                              width: 36,
                              height: 32,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: _now[b.id] == x ? p.primary : Colors.transparent,
                                borderRadius: BorderRadius.circular(9),
                                border: Border.all(color: _now[b.id] == x ? p.primary : p.hairline),
                              ),
                              child: Text(x.sign,
                                  textScaler: TextScaler.noScaling,
                                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _now[b.id] == x ? Colors.white : p.muted)),
                            ),
                          ),
                        ),
                      ),
                  ]),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
            child: Row(children: [
              if (any)
                TextButton(
                    onPressed: () => setState(() {
                          for (final k in _now.keys.toList()) {
                            _now[k] = Pose.v;
                          }
                        }),
                    child: const Text('Todos em pé')),
              const Spacer(),
              FilledButton(onPressed: changed.isEmpty ? null : () => Navigator.pop(context, changed), child: const Text('Salvar')),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Três livros na tábua, com o do jeito [pose] em destaque.
class _Drawing extends CustomPainter {
  final Pose pose;
  final Color ink, on;
  const _Drawing(this.pose, {required this.ink, required this.on});
  @override
  void paint(Canvas canvas, Size size) {
    final quiet = Paint()..color = ink.withValues(alpha: .24), loud = Paint()..color = on;
    void box(double x, double y, double w, double h, Paint p) => canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), const Radius.circular(1.6)), p);
    final floor = size.height - 3;
    canvas.drawRect(Rect.fromLTWH(0, floor + .5, size.width, 2.5), Paint()..color = ink.withValues(alpha: .55));
    switch (pose) {
      case Pose.v:
        for (final (i, h) in const [30.0, 26.0, 32.0, 28.0].indexed) {
          box(10 + i * 10, floor - h, 8, h, loud);
        }
      case Pose.h:
        box(4, floor - 30, 8, 30, quiet);
        box(14, floor - 26, 8, 26, quiet);
        for (var i = 0; i < 3; i++) {
          box(26, floor - 7 - i * 8, 28, 7, loud);
        }
      case Pose.hv:
        for (final (i, h) in const [20.0, 18.0, 20.0, 19.0].indexed) {
          box(9 + i * 10, floor - h, 8, h, quiet);
        }
        box(12, floor - 27.5, 32, 6.5, loud);
        box(14, floor - 35, 29, 6.5, loud);
    }
  }

  @override
  bool shouldRepaint(_Drawing old) => old.on != on || old.ink != ink;
}
