import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/photo.dart';
import '../../core/theme.dart';
import '../../domain/page_text.dart';
import '../../services/device.dart';

/// Trecho marcado numa foto e, se estava à vista, o número da página.
typedef PagePassage = ({String text, int? page});

/// Fotografa uma página (ou usa uma foto da galeria) e deixa marcar o trecho.
Future<PagePassage?> passageFromPhoto(BuildContext context, ImageSource src) async {
  final f = await pickPhoto(context, src, maxSide: 3200);
  if (f == null || !context.mounted) return null;
  return Navigator.of(context).push<PagePassage>(
      MaterialPageRoute(fullscreenDialog: true, builder: (_) => PhotoTextPage(path: f.path, source: src)));
}

/// A foto com o texto reconhecido em destaque. Toque na primeira e na última
/// palavra, ou segure e arraste, como quem passa o marca-texto.
class PhotoTextPage extends StatefulWidget {
  final String path;
  final ImageSource source;

  /// Trocável nos testes.
  final Future<PhotoText?> Function(String path) read;
  const PhotoTextPage({super.key, required this.path, this.source = ImageSource.camera, this.read = Device.readText});
  @override
  State<PhotoTextPage> createState() => _PhotoTextPageState();
}

class _PhotoTextPageState extends State<PhotoTextPage> {
  late String _path = widget.path;
  PhotoText? _text;
  bool _loading = true;
  int? _from, _to;
  int? _anchor; // palavra em que o arraste começou

  @override
  void initState() {
    super.initState();
    unawaited(_read());
  }

  Future<void> _read() async {
    final t = await widget.read(_path);
    if (!mounted) return;
    setState(() {
      _text = t;
      _loading = false;
      _from = _to = null;
    });
  }

  Future<void> _again() async {
    final f = await pickPhoto(context, widget.source, maxSide: 3200);
    if (f == null || !mounted) return;
    setState(() {
      _path = f.path;
      _loading = true;
    });
    await _read();
  }

  /// Primeiro toque marca uma palavra; os seguintes levam até lá a ponta mais
  /// próxima do trecho.
  void _tap(int i) => setState(() {
        final a = _from, z = _to;
        if (a == null || z == null) {
          _from = _to = i;
        } else if (i < a) {
          _from = i;
        } else if (i > z) {
          _to = i;
        } else if (a == z) {
          _from = _to = null; // de novo na única palavra marcada: desmarca
        } else {
          (i - a) < (z - i) ? _from = i : _to = i;
        }
      });

  void _drag(int i) => setState(() {
        final s = _anchor ??= i;
        _from = math.min(s, i);
        _to = math.max(s, i);
      });

  @override
  Widget build(BuildContext context) {
    final t = _text;
    final ready = t != null && !t.isEmpty;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(ready ? 'Marque o trecho' : 'Texto da foto'),
        actions: [
          if (ready)
            TextButton(
              style: TextButton.styleFrom(foregroundColor: Colors.white),
              onPressed: () => setState(() {
                final all = _from == 0 && _to == t.words.length - 1;
                _from = all ? null : 0;
                _to = all ? null : t.words.length - 1;
              }),
              child: Text(_from == 0 && _to == t.words.length - 1 ? 'Limpar' : 'Tudo'),
            ),
        ],
      ),
      body: Column(children: [
        Expanded(child: ready ? _Marked(path: _path, text: t, from: _from, to: _to, onTap: _tap, onDrag: _drag, onDragEnd: () => _anchor = null) : _plain()),
        if (ready) _Tray(text: t, from: _from, to: _to) else if (!_loading) _nothing(),
      ]),
    );
  }

  Widget _plain() => Stack(fit: StackFit.expand, children: [
        Opacity(opacity: .45, child: Image.file(File(_path), fit: BoxFit.contain, cacheWidth: 1200, errorBuilder: (_, _, _) => const SizedBox.shrink())),
        if (_loading)
          const Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              CircularProgressIndicator(color: Colors.white),
              SizedBox(height: 14),
              Text('Lendo a página', style: TextStyle(color: Colors.white)),
            ]),
          ),
      ]);

  Widget _nothing() => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 18, 24, 20),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('Nenhum texto encontrado', style: context.display(const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w600))),
            const SizedBox(height: 6),
            const Text('Aproxime a câmera, deixe a página reta e procure mais luz.',
                textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, height: 1.35)),
            const SizedBox(height: 16),
            FilledButton(onPressed: _again, child: Text(widget.source == ImageSource.camera ? 'Tirar outra foto' : 'Escolher outra foto')),
          ]),
        ),
      );
}

class _Marked extends StatelessWidget {
  final String path;
  final PhotoText text;
  final int? from, to;
  final ValueChanged<int> onTap, onDrag;
  final VoidCallback onDragEnd;
  const _Marked({required this.path, required this.text, required this.from, required this.to, required this.onTap, required this.onDrag, required this.onDragEnd});

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final fit = applyBoxFit(BoxFit.contain, text.size, c.biggest).destination;
        final k = fit.width / text.size.width;
        int? at(Offset p) => text.wordAt(p / k);
        void drag(Offset p) {
          if (at(p) case final i?) onDrag(i);
        }

        return InteractiveViewer(
          maxScale: 6,
          boundaryMargin: const EdgeInsets.all(24),
          child: Center(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTapUp: (d) {
                if (at(d.localPosition) case final i?) onTap(i);
              },
              onLongPressStart: (d) => drag(d.localPosition),
              onLongPressMoveUpdate: (d) => drag(d.localPosition),
              onLongPressEnd: (_) => onDragEnd(),
              child: SizedBox.fromSize(
                size: fit,
                child: Stack(fit: StackFit.expand, children: [
                  Image.file(File(path), semanticLabel: 'Foto da página', fit: BoxFit.fill, cacheWidth: 2200, errorBuilder: (_, _, _) => const ColoredBox(color: Color(0xFFF4F0E8))),
                  CustomPaint(painter: _MarkPainter(text, from, to, k)),
                ]),
              ),
            ),
          ),
        );
      });
}

/// Escurece o que não é texto e passa o marca-texto no trecho escolhido.
class _MarkPainter extends CustomPainter {
  final PhotoText text;
  final int? from, to;
  final double k;
  const _MarkPainter(this.text, this.from, this.to, this.k);

  @override
  void paint(Canvas canvas, Size size) {
    Rect scaled(Rect r) => Rect.fromLTRB(r.left * k, r.top * k, r.right * k, r.bottom * k);
    // Uma faixa por linha, para não parecer uma grade de palavras.
    List<Rect> bands(int a, int z) {
      final out = <Rect>[];
      int? line;
      for (var i = a; i <= z; i++) {
        final w = text.words[i];
        final r = scaled(w.box);
        w.line == line ? out.last = out.last.expandToInclude(r) : out.add(r);
        line = w.line;
      }
      return out;
    }

    canvas.saveLayer(Offset.zero & size, Paint());
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0x73000000));
    final clear = Paint()..blendMode = BlendMode.clear;
    for (final r in bands(0, text.words.length - 1)) {
      canvas.drawRRect(RRect.fromRectAndRadius(r.inflate(3), const Radius.circular(3)), clear);
    }
    canvas.restore();

    final a = from, z = to;
    if (a == null || z == null) return;
    final marker = Paint()
      ..color = const Color(0xFFFFE04A)
      ..blendMode = BlendMode.multiply;
    final rows = bands(a, z);
    for (final r in rows) {
      canvas.drawRRect(RRect.fromRectAndRadius(r.inflate(2.5), const Radius.circular(2.5)), marker);
    }
    // As duas pontas, como numa seleção de texto.
    final pin = Paint()..color = BibliotecaColors.secondary;
    void handle(Offset top, double h, bool start) {
      canvas.drawRect(Rect.fromLTWH(top.dx - 1, top.dy, 2, h), pin);
      canvas.drawCircle(top.translate(0, start ? -3 : h + 3), 5, pin);
    }

    handle(rows.first.topLeft.translate(-2.5, 0), rows.first.height, true);
    handle(rows.last.topRight.translate(2.5, 0), rows.last.height, false);
  }

  @override
  bool shouldRepaint(_MarkPainter old) => old.from != from || old.to != to || old.k != k || old.text != text;
}

/// O que já foi marcado, do jeito que vai para a nota.
class _Tray extends StatelessWidget {
  final PhotoText text;
  final int? from, to;
  const _Tray({required this.text, required this.from, required this.to});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final a = from, z = to;
    final picked = a == null || z == null ? null : text.passage(a, z);
    final page = text.pageNumber(near: a);
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(color: p.card, borderRadius: const BorderRadius.vertical(top: Radius.circular(22))),
      padding: EdgeInsets.fromLTRB(20, 16, 20, 14 + MediaQuery.paddingOf(context).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // Altura fixa: a foto não pode sair do lugar entre um toque e outro.
        SizedBox(
          height: MediaQuery.sizeOf(context).height * .15,
          child: SingleChildScrollView(
            reverse: picked != null, // o fim do trecho é o que está mudando
            child: picked == null
                ? Text('Toque na primeira palavra do trecho e depois na última. Também dá para segurar e arrastar.',
                    style: TextStyle(color: p.muted, height: 1.4))
                : Text(picked, style: context.display(TextStyle(fontSize: 16.5, height: 1.45, color: p.text))),
          ),
        ),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(child: Text(page == null || picked == null ? '' : 'Página $page', style: TextStyle(color: p.muted))),
          FilledButton(
            onPressed: picked == null || picked.isEmpty ? null : () => Navigator.pop<PagePassage>(context, (text: picked, page: page)),
            child: const Text('Usar este trecho'),
          ),
        ]),
      ]),
    );
  }
}
