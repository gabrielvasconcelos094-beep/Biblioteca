import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/prefs.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/library_store.dart';
import '../../domain/review.dart';
import 'note_page.dart';
import 'note_tile.dart';
import 'review_page.dart';

/// No Início: um trecho por dia, dos seus livros, e o que há para rever.
class DayNoteCard extends StatelessWidget {
  final DateTime now;
  const DayNoteCard({super.key, required this.now});
  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final n = noteOfTheDay(s, now);
    if (n == null) return const SizedBox.shrink();
    final p = context.pal;
    final b = s.book(n.bookId);
    final due = reviewPlan(s, now, newPerDay: store.reviewNewPerDay, likedOnly: store.reviewLikedOnly).count;
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(18, 16, 12, 8),
      onTap: () => openNote(context, n),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.only(right: 6),
          child: Text(quoted(n.body), maxLines: 7, overflow: TextOverflow.ellipsis, style: noteStyle(context, 'quote', 18)),
        ),
        const SizedBox(height: 6),
        Row(children: [
          if (b != null) ...[CoverImage(b, width: 20, radius: 2), const SizedBox(width: 8)],
          Expanded(
            child: Text(b?.title ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.muted, fontSize: 13.5)),
          ),
          if (due > 0)
            TextButton(onPressed: () => openReview(context), child: Text(due == 1 ? 'Rever uma nota' : 'Rever $due notas'))
          else
            const SizedBox(height: 40),
        ]),
      ]),
    );
  }
}
