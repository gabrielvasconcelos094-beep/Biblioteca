import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../data/library_store.dart';
import '../achievements/achievements_page.dart';
import '../add_book/add_book_launcher.dart';
import '../home/home_page.dart';
import '../notes/memorize_page.dart';
import '../profile/profile_page.dart';

/// Casca com as 4 abas do app (Início, Conquistas, Memorizar, Perfil) e o
/// botão central "Adicionar livro".
class MainShell extends StatefulWidget {
  const MainShell({super.key});
  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final p = context.pal;
    final pages = const [HomePage(), AchievementsPage(), MemorizePage(), ProfilePage()];
    if (!store.loaded) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    return Scaffold(
      body: IndexedStack(index: _tab, children: pages),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      floatingActionButton: FloatingActionButton(
        tooltip: 'Adicionar livro',
        onPressed: () => showAddBookMenu(context),
        backgroundColor: p.secondary,
        foregroundColor: Colors.black,
        shape: const CircleBorder(),
        child: const Icon(Icons.add, size: 30),
      ),
      bottomNavigationBar: BottomAppBar(
        color: p.card,
        shape: const CircularNotchedRectangle(),
        notchMargin: 8,
        padding: EdgeInsets.zero,
        child: Row(children: [
          _item(0, Icons.home_outlined, Icons.home, 'Início'),
          _item(1, Icons.emoji_events_outlined, Icons.emoji_events, 'Conquistas'),
          const SizedBox(width: 72),
          _item(2, Icons.edit_note_outlined, Icons.edit_note, 'Memorizar'),
          _item(3, Icons.person_outline, Icons.person, 'Perfil'),
        ]),
      ),
    );
  }

  Widget _item(int i, IconData off, IconData on, String label) {
    final sel = _tab == i;
    final p = context.pal;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _tab = i),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(sel ? on : off, color: sel ? p.primary : p.muted),
            Text(label,
                style: TextStyle(
                    fontSize: 11,
                    fontWeight: sel ? FontWeight.w700 : FontWeight.w400,
                    color: sel ? p.primary : p.muted)),
          ]),
        ),
      ),
    );
  }
}
