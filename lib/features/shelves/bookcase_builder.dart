import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/undo.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/shelf_grid.dart';
import '../../domain/shelf_names.dart';
import 'spines.dart' show woodOf;

/// Uma estante nova: nome, colunas e fileiras de uma vez. Devolve o id dela.
Future<int?> showNewBookcase(BuildContext context) => showSheet<int>(context: context, builder: (_) => const _Builder());

/// Acrescenta ou tira colunas e fileiras de uma estante que já existe.
Future<void> shapeBookcase(BuildContext context, BookcaseRow bc) => showSheet<int>(context: context, builder: (_) => _Builder(bookcase: bc));

class _Builder extends StatefulWidget {
  final BookcaseRow? bookcase;
  const _Builder({this.bookcase});
  @override
  State<_Builder> createState() => _BuilderState();
}

class _BuilderState extends State<_Builder> {
  static const _maxColumns = 12, _maxRows = 15;
  final _name = TextEditingController(), _code = TextEditingController();
  bool _codeTouched = false, _busy = false;
  String? _nameError, _codeError;

  late final LibraryStore _store = context.read<LibraryStore>();
  late final ShelfGrid? _was = widget.bookcase == null ? null : gridOf(_store.snap, widget.bookcase!.id);

  /// A estante de uma coluna só, de quando os rótulos eram 1, 2, 3: ganha a letra A ao
  /// ganhar a segunda coluna.
  late final bool _plain = _was != null && _was.columns.length == 1 && _was.columns.single.isEmpty;

  /// Uma coluna sem letra ao lado de outras com letra: fica onde está.
  late final bool _mixed = _was != null && _was.columns.length > 1 && _was.columns.first.isEmpty;

  late int _columns = switch (_was?.columns.lastOrNull) { null => 1, '' => 1, final c => c.codeUnitAt(0) - 64 };
  late int _rows = _was == null || _was.isEmpty ? 4 : _was.rows.reduce(math.max);
  late bool _up = _was?.up ?? countsUp(_store.snap);

  /// Os vãos sem prateleira dentro da estante.
  late final Set<ShelfSpot> _off = {
    if (_was != null && !_was.isEmpty)
      for (var c = 0; c < _columns; c++)
        for (var r = 1; r <= _rows; r++)
          if (_shelfAt(c, r) == null) _spot(c, r),
  };

  ShelfSpot _spot(int c, int r) => ShelfSpot(String.fromCharCode(65 + c), r);
  ShelfRow? _shelfAt(int c, int r) => _was?.at[_plain && c == 0 ? ShelfSpot('', r) : _spot(c, r)];
  int _booksAt(int c, int r) => switch (_shelfAt(c, r)) { null => 0, final x => _store.snap.locationsOn(x.id).length };

  /// Sem letra enquanto ela não faz falta: ninguém troca de etiqueta à toa.
  String _label(int c, int r) => _plain && _columns == 1 ? '$r' : _spot(c, r).label;
  bool _on(int c, int r) => !_off.contains(_spot(c, r));

  bool get _new => widget.bookcase == null;
  bool get _lastColumnFull => [for (var r = 1; r <= _rows; r++) _booksAt(_columns - 1, r)].any((n) => n > 0);
  bool get _lastRowFull => [for (var c = 0; c < _columns; c++) _booksAt(c, _rows)].any((n) => n > 0);

  @override
  void dispose() {
    _name.dispose();
    _code.dispose();
    super.dispose();
  }

  void _trim() => _off.removeWhere((x) => x.row > _rows || x.column.codeUnitAt(0) - 64 > _columns);

  void _lessColumns() {
    if (_lastColumnFull) return toast(context, 'A coluna ${_spot(_columns - 1, 1).column} tem livros. Passe-os para outra antes.');
    setState(() {
      _columns--;
      _trim();
    });
  }

  void _lessRows() {
    if (_lastRowFull) return toast(context, 'A fileira $_rows tem livros. Passe-os para outra antes.');
    setState(() {
      _rows--;
      _trim();
    });
  }

  Future<void> _save() async {
    final s = _store.snap;
    final name = _name.text.trim(), code = LibraryStore.normalizeCode(_code.text);
    if (_new) {
      setState(() {
        _nameError = name.isEmpty ? 'Dê um nome à estante' : null;
        _codeError = code.isEmpty ? 'Informe a sigla' : (s.bookcases.any((b) => b.code == code) ? 'Sigla já usada' : null);
      });
      if (_nameError != null || _codeError != null) return;
    }
    if (_busy) return;
    _busy = true;
    final messenger = ScaffoldMessenger.of(context);
    final add = <String>[], rename = <int, String>{}, keep = <int>{};
    for (var c = 0; c < _columns; c++) {
      for (var r = 1; r <= _rows; r++) {
        if (!_on(c, r)) continue;
        final x = _shelfAt(c, r), label = _label(c, r);
        if (x == null) {
          add.add(label);
        } else {
          keep.add(x.id);
          if (x.label != label) rename[x.id] = label;
        }
      }
    }
    final remove = {
      if (_was != null)
        for (final e in _was.at.entries)
          if (!keep.contains(e.value.id) && !(_mixed && e.key.column.isEmpty)) e.value.id,
    };
    final id = widget.bookcase?.id ?? await _store.createBookcase(name, code);
    final undo = await _store.shapeBookcase(id, rename: rename, add: add, remove: remove, up: _up);
    await _store.reload();
    if (!mounted) return;
    Navigator.pop(context, id);
    if (!_new && (add.isNotEmpty || rename.isNotEmpty || remove.isNotEmpty || _up != _was!.up)) undoSnack(messenger, '${widget.bookcase!.name} mudou de forma.', undo);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final n = [for (var c = 0; c < _columns; c++) for (var r = 1; r <= _rows; r++) if (_on(c, r)) 1].length;
    final named = _plain && _columns > 1;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(_new ? 'Nova estante' : 'Colunas e fileiras', style: context.display(TextStyle(fontSize: 21, fontWeight: FontWeight.w600, color: p.text))),
          const SizedBox(height: 4),
          Text('A letra é a coluna, e o número, a fileira: ${_columns > 1 && _rows > 2 ? 'B3 é a segunda coluna, terceira fileira' : 'A2 é a primeira coluna, segunda fileira'}.',
              style: TextStyle(color: p.muted, height: 1.35)),
          if (_new) ...[
            const SizedBox(height: 14),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                flex: 5,
                child: TextField(
                  controller: _name,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(labelText: 'Nome da estante', hintText: 'Sala, Quarto…', errorText: _nameError),
                  onChanged: (v) {
                    if (!_codeTouched) _code.text = suggestCode(v, _store.snap.bookcases.map((b) => b.code));
                    setState(() => _nameError = null);
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 3,
                child: TextField(
                  controller: _code,
                  textCapitalization: TextCapitalization.characters,
                  decoration: InputDecoration(labelText: 'Sigla', errorText: _codeError, errorMaxLines: 2),
                  onChanged: (_) => setState(() {
                    _codeTouched = true;
                    _codeError = null;
                  }),
                ),
              ),
            ]),
          ],
          const SizedBox(height: 14),
          _Count(
            label: 'Colunas',
            value: _columns,
            onLess: _columns <= 1 ? null : _lessColumns,
            onMore: _columns >= _maxColumns ? null : () => setState(() => _columns++),
          ),
          _Count(
            label: 'Fileiras',
            value: _rows,
            onLess: _rows <= 1 ? null : _lessRows,
            onMore: _rows >= _maxRows ? null : () => setState(() => _rows++),
          ),
          Row(children: [
            Expanded(child: Text('Fileira 1', style: TextStyle(color: p.text, fontSize: 16))),
            SegmentedButton<bool>(
              showSelectedIcon: false,
              style: const ButtonStyle(visualDensity: VisualDensity.compact),
              segments: const [ButtonSegment(value: false, label: Text('Em cima')), ButtonSegment(value: true, label: Text('Embaixo'))],
              selected: {_up},
              onSelectionChanged: (v) => setState(() => _up = v.first),
            ),
          ]),
          const SizedBox(height: 14),
          Center(child: _Plan(
            columns: _columns,
            rows: [for (var i = 1; i <= _rows; i++) _up ? _rows + 1 - i : i],
            label: _label,
            on: _on,
            books: _booksAt,
            onTap: (c, r) {
              final books = _booksAt(c, r);
              if (books > 0) return toast(context, '${_label(c, r)} tem ${plural(books, 'livro', 'livros')}. Passe-os para outra antes.');
              setState(() => _off.remove(_spot(c, r)) ? null : _off.add(_spot(c, r)));
            },
          )),
          const SizedBox(height: 8),
          Text(
            [
              'Toque num vão para tirar ou pôr a prateleira dele.',
              if (named) 'As prateleiras de hoje ganham a letra A, e os livros continuam nelas. As etiquetas já impressas ainda funcionam.',
              if (_was != null && _was.others.isNotEmpty) 'As de nome próprio não mudam.',
            ].join(' '),
            style: TextStyle(color: p.muted, fontSize: 13, height: 1.35),
          ),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: n == 0 ? null : _save,
            child: Text(_new ? 'Criar com ${plural(n, 'prateleira', 'prateleiras')}' : 'Salvar com ${plural(n, 'prateleira', 'prateleiras')}'),
          ),
        ]),
      ),
    );
  }
}

class _Count extends StatelessWidget {
  final String label;
  final int value;
  final VoidCallback? onLess, onMore;
  const _Count({required this.label, required this.value, required this.onLess, required this.onMore});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final one = label.substring(0, label.length - 1).toLowerCase();
    return Row(children: [
      Expanded(child: Text(label, style: TextStyle(color: p.text, fontSize: 16))),
      IconButton(tooltip: 'Menos uma $one', onPressed: onLess, icon: const Icon(Icons.remove_circle_outline)),
      SizedBox(
        width: 34,
        child: Text('$value', textAlign: TextAlign.center, semanticsLabel: value == 1 ? '1 ${label.toLowerCase().replaceFirst(RegExp(r's$'), '')}' : '$value ${label.toLowerCase()}', style: context.display(TextStyle(fontSize: 21, fontWeight: FontWeight.w600, color: p.text))),
      ),
      IconButton(tooltip: 'Mais uma $one', onPressed: onMore, icon: const Icon(Icons.add_circle_outline)),
    ]);
  }
}

/// A planta: cada vão com o nome que a prateleira terá.
class _Plan extends StatelessWidget {
  final int columns;
  final List<int> rows;
  final String Function(int c, int r) label;
  final bool Function(int c, int r) on;
  final int Function(int c, int r) books;
  final void Function(int c, int r) onTap;
  const _Plan({required this.columns, required this.rows, required this.label, required this.on, required this.books, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final wood = woodOf(p), back = Color.lerp(p.card, wood, p.dark ? .16 : .3)!;
    return LayoutBuilder(builder: (context, box) {
      final w = math.max(52.0, math.min(150.0, (box.maxWidth - 6) / columns - 5));
      final h = math.max(40.0, MediaQuery.textScalerOf(context).scale(30));
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Container(
          padding: const EdgeInsets.fromLTRB(5, 5, 0, 0),
          decoration: BoxDecoration(color: wood, borderRadius: BorderRadius.circular(6)),
          child: Column(children: [
            for (final r in rows)
              Row(children: [
                for (var c = 0; c < columns; c++)
                  Padding(
                    padding: const EdgeInsets.only(right: 5, bottom: 5),
                    child: Semantics(
                      button: true,
                      toggled: on(c, r),
                      label: 'Prateleira ${label(c, r)}${books(c, r) > 0 ? ', ${plural(books(c, r), 'livro', 'livros')}' : ''}',
                      excludeSemantics: true,
                      onTap: () => onTap(c, r),
                      child: Material(
                        key: ValueKey('vao-${label(c, r)}'),
                        color: on(c, r) ? back : Colors.transparent,
                        borderRadius: BorderRadius.circular(3),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(3),
                          onTap: () => onTap(c, r),
                          child: SizedBox(
                            width: w,
                            height: h,
                            child: Center(
                              child: on(c, r)
                                  ? Text.rich(TextSpan(children: [
                                      TextSpan(text: label(c, r), style: TextStyle(fontWeight: FontWeight.w700, color: p.text)),
                                      if (books(c, r) > 0 && w > 70) TextSpan(text: '  ${books(c, r)}', style: TextStyle(color: p.muted, fontSize: 12.5)),
                                    ]))
                                  : const Icon(Icons.add, size: 18, color: Colors.white70),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ]),
          ]),
        ),
      );
    });
  }
}
