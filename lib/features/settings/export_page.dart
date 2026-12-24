import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/cloth.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/library_store.dart';
import '../../domain/snapshot.dart';
import '../../services/csv_service.dart';
import 'backup_page.dart';
import 'files.dart';

/// Todas as notas em texto, por livro e na ordem das páginas.
String notesText(Snapshot s) {
  final b = StringBuffer();
  final books = {for (final n in s.notes) n.bookId}.map(s.book).nonNulls.toList()
    ..sort((x, y) => sortTitle(x.title, x.languageCode).compareTo(sortTitle(y.title, y.languageCode)));
  for (final k in books) {
    final authors = s.authorsOf(k).join(', ');
    b.writeln(authors.isEmpty ? k.title : '${k.title}, de $authors');
    b.writeln('=' * 40);
    final notes = s.notesOf(k.id).toList()
      ..sort((x, y) => (x.page ?? 1 << 30) != (y.page ?? 1 << 30) ? (x.page ?? 1 << 30).compareTo(y.page ?? 1 << 30) : x.createdAt.compareTo(y.createdAt));
    for (final n in notes) {
      b.writeln();
      b.writeln(n.kind == 'quote' ? '“${n.body}”' : n.body);
      final where = [
        if (n.kind == 'summary') 'resumo' else if (n.kind != 'quote') 'reflexão',
        if (n.page != null) 'página ${n.page}',
      ];
      if (where.isNotEmpty) b.writeln('(${where.join(', ')})');
    }
    b.writeln('\n');
  }
  return b.toString().trimRight();
}

class ExportPage extends StatelessWidget {
  const ExportPage({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final s = context.watch<LibraryStore>().snap;
    final day = DateTime.now().toIso8601String().substring(0, 10);
    return Scaffold(
      appBar: ClothBar(title: const Text('Exportar')),
      body: ListView(padding: EdgeInsets.fromLTRB(16, 16, 16, bottomGap(context, 16)), children: [
        _Export(
          icon: Icons.table_chart_outlined,
          title: 'Lista de livros',
          about: 'Planilha com título, autores, ISBN, idioma, situação, nota, datas, coleções, tags e lugar na estante. Abre no Excel e no Google Planilhas.',
          file: 'biblioteca-livros-$day.csv',
          subject: 'Meus livros',
          // o BOM faz o Excel reconhecer os acentos
          make: s.books.isEmpty ? null : (s) => '\uFEFF${CsvService.export(s)}',
        ),
        const SizedBox(height: 12),
        _Export(
          icon: Icons.notes,
          title: 'Trechos e anotações',
          about: s.notes.isEmpty ? 'Ainda não há nenhum' : 'Texto com ${plural(s.notes.length, 'anotação', 'anotações')}, livro por livro.',
          file: 'biblioteca-notas-$day.txt',
          subject: 'Minhas notas',
          make: s.notes.isEmpty ? null : notesText,
        ),
        const SizedBox(height: 18),
        Text('Nenhum dos dois leva as capas, as estantes nem o histórico de leitura. Para guardar tudo e poder voltar atrás, faça uma cópia de segurança.',
            style: TextStyle(color: p.muted, height: 1.4)),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const BackupPage())),
            child: const Text('Abrir a cópia de segurança'),
          ),
        ),
      ]),
    );
  }
}

/// Um arquivo que o app gera: vai para outro app ou fica em Downloads.
class _Export extends StatelessWidget {
  final IconData icon;
  final String title, about, file, subject;

  /// `null` = ainda não há o que exportar.
  final String Function(Snapshot)? make;
  const _Export({required this.icon, required this.title, required this.about, required this.file, required this.subject, required this.make});

  Future<void> _run(BuildContext context, Future<String?> Function(File f) then) async {
    String? said;
    try {
      said = await then(await fileToShare(file, make!(context.read<LibraryStore>().snap)));
    } on Object {
      said = 'Não deu para gerar o arquivo. Veja se há espaço livre no aparelho.';
    }
    if (said != null && context.mounted) toast(context, said);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 12, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, color: make == null ? p.muted : p.accent),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: context.display(TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: p.text))),
              const SizedBox(height: 4),
              Text(about, style: TextStyle(color: p.muted, height: 1.4)),
            ]),
          ),
        ]),
        if (make != null)
          Padding(
            padding: const EdgeInsets.only(left: 26, top: 6),
            child: Wrap(spacing: 4, children: [
              TextButton(
                onPressed: () => _run(context, (f) async {
                  await shareFile(f, subject: subject);
                  return null;
                }),
                child: const Text('Enviar'),
              ),
              TextButton(
                onPressed: () => _run(
                    context,
                    (f) async => await saveToDownloads(f)
                        ? 'Está na pasta Downloads/Biblioteca.'
                        : 'Sem acesso aos arquivos, não deu para guardar. Toque em Enviar para mandar a outro app.'),
                child: const Text('Guardar em Downloads'),
              ),
            ]),
          )
        else
          const SizedBox(height: 8),
      ]),
    );
  }
}
