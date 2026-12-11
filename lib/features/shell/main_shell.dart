import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../data/library_store.dart';
import '../achievements/achievements_page.dart';
import '../home/home_page.dart';
import '../notes/memorize_page.dart';
import '../profile/profile_page.dart';

/// Casca com as 4 abas do app, como no original: livro (Início), lâmpada
/// (Memorizar), medalha (Conquista) e pessoa (Perfil). Barra só com ícones; a
/// aba ativa vira um círculo colorido.
class MainShell extends StatefulWidget {
  const MainShell({super.key});
  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _tab = 0;

  static const _icons = [
    (Icons.local_library_outlined, Icons.local_library, 'Início'),
    (Icons.lightbulb_outline, Icons.lightbulb, 'Memorizar'),
    (Icons.military_tech_outlined, Icons.military_tech, 'Conquista'),
    (Icons.person_outline, Icons.person, 'Perfil'),
  ];

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final p = context.pal;
    if (!store.loaded) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    const pages = [HomePage(), MemorizePage(), AchievementsPage(), ProfilePage()];
    return Scaffold(
      extendBody: true,
      body: IndexedStack(index: _tab, children: pages),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: p.dark ? p.card : const Color(0xFFF0EFED),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 10)],
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 66,
            child: Row(children: [
              for (var i = 0; i < _icons.length; i++)
                Expanded(
                  child: Semantics(
                    label: _icons[i].$3,
                    button: true,
                    selected: i == _tab,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => setState(() => _tab = i),
                      child: Center(
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          width: i == _tab ? 54 : 40,
                          height: i == _tab ? 54 : 40,
                          transform: Matrix4.translationValues(0, i == _tab ? -10 : 0, 0),
                          decoration: BoxDecoration(
                            color: i == _tab ? p.primary : Colors.transparent,
                            shape: BoxShape.circle,
                            boxShadow: i == _tab ? const [BoxShadow(color: Colors.black26, blurRadius: 8, offset: Offset(0, 3))] : null,
                          ),
                          child: Icon(i == _tab ? _icons[i].$2 : _icons[i].$1,
                              size: 28, color: i == _tab ? Colors.white : p.muted),
                        ),
                      ),
                    ),
                  ),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}
