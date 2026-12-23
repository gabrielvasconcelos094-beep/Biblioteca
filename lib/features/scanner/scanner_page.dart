import 'package:flutter/material.dart';
import 'package:isbn_core/isbn_core.dart';

import '../add_book/add_book_sheet.dart';
import '../diagnostics/diagnostic_log.dart';
import 'isbn_scanner.dart';

/// Leitor de ISBN para cadastrar: lê o código, mostra o livro e grava depois da
/// confirmação. Dá para emendar um livro no outro sem sair da câmera.
class ScannerPage extends StatefulWidget {
  /// Situação sugerida na folha de cadastro (lista de desejos, por exemplo).
  final AddAs addAs;
  const ScannerPage({super.key, this.addAs = AddAs.shelf});

  @override
  State<ScannerPage> createState() => _ScannerPageState();
}

class _ScannerPageState extends State<ScannerPage> {
  int _added = 0; // cadastrados em sequência nesta abertura do leitor

  Future<ScanReply> _onIsbn(Isbn13 isbn) async {
    var another = false;
    final outcome = await showAddBookSheet(context, isbn, addAs: widget.addAs, onAnother: (_) => another = true);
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

/// Só lê: devolve o ISBN do livro que está na mão, ou `null` se desistiu.
Future<Isbn13?> readIsbn(BuildContext context, {String? title, String? idle}) => Navigator.of(context).push<Isbn13>(
      MaterialPageRoute(
        builder: (ctx) => IsbnScanner(
          title: title ?? 'Lendo códigos de barras…',
          idle: idle ?? 'Aponte para o código de barras do livro',
          onIsbn: (isbn) async {
            Navigator.of(ctx).pop(isbn);
            return const ScanReply(ScanNext.stop);
          },
        ),
      ),
    );
