import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/languages.dart';
import '../../core/theme.dart';
import '../../data/app_database.dart';
import '../../data/book_repository.dart';
import '../../data/cover_store.dart';
import '../add_book/add_book_flow.dart';
import '../add_book/add_book_sheet.dart';
import '../add_book/manual_isbn_dialog.dart';
import '../diagnostics/diagnostics_page.dart';
import '../scanner/scanner_page.dart';

/// Biblioteca mínima da PoC: prova que o cadastro por ISBN persiste.
/// (A navegação e telas completas do Bookmory vêm nas etapas seguintes.)
class LibraryPage extends StatefulWidget {
  const LibraryPage({super.key});
  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> {
  int _taps = 0;
  Timer? _tapReset;

  void _titleTap() {
    _tapReset?.cancel();
    _tapReset = Timer(const Duration(seconds: 2), () => _taps = 0);
    if (++_taps >= 5) {
      _taps = 0;
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const DiagnosticsPage()));
    }
  }

  Future<void> _addByCamera() async {
    final saved = await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => const ScannerPage()));
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Livro adicionado.')));
    }
  }

  Future<void> _addByIsbn() async {
    final isbn = await showManualIsbnDialog(context);
    if (isbn == null || !mounted) return;
    final saved = await showAddBookSheet(context, isbn);
    if (saved && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Livro adicionado.')));
    }
  }

  void _menu() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: BibliotecaColors.background,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(height: 12),
          Text('Adicionar um livro', style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          ListTile(
            leading: const Icon(Icons.qr_code_scanner, color: BibliotecaColors.primary),
            title: const Text('Por código de barras'),
            onTap: () {
              Navigator.pop(ctx);
              _addByCamera();
            },
          ),
          ListTile(
            leading: const Icon(Icons.keyboard, color: BibliotecaColors.primary),
            title: const Text('Digitando o ISBN'),
            onTap: () {
              Navigator.pop(ctx);
              _addByIsbn();
            },
          ),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.read<BookRepository>();
    final covers = context.read<CoverStore>();
    return Scaffold(
      body: Column(children: [
        _Header(onTitleTap: _titleTap),
        StreamBuilder<int>(
          stream: repo.watchPendingCount(),
          builder: (_, snap) {
            final n = snap.data ?? 0;
            if (n == 0) return const SizedBox.shrink();
            return _PendingBanner(count: n);
          },
        ),
        Expanded(
          child: StreamBuilder<List<BookRow>>(
            stream: repo.watchAll(),
            builder: (_, snap) {
              final books = snap.data ?? const [];
              if (books.isEmpty) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(32),
                    child: Text('Sua biblioteca está vazia.\nToque em “Adicionar livro” para ler um código de barras.',
                        textAlign: TextAlign.center),
                  ),
                );
              }
              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                itemCount: books.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (_, i) => _BookTile(book: books[i], covers: covers),
              );
            },
          ),
        ),
      ]),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _menu,
        backgroundColor: BibliotecaColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Adicionar livro'),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final VoidCallback onTitleTap;
  const _Header({required this.onTitleTap});
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: EdgeInsets.fromLTRB(22, MediaQuery.of(context).padding.top + 18, 22, 26),
        decoration: const BoxDecoration(
          color: BibliotecaColors.primary,
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
        ),
        child: GestureDetector(
          onTap: onTitleTap,
          behavior: HitTestBehavior.opaque,
          child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Biblioteca',
                style: TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w800)),
            SizedBox(height: 4),
            Text('Meus livros', style: TextStyle(color: Colors.white70, fontSize: 15)),
          ]),
        ),
      );
}

class _PendingBanner extends StatefulWidget {
  final int count;
  const _PendingBanner({required this.count});
  @override
  State<_PendingBanner> createState() => _PendingBannerState();
}

class _PendingBannerState extends State<_PendingBanner> {
  bool _busy = false;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: Card(
          color: BibliotecaColors.secondary.withValues(alpha: .35),
          child: ListTile(
            leading: const Icon(Icons.cloud_sync, color: BibliotecaColors.primaryDark),
            title: Text(widget.count == 1
                ? '1 livro com dados pendentes'
                : '${widget.count} livros com dados pendentes'),
            subtitle: const Text('Foram salvos só com o ISBN.'),
            trailing: _busy
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : TextButton(
                    onPressed: () async {
                      final flow = context.read<AddBookFlow>();
                      final messenger = ScaffoldMessenger.of(context);
                      setState(() => _busy = true);
                      final n = await flow.completePending(force: true);
                      if (!mounted) return;
                      setState(() => _busy = false);
                      messenger.showSnackBar(SnackBar(
                          content: Text(n > 0
                              ? '$n livro(s) completado(s).'
                              : 'Ainda sem resposta dos serviços — tente de novo mais tarde.')));
                    },
                    child: const Text('Completar'),
                  ),
          ),
        ),
      );
}

class _BookTile extends StatelessWidget {
  final BookRow book;
  final CoverStore covers;
  const _BookTile({required this.book, required this.covers});
  @override
  Widget build(BuildContext context) {
    final authors = BookRepository.decodeList(book.authors);
    final pending = book.metadataStatus == MetadataStatus.pending.name;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              width: 56,
              height: 82,
              child: book.coverFile == null
                  ? const ColoredBox(
                      color: BibliotecaColors.primaryLight,
                      child: Icon(Icons.menu_book, color: Colors.white70))
                  : Image.file(covers.resolve(book.coverFile!), fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const ColoredBox(
                          color: BibliotecaColors.primaryLight,
                          child: Icon(Icons.broken_image, color: Colors.white70))),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(book.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              if (authors.isNotEmpty)
                Text(authors.join(', '), maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.black54)),
              const SizedBox(height: 6),
              Wrap(spacing: 6, runSpacing: 4, children: [
                _Chip(languageLabel(book.languageCode)),
                if (book.isbn13 != null) _Chip(book.isbn13!),
                if (pending) const _Chip('dados pendentes', warn: true),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final String text;
  final bool warn;
  const _Chip(this.text, {this.warn = false});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: warn ? BibliotecaColors.secondary.withValues(alpha: .5) : BibliotecaColors.background,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(text, style: const TextStyle(fontSize: 11)),
      );
}
