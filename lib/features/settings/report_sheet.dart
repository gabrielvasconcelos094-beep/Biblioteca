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

/// Pergunta o que levar no documento (de saída, tudo) e o destino, e o entrega.
Future<void> sendReport(BuildContext context, Report r) async {
  final title = '${r.title} de ${r.big}';
  final pick = await showSheet<({Report report, bool save})>(context: context, builder: (_) => _Contents(r, title));
  if (pick == null || !context.mounted) return;
  await deliver(context, () => reportFile(pick.report), save: pick.save, subject: title);
}

class _Contents extends StatefulWidget {
  final Report report;
  final String title;
  const _Contents(this.report, this.title);
  @override
  State<_Contents> createState() => _ContentsState();
}

class _ContentsState extends State<_Contents> {
  bool _map = true, _numbers = true, _books = true;

  @override
  Widget build(BuildContext context) {
    final p = context.pal, r = widget.report;
    Widget part(String title, String about, bool on, ValueChanged<bool> set) => CheckboxListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 20),
          title: Text(title),
          subtitle: Text(about),
          value: on,
          onChanged: (v) => setState(() => set(v!)),
        );
    final has = (map: r.map != null || r.written.isNotEmpty, numbers: r.summary.isNotEmpty || r.groups.isNotEmpty, books: r.sections.isNotEmpty);
    // Uma folha só com o título não serve a ninguém.
    final any = (has.map && _map) || (has.numbers && _numbers) || (has.books && _books);
    void go(bool save) => Navigator.pop(context, (report: r.only(map: _map, numbers: _numbers, books: _books), save: save));
    return SingleChildScrollView(
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 4),
          child: Text('${widget.title} em PDF', style: context.display(TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: p.text))),
        ),
        Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 4), child: Text('O que vai no documento:', style: TextStyle(color: p.muted, height: 1.4))),
        if (has.map)
          part(r.map == null ? 'Linha do tempo' : (r.written.isEmpty ? 'Mapa' : 'Mapa e linha do tempo'), 'De onde são os livros e quando foram escritos', _map, (v) => _map = v),
        if (has.books) part('Lista dos livros', 'Cada um com a bandeira e os seus dados', _books, (v) => _books = v),
        if (has.numbers) part('Retrato em números', 'Países, idiomas, gêneros, temas, autores e o ano de cada livro', _numbers, (v) => _numbers = v),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
          child: Wrap(spacing: 10, runSpacing: 6, children: [
            FilledButton.icon(onPressed: any ? () => go(false) : null, icon: const Icon(Icons.share), label: const Text('Enviar')),
            OutlinedButton.icon(onPressed: any ? () => go(true) : null, icon: const Icon(Icons.download), label: const Text('Guardar em Downloads')),
          ]),
        ),
      ]),
    );
  }
}

/// Pergunta o destino de qualquer documento em PDF e o entrega.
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
