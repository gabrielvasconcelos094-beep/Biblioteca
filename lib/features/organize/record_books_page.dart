import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/cloth.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/undo.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart' show BookRow;
import '../../data/library_store.dart';
import '../../domain/record_answer.dart';
import '../books/book_detail_page.dart';
import 'ai_records_page.dart' show settleRecords, unsettleRecords;

/// Os livros a que falta alguma coisa, um a um: dar por conferido o que está certo assim
/// mesmo, para não voltar ao pedido, ou voltar atrás.
class RecordBooksPage extends StatefulWidget {
  final Set<RecordTopic> topics;
  final Set<int>? only;
  const RecordBooksPage({super.key, required this.topics, this.only});
  @override
  State<RecordBooksPage> createState() => _RecordBooksPageState();
}

class _RecordBooksPageState extends State<RecordBooksPage> {
  bool _settled = false;

  /// Marca (ou desmarca) estes livros em tudo o que ainda lhes falta.
  Future<void> _mark(List<BookRow> books, {required bool on}) async {
    final store = context.read<LibraryStore>(), messenger = ScaffoldMessenger.of(context);
    final before = await settleRecords(store, {
      for (final t in widget.topics) t: [for (final b in books) if (lacks(b, t)) b.id],
    }, on: on);
    undoSnack(messenger, '${plural(books.length, 'livro', 'livros')} ${on ? (books.length == 1 ? 'conferido' : 'conferidos') : 'de volta ao pedido'}.', () => unsettleRecords(store, before));
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final p = context.pal;
    final none = saidNone(s);
    final open = booksToOrganize(s, widget.topics, only: widget.only), settled = settledBooks(s, widget.topics, only: widget.only);
    final books = _settled ? settled : open;
    return Scaffold(
      appBar: ClothBar(title: const Text('O que falta em cada livro')),
      body: CustomScrollView(slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          sliver: SliverList.list(children: [
            Wrap(spacing: 8, children: [
              for (final (v, name, n) in [(false, 'Por completar', open.length), (true, 'Conferidos', settled.length)])
                ChoiceChip(label: CountLabel(name, n), selected: _settled == v, showCheckmark: false, onSelected: (_) => setState(() => _settled = v)),
            ]),
            const SizedBox(height: 6),
            Text(
                _settled
                    ? 'Estes não vão ao pedido, mesmo com algo em branco.'
                    : 'O livro não faz parte de série, ou o que falta não existe? Toque em “Está certo” e ele não volta ao pedido.',
                style: TextStyle(color: p.muted, height: 1.35)),
            if (books.length > 1)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4)),
                  onPressed: () => _mark(books, on: !_settled),
                  child: Text(_settled ? 'Devolver todos ao pedido' : 'Todos estão certos assim'),
                ),
              ),
          ]),
        ),
        if (books.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: EmptyState(icon: Icons.fact_check_outlined, text: _settled ? 'Nenhum livro foi dado por conferido.' : 'Nada por completar aqui.'),
          ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, bottomGap(context, 24)),
          sliver: SliverList.builder(
            itemCount: books.length,
            itemBuilder: (_, i) {
              final b = books[i];
              final gaps = gapsOf(b, widget.topics, none: _settled ? const {} : none);
              return Container(
                key: ValueKey(b.id),
                decoration: BoxDecoration(border: Border(top: BorderSide(color: p.hairline))),
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(children: [
                  Expanded(
                    child: InkWell(
                      onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => BookDetailPage(bookId: b.id))),
                      child: Row(children: [
                        CoverImage(b, width: 42, radius: 4),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(b.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.text, fontWeight: FontWeight.w600, height: 1.25)),
                            Text(toSentence(joinWords([for (final t in gaps) t.label.toLowerCase()])), style: TextStyle(color: p.muted, fontSize: 13, height: 1.3)),
                          ]),
                        ),
                      ]),
                    ),
                  ),
                  const SizedBox(width: 8),
                  TextButton(onPressed: () => _mark([b], on: !_settled), child: Text(_settled ? 'Pedir de novo' : 'Está certo')),
                ]),
              );
            },
          ),
        ),
      ]),
    );
  }
}
