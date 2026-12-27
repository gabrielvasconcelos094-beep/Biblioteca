import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../services/device.dart';
import '../services/lock.dart';
import 'theme.dart';
import 'widgets.dart';

/// Quadro de tamanho fixo que vira imagem: aparece na tela encolhido para caber
/// e sai em 1080 px de largura, igual em qualquer aparelho.
class Poster extends StatelessWidget {
  static const width = 360.0;

  /// Nula = a do conteúdo, com no mínimo 450.
  final double? height;
  final Color color;

  /// Identifica a parte exportada.
  final GlobalKey boundary;
  final Widget child;
  const Poster({super.key, required this.boundary, required this.color, required this.child, this.height = 640});

  @override
  Widget build(BuildContext context) => FittedBox(
        child: SizedBox(
          width: width,
          height: height,
          child: RepaintBoundary(
            key: boundary,
            // A imagem é a mesma com qualquer tamanho de letra do sistema.
            child: MediaQuery.withNoTextScaling(
              child: ColoredBox(
                color: color,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: height == null ? 450 : 0),
                  child: DefaultTextStyle.merge(style: const TextStyle(decoration: TextDecoration.none), child: child),
                ),
              ),
            ),
          ),
        ),
      );
}

/// PNG do quadro marcado por [boundary].
Future<List<int>> posterPng(GlobalKey boundary) async {
  final box = boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final img = await box.toImage(pixelRatio: 3);
  try {
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  } finally {
    img.dispose();
  }
}

/// Abre o compartilhamento do sistema com o quadro em imagem.
Future<void> sharePoster(BuildContext context, GlobalKey boundary, String name, {String? text}) =>
    shareImages(context, () async => {name: await posterPng(boundary)}, text: text);

/// Guarda o quadro na galeria do aparelho e conta se deu certo.
Future<void> savePoster(BuildContext context, GlobalKey boundary, String name) =>
    saveImages(context, () async => {name: await posterPng(boundary)});

/// Compartilha as imagens que [make] desenhar, pelo nome de cada uma.
Future<void> shareImages(BuildContext context, Future<Map<String, List<int>>> Function() make, {String? text}) async {
  try {
    final images = await make();
    final dir = await getTemporaryDirectory();
    final files = <XFile>[];
    for (final MapEntry(key: name, value: bytes) in images.entries) {
      final f = File(p.join(dir.path, '$name.png'));
      await f.writeAsBytes(bytes, flush: true);
      files.add(XFile(f.path, mimeType: 'image/png'));
    }
    await LockGate.whileExternal(() => SharePlus.instance.share(ShareParams(files: files, text: text)));
  } catch (_) {
    if (context.mounted) toast(context, 'Não foi possível criar a imagem. Tente de novo.');
  }
}

Future<void> saveImages(BuildContext context, Future<Map<String, List<int>>> Function() make) async {
  var ok = false, allowed = true, n = 1;
  try {
    allowed = await LockGate.whileExternal(Device.askStorage);
    if (!allowed) throw StateError('sem acesso aos arquivos');
    final images = await make();
    n = images.length;
    ok = n > 0;
    for (final MapEntry(key: name, value: bytes) in images.entries) {
      final file = '$name-${DateTime.now().millisecondsSinceEpoch}.png';
      final f = File(p.join((await getTemporaryDirectory()).path, file));
      await f.writeAsBytes(bytes, flush: true);
      ok = await Device.saveImage(f.path, file) && ok;
      await f.delete();
    }
  } on Object {
    ok = false;
  }
  if (!context.mounted) return;
  toast(
      context,
      ok
          ? n == 1
              ? 'Imagem guardada na galeria, em Biblioteca.'
              : '$n imagens guardadas na galeria, em Biblioteca.'
          : allowed
              ? 'Não deu para guardar a imagem. Veja se há espaço livre no aparelho.'
              : 'Sem acesso aos arquivos a imagem não vai para a galeria. Use Enviar.');
}

/// As cores de fundo oferecidas para uma imagem, com o nome de cada uma.
const kPosterColors = <(Color, String)>[
  (Color(0xFF431A3A), 'Ameixa'),
  (Color(0xFF17243F), 'Noite'),
  (Color(0xFF1D4A3A), 'Mata'),
  (Color(0xFF6B2230), 'Vinho'),
  (Color(0xFFB4573C), 'Terracota'),
  (Color(0xFFD9A336), 'Mostarda'),
  (Color(0xFFEFC4C4), 'Rosa'),
  (Color(0xFFCFC4EC), 'Lilás'),
  (Color(0xFFC3DCCB), 'Menta'),
  (Color(0xFFBDD6EA), 'Céu'),
  (Color(0xFFF5ECDA), 'Creme'),
  (Color(0xFF181512), 'Preto'),
];

/// A fileira de cores para o fundo da imagem. Nula = [own], a do próprio livro.
class PosterSwatches extends StatelessWidget {
  final Color own;
  final Color? value;
  final ValueChanged<Color?> onChanged;
  const PosterSwatches({super.key, required this.own, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return SizedBox(
      height: 48,
      child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 14), children: [
        for (final (c, name) in <(Color?, String)>[(null, 'Cor do livro'), ...kPosterColors])
          Semantics(
            button: true,
            selected: value == c,
            label: name,
            excludeSemantics: true,
            onTap: () => onChanged(c),
            child: Tooltip(
              message: name,
              child: InkResponse(
                radius: 24,
                onTap: () => onChanged(c),
                child: SizedBox(
                  width: 44,
                  child: Center(
                    child: Container(
                      width: 34,
                      height: 34,
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: value == c ? p.accent : Colors.transparent, width: 2)),
                      child: DecoratedBox(
                        decoration: BoxDecoration(color: c ?? own, shape: BoxShape.circle, border: Border.all(color: p.muted.withValues(alpha: .35))),
                        child: c == null ? Icon(Icons.auto_stories, size: 13, color: ThemeData.estimateBrightnessForColor(own) == Brightness.dark ? Colors.white : Colors.black87) : null,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}
