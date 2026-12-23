import 'package:flutter/material.dart';
import 'package:isbn_core/isbn_core.dart';

import '../../core/photo.dart';
import '../../core/theme.dart';
import '../../domain/page_text.dart';
import '../../services/device.dart';

/// Para livro sem código de barras: fotografa o ISBN impresso (verso da folha de
/// rosto, ficha catalográfica, quarta capa) e lê o número no próprio aparelho.
/// Só devolve número com dígito verificador certo. `null` = desistiu.
Future<Isbn13?> isbnFromPhoto(BuildContext context, {Future<PhotoText?> Function(String path) read = Device.readText}) async {
  while (true) {
    final f = await pickPhoto(context, ImageSource.camera, maxSide: 3200);
    if (f == null || !context.mounted) return null;
    final nav = Navigator.of(context, rootNavigator: true);
    final wait = showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const PopScope(
        canPop: false,
        child: AlertDialog(
          content: Row(children: [CircularProgressIndicator(), SizedBox(width: 20), Expanded(child: Text('Procurando o ISBN na foto'))]),
        ),
      ),
    );
    final text = await read(f.path);
    nav.pop();
    await wait;
    if (!context.mounted) return null;
    final found = findPrintedIsbns(text?.plain ?? '');
    if (found.length == 1) return found.single;
    if (found.length > 1) return _choose(context, found, text!);
    final again = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nenhum ISBN nesta foto'),
        content: Text(
          text == null || text.isEmpty
              ? 'Não deu para ler nada. Aproxime a câmera e procure mais luz.'
              : 'Enquadre a linha em que está escrito ISBN. Costuma ficar no verso da folha de rosto ou na contracapa. '
                  'Livros de antes de 1970, em geral, não têm esse número.',
          style: const TextStyle(height: 1.4),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Tirar outra foto')),
        ],
      ),
    );
    if (again != true || !context.mounted) return null;
  }
}

/// Mais de um número na página: volumes, brochura e capa dura, e-book.
Future<Isbn13?> _choose(BuildContext context, List<Isbn13> found, PhotoText text) {
  final lines = text.plain.split('\n');
  // A linha em que o número aparece diz de que edição ele é.
  String near(Isbn13 i) => lines.where((l) => findPrintedIsbns(l).contains(i)).firstOrNull?.trim() ?? '';
  return showModalBottomSheet<Isbn13>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
      child: ListView(shrinkWrap: true, padding: const EdgeInsets.only(top: 10, bottom: 8), children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 6),
          child: Text('Qual destes é o do livro?', style: ctx.display(TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: ctx.pal.text))),
        ),
        for (final i in found)
          ListTile(
            leading: const Icon(Icons.menu_book),
            title: Text(i.value),
            subtitle: near(i).isEmpty ? null : Text(near(i)),
            onTap: () => Navigator.pop(ctx, i),
          ),
      ]),
    ),
  );
}
