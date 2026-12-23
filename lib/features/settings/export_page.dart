import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/library_store.dart';
import '../../domain/snapshot.dart';
import '../../services/csv_service.dart';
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

  Future<void> _share(BuildContext context, String name, String subject, String Function(Snapshot) make) async {
    try {
      final f = await fileToShare(name, make(context.read<LibraryStore>().snap));
      await shareFile(f, subject: subject);
    } on Object {
      if (context.mounted) toast(context, 'Não deu para gerar o arquivo.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final s = context.watch<LibraryStore>().snap;
    return Scaffold(
      appBar: AppBar(title: const Text('Exportar')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        SoftCard(
          padding: EdgeInsets.zero,
          child: Column(children: [
            ListTile(
              leading: Icon(Icons.table_chart_outlined, color: p.primary),
              title: const Text('Lista de livros'),
              subtitle: const Text('Planilha CSV com título, autores, ISBN, idioma, situação, nota, datas, coleções, tags e lugar na estante'),
              enabled: s.books.isNotEmpty,
              // o BOM faz o Excel reconhecer os acentos
              onTap: () => _share(context, 'biblioteca-livros.csv', 'Meus livros', (s) => '\uFEFF${CsvService.export(s)}'),
            ),
            ListTile(
              leading: Icon(Icons.notes, color: p.primary),
              title: const Text('Trechos e anotações'),
              subtitle: Text(s.notes.isEmpty ? 'Ainda não há nenhum' : 'Texto com ${plural(s.notes.length, 'anotação', 'anotações')}, livro por livro'),
              enabled: s.notes.isNotEmpty,
              onTap: () => _share(context, 'biblioteca-notas.txt', 'Minhas notas', notesText),
            ),
          ]),
        ),
        const SizedBox(height: 14),
        Text('Para guardar tudo e poder restaurar depois, use o Backup: a planilha não leva capas, estantes nem o histórico de leitura.',
            style: TextStyle(color: p.muted, fontSize: 14, height: 1.4)),
      ]),
    );
  }
}
