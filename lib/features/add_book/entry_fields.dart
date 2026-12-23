import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/prefs.dart';
import '../../core/theme.dart';
import '../../data/library_store.dart';
import '../../domain/days.dart';
import '../../domain/snapshot.dart';
import '../shelves/location_fields.dart';

/// Situação com que o livro entra na biblioteca.
enum AddAs { shelf, wishlist, reading, done }

/// Como um livro novo entra: situação, página, dia do término e lugar.
class EntryChoice {
  AddAs as;

  /// Em leitura: a página em que já está.
  int page = 0;

  /// Já lido: o dia em que terminou (nulo = não lembra).
  DateTime? finishedAt;
  LocationChoice location = const LocationChoice(null);
  EntryChoice(this.as);

  Future<void> apply(LibraryStore store, int id) async {
    switch (as) {
      case AddAs.shelf:
        break;
      case AddAs.wishlist:
        await store.setStatus(id, BookStatus.wishlist);
      case AddAs.reading:
        await store.setStatus(id, BookStatus.reading);
        // Páginas lidas antes de o livro entrar no app: progresso, não "hoje".
        if (page > 0) await store.setCurrentPage(id, page, undated: true);
      case AddAs.done:
        await store.addPastRead(id, finishedAt: finishedAt);
    }
    if (as != AddAs.wishlist && location.shelfId != null) {
      await store.assignLocation(id, location.shelfId!, position: location.position);
      await store.setLastShelfId(location.shelfId!);
    }
  }
}

/// Os campos de [EntryChoice], para o fim de qualquer cadastro.
class EntryFields extends StatefulWidget {
  final EntryChoice choice;

  /// Chamado quando a situação muda.
  final VoidCallback? onChanged;
  const EntryFields({super.key, required this.choice, this.onChanged});
  @override
  State<EntryFields> createState() => _EntryFieldsState();
}

class _EntryFieldsState extends State<EntryFields> {
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final c = widget.choice;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Como este livro entra?', style: TextStyle(color: p.muted, fontSize: 13)),
      const SizedBox(height: 4),
      Wrap(spacing: 8, runSpacing: 2, children: [
        for (final (v, label) in const [
          (AddAs.shelf, 'Na estante'),
          (AddAs.reading, 'Estou lendo'),
          (AddAs.done, 'Já li'),
          (AddAs.wishlist, 'Quero ler'),
        ])
          ChoiceChip(
            label: Text(label),
            selected: c.as == v,
            onSelected: (_) {
              setState(() => c.as = v);
              widget.onChanged?.call();
            },
          ),
      ]),
      if (c.as == AddAs.reading)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: TextFormField(
            initialValue: c.page == 0 ? '' : '${c.page}',
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            onChanged: (v) => c.page = int.tryParse(v) ?? 0,
            decoration: const InputDecoration(labelText: 'Já está em que página?', helperText: 'Vazio se vai começar agora'),
          ),
        ),
      if (c.as == AddAs.done) _finish(),
      if (c.as != AddAs.wishlist) ...[
        const SizedBox(height: 12),
        LocationFields(initialShelf: c.location.shelfId, initialPosition: c.location.position, onChanged: (x) => c.location = x),
      ],
    ]);
  }

  Widget _finish() {
    final c = widget.choice;
    final fmt = Fmt.of(context.read<LibraryStore>());
    final now = DateTime.now();
    final at = c.finishedAt;
    final today = at != null && daysBetween(at, now) == 0;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Wrap(spacing: 8, runSpacing: 2, crossAxisAlignment: WrapCrossAlignment.center, children: [
        Text('Terminou:', style: TextStyle(color: context.pal.muted, fontSize: 13)),
        ChoiceChip(label: const Text('Não lembro'), selected: at == null, onSelected: (_) => setState(() => c.finishedAt = null)),
        ChoiceChip(label: const Text('Hoje'), selected: today, onSelected: (_) => setState(() => c.finishedAt = now)),
        ChoiceChip(
          label: Text(at != null && !today ? fmt.date(at) : 'Em outro dia'),
          selected: at != null && !today,
          onSelected: (_) async {
            final d = await showDatePicker(
                context: context, initialDate: at ?? now, firstDate: DateTime(1920), lastDate: now, helpText: 'Data de término');
            if (d != null && mounted) setState(() => c.finishedAt = d.add(const Duration(hours: 12)));
          },
        ),
      ]),
    );
  }
}
