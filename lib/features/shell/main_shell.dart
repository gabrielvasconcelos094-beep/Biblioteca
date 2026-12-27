import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../data/library_store.dart';
import '../../domain/days.dart';
import '../../domain/snapshot.dart';
import '../../services/launch_actions.dart';
import '../add_book/add_book_launcher.dart';
import '../books/book_detail_page.dart';
import '../feed/feed_page.dart';
import '../home/home_page.dart';
import '../library/library_page.dart';
import '../library/library_view.dart' show GoalsOpen;
import '../notes/memorize_page.dart' show writeNote;
import '../notes/review_page.dart';
import '../profile/profile_page.dart';
import '../shelves/locator_page.dart';
import '../stats/stats_page.dart';
import '../timer/mini_timer.dart';
import '../timer/reading_timer_page.dart';
import '../timer/session_end_sheet.dart';
import '../timer/timer_state.dart';

/// Casca do app: cinco abas, o botão de adicionar e a barra da sessão em curso.
class MainShell extends StatefulWidget {
  const MainShell({super.key});
  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> with WidgetsBindingObserver {
  int _tab = 0;

  /// O dia que as telas estão mostrando.
  DateTime _day = dayOf(DateTime.now());

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  /// O app fica aberto por trás de um dia para o outro: na volta, a data, a meta do
  /// ano e os convites são os de hoje.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final today = dayOf(DateTime.now());
    if (state != AppLifecycleState.resumed || today == _day) return;
    _day = today;
    context.read<LibraryStore>().reload();
  }

  /// Abas já visitadas: as outras só são montadas quando abertas.
  final _seen = {0};
  LaunchActions? _actions;

  static const _items = [
    (Icons.local_library_outlined, Icons.local_library, 'Início'),
    (Icons.menu_book_outlined, Icons.menu_book, 'Biblioteca'),
    (Icons.insights_outlined, Icons.insights, 'Números'),
    (Icons.dynamic_feed_outlined, Icons.dynamic_feed, 'Feed'),
    (Icons.person_outline, Icons.person, 'Perfil'),
  ];
  static const _pages = [HomePage(), LibraryPage(), StatsPage(inShell: true), FeedPage(), ProfilePage()];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final a = context.read<LaunchActions?>();
    if (a == _actions) return;
    _actions?.removeListener(_launch);
    _actions = a?..addListener(_launch);
    WidgetsBinding.instance.addPostFrameCallback((_) => _launch());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _actions?.removeListener(_launch);
    super.dispose();
  }

  /// O "+" some enquanto se desce a lista, para não cobrir o que se lê, e volta ao
  /// subir. Na guia das metas ele não aparece.
  bool _adding = true, _inGoals = false;

  void _showAdd(bool v) {
    if (v != _adding && mounted) setState(() => _adding = v);
  }

  /// A aba [i], com a rolagem dela decidindo o "+". As outras, montadas por trás,
  /// também avisam que estão no topo, e não contam.
  Widget _watched(int i) => NotificationListener<ScrollMetricsNotification>(
        // Uma lista que ficou curta não rola: o botão não pode ficar escondido.
        onNotification: (n) {
          if (i == _tab && n.depth == 0 && n.metrics.axis == Axis.vertical && n.metrics.pixels <= 0) _showAdd(true);
          return false;
        },
        child: NotificationListener<ScrollNotification>(onNotification: (n) => _onScroll(i, n), child: _pages[i]),
      );

  bool _onScroll(int i, ScrollNotification n) {
    if (i != _tab || n.depth != 0 || n.metrics.axis != Axis.vertical) return false;
    if (n.metrics.pixels <= 0) {
      _showAdd(true);
    } else if (n is ScrollUpdateNotification && (n.scrollDelta ?? 0).abs() > 1) {
      _showAdd(n.scrollDelta! < 0);
    }
    return false;
  }

  void _go(int i) => setState(() {
        _adding = true;
        _tab = i;
        _seen.add(i);
      });

  /// Atende notificação, atalho do ícone ou widget.
  void _launch() {
    if (!mounted || _actions?.value == null) return;
    final store = context.read<LibraryStore>();
    if (!store.loaded) return;
    final target = _actions!.take()!;
    final nav = Navigator.of(context);
    Route<dynamic>? top;
    nav.popUntil((r) {
      top = r;
      return true;
    });
    if (target == 'scan' && top?.settings.name == kScanRoute) return; // o leitor já está na tela
    if (target == 'finish' && top?.settings.name == kEndRoute) return; // já está perguntando a página
    nav.popUntil((r) => r.isFirst);
    void open(Widget page) => nav.push(MaterialPageRoute<void>(builder: (_) => page));
    switch (target) {
      case 'scan':
        scanAndAdd(context);
      case 'search':
        searchAndAdd(context);
      case 'library':
        _go(1);
      case 'review':
        _go(3);
        openReview(context);
      case 'locate':
        open(const LocatorPage(autofocus: true));
      case 'timer' || 'read':
        // "Ler agora" sem dizer o livro: o que já está contando ou o último lido.
        final reading = store.snap.withStatus(BookStatus.reading);
        final id = store.timer?.bookId ?? (target == 'read' && reading.isNotEmpty ? lastRead(store.snap, reading).id : null);
        id == null ? _go(0) : open(ReadingTimerPage(bookId: id, autostart: target == 'read'));
      case 'finish':
        _go(0);
        if (store.timer != null) endReadingSession(context);
      case final t when t.startsWith('read:'):
        final id = int.tryParse(t.substring(5));
        id != null && store.snap.book(id) != null ? open(ReadingTimerPage(bookId: id, autostart: true)) : _go(0);
      default:
        final id = target.startsWith('book:') ? int.tryParse(target.substring(5)) : null;
        id != null && store.snap.book(id) != null ? open(BookDetailPage(bookId: id)) : _go(0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loaded = context.select<LibraryStore, bool>((s) => s.loaded);
    if (!loaded) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    return PopScope(
      // Voltar, em outra aba, leva ao Início antes de sair do app.
      canPop: _tab == 0,
      onPopInvokedWithResult: (did, _) {
        if (!did) _go(0);
      },
      child: Scaffold(
        extendBody: true,
        body: NotificationListener<GoalsOpen>(
          onNotification: (n) {
            setState(() {
              _inGoals = n.open;
              _adding = true;
            });
            return true;
          },
          child: IndexedStack(index: _tab, children: [
            for (var i = 0; i < _pages.length; i++)
              _seen.contains(i) ? TickerMode(enabled: i == _tab, child: _watched(i)) : const SizedBox.shrink(),
          ]),
        ),
        floatingActionButton: switch (_tab) {
          _ when !_adding || (_tab == 1 && _inGoals) => null,
          0 || 1 => FloatingActionButton(
              tooltip: 'Adicionar um livro',
              onPressed: () => showAddBookMenu(context),
              child: const Icon(Icons.add, size: 30),
            ),
          3 when context.select<LibraryStore, bool>((s) => s.snap.books.isNotEmpty) => FloatingActionButton(
              tooltip: 'Escrever uma nota',
              onPressed: () => writeNote(context),
              child: const Icon(Icons.edit_outlined, size: 26),
            ),
          _ => null,
        },
        bottomNavigationBar: Column(mainAxisSize: MainAxisSize.min, children: [
          const MiniTimer(),
          _NavBar(tab: _tab, items: _items, onTap: _go),
        ]),
      ),
    );
  }
}

class _NavBar extends StatelessWidget {
  final int tab;
  final List<(IconData, IconData, String)> items;
  final ValueChanged<int> onTap;
  const _NavBar({required this.tab, required this.items, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final accent = p.accent;
    final color = p.dark ? p.card : Color.lerp(p.card, Colors.white, .3)!;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: barsOver(context, bottom: color),
      child: _bar(p, accent, color),
    );
  }

  Widget _bar(AppPalette p, Color accent, Color color) {
    return Container(
      decoration: BoxDecoration(
        color: color,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 10)],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 66,
          child: Row(children: [
            for (final (i, (off, on, label)) in items.indexed)
              Expanded(
                child: Semantics(
                  label: label,
                  button: true,
                  selected: i == tab,
                  excludeSemantics: true,
                  onTap: () => onTap(i),
                  child: InkResponse(
                    onTap: () => onTap(i),
                    radius: 44,
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      // A aba ativa sobe num círculo da cor do tema.
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        curve: Curves.easeOutCubic,
                        width: i == tab ? 44 : 32,
                        height: i == tab ? 44 : 30,
                        transform: Matrix4.translationValues(0, i == tab ? -9 : 0, 0),
                        decoration: BoxDecoration(
                          color: i == tab ? p.primary : p.primary.withValues(alpha: 0),
                          shape: BoxShape.circle,
                          boxShadow: i == tab ? const [BoxShadow(color: Colors.black26, blurRadius: 8, offset: Offset(0, 3))] : null,
                        ),
                        child: Icon(i == tab ? on : off, size: 24, color: i == tab ? Colors.white : p.muted),
                      ),
                      Transform.translate(
                        offset: Offset(0, i == tab ? -5 : 0),
                        child: Text(
                          label,
                          maxLines: 1,
                          textScaler: TextScaler.noScaling,
                          style: TextStyle(
                              fontSize: 11,
                              height: 1.1,
                              color: i == tab ? accent : p.muted,
                              fontWeight: i == tab ? FontWeight.w700 : FontWeight.w500),
                        ),
                      ),
                    ]),
                  ),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}
