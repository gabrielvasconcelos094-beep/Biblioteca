import 'dart:math';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/prefs.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../books/book_list_page.dart';
import 'note_edit_page.dart';

/// Aba "Memorizar": trechos e reflexões de todos os livros.
class MemorizePage extends StatefulWidget {
  const MemorizePage({super.key});
  @override
  State<MemorizePage> createState() => _MemorizePageState();
}

class _MemorizePageState extends State<MemorizePage> {
  final _q = TextEditingController();
  bool _likedOnly = false;
  bool _search = false;

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final fmt = Fmt.of(store);
    final q = fold(_q.text.trim());
    final notes = s.notes.where((n) {
      if (_likedOnly && !n.liked) return false;
      if (q.isEmpty) return true;
      return fold('${n.body} ${s.book(n.bookId)?.title ?? ''}').contains(q);
    }).toList();
    return Column(children: [
      CurvedHeader(
        title: 'Memorizar',
        subtitle: s.notes.isEmpty ? 'Guarde o que quer lembrar' : '${s.notes.length} nota(s) escrita(s)',
        actions: [
          IconButton(
            tooltip: 'Nota aleatória',
            color: Colors.white,
            disabledColor: Colors.white38,
            icon: const Icon(Icons.shuffle),
            onPressed: s.notes.isEmpty
                ? null
                : () {
                    final n = s.notes[Random().nextInt(s.notes.length)];
                    _showRandom(context, n);
                  },
          ),
          IconButton(
            tooltip: _likedOnly ? 'Mostrar todas' : 'Só as curtidas',
            icon: Icon(_likedOnly ? Icons.favorite : Icons.favorite_border),
            onPressed: () => setState(() => _likedOnly = !_likedOnly),
          ),
          IconButton(tooltip: 'Buscar', icon: const Icon(Icons.search), onPressed: () => setState(() => _search = !_search)),
        ],
      ),
      if (_search)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: TextField(
            controller: _q,
            autofocus: true,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(hintText: 'Buscar nas notas', prefixIcon: Icon(Icons.search)),
          ),
        ),
      Expanded(
        child: notes.isEmpty
            ? EmptyState(
                icon: Icons.edit_note,
                text: s.books.isEmpty
                    ? 'Depois de ler, anote o que quiser lembrar.\nPrimeiro, cadastre um livro.'
                    : (_likedOnly || q.isNotEmpty ? 'Nenhuma nota encontrada.' : 'Nenhuma nota ainda. Escreva a primeira!'),
                action: s.books.isEmpty
                    ? null
                    : FilledButton.icon(
                        onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const NoteEditPage())),
                        icon: const Icon(Icons.add),
                        label: const Text('Nova nota'),
                      ),
              )
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
                itemCount: notes.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (_, i) {
                  final n = notes[i];
                  final b = s.book(n.bookId);
                  return Card(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => NoteEditPage(note: n))),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(n.body, style: TextStyle(fontSize: 15, fontStyle: n.kind == 'quote' ? FontStyle.italic : FontStyle.normal)),
                          const SizedBox(height: 10),
                          Row(children: [
                            Expanded(
                              child: Text(
                                '${b?.title ?? ''}${n.page == null ? '' : ' • pág. ${n.page}'} • ${fmt.date(n.createdAt)}',
                                style: TextStyle(fontSize: 12, color: context.pal.muted),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: Icon(n.liked ? Icons.favorite : Icons.favorite_border, color: n.liked ? Colors.redAccent : null),
                              onPressed: () => store.toggleLike(n.id, !n.liked),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.share, size: 20),
                              onPressed: () => SharePlus.instance.share(ShareParams(text: '“${n.body}”\n— ${b?.title ?? ''}')),
                            ),
                          ]),
                        ]),
                      ),
                    ),
                  );
                },
              ),
      ),
    ]);
  }

  void _showRandom(BuildContext context, NoteRow n) {
    final s = context.read<LibraryStore>().snap;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Para lembrar'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('“${n.body}”', style: const TextStyle(fontSize: 16, fontStyle: FontStyle.italic)),
          const SizedBox(height: 10),
          Text('— ${s.book(n.bookId)?.title ?? ''}', style: TextStyle(color: context.pal.muted)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Fechar')),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              final all = s.notes;
              _showRandom(context, all[Random().nextInt(all.length)]);
            },
            child: const Text('Outra'),
          ),
        ],
      ),
    );
  }
}
