import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/prefs.dart';
import '../../core/theme.dart';
import '../../data/library_store.dart';
import '../../domain/snapshot.dart';
import 'shelf_picker.dart';

/// Escolha de prateleira + posição (opcional). Usado no cadastro e na edição.
class LocationChoice {
  final int? shelfId;
  final int? position; // null = ao final da prateleira
  const LocationChoice(this.shelfId, [this.position]);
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
  late int? _shelf = widget.initialShelf;
  late int? _pos = widget.initialPosition;

  void _set(int? shelf, int? pos) {
    setState(() {
      _shelf = shelf;
      _pos = pos;
    });
    widget.onChanged(LocationChoice(shelf, pos));
  }

  Future<void> _pick() async {
    final r = await showShelfPicker(context, current: _shelf, allowNone: _shelf != null);
    if (r == null || r.shelfId == _shelf) return;
    _set(r.shelfId, null);
  }

  Future<void> _pickPosition(int max) async {
    final c = TextEditingController(text: '${_pos ?? max}');
    final v = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Posição na prateleira'),
        content: TextField(
          controller: c,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(helperText: 'De 1 a $max, contando da esquerda'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () {
              final n = int.tryParse(c.text.trim());
              if (n != null && n >= 1) Navigator.pop(ctx, n > max ? max : n);
            },
            child: const Text('Usar'),
          ),
        ],
      ),
    );
    if (v != null) _set(_shelf, v == max ? null : v);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final p = context.pal;
    final sh = _shelf == null ? null : s.shelf(_shelf!);
    final last = s.shelf(store.lastShelfId ?? -1);
    // Numa prateleira em que o livro já está, ele não conta como vaga nova.
    final here = widget.initialShelf == _shelf && widget.initialPosition != null ? 1 : 0;
    final end = sh == null ? 1 : s.locationsOn(sh.id).length + 1 - here;
    final code = sh == null ? null : formatLocationCode(s.bookcase(sh.bookcaseId)?.code ?? '?', sh.label, _pos ?? end);
    return DecoratedBox(
      decoration: BoxDecoration(color: p.sunken, borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.place_outlined, size: 20, color: p.muted),
            const SizedBox(width: 10),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: sh == null
                    ? Text('Lugar na estante', style: TextStyle(color: p.text))
                    : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(shelfName(s, sh), style: TextStyle(color: p.text, fontWeight: FontWeight.w600)),
                        Text('Código $code${_pos == null ? ', no fim' : ''}', style: TextStyle(color: p.muted, fontSize: 13)),
                      ]),
              ),
            ),
            if (sh != null) TextButton(onPressed: () => _pickPosition(end), child: const Text('Posição')),
            TextButton(onPressed: _pick, child: Text(sh == null ? 'Escolher' : 'Mudar')),
          ]),
          if (sh == null && last != null)
            Padding(
              padding: const EdgeInsets.only(left: 30, bottom: 6),
              child: ActionChip(
                avatar: const Icon(Icons.history, size: 18),
                label: Text('Junto do último: ${shelfName(s, last)}'),
                onPressed: () => _set(last.id, null),
              ),
            ),
        ]),
      ),
    );
  }
}
