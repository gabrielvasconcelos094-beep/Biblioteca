import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';

import '../../core/cloth.dart';
import '../../core/pdf.dart';
import '../../core/prefs.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/library_store.dart';
import '../../domain/shelf_label.dart';
import '../../domain/snapshot.dart';
import '../../services/device.dart';
import '../../services/lock.dart';
import '../settings/files.dart';

/// Etiquetas com QR para colar nas prateleiras: a prévia é a folha que sai na
/// impressora.
class LabelsPage extends StatefulWidget {
  /// Prateleiras já escolhidas; nulo = todas.
  final Set<int>? shelves;
  const LabelsPage({super.key, this.shelves});
  @override
  State<LabelsPage> createState() => _LabelsPageState();
}

class _LabelsPageState extends State<LabelsPage> {
  late final Set<int> _on = widget.shelves == null
      ? {for (final sh in context.read<LibraryStore>().snap.shelves) sh.id}
      : {...widget.shelves!};
  var _size = LabelSize.edge;
  bool _busy = false;

  List<ShelfLabel> _labels(Snapshot s) => [
        for (final bc in s.bookcases)
          for (final sh in s.shelvesOf(bc.id))
            if (_on.contains(sh.id)) (code: s.shelfCode(sh), bookcase: bc.name, shelf: sh.label),
      ];

  Uint8List _pdf(Snapshot s) => buildPdf([
        for (final labels in labelPages(_size, _labels(s)))
          () {
            final page = PdfPage();
            drawLabels(page, _size, labels);
            return page;
          }(),
      ], title: 'Etiquetas das prateleiras');

  Future<void> _out(Future<bool> Function(File f) how) async {
    setState(() => _busy = true);
    final store = context.read<LibraryStore>();
    try {
      final f = await bytesToShare('etiquetas-das-prateleiras.pdf', _pdf(store.snap));
      final ok = await how(f);
      if (ok) await store.setHasShelfLabels();
      if (!ok && mounted) toast(context, 'Não deu para abrir. Tente “Enviar PDF”.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final pal = context.pal;
    final pages = labelPages(_size, _labels(s));
    final n = pages.fold<int>(0, (a, x) => a + x.length);
    return Scaffold(
      appBar: ClothBar(title: const Text('Etiquetas')),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: OverflowBar(alignment: MainAxisAlignment.end, spacing: 8, overflowSpacing: 4, overflowAlignment: OverflowBarAlignment.center, children: [
            TextButton.icon(
              onPressed: n == 0 || _busy
                  ? null
                  : () => _out((f) async {
                        await shareFile(f, subject: 'Etiquetas das prateleiras');
                        return true;
                      }),
              icon: const Icon(Icons.share, size: 20),
              label: const Text('Enviar PDF'),
            ),
            FilledButton.icon(
              onPressed: n == 0 || _busy
                  ? null
                  : () => _out((f) => LockGate.whileExternal(() => Device.printPdf(f.path, p.basenameWithoutExtension(f.path)))),
              icon: const Icon(Icons.print, size: 20),
              label: Text(n == 0 ? 'Imprimir' : 'Imprimir ${plural(n, 'etiqueta', 'etiquetas')}'),
            ),
          ]),
        ),
      ),
      body: ListView(padding: EdgeInsets.only(top: 16, bottom: bottomGap(context, 16)), children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Text(
            'Cole cada etiqueta na sua prateleira. Ao ler vários livros em sequência, aponte primeiro para a etiqueta: '
            'os livros seguintes já entram naquele lugar. No Localizador, ela abre a prateleira.',
            style: TextStyle(color: pal.muted, height: 1.4),
          ),
        ),
        const SizedBox(height: 16),
        if (pages.isEmpty)
          SizedBox(height: 120, child: Center(child: Text('Escolha pelo menos uma prateleira.', style: TextStyle(color: pal.muted))))
        else
          LayoutBuilder(builder: (context, c) {
            // Só a parte usada da folha, para dar para ler o que vai sair.
            final used = 2 * LabelSize.margin + (pages.first.length / _size.columns).ceil() * _size.height;
            final k = [(c.maxWidth - 40) / 210, 340 / used].reduce((a, b) => a < b ? a : b);
            return SizedBox(
              height: used * k + 12,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                itemCount: pages.length,
                separatorBuilder: (_, _) => const SizedBox(width: 14),
                itemBuilder: (_, i) => Semantics(
                  label: 'Folha ${i + 1} de ${pages.length}, com ${plural(pages[i].length, 'etiqueta', 'etiquetas')}',
                  child: Container(
                    width: 210 * k,
                    decoration: const BoxDecoration(
                        color: Colors.white, boxShadow: [BoxShadow(color: Color(0x33000000), blurRadius: 10, offset: Offset(0, 3))]),
                    child: CustomPaint(painter: LabelSheetPainter(_size, pages[i])),
                  ),
                ),
              ),
            );
          }),
        if (pages.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
            child: Text(pages.length == 1 ? 'Sai em uma folha A4.' : 'Saem em ${pages.length} folhas A4.', style: TextStyle(color: pal.muted, fontSize: 13)),
          ),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Wrap(spacing: 8, runSpacing: 4, children: [
            for (final z in LabelSize.values)
              ChoiceChip(
                selected: z == _size,
                label: Text('${z.label}, ${z.width.round()} por ${z.height.round()} mm'),
                onSelected: (_) => setState(() => _size = z),
              ),
          ]),
        ),
        for (final bc in s.bookcases)
          if (s.shelvesOf(bc.id) case final shelves when shelves.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(
                    child: Text(bc.name, style: context.display(TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: pal.text))),
                  ),
                  if (shelves.length > 1)
                    if (shelves.every((x) => _on.contains(x.id)))
                      TextButton(
                          onPressed: () => setState(() => _on.removeAll([for (final x in shelves) x.id])), child: const Text('Nenhuma'))
                    else
                      TextButton(onPressed: () => setState(() => _on.addAll([for (final x in shelves) x.id])), child: const Text('Todas')),
                ]),
                Wrap(spacing: 8, runSpacing: 4, children: [
                  for (final sh in shelves)
                    FilterChip(
                      selected: _on.contains(sh.id),
                      label: Text(sh.label),
                      onSelected: (v) => setState(() => v ? _on.add(sh.id) : _on.remove(sh.id)),
                    ),
                ]),
              ]),
            ),
      ]),
    );
  }
}

/// A folha de etiquetas na tela, com as mesmas medidas do PDF.
class LabelSheetPainter extends CustomPainter {
  final LabelSize size;
  final List<ShelfLabel> labels;
  const LabelSheetPainter(this.size, this.labels);

  @override
  void paint(Canvas canvas, Size box) => drawLabels(_ScreenSheet(canvas, box.width / 210), size, labels);

  @override
  bool shouldRepaint(LabelSheetPainter old) => old.size != size || old.labels.join() != labels.join();
}

class _ScreenSheet implements Sheet {
  final Canvas canvas;
  final double k; // pixels por milímetro
  _ScreenSheet(this.canvas, this.k);

  static Color _gray(double g) => Color.from(alpha: 1, red: g, green: g, blue: g);

  @override
  void rects(Iterable<(double, double, double, double)> all, {double gray = 0}) {
    final path = Path();
    for (final (x, y, w, h) in all) {
      path.addRect(Rect.fromLTWH(x * k, y * k, w * k, h * k));
    }
    canvas.drawPath(path, Paint()..color = _gray(gray));
  }

  @override
  void line(double x1, double y1, double x2, double y2, {double gray = .6, double width = .15, double? dash}) {
    final paint = Paint()
      ..color = _gray(gray)
      ..strokeWidth = (width * k).clamp(.5, 2);
    final a = Offset(x1, y1) * k, b = Offset(x2, y2) * k;
    if (dash == null) return canvas.drawLine(a, b, paint);
    final step = dash * k, len = (b - a).distance, dir = (b - a) / len;
    for (var d = 0.0; d < len; d += step * 2) {
      canvas.drawLine(a + dir * d, a + dir * (d + step > len ? len : d + step), paint);
    }
  }

  @override
  void text(String s, double x, double y, double size, {bool bold = false, double gray = 0}) {
    final t = TextPainter(
      text: TextSpan(
          text: s,
          style: TextStyle(
              fontFamily: 'Roboto', fontSize: size * 25.4 / 72 * k, fontWeight: bold ? FontWeight.w700 : FontWeight.w400, color: _gray(gray))),
      textDirection: TextDirection.ltr,
    )..layout();
    // A largura da fonte do PDF manda: a prévia não pode prometer outro corte.
    final want = pdfWidth(s, size, bold: bold) * k;
    canvas
      ..save()
      ..translate(x * k, y * k - t.computeDistanceToActualBaseline(TextBaseline.alphabetic))
      ..scale(t.width == 0 ? 1 : want / t.width, 1);
    t.paint(canvas, Offset.zero);
    canvas.restore();
    t.dispose();
  }
}
