import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/prefs.dart';
import '../../core/text.dart' show plural;
import '../../core/theme.dart';
import '../../core/when.dart';
import '../../core/widgets.dart';
import '../../data/library_store.dart';
import '../../domain/library_query.dart';
import '../../domain/medals.dart';
import '../../domain/rewind.dart' show openRewinds;
import '../../domain/series.dart';
import '../../domain/stats.dart';
import '../../services/auto_backup.dart';
import '../achievements/medals_page.dart';
import '../achievements/seal.dart';
import '../books/calendar_page.dart';
import '../../domain/favorites.dart';
import '../home/home_rewind.dart';
import '../rewind/favorites_page.dart';
import '../rewind/rewind_page.dart';
import '../classes/explore_page.dart';
import '../diagnostics/diagnostics_page.dart';
import '../goals/goals_page.dart';
import '../notes/memorize_page.dart' show NotesPage;
import '../organize/ai_hub_page.dart';
import '../organize/index_page.dart';
import '../organize/organize_pages.dart';
import '../organize/series_page.dart';
import '../settings/backup_page.dart';
import '../settings/export_page.dart';
import '../settings/import_page.dart';
import '../settings/settings_page.dart';
import '../shelves/locator_page.dart';
import '../shelves/shelves_page.dart';
import '../stats/stats_page.dart';
import 'about_page.dart';
import '../settings/developer_page.dart';

/// Aba "Perfil": a pessoa em números e a porta para tudo o que não está nas
/// outras abas, cada linha já contando como vão as coisas.
class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final backup = context.watch<AutoBackup?>();
    final s = store.snap;
    final now = DateTime.now();
    final t = totals(s, const DateRange.all()), y = totals(s, DateRange.year(now.year));
    final goal = store.yearGoal(now.year, now: now), next = store.yearGoal(now.year + 1, now: now);
    final run = streak(s, now).current;
    final medals = medalStates(s);
    final won = [for (final m in medals) if (m.done) m]
      ..sort((a, b) => (b.won!.at ?? DateTime(1900)).compareTo(a.won!.at ?? DateTime(1900)));
    final series = seriesViews(s);
    final underway = series.where((v) => v.started && !v.complete).length;
    final loose = const BookFilter(unplaced: true).apply(s).length;
    final owned = s.library.length;
    String? count(int n, String one, String many) => n == 0 ? null : plural(n, one, many);
    return Column(children: [
      CurvedHeader(
        title: store.readerName.isEmpty ? 'Meu perfil' : store.readerName,
        actions: [
          IconButton(tooltip: store.readerName.isEmpty ? 'Dizer o seu nome' : 'Trocar o nome', icon: const Icon(Icons.edit_outlined), onPressed: () => editReaderName(context)),
          IconButton(tooltip: 'Configurações', icon: const Icon(Icons.settings), onPressed: () => _go(context, const SettingsPage())),
        ],
        bottom: Padding(
          padding: const EdgeInsets.only(right: 12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _Stat('$owned', owned == 1 ? 'livro' : 'livros'),
            _Stat('${t.books}', t.books == 1 ? 'lido' : 'lidos'),
            _Stat(t.seconds == 0 ? '0 h' : Fmt.span(t.seconds), 'lendo'),
            _Stat('${s.notes.length}', s.notes.length == 1 ? 'nota' : 'notas'),
          ]),
        ),
      ),
      Expanded(
        child: ListView(padding: EdgeInsets.fromLTRB(16, 12, 16, bottomGap(context, 100)), children: [
          _Group('Leitura', [
            _Line(Icons.bar_chart, 'Estatísticas', const StatsPage(),
                sub: y.books == 0 && y.pages == 0
                    ? 'Livros, páginas, horas e idiomas'
                    : 'Em ${now.year}: ${[if (y.books > 0) plural(y.books, 'livro', 'livros'), '${Fmt.number(y.pages)} páginas'].join(' e ')}'),
            _Line(Icons.flag_outlined, 'Metas', const GoalsPage(),
                sub: goal != null
                    ? '${y.books} de ${plural(goal.books, 'livro', 'livros')} em ${now.year}'
                    : next != null
                        ? '${plural(next.books, 'livro', 'livros')} em ${next.year}'
                        : 'Quantos e quais livros ler no ano'),
            _Line(Icons.calendar_month_outlined, 'Calendário', const CalendarPage(),
                sub: run > 1 ? '$run dias seguidos de leitura' : 'O que você leu em cada dia'),
            if (openRewinds(s, now).firstOrNull case final y?)
              _Line(Icons.auto_awesome_outlined, 'Retrospectiva', RewindPage(year: y), sub: 'A história de $y'),
            _Line(Icons.emoji_events_outlined, 'Favoritos do ano', FavoritesPage(year: favoritesYear(s, now)),
                sub: switch (pickedFavorites(s, favoritesYear(s, now)).length) {
                  0 => 'Escolha os cinco melhores de ${favoritesYear(s, now)}',
                  final n => '${plural(n, 'livro escolhido', 'livros escolhidos')} em ${favoritesYear(s, now)}',
                }),
            _Line(Icons.sticky_note_2_outlined, 'Notas', const NotesPage(), sub: count(s.notes.length, 'nota guardada, para reler e rever', 'notas guardadas, para reler e rever') ?? 'Trechos, ideias e resenhas dos seus livros'),
            _Line(Icons.military_tech_outlined, 'Medalhas', const MedalsPage(),
                sub: won.isEmpty ? 'A primeira vem com o primeiro livro' : '${won.length} de ${medals.length}',
                trailing: won.isEmpty ? null : _Seals(won.take(3).toList())),
          ]),
          _Group('Acervo', [
            _Line(Icons.search, 'Localizador', const LocatorPage(),
                sub: loose > 0 && loose < owned ? plural(loose, 'livro ainda sem lugar', 'livros ainda sem lugar') : 'Onde está cada livro'),
            _Line(Icons.shelves, 'Estantes', const ShelvesPage(),
                sub: s.shelves.isEmpty
                    ? 'Monte as estantes da sua casa'
                    : '${plural(s.bookcases.length, 'estante', 'estantes')}, ${plural(s.shelves.length, 'prateleira', 'prateleiras')}'),
            _Line(Icons.format_list_numbered, 'Séries', const SeriesPage(),
                sub: underway > 0 ? '$underway em andamento' : count(series.length, 'série', 'séries') ?? 'Volumes em ordem e os que faltam'),
            _Line(Icons.collections_bookmark_outlined, 'Coleções', const CollectionsPage(),
                sub: count(s.collections.length, 'coleção', 'coleções') ?? 'Livros juntos do seu jeito'),
            _Line(Icons.category_outlined, 'Classificações', const ExplorePage(),
                sub: switch (s.books.where((b) => s.classesOf(b.id).isNotEmpty).length) {
                  0 => 'Gêneros, movimentos, temas e estilos',
                  final n => plural(n, 'livro classificado', 'livros classificados'),
                }),
            _Line(Icons.sell_outlined, 'Tags', const TagsPage(), sub: count(s.freeTags.length, 'tag', 'tags') ?? 'Assuntos, indicações e o que mais quiser'),
            const _Line(Icons.sort_by_alpha, 'Autores, editoras e idiomas', IndexPage(), sub: 'O índice da biblioteca'),
          ]),
          _Group('Dados', [
            _Line(Icons.backup_outlined, 'Cópia de segurança', const BackupPage(),
                sub: backup?.last == null ? 'Nenhuma ainda' : 'A última foi ${momentName(backup!.last!)}'),
            const _Line(Icons.file_download_outlined, 'Trazer uma biblioteca', ImportPage(), sub: 'De outro app, de uma planilha ou com ajuda de uma IA'),
            const _Line(Icons.auto_awesome_outlined, 'Organizar com IA', AiHubPage(), sub: 'Séries, tradução, países, temas e o que faltar nas fichas'),
            const _Line(Icons.file_upload_outlined, 'Exportar', ExportPage(), sub: 'Livros e notas em arquivos abertos'),
          ]),
          _Group('Aplicativo', [
            const _Line(Icons.settings_outlined, 'Configurações', SettingsPage()),
            const _Line(Icons.bug_report_outlined, 'Diagnóstico do leitor', DiagnosticsPage(), sub: 'O registro técnico da câmera'),
            if (store.devMode) const _Line(Icons.developer_mode, 'Opções de desenvolvedor', DeveloperPage(), sub: 'Ferramentas que não são do dia a dia'),
            const _Line(Icons.info_outline, 'Sobre o Biblio', AboutPage(), sub: 'Como nasceu e a quem é dedicado'),
          ]),
        ]),
      ),
    ]);
  }
}

void _go(BuildContext c, Widget w) => Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => w));

class _Stat extends StatelessWidget {
  final String value, label;
  const _Stat(this.value, this.label);
  @override
  Widget build(BuildContext context) => Expanded(
        // O número e o nome dele são uma coisa só para o leitor de tela.
        child: MergeSemantics(
          child: Padding(
            // "30 min" ocupa a coluna inteira e encostava no número seguinte.
            padding: const EdgeInsets.only(right: 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(value,
                  maxLines: 1,
                  style: context.display(const TextStyle(color: Colors.white, fontSize: 25, height: 1.2, fontWeight: FontWeight.w600))),
            ),
            Text(label, style: TextStyle(color: context.pal.soft, fontSize: 13.5)),
          ])),
        ),
      );
}

class _Group extends StatelessWidget {
  final String title;
  final List<Widget> lines;
  const _Group(this.title, this.lines);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
            child: Text(title, style: context.display(TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: context.pal.text))),
          ),
          SoftCard(padding: const EdgeInsets.symmetric(vertical: 6), child: Column(children: lines)),
        ]),
      );
}

class _Line extends StatelessWidget {
  final IconData icon;
  final String title;
  final Widget page;
  final String? sub;
  final Widget? trailing;
  const _Line(this.icon, this.title, this.page, {this.sub, this.trailing});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return InkWell(
      onTap: () => _go(context, page),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 54),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 7, 12, 7),
          child: Row(children: [
            Icon(icon, size: 23, color: p.accent),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: TextStyle(fontSize: 16, color: p.text)),
                if (sub != null) Text(sub!, style: TextStyle(fontSize: 13.5, height: 1.3, color: p.muted)),
              ]),
            ),
            const SizedBox(width: 8),
            ?trailing,
            Icon(Icons.chevron_right, size: 20, color: p.muted.withValues(alpha: .7)),
          ]),
        ),
      ),
    );
  }
}

/// As últimas medalhas, lado a lado: o número de cada uma fica à vista.
class _Seals extends StatelessWidget {
  final List<MedalState> medals;
  const _Seals(this.medals);
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          for (final m in medals) Padding(padding: const EdgeInsets.only(left: 3), child: MedalSeal.of(m, size: 30)),
        ]),
      );
}
