import 'package:flutter/material.dart';
import 'package:isbn_core/isbn_core.dart';
import 'package:provider/provider.dart';

import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/shelf_label.dart';
import '../add_book/add_book_sheet.dart';
import '../diagnostics/diagnostic_log.dart';
import 'isbn_scanner.dart';

/// Leitor de ISBN para cadastrar: lê o código, mostra o livro e grava depois da
/// confirmação. Dá para emendar um livro no outro sem sair da câmera.
class ScannerPage extends StatefulWidget {
  /// Situação sugerida na folha de cadastro (lista de desejos, por exemplo).
  final AddAs addAs;

  /// O livro é para outra tarefa (a lista da meta, uma série): lê um e volta.
  final bool passing;
  const ScannerPage({super.key, this.addAs = AddAs.shelf, this.passing = false});

  @override
  State<ScannerPage> createState() => _ScannerPageState();
}

class _ScannerPageState extends State<ScannerPage> {
  int _added = 0; // cadastrados em sequência nesta abertura do leitor

  Future<ScanReply> _onIsbn(Isbn13 isbn) async {
    var another = false;
    final outcome = await showAddBookSheet(context, isbn, addAs: widget.addAs, onAnother: widget.passing ? null : (_) => another = true, passing: widget.passing);
    DiagnosticLog.instance.add('sheet_closed', {'isbn': isbn.value, 'saved': outcome != null || another});
    if (!mounted) return const ScanReply(ScanNext.stop);
    if (outcome != null) {
      Navigator.of(context).pop(outcome);
      return const ScanReply(ScanNext.stop);
    }
    if (!another) return const ScanReply(ScanNext.again);
    _added++;
    return ScanReply(ScanNext.again,
        _added == 1 ? 'Livro adicionado. Aponte para o próximo.' : '$_added livros adicionados. Aponte para o próximo.');
  }

  @override
  Widget build(BuildContext context) => IsbnScanner(onIsbn: _onIsbn);
}

/// O que está na frente da câmera: um livro ou a etiqueta de uma prateleira.
typedef ScannedThing = ({Isbn13? isbn, ShelfRow? shelf});

/// Lê um livro ou uma etiqueta de prateleira e volta. `null` = desistiu.
Future<ScannedThing?> readBookOrShelf(BuildContext context, {required String title, required String idle}) =>
    Navigator.of(context).push<ScannedThing>(MaterialPageRoute(builder: (_) => _ReadOnce(title: title, idle: idle)));

/// Lê a etiqueta de uma prateleira. `null` = desistiu.
Future<ShelfRow?> readShelfLabel(BuildContext context) async {
  final r = await Navigator.of(context).push<ScannedThing>(MaterialPageRoute(
      builder: (_) => const _ReadOnce(title: 'Etiqueta da prateleira', idle: 'Aponte para a etiqueta colada na prateleira', books: false)));
  return r?.shelf;
}

class _ReadOnce extends StatelessWidget {
  final String title, idle;
  final bool books;
  const _ReadOnce({required this.title, required this.idle, this.books = true});

  @override
  Widget build(BuildContext context) => IsbnScanner(
        title: title,
        idle: idle,
        hint: books ? null : 'Não consegui ler. Ligue a lanterna e aproxime a câmera da etiqueta.',
        tray: books ? null : const SizedBox(height: 28),
        onIsbn: (isbn) async {
          if (!books) return const ScanReply(ScanNext.again, 'Este é o código de um livro. Aponte para a etiqueta da prateleira.');
          Navigator.of(context).pop<ScannedThing>((isbn: isbn, shelf: null));
          return const ScanReply(ScanNext.stop);
        },
        onShelf: (code) async {
          final sh = shelfByCode(context.read<LibraryStore>().snap, code);
          if (sh == null) return ScanReply(ScanNext.again, unknownShelf(code));
          Navigator.of(context).pop<ScannedThing>((isbn: null, shelf: sh));
          return const ScanReply(ScanNext.stop);
        },
      );
}

String unknownShelf(String code) => 'Nenhuma prateleira tem o código $code. Se ele mudou, imprima a etiqueta de novo.';
