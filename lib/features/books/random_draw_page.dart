import 'dart:math';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/book_repository.dart';
import '../../data/library_store.dart';
import '../../domain/snapshot.dart';
import 'book_detail_page.dart';

/// Sorteia o próximo livro entre os não iniciados (e os da lista de desejos que você já tem? não: só não iniciados).
class RandomDrawPage extends StatefulWidget {
  const RandomDrawPage({super.key});
  @override
  State<RandomDrawPage> createState() => _RandomDrawPageState();
}

class _RandomDrawPageState extends State<RandomDrawPage> {
  BookRow? _pick;
  final _rnd = Random();

  void _draw(List<BookRow> pool) {
    if (pool.isEmpty) return;
    var b = pool[_rnd.nextInt(pool.length)];
    if (pool.length > 1) {
      while (b.id == _pick?.id) {
        b = pool[_rnd.nextInt(pool.length)];
      }
    }
    setState(() => _pick = b);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final pool = store.snap.withStatus(BookStatus.notStarted);
    final b = _pick;
    return Scaffold(
      appBar: AppBar(title: const Text('Sortear o próximo livro')),
      body: pool.isEmpty
          ? const EmptyState(icon: Icons.casino_outlined, text: 'Nenhum livro “não iniciado” para sortear.')
          : Padding(
              padding: const EdgeInsets.all(24),
              child: Column(children: [
                Text('${pool.length} livro(s) esperando na fila', style: TextStyle(color: Theme.of(context).hintColor)),
                const Spacer(),
                if (b == null)
                  const Icon(Icons.casino, size: 96)
                else ...[
                  CoverImage(b, width: 150, radius: 14),
                  const SizedBox(height: 14),
                  Text(b.title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                  Text(BookRepository.decodeList(b.authors).join(', ')),
                ],
                const Spacer(),
                FilledButton.icon(
                  onPressed: () => _draw(pool),
                  icon: const Icon(Icons.casino),
                  label: Text(b == null ? 'Sortear' : 'Sortear de novo'),
                ),
                if (b != null) ...[
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () async {
                      await store.setStatus(b.id, BookStatus.reading);
                      if (!context.mounted) return;
                      Navigator.pushReplacement(context, MaterialPageRoute<void>(builder: (_) => BookDetailPage(bookId: b.id)));
                    },
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('Começar a ler este'),
                  ),
                ],
              ]),
            ),
    );
  }
}
