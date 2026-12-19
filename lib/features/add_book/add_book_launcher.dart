import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/library_store.dart';
import '../../domain/snapshot.dart';
import '../books/book_detail_page.dart';
import '../books/book_edit_page.dart';
import '../scanner/scanner_page.dart';
import 'add_book_sheet.dart';
import 'book_search_page.dart';
import 'manual_isbn_dialog.dart';

/// Menu "Adicionar livro": busca por título/autor, leitor de código de barras,
/// ISBN digitado e cadastro manual.
Future<void> showAddBookMenu(BuildContext context, {bool wishlist = false}) {
  return showModalBottomSheet<void>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const SizedBox(height: 12),
        Text(wishlist ? 'Adicionar à lista de desejos' : 'Adicionar um livro',
            style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        ListTile(
          leading: Icon(Icons.travel_explore, color: ctx.pal.primary),
          title: const Text('Buscar por título ou autor'),
          subtitle: const Text('Sem código: procure pelo nome do livro'),
          onTap: () {
            Navigator.pop(ctx);
            searchAndAdd(context, wishlist: wishlist);
          },
        ),
        ListTile(
          leading: Icon(Icons.qr_code_scanner, color: ctx.pal.primary),
          title: const Text('Ler código de barras (ISBN)'),
          subtitle: const Text('Aponte a câmera para o código do livro'),
          onTap: () {
            Navigator.pop(ctx);
            scanAndAdd(context, wishlist: wishlist);
          },
        ),
        ListTile(
          leading: Icon(Icons.keyboard, color: ctx.pal.primary),
          title: const Text('Digitar o ISBN'),
          onTap: () {
            Navigator.pop(ctx);
            typeIsbnAndAdd(context, wishlist: wishlist);
          },
        ),
        ListTile(
          leading: Icon(Icons.edit_outlined, color: ctx.pal.primary),
          title: const Text('Cadastrar manualmente'),
          subtitle: const Text('Livro sem ISBN ou sem dados na internet'),
          onTap: () {
            Navigator.pop(ctx);
            Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => BookEditPage(startAsWishlist: wishlist)));
          },
        ),
        const SizedBox(height: 8),
      ]),
    ),
  );
}

Future<void> scanAndAdd(BuildContext context, {bool wishlist = false}) async {
  final id = await Navigator.of(context)
      .push<int?>(MaterialPageRoute(builder: (_) => const ScannerPage()));
  if (id != null && context.mounted) await _afterAdded(context, id, wishlist);
}

Future<void> searchAndAdd(BuildContext context, {bool wishlist = false}) async {
  final id = await searchAndAddBook(context);
  if (id != null && context.mounted) await _afterAdded(context, id, wishlist);
}

Future<void> typeIsbnAndAdd(BuildContext context, {bool wishlist = false}) async {
  final isbn = await showManualIsbnDialog(context);
  if (isbn == null || !context.mounted) return;
  final id = await showAddBookSheet(context, isbn);
  if (id != null && context.mounted) await _afterAdded(context, id, wishlist);
}

Future<void> _afterAdded(BuildContext context, int id, bool wishlist) async {
  if (wishlist) {
    await context.read<LibraryStore>().setStatus(id, BookStatus.wishlist);
  }
  if (!context.mounted) return;
  toast(context, 'Livro adicionado.');
  await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => BookDetailPage(bookId: id)));
}
