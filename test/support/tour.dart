// Todas as telas, abertas sobre a biblioteca de exemplo.
import 'package:biblioteca/features/achievements/medals_page.dart';
import 'package:biblioteca/features/books/book_edit_page.dart';
import 'package:biblioteca/features/books/calendar_page.dart';
import 'package:biblioteca/features/books/random_draw_page.dart';
import 'package:biblioteca/features/books/rewind_page.dart';
import 'package:biblioteca/features/goals/goals_page.dart';
import 'package:biblioteca/features/notes/memorize_page.dart';
import 'package:biblioteca/features/notes/note_edit_page.dart';
import 'package:biblioteca/features/library/library_view.dart';
import 'package:biblioteca/features/organize/index_page.dart';
import 'package:biblioteca/features/organize/organize_pages.dart';
import 'package:biblioteca/core/prefs.dart';
import 'package:biblioteca/features/profile/profile_page.dart';
import 'package:biblioteca/features/settings/data_pages.dart';
import 'package:biblioteca/features/settings/settings_page.dart';
import 'package:biblioteca/features/timer/reading_timer_page.dart';
import 'package:biblioteca/features/books/book_detail_page.dart';
import 'package:biblioteca/features/books/book_list_page.dart';
import 'package:biblioteca/features/shell/main_shell.dart';
import 'package:biblioteca/features/shelves/locator_page.dart';
import 'package:biblioteca/features/shelves/shelf_page.dart';
import 'package:biblioteca/features/shelves/shelves_page.dart';
import 'package:biblioteca/features/stats/language_page.dart';
import 'package:biblioteca/features/stats/stats_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'screens.dart';

class TourScreen {
  final String name;
  final Widget Function(Screens s) page;
  final List<double> scroll;
  final Future<void> Function(Screens s)? before;
  final Future<void> Function(WidgetTester t, Screens s)? then;
  const TourScreen(this.name, this.page, {this.scroll = const [], this.before, this.then});

  Future<void> visit(WidgetTester t, Screens s) async {
    final b = before;
    if (b != null) await t.runAsync(() => b(s));
    await s.show(t, page(s));
    await s.shot(t, name);
    for (var i = 0; i < scroll.length; i++) {
      await t.drag(find.byType(Scrollable).first, Offset(0, -scroll[i]));
      await s.settle(t, 3);
      await s.shot(t, '${name}_${i + 2}');
    }
    await then?.call(t, s);
    await s.close(t);
  }
}

final tourScreens = <TourScreen>[
  TourScreen('inicio', (_) => const MainShell(), scroll: [760, 760]),
  TourScreen('livro_lendo', (s) => BookDetailPage(bookId: s.ids['Crime e Castigo']!), scroll: [700, 700]),
  TourScreen('livro_lido', (s) => BookDetailPage(bookId: s.ids['Dom Casmurro']!), scroll: [700]),
  TourScreen('lista', (_) => const BookListPage(filter: BookFilter(), title: 'Minha biblioteca')),
  TourScreen('biblioteca', (_) => const MainShell(), then: (t, s) async {
    await t.tap(find.text('Biblioteca').last);
    await s.settle(t);
    await s.shot(t, 'biblioteca');
    await t.longPress(find.byType(BookCell).first);
    await s.settle(t, 2);
    await s.shot(t, 'biblioteca_selecao');
    await t.tap(find.byTooltip('Sair da seleção'));
    await s.settle(t, 2);
    await t.tap(find.byTooltip('Filtrar'));
    await s.settle(t, 3);
    await s.shot(t, 'biblioteca_filtros');
  }),
  for (final v in ['list', 'spines'])
    TourScreen('lista_$v', (_) => const BookListPage(filter: BookFilter(), title: 'Minha biblioteca'),
        before: (s) => s.store.setLibraryView(v)),
  TourScreen('indices', (_) => const IndexPage()),
  TourScreen('estantes', (_) => const ShelvesPage(), scroll: [500]),
  TourScreen('estante', (s) => BookcasePage(bookcaseId: s.store.snap.bookcases.first.id)),
  TourScreen('prateleira', (s) => ShelfPage(shelfId: s.store.snap.shelves.first.id), then: (t, s) async {
    await t.tap(find.text('Pôr livros'));
    await s.settle(t);
    await s.shot(t, 'por_livros');
  }),
  TourScreen('localizador', (_) => const LocatorPage(), then: (t, s) async {
    await t.enterText(find.byType(TextField), 'machado');
    await s.settle(t);
    await s.shot(t, 'localizador_achado');
  }),
  TourScreen('estatisticas', (_) => const StatsPage(), scroll: [800, 800, 800]),
  TourScreen('estatisticas_mes', (_) => const StatsPage(), then: (t, s) async {
    await t.tap(find.text('${DateTime.now().year}').first);
    await s.settle(t);
    await s.shot(t, 'estatisticas_periodo');
    final m = find.widgetWithText(ActionChip, 'Dezembro');
    await t.ensureVisible(m);
    await s.settle(t, 2);
    await t.tap(m);
    await s.settle(t);
    await s.shot(t, 'estatisticas_mes');
  }),
  TourScreen('estatisticas_todos', (_) => const StatsPage(), then: (t, s) async {
    await t.tap(find.text('${DateTime.now().year}').first);
    await s.settle(t);
    final all = find.text('Ver todos os anos');
    await t.ensureVisible(all);
    await s.settle(t, 2);
    await t.tap(all);
    await s.settle(t);
    await s.shot(t, 'estatisticas_todos');
  }),
  TourScreen('idiomas', (_) => const StatsPage(), before: (s) async {}, then: (t, s) async {
    await t.tap(find.text('Idiomas'));
    await s.settle(t);
    await s.shot(t, 'idiomas');
    for (var i = 2; i <= 3; i++) {
      await t.drag(find.byType(Scrollable).first, const Offset(0, -800));
      await s.settle(t, 3);
      await s.shot(t, 'idiomas_$i');
    }
  }),
  TourScreen('idioma_frances', (_) => const LanguagePage(code: 'fr'), scroll: [700]),
  TourScreen('acervo', (_) => const StatsPage(), then: (t, s) async {
    await t.tap(find.text('Acervo'));
    await s.settle(t);
    await s.shot(t, 'acervo');
    await t.drag(find.byType(Scrollable).first, const Offset(0, -800));
    await s.settle(t, 3);
    await s.shot(t, 'acervo_2');
  }),
  TourScreen('calendario', (_) => const CalendarPage(), scroll: [600]),
  TourScreen('metas', (_) => const GoalsPage(), scroll: [700]),
  TourScreen('retrospectiva', (_) => RewindPage(year: DateTime.now().year), then: (t, s) async {
    for (var i = 2; i <= 9; i++) {
      await t.tapAt(t.getCenter(find.byType(PageView)) + const Offset(100, 0));
      await s.settle(t, 3);
      await s.shot(t, 'retrospectiva_$i');
    }
  }),
  TourScreen('medalhas', (_) => const MedalsPage()),
  TourScreen('memorizar', (_) => const Scaffold(body: MemorizePage())),
  TourScreen('perfil', (_) => const Scaffold(body: ProfilePage()), scroll: [600]),
  TourScreen('config', (_) => const SettingsPage()),
  TourScreen('backup', (_) => const BackupPage()),
  TourScreen('importar', (_) => const ImportPage()),
  TourScreen('exportar', (_) => const ExportPage()),
  TourScreen('sortear', (_) => const RandomDrawPage()),
  TourScreen('cronometro', (s) => ReadingTimerPage(bookId: s.ids['Crime e Castigo']!)),
  TourScreen('editar', (s) => BookEditPage(bookId: s.ids['Crime e Castigo']!), scroll: [700]),
  TourScreen('nota', (s) => NoteEditPage(bookId: s.ids['Crime e Castigo']!)),
  TourScreen('colecoes', (_) => const CollectionsPage()),
  TourScreen('series', (_) => const SeriesPage()),
  TourScreen('tags', (_) => const TagsPage()),
];
