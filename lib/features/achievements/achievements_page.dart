import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/library_store.dart';
import '../../domain/snapshot.dart';
import '../../domain/stats.dart';

class Achievement {
  final String id;
  final String title;
  final String desc;
  final IconData icon;
  final int goal;
  final int Function(Snapshot) value;
  const Achievement(this.id, this.title, this.desc, this.icon, this.goal, this.value);
}

int _books(Snapshot s) => s.reads.where((r) => r.status == 'done').map((r) => r.bookId).toSet().length;
int _hours(Snapshot s) => totals(s, const DateRange.all()).seconds ~/ 3600;
int _pages(Snapshot s) => totals(s, const DateRange.all()).pages;
int _langs(Snapshot s) => languageStats(s, const DateRange.all()).where((e) => e.m.books > 0 && e.code != null).length;
int _located(Snapshot s) => s.books.isNotEmpty && s.locations.length == s.books.length ? s.books.length : 0;

final kAchievements = <Achievement>[
  Achievement('b1', 'Primeiro livro', 'Conclua 1 livro', Icons.menu_book, 1, _books),
  Achievement('b5', 'Leitor frequente', 'Conclua 5 livros', Icons.auto_stories, 5, _books),
  Achievement('b10', 'Dez livros', 'Conclua 10 livros', Icons.library_books, 10, _books),
  Achievement('b25', 'Estante cheia', 'Conclua 25 livros', Icons.shelves, 25, _books),
  Achievement('b50', 'Meio centenário', 'Conclua 50 livros', Icons.workspace_premium, 50, _books),
  Achievement('b100', 'Centena', 'Conclua 100 livros', Icons.emoji_events, 100, _books),
  Achievement('s3', 'Três dias seguidos', 'Leia 3 dias seguidos', Icons.local_fire_department, 3, (s) => streak(s, DateTime.now()).best),
  Achievement('s7', 'Semana inteira', 'Leia 7 dias seguidos', Icons.whatshot, 7, (s) => streak(s, DateTime.now()).best),
  Achievement('s30', 'Hábito de ferro', 'Leia 30 dias seguidos', Icons.bolt, 30, (s) => streak(s, DateTime.now()).best),
  Achievement('h10', '10 horas', 'Acumule 10 horas de leitura', Icons.timer, 10, _hours),
  Achievement('h50', '50 horas', 'Acumule 50 horas de leitura', Icons.hourglass_bottom, 50, _hours),
  Achievement('h100', '100 horas', 'Acumule 100 horas de leitura', Icons.schedule, 100, _hours),
  Achievement('p1k', '1.000 páginas', 'Leia 1.000 páginas', Icons.description, 1000, _pages),
  Achievement('p10k', '10.000 páginas', 'Leia 10.000 páginas', Icons.article, 10000, _pages),
  Achievement('n1', 'Primeira nota', 'Escreva 1 nota', Icons.edit_note, 1, (s) => s.notes.length),
  Achievement('n25', 'Anotador', 'Escreva 25 notas', Icons.sticky_note_2, 25, (s) => s.notes.length),
  Achievement('l2', 'Poliglota', 'Conclua livros em 2 idiomas', Icons.translate, 2, _langs),
  Achievement('l4', 'Cidadão do mundo', 'Conclua livros em 4 idiomas', Icons.public, 4, _langs),
  Achievement('o1', 'Tudo em seu lugar', 'Dê localização física a todos os livros (mín. 1)', Icons.place, 1, _located),
];

class AchievementsPage extends StatelessWidget {
  const AchievementsPage({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final items = [for (final a in kAchievements) (a, a.value(s))];
    final unlocked = items.where((e) => e.$2 >= e.$1.goal).length;
    final p = context.pal;
    return Column(children: [
      CurvedHeader(title: 'Conquistas', subtitle: '$unlocked de ${items.length} desbloqueadas'),
      Expanded(
        child: ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
          itemCount: items.length,
          separatorBuilder: (_, _) => const SizedBox(height: 8),
          itemBuilder: (_, i) {
            final (a, v) = items[i];
            final done = v >= a.goal;
            return Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: done ? BibliotecaColors.secondary : p.muted.withValues(alpha: .2),
                  child: Icon(a.icon, color: done ? Colors.black : p.muted),
                ),
                title: Text(a.title, style: TextStyle(fontWeight: FontWeight.w800, color: done ? p.text : p.muted)),
                subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(a.desc, style: const TextStyle(fontSize: 12)),
                  if (!done) ...[
                    const SizedBox(height: 4),
                    LinearProgressIndicator(value: (v / a.goal).clamp(0.0, 1.0), minHeight: 5, borderRadius: BorderRadius.circular(4)),
                    Text('$v / ${a.goal}', style: TextStyle(fontSize: 11, color: p.muted)),
                  ],
                ]),
                trailing: done ? const Icon(Icons.check_circle, color: BibliotecaColors.ok) : null,
              ),
            );
          },
        ),
      ),
    ]);
  }
}
