import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/undo.dart';
import '../../data/library_store.dart';
import '../../domain/snapshot.dart';
import '../books/book_detail_page.dart';
import '../books/page_sheet.dart';
import '../shelves/shelf_picker.dart';

/// O que fazer depois que o cadastro (ou a leitura do código) terminou.
enum AfterAdd {
  open,
  start,
  updatePage,
  changePlace,

  /// Ficar na tela de onde o cadastro foi chamado.
  stay,

  /// Cadastrar mais um, do mesmo jeito (quem chamou recomeça).
  another,
}

/// Resultado do cadastro: o livro novo, ou o que já estava na biblioteca.
final class AddOutcome {
  final int bookId;

  /// Falso quando o livro já existia.
  final bool added;
  final AfterAdd next;
  const AddOutcome(this.bookId, {this.added = true, this.next = AfterAdd.open});
}

/// Segue com a ação escolhida, a partir da tela que chamou o cadastro.
Future<void> followOutcome(BuildContext context, AddOutcome o) async {
  final store = context.read<LibraryStore>();
  await store.reload();
  if (!context.mounted) return;
  final nav = Navigator.of(context);
  void offerUndo() {
    if (!o.added) return;
    final messenger = ScaffoldMessenger.of(context);
    undoSnack(messenger, 'Livro adicionado.', () async {
      if (o.next == AfterAdd.open) nav.popUntil((r) => r.isFirst);
      await store.deleteBook(o.bookId);
    });
  }

  switch (o.next) {
    case AfterAdd.stay || AfterAdd.another:
      offerUndo();
    case AfterAdd.open:
      offerUndo();
      await nav.push(MaterialPageRoute<void>(builder: (_) => BookDetailPage(bookId: o.bookId)));
    case AfterAdd.start:
      await store.setStatus(o.bookId, BookStatus.reading);
      if (nav.mounted) await nav.push(MaterialPageRoute<void>(builder: (_) => BookDetailPage(bookId: o.bookId)));
    case AfterAdd.updatePage:
      await showPageSheet(context, o.bookId);
    case AfterAdd.changePlace:
      await editBookLocation(context, o.bookId);
  }
}

