import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/languages.dart';
import '../../core/prefs.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/library_store.dart';
import '../../domain/snapshot.dart';
import '../../domain/goals.dart';
import '../../domain/stats.dart';
import '../goals/goals_page.dart';

/// Retrospectiva do ano.
class RewindPage extends StatelessWidget {
  final int year;
  const RewindPage({super.key, required this.year});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final fmt = Fmt.of(store);
    final r = DateRange.year(year);
    final t = totals(s, r);
    final langs = languageStats(s, r);
    final months = [for (var m = 1; m <= 12; m++) totals(s, DateRange.month(year, m))];
    var bestM = 0;
    for (var i = 0; i < 12; i++) {
      if (months[i].books > months[bestM].books) bestM = i;
    }
    final doneBooks = s.books.where((b) => s.readsOf(b.id).any((x) => x.status == 'done' && x.finishedAt != null && r.contains(x.finishedAt!))).toList();
    doneBooks.sort((a, b) => (b.pageCount ?? 0).compareTo(a.pageCount ?? 0));
    final top = [...doneBooks]..sort((a, b) => (b.rating ?? 0).compareTo(a.rating ?? 0));
    final notes = s.notes.where((n) => r.contains(n.createdAt)).length;
    final p = context.pal;
    final summary = StringBuffer('Minha leitura em $year: ${t.books} livros, ${t.pages} páginas, ${Fmt.duration(t.seconds)} lendo.');
    if (langs.isNotEmpty) summary.write(' Idioma mais lido: ${languageLabel(langs.first.code)}.');
    return Scaffold(
      appBar: AppBar(title: Text('Retrospectiva $year'), actions: [
        IconButton(icon: const Icon(Icons.share), onPressed: () => SharePlus.instance.share(ShareParams(text: summary.toString()))),
      ]),
      body: t.books == 0 && t.seconds == 0
          ? EmptyState(icon: Icons.auto_awesome_outlined, text: 'Ainda não há leituras registradas em $year.')
          : ListView(padding: const EdgeInsets.all(16), children: [
              Card(
                color: p.primary,
                child: Padding(
                  padding: const EdgeInsets.all(22),
                  child: Column(children: [
                    Text('${t.books}', style: TextStyle(fontSize: 64, fontWeight: FontWeight.w900, color: p.dark ? Colors.black : Colors.white)),
                    Text('livros lidos em $year', style: TextStyle(color: p.dark ? Colors.black87 : Colors.white70)),
                  ]),
                ),
              ),
              if (yearRecap(s, s.settings, year, DateTime.now()).goalVerdict case final verdict?)
                Card(
                  child: ListTile(
                    leading: Icon(t.books >= store.yearGoal(year)!.books ? Icons.emoji_events : Icons.flag_outlined, color: p.primary),
                    title: Text('Meta de $year: ${store.yearGoal(year)!.books} livros'),
                    subtitle: Text(verdict),
                  ),
                ),
              const SizedBox(height: 10),
              Row(children: [
                statCell(context, '${t.pages}', 'páginas'),
                statCell(context, Fmt.duration(t.seconds), 'lendo'),
                statCell(context, '$notes', 'notas'),
              ]),
              const SizedBox(height: 10),
              if (months[bestM].books > 0)
                Card(child: ListTile(leading: const Icon(Icons.calendar_month), title: Text('Melhor mês: ${fmt.monthShort(bestM + 1)}'), subtitle: Text('${months[bestM].books} livro(s)'))),
              if (langs.isNotEmpty)
                Card(child: ListTile(leading: const Icon(Icons.translate), title: Text('Idioma mais lido: ${languageLabel(langs.first.code)}'), subtitle: Text('${langs.first.m.books} livro(s) • ${langs.first.m.pages} páginas'))),
              if (doneBooks.isNotEmpty && doneBooks.first.pageCount != null)
                Card(child: ListTile(leading: CoverImage(doneBooks.first, width: 34), title: const Text('Maior livro'), subtitle: Text('${doneBooks.first.title} — ${doneBooks.first.pageCount} págs.'))),
              if (top.isNotEmpty && top.first.rating != null)
                Card(child: ListTile(leading: CoverImage(top.first, width: 34), title: const Text('Mais bem avaliado'), subtitle: Text('${top.first.title} — ★ ${top.first.rating}'))),
              if (s.withStatus(BookStatus.done).isEmpty) const SizedBox.shrink(),
              if (year >= DateTime.now().year && store.yearGoal(year + 1) == null) ...[
                const SizedBox(height: 18),
                FilledButton.icon(
                  onPressed: () => openGoalCeremony(context, year + 1),
                  icon: const Icon(Icons.approval),
                  label: Text('Definir minha meta de ${year + 1}'),
                ),
              ],
            ]),
    );
  }

  Widget statCell(BuildContext c, String v, String l) => Expanded(
        child: Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Column(children: [Text(v, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)), Text(l, style: TextStyle(fontSize: 11, color: c.pal.muted))]),
          ),
        ),
      );
}
