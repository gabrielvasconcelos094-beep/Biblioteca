import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/undo.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/possession.dart';

/// Onde o livro está com a pessoa: no papel, na tela, nos dois ou em nenhum. Um
/// toque muda, qualquer que seja a situação de leitura.
class PossessionChips extends StatelessWidget {
  final BookRow book;
  const PossessionChips(this.book, {super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.read<LibraryStore>();
    final messenger = ScaffoldMessenger.of(context);
    final b = book;
    Future<void> own(String said, {bool? print, Value<String?> digital = const Value.absent()}) async =>
        undoSnack(messenger, said, await store.setPossession([b.id], print: print, digital: digital));
    final borrowed = isBorrowed(b);
    return Wrap(spacing: 8, runSpacing: 2, children: [
      FilterChip(
        label: Text(borrowed ? possessionText(b).split(' e ').first : 'Na estante'),
        tooltip: borrowed ? 'Toque se o livro agora é seu' : 'Tenho o livro impresso',
        selected: b.acquisition != 'none',
        onSelected: (_) => hasPrint(b)
            ? own('Saiu do acervo físico.', print: false)
            : own(borrowed ? 'Agora é seu, no acervo físico.' : 'No seu acervo físico.', print: true),
      ),
      FilterChip(
        label: Text(b.digital == null ? 'Kindle' : digitalLabel(b.digital!)),
        tooltip: 'Tenho o livro digital',
        selected: hasDigital(b),
        onSelected: (_) => hasDigital(b)
            ? own('Saiu do acervo digital.', digital: const Value(null))
            : own('No seu acervo digital, no Kindle.', digital: const Value('kindle')),
      ),
    ]);
  }
}
