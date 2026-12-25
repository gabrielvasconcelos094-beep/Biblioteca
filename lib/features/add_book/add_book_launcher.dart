import 'package:flutter/material.dart';
import 'package:isbn_core/isbn_core.dart';
import 'package:provider/provider.dart';

import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/library_store.dart';
import '../books/book_edit_page.dart';
import '../scanner/scanner_page.dart';
import '../scanner/shelf_scan.dart';
import '../scanner/shelf_scan_page.dart';
import 'add_book_sheet.dart';
import 'book_search_page.dart';
import 'manual_isbn_dialog.dart';

/// Menu "Adicionar livro": busca por título/autor, leitor de código de barras,
/// ISBN digitado e cadastro manual.
Future<void> showAddBookMenu(BuildContext context, {bool wishlist = false}) {
  return showSheet<void>(
    context: context,
    builder: (ctx) => SafeArea(
      child: ListView(shrinkWrap: true, children: [
        const SizedBox(height: 16),
        Text(wishlist ? 'Adicionar um livro que quero ler' : 'Adicionar um livro',
            textAlign: TextAlign.center,
            style: ctx.display(TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: ctx.pal.text))),
        const SizedBox(height: 4),
        ListTile(
          leading: Icon(Icons.travel_explore),
          title: const Text('Buscar por título ou autor'),
          subtitle: const Text('Sem código: procure pelo nome do livro'),
          onTap: () {
            Navigator.pop(ctx);
            searchAndAdd(context, wishlist: wishlist);
          },
        ),
        ListTile(
          leading: Icon(Icons.qr_code_scanner),
          title: const Text('Ler código de barras (ISBN)'),
          subtitle: const Text('Aponte a câmera para o código do livro'),
          onTap: () {
            Navigator.pop(ctx);
            scanAndAdd(context, wishlist: wishlist);
          },
        ),
        if (!wishlist)
          ListTile(
            leading: Icon(Icons.shelves),
            title: const Text('Ler uma prateleira inteira'),
            subtitle: Text(switch (ShelfScan.pendingIn(ctx.read<LibraryStore>(), null)) {
              0 => 'Um código atrás do outro, na ordem da estante',
              final n => 'Continuar: ${plural(n, 'livro lido', 'livros lidos')} por guardar',
            }),
            onTap: () {
              Navigator.pop(ctx);
              scanShelf(context);
            },
          ),
        ListTile(
          leading: Icon(Icons.keyboard),
          title: const Text('Digitar o ISBN'),
          subtitle: const Text('Ou fotografar o número, em livro sem código de barras'),
          onTap: () {
            Navigator.pop(ctx);
            typeIsbnAndAdd(context, wishlist: wishlist);
          },
        ),
        ListTile(
          leading: Icon(Icons.edit_outlined),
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

/// O nome da rota do leitor: um atalho não abre outro por cima.
const kScanRoute = 'scan';

Future<void> scanAndAdd(BuildContext context, {bool wishlist = false}) async {
  final r = await Navigator.of(context).push<AddOutcome>(MaterialPageRoute(
      settings: const RouteSettings(name: kScanRoute), builder: (_) => ScannerPage(addAs: wishlist ? AddAs.wishlist : AddAs.none)));
  if (r != null && context.mounted) await followOutcome(context, r);
}

Future<void> searchAndAdd(BuildContext context, {bool wishlist = false}) async {
  final r = await searchAndAddBook(context, addAs: wishlist ? AddAs.wishlist : AddAs.none);
  if (r == null || !context.mounted) return;
  await followOutcome(context, r);
  if (r.next == AfterAdd.another && context.mounted) await searchAndAdd(context, wishlist: wishlist);
}

Future<void> typeIsbnAndAdd(BuildContext context, {bool wishlist = false}) async {
  final isbn = await showManualIsbnDialog(context, photo: true);
  if (isbn != null && context.mounted) await addIsbn(context, isbn, wishlist: wishlist);
}

/// Cadastra um ISBN já conhecido (lido ou digitado).
Future<void> addIsbn(BuildContext context, Isbn13 isbn, {bool wishlist = false}) async {
  final r = await showAddBookSheet(context, isbn, addAs: wishlist ? AddAs.wishlist : AddAs.none);
  if (r == null || !context.mounted) return;
  await followOutcome(context, r);
  if (r.next == AfterAdd.another && context.mounted) await typeIsbnAndAdd(context, wishlist: wishlist);
}
