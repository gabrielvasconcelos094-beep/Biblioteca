import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/text.dart';
import '../../core/theme.dart';
import '../../data/library_store.dart';
import '../../domain/rewind.dart';
import '../../domain/snapshot.dart';
import '../../domain/stats.dart';
import '../../domain/favorites.dart';
import '../rewind/favorites_page.dart';
import '../rewind/rewind_page.dart';
import '../rewind/stage.dart';
import 'home_books.dart';

/// O ano dos favoritos da vez: em janeiro, ainda é o que acabou de passar.
int favoritesYear(Snapshot s, DateTime now) => now.month == 1 && booksDoneInYear(s, now.year - 1) > 0 ? now.year - 1 : now.year;

/// O ano que o Início convida a rever: de 1º de dezembro a 10 de janeiro, se houve ao
/// menos um livro terminado. Depois, a retrospectiva fica com as outras.
int? rewindInviteYear(Snapshot s, DateTime now) {
  if (now.month != 12 && !(now.month == 1 && now.day <= 10)) return null;
  final y = now.month == 12 ? now.year : now.year - 1;
  return booksDoneInYear(s, y) > 0 ? y : null;
}

void _open(BuildContext context, int year) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => RewindPage(year: year)));

/// O convite de fim de ano: papel marmorizado e as capas do ano.
class RewindInvite extends StatelessWidget {
  final int year;
  final DateTime now;
  const RewindInvite({super.key, required this.year, required this.now});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final books = [for (final r in s.reads) if (r.status == 'done' && r.finishedAt?.year == year) s.book(r.bookId)].nonNulls.toSet().toList();
    // as capas de verdade aparecem primeiro
    books.sort((a, b) => (b.coverFile == null ? 0 : 1) - (a.coverFile == null ? 0 : 1));
    final m = marbleOf(year);
    return Material(
      elevation: 3,
      shadowColor: Colors.black45,
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: CustomPaint(
        painter: MarblePainter(m),
        child: InkWell(
          onTap: () => _open(context, year),
          child: Row(children: [
            Expanded(
              child: Container(
                margin: const EdgeInsets.fromLTRB(14, 14, 0, 14),
                padding: const EdgeInsets.fromLTRB(16, 13, 14, 14),
                decoration: BoxDecoration(color: const Color(0xFFFCF6E8), borderRadius: BorderRadius.circular(6)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('O seu $year',
                      style: context.display(TextStyle(color: legible(m.ground, const Color(0xFFFCF6E8)), fontSize: 23, height: 1.15, fontWeight: FontWeight.w700))),
                  const SizedBox(height: 4),
                  Text(
                    now.year == year
                        ? '${plural(booksDoneInYear(s, year), 'livro', 'livros')} até aqui. A retrospectiva já pode ser aberta.'
                        : 'O ano fechou com ${plural(booksDoneInYear(s, year), 'livro', 'livros')}. A retrospectiva conta como foi.',
                    style: const TextStyle(color: Color(0xFF4B4238), height: 1.3, fontSize: 13.5),
                  ),
                  if (pickedFavorites(s, year).isEmpty)
                    TextButton(
                      style: TextButton.styleFrom(
                        foregroundColor: legible(m.ground, const Color(0xFFFCF6E8)),
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(48, 48),
                        alignment: Alignment.centerLeft,
                      ),
                      onPressed: () => openFavorites(context, year),
                      child: const Text('Escolher os favoritos'),
                    ),
                ]),
              ),
            ),
            SizedBox(
              width: 122,
              height: 124,
              child: Stack(alignment: Alignment.center, children: [
                for (final (i, b) in books.take(3).indexed.toList().reversed)
                  Transform.translate(
                    offset: Offset((i - (books.length.clamp(1, 3) - 1) / 2) * 25, 0),
                    child: Transform.rotate(angle: (i - (books.length.clamp(1, 3) - 1) / 2) * .11, child: Cover(b, 58)),
                  ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Um volume encadernado por ano lido; tocar abre a retrospectiva daquele ano.
class RewindShelf extends StatelessWidget {
  final DateTime now;
  const RewindShelf({super.key, required this.now});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final years = openRewinds(s, now);
    if (years.isEmpty) return const SizedBox.shrink();
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.6);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const HomeTitle('Retrospectivas'),
      SizedBox(
        height: 136 * scale,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          itemCount: years.length,
          separatorBuilder: (_, _) => const SizedBox(width: 12),
          itemBuilder: (context, i) {
            final y = years[i], m = marbleOf(y), n = booksDoneInYear(s, y);
            return Semantics(
              button: true,
              label: 'Retrospectiva de $y, ${n == 0 ? 'nenhum livro terminado' : plural(n, 'livro', 'livros')}',
              excludeSemantics: true,
              onTap: () => _open(context, y),
              child: Material(
                elevation: 3,
                shadowColor: Colors.black45,
                borderRadius: const BorderRadius.horizontal(left: Radius.circular(3), right: Radius.circular(9)),
                clipBehavior: Clip.antiAlias,
                child: CustomPaint(
                  painter: MarblePainter(m),
                  child: InkWell(
                    onTap: () => _open(context, y),
                    child: Container(
                      width: 100 * scale,
                      // a lombada de couro, à esquerda
                      decoration: BoxDecoration(border: Border(left: BorderSide(color: m.veins.last, width: 11))),
                      alignment: Alignment.center,
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(8, 5, 8, 7),
                        decoration: BoxDecoration(color: const Color(0xFFFCF6E8), borderRadius: BorderRadius.circular(3)),
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          Text('$y',
                              style: context.display(TextStyle(
                                  color: legible(m.ground, const Color(0xFFFCF6E8)), fontSize: 22, height: 1.15, fontWeight: FontWeight.w700))),
                          Text(plural(n, 'livro', 'livros'), style: const TextStyle(color: Color(0xFF4B4238), fontSize: 12, height: 1.2)),
                        ]),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    ]);
  }
}
