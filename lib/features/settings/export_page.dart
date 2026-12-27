import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/cloth.dart';
import '../../core/prefs.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/library_store.dart';
import '../../domain/report.dart';
import '../../domain/snapshot.dart';
import '../../domain/stats.dart' show activityYears, booksDoneInYear;
import '../../core/when.dart';
import '../../domain/book_history.dart';
import '../../services/csv_service.dart';
import '../books/history_text.dart';
import '../notes/note_tile.dart' show noteKind;
import 'backup_page.dart';
import 'files.dart';
import 'report_sheet.dart';
import '../books/skoob_section.dart';
import '../../domain/skoob_file.dart';

/// Todas as notas em texto, por livro e na ordem das páginas, e o que se escreveu
/// no diário de leitura, na ordem dos dias.
String notesText(Snapshot s) {
  final b = StringBuffer();
  final fmt = Fmt('dd/MM/yyyy', true);
  final books = {for (final n in s.notes) n.bookId, for (final r in s.skoob) r.bookId, for (final m in s.marks) if ((m.comment ?? m.quote) != null) m.bookId, for (final x in s.sessions) if ((x.comment ?? x.quote) != null) x.bookId}.map(s.book).nonNulls.toList()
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
        if (n.kind != 'quote') noteKind(n.kind).$2.toLowerCase(),
        if (n.page != null) 'página ${n.page}',
      ];
      if (where.isNotEmpty) b.writeln('(${where.join(', ')})');
    }
    final diary = bookDiary(s, k.id, onlyComments: true);
    if (diary.isNotEmpty) b.writeln('\nDiário de leitura');
    for (final d in diary) {
      for (final e in d.entries) {
        b.writeln('\n${[if (d.day != null) fullDate(d.day!), historyText(e).text.toLowerCase()].join(', ')}\n${[if (e.quote case final q?) '“$q”', ?e.comment].join('\n')}');
      }
    }
    final skoob = s.skoobOf(k.id);
    if (skoob.isNotEmpty) b.writeln('\nHistórico do Skoob');
    for (final r in skoob.map(SkoobRecord.of)) {
      b.writeln('\n${[skoobWhen(fmt, r), ?r.status, ?skoobProgress(r)].join(', ')}');
      if (r.reaction != null || r.comment != null) b.writeln([?r.reaction, ?r.comment].join(' '));
      if (r.partial) b.writeln('(Registro incompleto.${r.note == null ? '' : ' ${r.note}'})');
    }
    b.writeln('\n');
  }
  return b.toString().trimRight();
}

class ExportPage extends StatefulWidget {
  const ExportPage({super.key});
  @override
  State<ExportPage> createState() => _ExportPageState();
}

class _ExportPageState extends State<ExportPage> {
  int? _year;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final years = [for (final y in activityYears(s)) if (booksDoneInYear(s, y) > 0) y]..sort((a, b) => b.compareTo(a));
    final year = years.contains(_year) ? _year! : years.firstOrNull;
    final written = s.notes.length + s.marks.where((m) => (m.comment ?? m.quote) != null).length + s.sessions.where((x) => (x.comment ?? x.quote) != null).length + s.skoob.length;
    final day = DateTime.now().toIso8601String().substring(0, 10);
    return Scaffold(
      appBar: ClothBar(title: const Text('Exportar')),
      body: ListView(padding: EdgeInsets.fromLTRB(16, 16, 16, bottomGap(context, 16)), children: [
        _Export(
          icon: Icons.menu_book_outlined,
          title: 'Catálogo em PDF',
          about: 'Os livros da biblioteca por autor, com a bandeira do país, para ler ou imprimir.',
          subject: 'O catálogo da minha biblioteca',
          make: s.books.isEmpty ? null : (s) => reportFile(catalogReport(s, reader: store.readerName)),
        ),
        const SizedBox(height: 12),
        _Export(
          icon: Icons.insights_outlined,
          title: 'Relatório de leitura em PDF',
          about: year == null
              ? 'Aparece quando houver um livro terminado'
              : 'O que você leu em $year, mês a mês, com os totais. O PDF de uma meta sai pela página do plano dela.',
          subject: 'As minhas leituras de $year',
          choice: years.length < 2
              ? null
              : Wrap(spacing: 8, children: [
                  for (final y in years.take(8))
                    ChoiceChip(label: Text('$y'), selected: y == year, showCheckmark: false, onSelected: (_) => setState(() => _year = y)),
                ]),
          make: year == null ? null : (s) => reportFile(yearReport(s, year, reader: store.readerName)),
        ),
        const SizedBox(height: 12),
        _Export(
          icon: Icons.table_chart_outlined,
          title: 'Lista de livros',
          about: 'Planilha com título, autores, ISBN, idioma, situação, nota, datas, favoritos, coleções com o lugar no ranking, tags e lugar na estante. Abre no Excel e no Google Planilhas.',
          subject: 'Meus livros',
          // o BOM faz o Excel reconhecer os acentos
          make: s.books.isEmpty ? null : (s) => fileToShare('biblio-livros-$day.csv', '\uFEFF${CsvService.export(s)}'),
        ),
        const SizedBox(height: 12),
        _Export(
          icon: Icons.notes,
          title: 'Anotações e diário',
          about: written == 0 ? 'Ainda não há nenhum' : 'Texto com os trechos, as ideias e os comentários do diário (${plural(written, 'anotação', 'anotações')}), livro por livro.',
          subject: 'Minhas notas',
          make: written == 0 ? null : (s) => fileToShare('biblio-notas-$day.txt', notesText(s)),
        ),
        const SizedBox(height: 18),
        Text('Nenhum destes arquivos leva as capas, as estantes nem o histórico completo. Para guardar tudo e poder voltar atrás, faça uma cópia de segurança.',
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
  final String title, about, subject;

  /// O que escolher antes (o ano do relatório).
  final Widget? choice;

  /// `null` = ainda não há o que exportar.
  final Future<File> Function(Snapshot)? make;
  const _Export({required this.icon, required this.title, required this.about, required this.subject, required this.make, this.choice});

  Future<void> _run(BuildContext context, {required bool save}) =>
      deliver(context, () => make!(context.read<LibraryStore>().snap), save: save, subject: subject);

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
        if (choice != null) Padding(padding: const EdgeInsets.only(left: 38, top: 8), child: choice),
        if (make != null)
          Padding(
            padding: const EdgeInsets.only(left: 26, top: 6),
            child: Wrap(spacing: 4, children: [
              TextButton(
                onPressed: () => _run(context, save: false),
                child: const Text('Enviar'),
              ),
              TextButton(
                onPressed: () => _run(context, save: true),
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
