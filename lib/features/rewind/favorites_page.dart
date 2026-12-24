import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/cloth.dart';
import '../../core/prefs.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/favorites.dart';
import '../library/library_view.dart' show MiniStars;

Future<void> openFavorites(BuildContext context, int year) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => FavoritesPage(year: year)));

/// Os cinco favoritos de um ano, escolhidos e ordenados por quem leu. Cada toque
/// já fica guardado.
class FavoritesPage extends StatefulWidget {
  final int year;
  const FavoritesPage({super.key, required this.year});
  @override
  State<FavoritesPage> createState() => _FavoritesPageState();
}

class _FavoritesPageState extends State<FavoritesPage> {
  late int _year = widget.year;

  /// A escolha na tela, à frente do banco enquanto ele grava.
  List<int>? _ids;

  void _save(List<int> ids) {
    setState(() => _ids = ids);
    context.read<LibraryStore>().setFavorites(_year, ids);
  }

  void _toggle(List<int> ids, BookRow b) {
    if (ids.contains(b.id)) return _save([for (final i in ids) if (i != b.id) i]);
    if (ids.length >= kFavorites) return toast(context, 'Já são cinco. Toque num dos escolhidos para tirar.');
    _save([...ids, b.id]);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final s = context.watch<LibraryStore>().snap;
    final books = favoriteCandidates(s, _year);
    final byId = {for (final b in books) b.id: b};
    final ids = [for (final i in _ids ?? [for (final b in pickedFavorites(s, _year)) b.id]) if (byId.containsKey(i)) i];
    final years = {_year, ...yearsWithBooks(s)}.toList()..sort((a, b) => b.compareTo(a));
    final rated = favoritesByRating(books);
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);
    return Scaffold(
      appBar: ClothBar(title: Text('Favoritos de $_year')),
      body: CustomScrollView(slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          sliver: SliverList.list(children: [
            if (years.length > 1)
              SizedBox(
                height: 32 + 18 * scale,
                child: ListView(scrollDirection: Axis.horizontal, children: [
                  for (final y in years)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text('$y'),
                        selected: y == _year,
                        showCheckmark: false,
                        onSelected: (_) => setState(() {
                          _year = y;
                          _ids = null;
                        }),
                      ),
                    ),
                ]),
              ),
            const SizedBox(height: 8),
            SoftCard(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(ids.isEmpty ? 'Quais foram os melhores?' : 'Os seus melhores',
                    style: context.display(TextStyle(fontSize: 21, fontWeight: FontWeight.w600, color: p.text))),
                const SizedBox(height: 4),
                Text(
                  switch (ids.length) {
                    0 => 'Escolha até cinco. O primeiro é o livro do ano, e todos aparecem na retrospectiva.',
                    1 => '“${byId[ids.first]!.title}” é o livro do ano.',
                    _ => '“${byId[ids.first]!.title}” é o livro do ano. Para mudar a ordem, segure uma capa e arraste.',
                  },
                  style: TextStyle(color: p.muted, height: 1.35),
                ),
                const SizedBox(height: 14),
                _Podium(
                  books: [for (final i in ids) byId[i]!],
                  onOrder: (from, to) {
                    final l = [...ids];
                    l.insert(to > from ? to - 1 : to, l.removeAt(from));
                    _save(l);
                  },
                ),
                if (ids.isEmpty && rated.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  TextButton.icon(
                    onPressed: () => _save([for (final b in rated) b.id]),
                    icon: const Icon(Icons.star_outline_rounded),
                    label: const Text('Começar pelas notas mais altas'),
                  ),
                ],
              ]),
            ),
            const SizedBox(height: 20),
            if (books.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
                child: Text(plural(books.length, 'livro terminado em $_year', 'livros terminados em $_year'), style: TextStyle(color: p.muted, fontWeight: FontWeight.w600)),
              ),
          ]),
        ),
        if (books.isEmpty)
          SliverToBoxAdapter(child: EmptyState(icon: Icons.emoji_events_outlined, text: 'Quando você terminar um livro em $_year, ele aparece aqui para ser escolhido.'))
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
            sliver: SliverLayoutBuilder(builder: (context, box) {
              final n = ((box.crossAxisExtent + 14) / 112).floor().clamp(2, 8);
              final w = (box.crossAxisExtent - (n - 1) * 14) / n;
              return SliverGrid.builder(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: n, crossAxisSpacing: 14, mainAxisSpacing: 16, mainAxisExtent: w * 1.46 + 26 + 36 * scale),
                itemCount: books.length,
                itemBuilder: (_, i) => _Candidate(books[i], width: w, place: ids.indexOf(books[i].id) + 1, onTap: () => _toggle(ids, books[i])),
              );
            }),
          ),
      ]),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: FilledButton(onPressed: () => Navigator.maybePop(context), child: const Text('Pronto')),
      ),
    );
  }
}

/// Os cinco lugares, do primeiro ao quinto; os vazios esperam.
class _Podium extends StatelessWidget {
  final List<BookRow> books;
  final void Function(int from, int to) onOrder;
  const _Podium({required this.books, required this.onOrder});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return LayoutBuilder(builder: (context, box) {
      final slot = (box.maxWidth / kFavorites).clamp(0.0, 92.0), w = slot - 9;
      Widget place(int i, Widget child) => SizedBox(
            width: slot,
            child: Align(
              alignment: Alignment.topLeft,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                child,
                const SizedBox(height: 6),
                Text('${i + 1}º', textScaler: TextScaler.noScaling, style: context.display(TextStyle(fontSize: 16, height: 1.2, fontWeight: FontWeight.w700, color: i < books.length ? p.accent : p.muted))),
              ]),
            ),
          );
      return SizedBox(
        height: w * 1.46 + 28,
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (books.isNotEmpty)
            SizedBox(
              width: slot * books.length,
              child: ReorderableListView(
                scrollDirection: Axis.horizontal,
                physics: const NeverScrollableScrollPhysics(),
                onReorder: onOrder,
                proxyDecorator: (child, _, _) => Material(type: MaterialType.transparency, child: Transform.scale(scale: 1.06, child: child)),
                children: [
                  for (final (i, b) in books.indexed)
                    KeyedSubtree(
                      key: ValueKey(b.id),
                      child: Semantics(label: '${i + 1}º, ${b.title}', excludeSemantics: true, child: place(i, CoverImage(b, width: w, radius: 5))),
                    ),
                ],
              ),
            ),
          for (var i = books.length; i < kFavorites; i++)
            ExcludeSemantics(
              child: place(
                i,
                Container(
                  width: w,
                  height: w * 1.46,
                  decoration: BoxDecoration(color: p.text.withValues(alpha: .05), borderRadius: BorderRadius.circular(5), border: Border.all(color: p.muted.withValues(alpha: .45))),
                ),
              ),
            ),
        ]),
      );
    });
  }
}

class _Candidate extends StatelessWidget {
  final BookRow book;
  final double width;

  /// 0 = fora dos cinco.
  final int place;
  final VoidCallback onTap;
  const _Candidate(this.book, {required this.width, required this.place, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final on = place > 0;
    return Semantics(
      button: true,
      selected: on,
      label: '${book.title}${book.rating == null ? '' : ', nota ${'${book.rating}'.replaceAll('.0', '').replaceAll('.', ',')}'}${on ? ', $placeº favorito' : ''}',
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Stack(clipBehavior: Clip.none, children: [
            CoverImage(book, width: width, radius: 8),
            if (on) ...[
              Positioned.fill(
                child: DecoratedBox(decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), border: Border.all(color: p.primary, width: 4))),
              ),
              Positioned(
                right: -5,
                top: -5,
                child: Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: p.primary, shape: BoxShape.circle, border: Border.all(color: p.background, width: 2.5)),
                  child: Text('$placeº', textScaler: TextScaler.noScaling, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w800)),
                ),
              ),
            ],
          ]),
          const SizedBox(height: 6),
          Text(book.title, maxLines: book.rating == null ? 2 : 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, height: 1.25, color: p.text, fontWeight: FontWeight.w600)),
          if (book.rating != null) MiniStars(book.rating!),
        ]),
      ),
    );
  }
}
