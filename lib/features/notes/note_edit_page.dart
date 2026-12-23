import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../books/book_list_page.dart';

class NoteEditPage extends StatefulWidget {
  final int? bookId;
  final NoteRow? note;

  /// Página sugerida numa nota nova (onde a leitura está).
  final int? page;
  const NoteEditPage({super.key, this.bookId, this.note, this.page});
  @override
  State<NoteEditPage> createState() => _NoteEditPageState();
}

class _NoteEditPageState extends State<NoteEditPage> {
  late final TextEditingController _body;
  late final TextEditingController _page;
  late String _kind;
  int? _bookId;

  @override
  void initState() {
    super.initState();
    _body = TextEditingController(text: widget.note?.body ?? '');
    _page = TextEditingController(text: widget.note?.page?.toString() ?? ((widget.page ?? 0) > 0 ? '${widget.page}' : ''));
    _kind = widget.note?.kind ?? 'quote';
    _bookId = widget.note?.bookId ?? widget.bookId;
  }

  @override
  void dispose() {
    _body.dispose();
    _page.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final text = _body.text.trim();
    if (text.isEmpty || _bookId == null) {
      toast(context, _bookId == null ? 'Escolha o livro da nota.' : 'Escreva a nota.');
      return;
    }
    final store = context.read<LibraryStore>();
    final page = int.tryParse(_page.text.trim());
    if (widget.note == null) {
      await store.addNote(_bookId!, text, kind: _kind, page: page);
    } else {
      await store.updateNote(widget.note!.id, body: text, kind: _kind, page: page);
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final book = _bookId == null ? null : s.book(_bookId!);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.note == null ? 'Nova nota' : 'Editar nota'),
        actions: [
          if (widget.note != null)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                if (await confirmDialog(context, 'Excluir nota?', 'Isso não pode ser desfeito.', ok: 'Excluir')) {
                  if (!context.mounted) return;
                  await context.read<LibraryStore>().deleteNote(widget.note!.id);
                  if (context.mounted) Navigator.pop(context);
                }
              },
            ),
          TextButton(onPressed: _save, child: Text('Salvar', style: TextStyle(color: Theme.of(context).appBarTheme.foregroundColor))),
        ],
      ),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Card(
          child: ListTile(
            leading: book == null ? const Icon(Icons.book_outlined) : CoverImage(book, width: 32),
            title: Text(book?.title ?? 'Escolher livro'),
            trailing: widget.note == null ? const Icon(Icons.expand_more) : null,
            onTap: widget.note != null
                ? null
                : () async {
                    final b = await pickBook(context);
                    if (b != null) setState(() => _bookId = b.id);
                  },
          ),
        ),
        const SizedBox(height: 12),
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'quote', icon: Icon(Icons.format_quote), label: Text('Trecho')),
            ButtonSegment(value: 'thought', icon: Icon(Icons.lightbulb_outline), label: Text('Reflexão')),
          ],
          selected: {_kind},
          onSelectionChanged: (v) => setState(() => _kind = v.first),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _body,
          minLines: 6,
          maxLines: 14,
          autofocus: widget.note == null,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(hintText: _kind == 'quote' ? 'Copie aqui o trecho que quer lembrar' : 'O que isso fez você pensar?'),
        ),
        const SizedBox(height: 12),
        TextField(controller: _page, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Página (opcional)')),
      ]),
    );
  }
}
