import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:isbn_core/isbn_core.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/book_repository.dart';
import '../../data/library_store.dart';
import '../../services/backup.dart';
import '../../services/csv_service.dart';

Future<String?> _pickText(BuildContext context, List<String> exts) async {
  final files = await FilePicker.pickFiles(type: FileType.any);
  if (files.isEmpty) return null;
  final path = files.first.path;
  if (path == null) return null;
  if (!exts.any((e) => path.toLowerCase().endsWith(e))) {
    if (context.mounted) toast(context, 'Escolha um arquivo ${exts.join(' ou ')}.');
    return null;
  }
  return File(path).readAsString();
}

Future<Uint8List?> _pickBytes(BuildContext context, List<String> exts) async {
  final files = await FilePicker.pickFiles(type: FileType.any);
  final path = files.isEmpty ? null : files.first.path;
  if (path == null) return null;
  if (!exts.any((e) => path.toLowerCase().endsWith(e))) {
    if (context.mounted) toast(context, 'Escolha um arquivo ${exts.join(' ou ')}.');
    return null;
  }
  return File(path).readAsBytes();
}

class BackupPage extends StatefulWidget {
  const BackupPage({super.key});
  @override
  State<BackupPage> createState() => _BackupPageState();
}

class _BackupPageState extends State<BackupPage> {
  bool _busy = false;

  Future<void> _backup() async {
    setState(() => _busy = true);
    try {
      final f = await context.read<BackupService>().exportToFile(await getTemporaryDirectory());
      await SharePlus.instance.share(ShareParams(files: [XFile(f.path)], text: 'Backup da Biblioteca'));
    } on Object catch (e) {
      if (mounted) toast(context, 'Falha ao gerar o backup: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restore() async {
    final bytes = await _pickBytes(context, ['.zip', '.json']);
    if (bytes == null || !mounted) return;
    final BackupContent content;
    try {
      content = await BackupService.open(bytes);
    } on FormatException catch (e) {
      if (mounted) toast(context, e.message);
      return;
    }
    final n = content.books;
    if (!mounted) return;
    final ok = await confirmDialog(context, 'Restaurar backup?',
        'Isto SUBSTITUI todos os dados atuais pelos do arquivo ($n livros). Faça um backup antes se precisar.', ok: 'Substituir tudo');
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    try {
      await context.read<BackupService>().restore(content);
      await context.read<LibraryStore>().reload();
      if (mounted) toast(context, 'Backup restaurado: $n livros.');
    } on Object catch (e) {
      if (mounted) toast(context, 'Falha ao restaurar (nada foi alterado): $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Backup e restauração')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('Seus dados ficam só neste aparelho. O backup gera um arquivo (.json) com livros, leituras, notas, estantes, '
                  'configurações e capas — salve-o no Drive, e-mail ou outro lugar seguro. A senha de bloqueio não é incluída.'),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(onPressed: _busy ? null : _backup, icon: const Icon(Icons.backup), label: const Text('Fazer backup e compartilhar')),
          const SizedBox(height: 10),
          OutlinedButton.icon(onPressed: _busy ? null : _restore, icon: const Icon(Icons.restore), label: const Text('Restaurar de um arquivo')),
          if (_busy) const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
        ]),
      );
}

class ExportPage extends StatefulWidget {
  const ExportPage({super.key});
  @override
  State<ExportPage> createState() => _ExportPageState();
}

class _ExportPageState extends State<ExportPage> {
  Future<void> _csv() async {
    final store = context.read<LibraryStore>();
    final dir = await getTemporaryDirectory();
    final f = File('${dir.path}/biblioteca-livros.csv');
    await f.writeAsString('﻿${CsvService.export(store.snap)}', flush: true);
    await SharePlus.instance.share(ShareParams(files: [XFile(f.path)], text: 'Meus livros'));
  }

  Future<void> _notes() async {
    final s = context.read<LibraryStore>().snap;
    final b = StringBuffer();
    for (final n in s.notes) {
      b.writeln('“${n.body}”');
      b.writeln('— ${s.book(n.bookId)?.title ?? ''}${n.page == null ? '' : ', pág. ${n.page}'}\n');
    }
    final dir = await getTemporaryDirectory();
    final f = File('${dir.path}/biblioteca-notas.txt');
    await f.writeAsString(b.toString(), flush: true);
    await SharePlus.instance.share(ShareParams(files: [XFile(f.path)], text: 'Minhas notas'));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Exportar')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          Card(
            child: Column(children: [
              ListTile(
                leading: const Icon(Icons.table_chart_outlined),
                title: const Text('Lista de livros (CSV)'),
                subtitle: const Text('Planilha com título, autores, ISBN, idioma, status, nota, datas e localização'),
                onTap: _csv,
              ),
              ListTile(
                leading: const Icon(Icons.notes),
                title: const Text('Notas (texto)'),
                subtitle: const Text('Todos os trechos e reflexões'),
                onTap: _notes,
              ),
            ]),
          ),
        ]),
      );
}

class ImportPage extends StatefulWidget {
  const ImportPage({super.key});
  @override
  State<ImportPage> createState() => _ImportPageState();
}

class _ImportPageState extends State<ImportPage> {
  bool _busy = false;
  String? _report;

  Future<void> _csv() async {
    final text = await _pickText(context, ['.csv', '.txt']);
    if (text == null || !mounted) return;
    setState(() => _busy = true);
    final store = context.read<LibraryStore>();
    final repo = context.read<BookRepository>();
    final rows = CsvService.parse(text.replaceFirst('﻿', ''));
    if (rows.length < 2) {
      setState(() {
        _busy = false;
        _report = 'Arquivo vazio ou sem linhas de dados.';
      });
      return;
    }
    final head = rows.first.map((e) => e.trim().toLowerCase()).toList();
    int col(List<String> names) => head.indexWhere(names.contains);
    final cTitle = col(['titulo', 'título', 'title']);
    final cAuth = col(['autores', 'autor', 'author', 'authors']);
    final cIsbn = col(['isbn13', 'isbn', 'isbn-13']);
    final cLang = col(['idioma', 'language']);
    final cPages = col(['paginas', 'páginas', 'pages']);
    final cPub = col(['editora', 'publisher']);
    final cYear = col(['ano', 'year']);
    if (cTitle < 0) {
      setState(() {
        _busy = false;
        _report = 'Não achei a coluna “titulo”. Use o cabeçalho do arquivo exportado pelo app.';
      });
      return;
    }
    String? at(List<String> r, int c) => (c < 0 || c >= r.length || r[c].trim().isEmpty) ? null : r[c].trim();
    var added = 0, dup = 0, bad = 0;
    final known = store.snap.books.map((b) => b.isbn13).whereType<String>().toSet();
    for (final r in rows.skip(1)) {
      final title = at(r, cTitle);
      if (title == null) {
        bad++;
        continue;
      }
      String? isbn;
      final rawIsbn = at(r, cIsbn);
      if (rawIsbn != null) {
        final p = parseManual(rawIsbn);
        if (p is IsbnAccepted) {
          isbn = p.isbn.value;
        } else {
          bad++;
          continue;
        }
        if (known.contains(isbn)) {
          dup++;
          continue;
        }
        known.add(isbn);
      }
      await repo.insert(BookDraft(
        isbn13: isbn,
        title: title,
        authors: (at(r, cAuth) ?? '').split(RegExp(r'[;]')).map((e) => e.trim()).where((e) => e.isNotEmpty).toList(),
        languageCode: at(r, cLang)?.toLowerCase(),
        pageCount: int.tryParse(at(r, cPages) ?? ''),
        publisher: at(r, cPub),
        publishedYear: int.tryParse(at(r, cYear) ?? ''),
        status: MetadataStatus.manual,
        userEditedFields: const {'title', 'authors'},
      ));
      added++;
    }
    await store.reload();
    setState(() {
      _busy = false;
      _report = '$added livro(s) importado(s) • $dup já existiam (mesmo ISBN) • $bad linha(s) ignorada(s) (sem título ou ISBN inválido).';
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Importar')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          Card(
            child: Column(children: [
              ListTile(
                leading: const Icon(Icons.table_chart_outlined),
                title: const Text('Importar lista de livros (CSV)'),
                subtitle: const Text('Colunas: titulo, autores (separe por ;), isbn13, idioma, paginas, editora, ano. '
                    'Livros com ISBN já cadastrado são ignorados.'),
                onTap: _busy ? null : _csv,
              ),
              ListTile(
                leading: const Icon(Icons.restore),
                title: const Text('Restaurar backup (.json)'),
                subtitle: const Text('Em Perfil › Backup e restauração'),
                enabled: false,
              ),
            ]),
          ),
          if (_busy) const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
          if (_report != null) Padding(padding: const EdgeInsets.all(8), child: Text(_report!)),
        ]),
      );
}

