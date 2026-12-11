import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/snapshot.dart';

/// Escolha de prateleira + posição (opcional). Usado no cadastro e na edição.
class LocationChoice {
  final int? shelfId;
  final int? position; // null = ao final da prateleira
  const LocationChoice(this.shelfId, [this.position]);
}

/// Rótulo "Sala (LF) · prateleira B2".
String shelfLabel(Snapshot s, ShelfRow sh) {
  final bc = s.bookcase(sh.bookcaseId);
  return '${bc?.name ?? '?'} (${bc?.code ?? '?'}) · prateleira ${sh.label}';
}

class LocationFields extends StatefulWidget {
  final int? initialShelf;
  final int? initialPosition;
  final ValueChanged<LocationChoice> onChanged;
  const LocationFields({super.key, this.initialShelf, this.initialPosition, required this.onChanged});
  @override
  State<LocationFields> createState() => _LocationFieldsState();
}

class _LocationFieldsState extends State<LocationFields> {
  int? _shelf;
  final _pos = TextEditingController();

  @override
  void initState() {
    super.initState();
    _shelf = widget.initialShelf;
    if (widget.initialPosition != null) _pos.text = '${widget.initialPosition}';
  }

  @override
  void dispose() {
    _pos.dispose();
    super.dispose();
  }

  void _emit() => widget.onChanged(LocationChoice(_shelf, int.tryParse(_pos.text.trim())));

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    if (s.shelves.isEmpty) {
      return Text('Nenhuma prateleira cadastrada. Crie uma em Início › Estantes e prateleiras.',
          style: TextStyle(color: context.pal.muted));
    }
    final ids = s.shelves.map((e) => e.id).toSet();
    final value = ids.contains(_shelf) ? _shelf : null;
    return Column(children: [
      DropdownButtonFormField<int?>(
        initialValue: value,
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'Onde guardar'),
        items: [
          const DropdownMenuItem(value: null, child: Text('Não definir agora')),
          for (final sh in s.shelves) DropdownMenuItem(value: sh.id, child: Text(shelfLabel(s, sh), overflow: TextOverflow.ellipsis)),
        ],
        onChanged: (v) {
          setState(() => _shelf = v);
          _emit();
        },
      ),
      if (value != null) ...[
        const SizedBox(height: 10),
        TextField(
          controller: _pos,
          keyboardType: TextInputType.number,
          onChanged: (_) => _emit(),
          decoration: InputDecoration(
            labelText: 'Posição na prateleira (vazio = no fim)',
            helperText: 'Hoje há ${s.locations.where((l) => l.shelfId == value).length} livro(s) nela.',
          ),
        ),
      ],
    ]);
  }
}
