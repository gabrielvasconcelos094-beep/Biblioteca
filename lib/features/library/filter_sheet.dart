import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/prefs.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/library_query.dart';
import '../classes/class_picker.dart' show pickClasses;

export '../../core/text.dart' show plural;

/// Filtros com a contagem que cada opção daria agora. Aplica na hora, com a
/// lista mudando por trás.
Future<void> showFilterSheet(
  BuildContext context, {
  required List<BookRow> Function() books,
  required LibraryQuery query,
  required Map<Facet, Set<String>> picked,
  required void Function(Facet, String) onToggle,
  required VoidCallback onClear,
  required String Function() text,
}) =>
    showSheet<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, set) {
        final s = ctx.watch<LibraryStore>().snap;
        final p = ctx.pal;
        final base = books();
        final q = LibraryQuery(text: text(), picked: picked, sort: query.sort, desc: query.desc);
        final n = q.run(s, base).length;
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: .72,
          maxChildSize: .95,
          builder: (_, scroll) => Column(children: [
            Expanded(
              child: ListView(controller: scroll, padding: const EdgeInsets.fromLTRB(20, 18, 20, 12), children: [
                Row(children: [
                  Expanded(
                    child: Text('Filtrar',
                        style: ctx.display(TextStyle(fontSize: 21, fontWeight: FontWeight.w600, color: p.text))),
                  ),
                  if (q.activeCount > 0)
                    TextButton(
                      onPressed: () {
                        onClear();
                        set(() {});
                      },
                      child: const Text('Limpar'),
                    ),
                ]),
                for (final f in Facet.values)
                  // "Na estante" já está em Posse, onde se soma à situação.
                  if ([for (final o in q.options(f, s, base)) if (f != Facet.status || o.key != kShelfKey || (picked[f]?.contains(kShelfKey) ?? false)) o] case final o when o.length > 1 || (o.isNotEmpty && (picked[f]?.isNotEmpty ?? false))) ...[
                    const SizedBox(height: 14),
                    Text(f.label, style: TextStyle(color: p.muted, fontSize: 13)),
                    const SizedBox(height: 4),
                    _Options(
                      options: o,
                      onAll: f != Facet.classes
                          ? null
                          : () async {
                              final was = {for (final k in picked[f] ?? const <String>{}) int.parse(k)};
                              final rest = LibraryQuery(text: text(), picked: {for (final e in picked.entries) if (e.key != f) e.key: e.value}).run(s, base);
                              final now = await pickClasses(ctx,
                                  title: 'Filtrar', picked: was, within: rest, ok: (n) => n == 0 ? 'Nenhum livro' : 'Ficar com ${plural(n, 'livro', 'livros')}');
                              if (now == null) return;
                              for (final id in {...was.difference(now), ...now.difference(was)}) {
                                onToggle(f, '$id');
                              }
                              if (ctx.mounted) set(() {});
                            },
                      picked: picked[f] ?? const {},
                      onTap: (k) {
                        onToggle(f, k);
                        set(() {});
                      },
                    ),
                  ],
              ]),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 14),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: Text(n == 0 ? 'Nenhum livro' : 'Ver ${plural(n, 'livro', 'livros')}'),
                  ),
                ),
              ),
            ),
          ]),
        );
      }),
    );

/// Opções de um critério; as muitas ficam atrás de "mais".
class _Options extends StatefulWidget {
  final List<FacetOption> options;
  final Set<String> picked;
  final ValueChanged<String> onTap;

  /// Abre a escolha completa em vez de mostrar todas aqui.
  final VoidCallback? onAll;
  const _Options({required this.options, required this.picked, required this.onTap, this.onAll});
  @override
  State<_Options> createState() => _OptionsState();
}

class _OptionsState extends State<_Options> {
  static const _few = 9;
  bool _all = false;
  @override
  Widget build(BuildContext context) {
    final o = widget.options;
    final shown = _all || o.length <= _few + 2 ? o : [...o.take(_few), for (final x in o.skip(_few)) if (widget.picked.contains(x.key)) x];
    return Wrap(spacing: 8, runSpacing: 2, children: [
      for (final x in shown)
        FilterChip(
          label: CountLabel(x.label, x.count),
          selected: widget.picked.contains(x.key),
          showCheckmark: false,
          onSelected: (_) => widget.onTap(x.key),
        ),
      if (shown.length < o.length)
        ActionChip(
            label: Text(widget.onAll == null ? 'Mais ${o.length - shown.length}' : 'Ver as ${o.length}'),
            onPressed: widget.onAll ?? () => setState(() => _all = true)),
    ]);
  }
}

/// Ordem da lista e modo de exibição.
Future<void> showArrangeSheet(
  BuildContext context, {
  required (LibrarySort, bool) Function() sort,
  required void Function(LibrarySort, bool desc) onSort,
  bool inSeries = false,

  /// Falso onde a ordem já está dada (os livros de uma meta).
  bool canSort = true,

  /// Com as guias da biblioteca, que mudam de lugar.
  bool tabs = false,
}) =>
    showSheet<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, set) {
        final store = ctx.watch<LibraryStore>();
        final p = ctx.pal;
        final (now, desc) = sort();
        String way(LibrarySort s, bool d) => switch (s) {
              LibrarySort.added || LibrarySort.read || LibrarySort.published => d ? 'recentes primeiro' : 'antigos primeiro',
              LibrarySort.rating => d ? 'maior primeiro' : 'menor primeiro',
              LibrarySort.pages => d ? 'mais longos primeiro' : 'mais curtos primeiro',
              LibrarySort.title || LibrarySort.author => d ? 'de Z a A' : 'de A a Z',
              LibrarySort.place || LibrarySort.series => d ? 'do fim ao começo' : 'do começo ao fim',
            };
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Mostrar como', style: ctx.display(TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: p.text))),
            const SizedBox(height: 10),
            SegmentedButton<String>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: 'covers', icon: Icon(Icons.grid_view), label: Text('Capas')),
                ButtonSegment(value: 'list', icon: Icon(Icons.view_agenda_outlined), label: Text('Lista')),
                ButtonSegment(value: 'spines', icon: Icon(Icons.shelves), label: Text('Lombadas')),
              ],
              selected: {store.libraryView},
              onSelectionChanged: (v) => store.setLibraryView(v.first),
            ),
            const SizedBox(height: 18),
            if (!canSort)
              Text('Nas metas, os livros por ler seguem a ordem da sua lista, e os lidos, a data em que terminaram.', style: TextStyle(color: p.muted, height: 1.4))
            else ...[
            Text('Ordenar por', style: ctx.display(TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: p.text))),
            const SizedBox(height: 4),
            for (final x in LibrarySort.values)
              if (x != LibrarySort.series || inSeries)
                ListTile(
                  dense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  selected: x == now,
                  selectedColor: p.accent,
                  title: Text(x.label, style: TextStyle(fontSize: 15, fontWeight: x == now ? FontWeight.w700 : FontWeight.w400)),
                  subtitle: x == now ? Text(way(x, desc)) : null,
                  trailing: x == now ? Icon(desc ? Icons.south : Icons.north, size: 20) : null,
                  onTap: () {
                    onSort(x, x == now ? !desc : x.descFirst);
                    set(() {});
                  },
                ),
            ],
            if (tabs) ...[
              const SizedBox(height: 14),
              Text('Para mudar a ordem das guias (Lido, Lendo…), segure uma delas e arraste.', style: TextStyle(color: p.muted, height: 1.4)),
              if (store.libraryTabsMoved)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4)),
                    icon: const Icon(Icons.restart_alt, size: 20),
                    label: const Text('Voltar as guias à ordem original'),
                    onPressed: () => store.setLibraryTabOrder(null),
                  ),
                ),
            ],
          ]),
        );
      }),
    );
