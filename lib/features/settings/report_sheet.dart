import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../domain/report.dart';
import '../../services/report_pdf.dart';
import 'files.dart';

/// Gera o arquivo e o leva a outro app ou a Downloads. O que houver a dizer
/// aparece no pé da tela.
Future<void> deliver(BuildContext context, Future<File> Function() make, {required bool save, String? subject}) async {
  String? said;
  try {
    final f = await make();
    if (save) {
      said = await saveToDownloads(f)
          ? 'Está na pasta Downloads/Biblioteca.'
          : 'Sem acesso aos arquivos, não deu para guardar. Toque em Enviar para mandar a outro app.';
    } else {
      await shareFile(f, subject: subject);
    }
  } on Object {
    said = 'Não deu para gerar o arquivo. Veja se há espaço livre no aparelho.';
  }
  if (said != null && context.mounted) toast(context, said);
}

Future<File> reportFile(Report r) async => bytesToShare(r.file, await reportPdf(r));

/// Pergunta o destino do documento e o entrega.
Future<void> sendReport(BuildContext context, Report r, {required String about}) =>
    sendPdf(context, '${r.title} de ${r.big}', () => reportFile(r), about: about);

/// O mesmo, para qualquer documento em PDF.
Future<void> sendPdf(BuildContext context, String title, Future<File> Function() make, {required String about}) async {
  final save = await showSheet<bool>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 4),
          child: Text('$title em PDF', style: ctx.display(TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: ctx.pal.text))),
        ),
        Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 6), child: Text(about, style: TextStyle(color: ctx.pal.muted, height: 1.4))),
        ListTile(leading: const Icon(Icons.share), title: const Text('Enviar'), onTap: () => Navigator.pop(ctx, false)),
        ListTile(leading: const Icon(Icons.download), title: const Text('Guardar em Downloads'), onTap: () => Navigator.pop(ctx, true)),
        const SizedBox(height: 8),
      ]),
    ),
  );
  if (save == null || !context.mounted) return;
  await deliver(context, make, save: save, subject: title);
}
