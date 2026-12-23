import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/prefs.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/library_store.dart';
import '../../domain/stats.dart';
import '../books/book_list_page.dart';
import '../books/calendar_page.dart';
import '../books/rewind_page.dart';
import '../achievements/medals_page.dart';
import '../diagnostics/diagnostics_page.dart';
import '../goals/goals_page.dart';
import '../organize/organize_pages.dart';
import '../settings/backup_page.dart';
import '../settings/export_page.dart';
import '../settings/import_page.dart';
import '../settings/settings_page.dart';
import '../shelves/locator_page.dart';
import '../shelves/shelves_page.dart';
import '../stats/stats_page.dart';

/// Aba "Perfil": resumo, atalhos e configurações.
class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  void _go(BuildContext c, Widget w) => Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => w));

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final t = totals(s, const DateRange.all());
    final p = context.pal;
    Widget tile(IconData i, String t, Widget page, {String? sub}) => ListTile(
          leading: Icon(i, color: p.primary),
          title: Text(t),
          subtitle: sub == null ? null : Text(sub),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _go(context, page),
        );
    return Column(children: [
      CurvedHeader(
        title: 'Meu perfil',
        subtitle: 'Ler é uma forma de ficar melhor.',
        actions: [IconButton(tooltip: 'Configurações', icon: const Icon(Icons.settings), onPressed: () => _go(context, const SettingsPage()))],
        bottom: Row(children: [
          _stat(context, '${s.books.length}', 'livros'),
          _stat(context, '${t.books}', 'lidos'),
          _stat(context, Fmt.duration(t.seconds), 'lendo'),
          _stat(context, '${s.notes.length}', 'notas'),
        ]),
      ),
      Expanded(
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 100), children: [
          Card(child: Column(children: [
            tile(Icons.bar_chart, 'Estatísticas', const StatsPage(), sub: 'Geral e por idioma'),
            tile(Icons.flag_outlined, 'Metas anuais', const GoalsPage(), sub: 'Ritmo do ano e ficha de ${DateTime.now().year + 1}'),
            tile(Icons.calendar_month_outlined, 'Calendário de leitura', const CalendarPage()),
            tile(Icons.auto_awesome_outlined, 'Retrospectiva', RewindPage(year: DateTime.now().year)),
            tile(Icons.military_tech_outlined, 'Medalhas', const MedalsPage()),
          ])),
          const SizedBox(height: 10),
          Card(child: Column(children: [
            tile(Icons.search, 'Localizador', const LocatorPage(), sub: 'Onde está cada livro'),
            tile(Icons.shelves, 'Estantes e prateleiras', const ShelvesPage()),
            tile(Icons.collections_bookmark_outlined, 'Coleções', const CollectionsPage()),
            tile(Icons.format_list_numbered, 'Séries', const SeriesPage()),
            tile(Icons.sell_outlined, 'Tags', const TagsPage()),
            tile(Icons.menu_book, 'Todos os livros', const BookListPage(filter: BookFilter(), title: 'Todos os livros')),
          ])),
          const SizedBox(height: 10),
          Card(child: Column(children: [
            tile(Icons.backup_outlined, 'Backup e restauração', const BackupPage()),
            tile(Icons.file_download_outlined, 'Exportar', const ExportPage()),
            tile(Icons.file_upload_outlined, 'Importar', const ImportPage()),
          ])),
          const SizedBox(height: 10),
          Card(child: Column(children: [
            tile(Icons.settings_outlined, 'Configurações', const SettingsPage()),
            tile(Icons.bug_report_outlined, 'Diagnóstico do leitor', const DiagnosticsPage(), sub: 'Registro técnico para testes em aparelho'),
            ListTile(
              leading: Icon(Icons.info_outline, color: p.primary),
              title: const Text('Sobre'),
              onTap: () => showAboutDialog(
                context: context,
                applicationName: 'Biblioteca',
                applicationVersion: '1.1.0',
                applicationLegalese: 'Aplicativo independente de organização de leitura. Dados guardados somente neste aparelho.',
              ),
            ),
          ])),
        ]),
      ),
    ]);
  }

  Widget _stat(BuildContext c, String v, String l) {
    final fg = c.pal.onPrimary;
    return Expanded(
      child: Column(children: [
        Text(v, style: TextStyle(color: fg, fontSize: 18, fontWeight: FontWeight.w800)),
        Text(l, style: TextStyle(color: fg.withValues(alpha: .8), fontSize: 11)),
      ]),
    );
  }
}
