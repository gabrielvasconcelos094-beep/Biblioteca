import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/cloth.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/library_store.dart';
import '../../domain/shelf_stats.dart';
import '../shelves/locator_page.dart';
import '../shelves/shelves_page.dart';
import 'stats_collection.dart';
import 'stats_page.dart' show StatsPage;

/// Aba Acervo: os livros que a pessoa tem, inteiros ou só os do papel ou da tela.
class HoldingsPage extends StatefulWidget {
  final DateTime? now;
  const HoldingsPage({super.key, this.now});
  @override
  State<HoldingsPage> createState() => _HoldingsPageState();
}

class _HoldingsPageState extends State<HoldingsPage> {
  Holdings _kind = Holdings.all;
  final _scroll = ScrollController();
  final _header = GlobalKey();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Outro acervo começa do começo, e não do meio de onde se estava.
  void _show(Holdings h) {
    setState(() => _kind = h);
    final head = _header.currentContext?.size?.height ?? 0;
    if (_scroll.hasClients && _scroll.offset > head) _scroll.jumpTo(head);
  }

  void _open(Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final top = MediaQuery.paddingOf(context).top;
    return Column(children: [
      Cloth(child: SizedBox(height: top, width: double.infinity)),
      Expanded(
        child: MediaQuery.removePadding(
          context: context,
          removeTop: true,
          child: Builder(
            builder: (context) => CustomScrollView(controller: _scroll, slivers: [
              SliverToBoxAdapter(
                child: KeyedSubtree(
                  key: _header,
                  child: CurvedHeader(above: top, title: 'Acervo', subtitle: 'Os livros que você tem', actions: [
                    IconButton(tooltip: 'Localizar um livro', icon: const Icon(Icons.search), onPressed: () => _open(const LocatorPage(autofocus: true))),
                    IconButton(tooltip: 'Estantes', icon: const Icon(Icons.shelves), onPressed: () => _open(const ShelvesPage())),
                  ]),
                ),
              ),
              PinnedHeaderSliver(
                child: ColoredBox(color: context.pal.background, child: _Tabs(chosen: _kind, count: (h) => s.books.where(h.has).length, onChanged: _show)),
              ),
              SliverPadding(
                // O fim da lista passa por cima do botão de adicionar.
                padding: EdgeInsets.fromLTRB(16, 4, 16, MediaQuery.paddingOf(context).bottom + 88),
                sliver: SliverList.list(
                    children: collectionSection(context, widget.now ?? DateTime.now(), _kind, onFill: () => _open(const StatsPage.fill()))),
              ),
            ]),
          ),
        ),
      ),
    ]);
  }
}

/// O acervo inteiro, o físico e o digital, com quantos livros há em cada um.
class _Tabs extends StatelessWidget {
  final Holdings chosen;
  final int Function(Holdings) count;
  final ValueChanged<Holdings> onChanged;
  const _Tabs({required this.chosen, required this.count, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
      child: Row(children: [
        for (final h in Holdings.values)
          Expanded(
            child: Semantics(
              button: true,
              inMutuallyExclusiveGroup: true,
              selected: h == chosen,
              label: '${h.label}, ${plural(count(h), 'livro', 'livros')}',
              excludeSemantics: true,
              onTap: () => onChanged(h),
              child: InkWell(
                onTap: () => onChanged(h),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 11),
                  decoration: BoxDecoration(
                    border: Border(bottom: BorderSide(color: h == chosen ? p.mark : p.hairline, width: h == chosen ? 3 : 1)),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(switch (h) { Holdings.all => Icons.auto_stories_outlined, Holdings.print => Icons.shelves, Holdings.digital => Icons.tablet_android_outlined }, size: 19, color: h == chosen ? p.accent : p.muted),
                      const SizedBox(width: 7),
                      Text(h.short, style: context.display(TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600, color: h == chosen ? p.text : p.muted))),
                      const SizedBox(width: 7),
                      Text('${count(h)}', style: TextStyle(fontSize: 14, color: p.muted)),
                    ]),
                  ),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}
