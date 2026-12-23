import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../services/device.dart';
import '../services/lock.dart';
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
Future<void> sharePoster(BuildContext context, GlobalKey boundary, String name, {String? text}) async {
  try {
    final bytes = await posterPng(boundary);
    final dir = await getTemporaryDirectory();
    final f = File(p.join(dir.path, '$name.png'));
    await f.writeAsBytes(bytes, flush: true);
    await LockGate.whileExternal(
        () => SharePlus.instance.share(ShareParams(files: [XFile(f.path, mimeType: 'image/png')], text: text)));
  } catch (_) {
    if (context.mounted) toast(context, 'Não foi possível criar a imagem. Tente de novo.');
  }
}

/// Guarda o quadro na galeria do aparelho e conta se deu certo.
Future<void> savePoster(BuildContext context, GlobalKey boundary, String name) async {
  var ok = false, allowed = true;
  try {
    allowed = await LockGate.whileExternal(Device.askStorage);
    if (!allowed) throw StateError('sem acesso aos arquivos');
    final file = '$name-${DateTime.now().millisecondsSinceEpoch}.png';
    final f = File(p.join((await getTemporaryDirectory()).path, file));
    await f.writeAsBytes(await posterPng(boundary), flush: true);
    ok = await Device.saveImage(f.path, file);
    await f.delete();
  } on Object {
    ok = false;
  }
  if (!context.mounted) return;
  toast(
      context,
      ok
          ? 'Imagem guardada na galeria, em Biblioteca.'
          : allowed
              ? 'Não deu para guardar a imagem. Veja se há espaço livre no aparelho.'
              : 'Sem acesso aos arquivos a imagem não vai para a galeria. Use Enviar.');
}
