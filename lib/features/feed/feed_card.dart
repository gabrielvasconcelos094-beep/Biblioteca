import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/feed.dart';
import 'feed_page.dart';

/// O Feed no Início: um botão só, com a semana e os últimos livros, que leva à página dele.
class FeedCard extends StatelessWidget {
  final DateTime now;
  const FeedCard({super.key, required this.now});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final p = context.pal;
    final last = recentBooks(s, now, max: 3);
    final r = rhythm(s, now, span: 14);
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(18, 14, 12, 14),
      onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const FeedPage())),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Feed', style: context.display(TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: p.text))),
            Text(
              r.week == 0 ? 'O seu dia a dia com os livros' : '${r.inPages ? plural(r.week, 'página', 'páginas') : plural(r.week, 'minuto', 'minutos')} em sete dias',
              style: TextStyle(color: p.muted, height: 1.3),
            ),
          ]),
        ),
        if (last.isNotEmpty) ExcludeSemantics(child: Padding(padding: const EdgeInsets.only(left: 12), child: _Fan(last))),
        const SizedBox(width: 6),
        Icon(Icons.chevron_right, color: p.muted),
      ]),
    );
  }
}

/// As últimas capas, uma por cima da outra.
class _Fan extends StatelessWidget {
  final List<BookRow> books;
  const _Fan(this.books);
  static const _w = 30.0, _step = 21.0;
  @override
  Widget build(BuildContext context) => SizedBox(
        width: _w + _step * (books.length - 1),
        height: _w * 1.46,
        child: Stack(children: [
          // A mais recente à frente.
          for (final (i, b) in books.indexed.toList().reversed)
            Positioned(
              left: _step * i,
              child: DecoratedBox(
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(4), border: Border.all(color: context.pal.card, width: 1.5)),
                child: CoverImage(b, width: _w, radius: 4),
              ),
            ),
        ]),
      );
}
