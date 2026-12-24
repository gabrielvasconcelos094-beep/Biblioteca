import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/cloth.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/library_query.dart';
import '../library/library_view.dart';

/// Escolhe vários livros, guardando a ordem dos toques. [first] separa os que
/// interessam mais num grupo de cima. `null` = desistiu.
Future<List<int>?> pickBooks(
  BuildContext context, {
  required String title,
  String? hint,
  required String Function(int n) ok,
  bool Function(BookRow)? where,
  bool Function(BookRow)? first,
  String firstLabel = '',
  String otherLabel = '',
}) =>
    Navigator.of(context).push<List<int>>(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => _MultiPicker(
          title: title, hint: hint, ok: ok, where: where, first: first, firstLabel: firstLabel, otherLabel: otherLabel),
    ));

class _MultiPicker extends StatefulWidget {
  final String title, firstLabel, otherLabel;
  final String? hint;
  final String Function(int) ok;
  final bool Function(BookRow)? where, first;
  const _MultiPicker(
      {required this.title, this.hint, required this.ok, this.where, this.first, required this.firstLabel, required this.otherLabel});
  @override
  State<_MultiPicker> createState() => _MultiPickerState();
}

class _MultiPickerState extends State<_MultiPicker> {
  final _q = TextEditingController();
  final _picked = <int>[];

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  void _toggle(int id) => setState(() => _picked.contains(id) ? _picked.remove(id) : _picked.add(id));

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final p = context.pal;
    final all = [
      for (final b in s.books)
        if ((widget.where?.call(b) ?? true) && LibraryQuery.matchesText(s, b, _q.text)) b,
    ];
    final top = widget.first == null ? all : [for (final b in all) if (widget.first!(b)) b];
    final rest = widget.first == null ? const <BookRow>[] : [for (final b in all) if (!widget.first!(b)) b];

    Widget group(List<BookRow> l) => SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverList.builder(
            itemCount: l.length,
            itemBuilder: (_, i) {
              final b = l[i];
              final at = _picked.indexOf(b.id);
              return BookLine(
                b,
                first: i == 0,
                last: i == l.length - 1,
                onTap: () => _toggle(b.id),
                trailing: Padding(padding: const EdgeInsets.only(left: 10), child: _Order(at < 0 ? null : at + 1)),
              );
            },
          ),
        );
    Widget head(String t, int n) => SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
            child: Text('$t ($n)', style: TextStyle(color: p.muted)),
          ),
        );

    return Scaffold(
      appBar: ClothBar(title: Text(widget.title)),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: TextField(
            textAlignVertical: TextAlignVertical.center,
            controller: _q,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Título, autor ou ISBN',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _q.text.isEmpty
                  ? null
                  : IconButton(tooltip: 'Limpar a busca', icon: const Icon(Icons.clear), onPressed: () => setState(_q.clear)),
            ),
          ),
        ),
        if (widget.hint != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
            child: Text(widget.hint!, style: TextStyle(color: p.muted, fontSize: 13)),
          ),
        Expanded(
          child: all.isEmpty
              ? EmptyState(
                  icon: Icons.search_off,
                  text: _q.text.trim().isEmpty ? 'Não há livros para escolher aqui.' : 'Nada encontrado para “${_q.text.trim()}”.')
              : CustomScrollView(slivers: [
                  if (top.isNotEmpty && widget.first != null && rest.isNotEmpty) head(widget.firstLabel, top.length),
                  if (top.isNotEmpty) group(top),
                  if (rest.isNotEmpty) head(widget.otherLabel, rest.length),
                  if (rest.isNotEmpty) group(rest),
                  const SliverToBoxAdapter(child: SizedBox(height: 24)),
                ]),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _picked.isEmpty ? null : () => Navigator.pop(context, _picked),
                child: Text(_picked.isEmpty ? 'Escolha os livros' : widget.ok(_picked.length)),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

/// Número de ordem do escolhido; vazio enquanto não foi.
class _Order extends StatelessWidget {
  final int? n;
  const _Order(this.n);
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Container(
      width: 28,
      height: 28,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: n == null ? null : p.primary,
        border: Border.all(color: n == null ? p.muted : p.primary, width: 1.6),
      ),
      child: n == null
          ? null
          : Text('$n',
              textScaler: TextScaler.noScaling,
              style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700)),
    );
  }
}
