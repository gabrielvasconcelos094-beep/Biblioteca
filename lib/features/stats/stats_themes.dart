import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/country_field.dart' show Flag;
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/classes.dart';
import '../../domain/origins.dart';
import '../../domain/vocabulary.dart';
import '../books/book_list_page.dart';
import '../classes/class_page.dart';
import '../classes/class_picker.dart' show openPage;
import '../classes/explore_page.dart';
import '../organize/index_page.dart' show FannedCovers;
import 'charts.dart';
import 'stats_origins.dart' show WorldCard;
import 'stats_page.dart';

/// Números > Temas: do que são feitos os livros, e o que combina com o quê.
class ThemesSection extends StatefulWidget {
  final Period period;
  const ThemesSection({super.key, required this.period});
  @override
  State<ThemesSection> createState() => _ThemesSectionState();
}

class _ThemesSectionState extends State<ThemesSection> {
  bool _whole = false;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final p = context.pal;
    final all = widget.period.kind == PeriodKind.all;
    final books = _whole ? s.books : originsOf(s, widget.period.range).all;
    final pic = classPicture(s, books);
    final n = pic.classified.length;
    final todo = withoutClasses(s).length;
    final pairs = strongPairs(pic);
    final again = rereadTags(pic);
    final where = _whole ? 'na biblioteca' : all ? 'entre os lidos' : 'entre os lidos em ${widget.period.label.toLowerCase()}';

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
        child: Wrap(spacing: 8, children: [
          for (final (v, t) in [(false, all ? 'Tudo o que li' : 'Lidos no período'), (true, 'Toda a biblioteca')])
            ChoiceChip(label: Text(t), selected: _whole == v, showCheckmark: false, onSelected: (_) => setState(() => _whole = v)),
        ]),
      ),
      if (n == 0)
        StatCard(
          title: 'Do que você lê',
          says: books.isEmpty
              ? 'Nenhum livro terminado neste período.'
              : 'Nenhum livro classificado $where. Com gênero, movimento e temas marcados, esta página mostra o que se repete, o que anda junto e o que você avalia melhor.',
          child: todo == 0 ? null : FilledButton(onPressed: () => openPage(context, const ToClassifyPage()), child: const Text('Classificar os livros')),
        )
      else ...[
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 2, 4, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (portrait(pic) case final t?) Text(t, style: context.display(TextStyle(fontSize: 22, height: 1.28, fontWeight: FontWeight.w600, color: p.text))),
            const SizedBox(height: 6),
            Text('${n == books.length ? (n == 1 ? 'O único livro está classificado' : 'Os $n livros estão classificados') : '$n de ${books.length} livros classificados'} $where.', style: TextStyle(color: p.muted)),
            Wrap(spacing: 12, children: [
              TextButton(
                style: TextButton.styleFrom(padding: EdgeInsets.zero),
                onPressed: () => openPage(context, const ExplorePage()),
                child: const Text('Explorar e combinar'),
              ),
              if (todo > 0)
                TextButton(
                  style: TextButton.styleFrom(padding: EdgeInsets.zero),
                  onPressed: () => openPage(context, const ToClassifyPage()),
                  child: Text(todo == 1 ? 'Classificar o que falta' : 'Classificar os $todo que faltam'),
                ),
            ]),
          ]),
        ),
        RankingCard(pic, title: 'O que mais aparece'),
        if (n >= 3) CrossCard(books: pic.classified),
        if (pairs.isNotEmpty)
          StatCard(
            title: 'O que anda junto',
            says: 'Pares que se repetem nos mesmos livros mais do que seria por acaso',
            child: Column(children: [for (final x in pairs) _Pair(x)]),
          ),
        BestCard(pic),
        if (again.isNotEmpty)
          StatCard(
            title: 'O que você quer reler',
            says: 'O que pesa mais entre os livros marcados com “Pretendo reler”',
            child: Column(children: [
              for (final x in again)
                BarRow(
                  label: x.count.tag.name,
                  value: '${x.again.length} de ${x.count.books.length}',
                  fraction: x.again.length / x.count.books.length,
                  onTap: () => _open(context, x.again, '${x.count.tag.name}, para reler'),
                ),
            ]),
          ),
      ],
    ]);
  }
}

void _open(BuildContext context, List<BookRow> books, String title) =>
    openPage(context, BookListPage(filter: BookFilter(only: {for (final b in books) b.id}), title: title));

/// As dimensões em chips, todas à vista.
class _Dimensions extends StatelessWidget {
  final List<TagCategoryRow> dims;
  final TagCategoryRow picked;
  final ValueChanged<TagCategoryRow> onPick;
  const _Dimensions(this.dims, this.picked, this.onPick);
  @override
  Widget build(BuildContext context) => Wrap(spacing: 8, runSpacing: -6, children: [
        for (final d in dims) ChoiceChip(label: Text(shortName(d)), selected: d.id == picked.id, showCheckmark: false, onSelected: (_) => onPick(d)),
      ]);
}

/// A distribuição de um conjunto de livros, uma dimensão por vez. A mesma nas
/// estatísticas e nas metas.
class RankingCard extends StatefulWidget {
  final ClassPicture picture;
  final String title;
  final String? says;

  /// Tocar mostra só os livros deste conjunto (os "da meta de 2026"), e não a página da
  /// classificação na biblioteca inteira.
  final String? only;
  const RankingCard(this.picture, {super.key, required this.title, this.says, this.only});
  @override
  State<RankingCard> createState() => _RankingCardState();
}

class _RankingCardState extends State<RankingCard> {
  String? _code;
  bool _all = false;
  static const _few = 7;

  @override
  Widget build(BuildContext context) {
    final pic = widget.picture, s = pic.s;
    final dims = [for (final d in s.dimensions) if (pic.of(d).isNotEmpty) d];
    if (dims.isEmpty) return const SizedBox.shrink();
    final dim = dims.where((d) => '${d.id}' == _code).firstOrNull ?? dims.where((d) => d.code == kDimTheme).firstOrNull ?? dims.first;
    final list = pic.of(dim), over = pic.covered[dim.id]!;
    final shown = _all || list.length <= _few + 1 ? list : list.take(_few).toList();
    return StatCard(
      title: widget.title,
      says: widget.says,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _Dimensions(dims, dim, (d) => setState(() => (_code = '${d.id}', _all = false))),
        const SizedBox(height: 6),
        for (final t in shown)
          BarRow(
            label: t.tag.name,
            value: plural(t.books.length, 'livro', 'livros'),
            fraction: t.books.length / list.first.books.length,
            onTap: () => widget.only == null ? openPage(context, ClassPage(ids: {t.tag.id})) : _open(context, t.books, '${t.tag.name}, ${widget.only}'),
          ),
        if (list.length > shown.length || _all)
          TextButton(onPressed: () => setState(() => _all = !_all), child: Text(_all ? 'Mostrar menos' : 'Ver as ${list.length}')),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
              over == 1 ? 'Um livro tem alguma destas.' : '$over livros têm alguma destas, e um livro pode ter várias.',
              style: TextStyle(color: context.pal.muted, fontSize: 12.5)),
        ),
      ]),
    );
  }
}

/// Dois critérios cruzados: em cada encontro, quantos livros.
class CrossCard extends StatefulWidget {
  final List<BookRow> books;
  const CrossCard({super.key, required this.books});
  @override
  State<CrossCard> createState() => _CrossCardState();
}

class _CrossCardState extends State<CrossCard> {
  CrossAxis? _row, _col;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final p = context.pal;
    final all = [for (final d in s.dimensions) CrossAxis.dimension(d), ...CrossAxis.facts];
    final can = [for (final a in all) if (widget.books.any((b) => a.of(s, b).isNotEmpty)) a];
    final rows = [for (final a in can) if (a.dimension != null) a];
    if (rows.isEmpty || can.length < 2) return const SizedBox.shrink();
    final row = rows.contains(_row) ? _row! : rows.where((a) => a.dimension!.code == kDimTheme).firstOrNull ?? rows.first;
    final cols = [for (final a in can) if (a != row || a.dimension?.code == kDimTheme) a];
    final col = cols.contains(_col) ? _col! : [CrossAxis.country, CrossAxis.century].where(cols.contains).firstOrNull ?? cols.first;
    final t = crossTable(s, widget.books, row, col);
    final star = t.standout(widget.books.length);

    Widget pick(String label, CrossAxis now, List<CrossAxis> of, ValueChanged<CrossAxis> go) => Expanded(
          child: DropdownButtonFormField<CrossAxis>(
            key: ValueKey('$label${now.key}'),
            initialValue: now,
            isExpanded: true,
            decoration: InputDecoration(labelText: label, isDense: true),
            items: [for (final a in of) DropdownMenuItem(value: a, child: Text(a.name, overflow: TextOverflow.ellipsis))],
            onChanged: (v) => v == null ? null : go(v),
          ),
        );
    return StatCard(
      title: 'O que combina com o quê',
      says: star == null
          ? 'Toque num encontro para ver os livros'
          : '${t.rows[star.row].$2} e ${col == CrossAxis.century ? 'século ' : ''}${t.cols[star.col].$2} se encontram mais do que o esperado: ${t.at(star.row, star.col).length} livros.',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          pick('Linhas', row, rows, (v) => setState(() => _row = v)),
          const SizedBox(width: 10),
          pick('Colunas', col, cols, (v) => setState(() => _col = v)),
        ]),
        const SizedBox(height: 16),
        if (t.isEmpty) Text('Nenhum livro tem os dois dados.', style: TextStyle(color: p.muted)) else CrossGrid(t, col: col),
      ]),
    );
  }
}

class CrossGrid extends StatelessWidget {
  final CrossTable table;
  final CrossAxis col;
  const CrossGrid(this.table, {super.key, required this.col});

  static const _cell = 44.0, _gap = 2.0;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.5);
    final short = col.timed, flags = col == CrossAxis.country;
    final headH = (short ? 26.0 : flags ? 40.0 : 104.0) * scale;
    final most = table.most;
    final ground = Color.lerp(p.card, p.muted, p.dark ? .12 : .09)!;
    final low = Color.lerp(p.card, p.mark, .16)!;

    Widget head(String key, String name) => SizedBox(
          width: _cell + _gap,
          height: headH,
          child: flags
              ? Center(child: Tooltip(message: name, child: Semantics(label: name, child: ExcludeSemantics(child: Flag(key, size: 30)))))
              : short
                  ? Center(child: Text(name, maxLines: 1, softWrap: false, overflow: TextOverflow.visible, style: TextStyle(color: p.muted, fontSize: 12)))
                  : Align(
                      alignment: Alignment.bottomCenter,
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: RotatedBox(
                          quarterTurns: 3,
                          child: Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.muted, fontSize: 12, height: 1.15)),
                        ),
                      ),
                    ),
        );

    Widget cell(int r, int c) {
      final l = table.at(r, c);
      final self = table.rows[r].$1 == table.cols[c].$1;
      final fill = l.isEmpty ? ground : Color.lerp(low, p.mark, most <= 1 ? .45 : (l.length - 1) / (most - 1))!;
      final ink = ThemeData.estimateBrightnessForColor(fill) == Brightness.dark ? Colors.white : const Color(0xFF1B1B1B);
      return Padding(
        padding: const EdgeInsets.only(right: _gap, bottom: _gap),
        child: Semantics(
          label: self ? null : '${table.rows[r].$2} e ${table.cols[c].$2}: ${plural(l.length, 'livro', 'livros')}',
          button: l.isNotEmpty,
          excludeSemantics: true,
          onTap: l.isEmpty ? null : () => _open(context, l, '${table.rows[r].$2} e ${table.cols[c].$2}'),
          child: Material(
            color: self ? Colors.transparent : fill,
            borderRadius: BorderRadius.circular(6),
            child: InkWell(
              borderRadius: BorderRadius.circular(6),
              onTap: l.isEmpty ? null : () => _open(context, l, '${table.rows[r].$2} e ${table.cols[c].$2}'),
              child: SizedBox(
                width: _cell,
                height: _cell,
                child: l.isEmpty ? null : Center(child: Text('${l.length}', style: TextStyle(color: ink, fontWeight: FontWeight.w600))),
              ),
            ),
          ),
        ),
      );
    }

    // Os nomes ficam; só as colunas rolam.
    return LayoutBuilder(
      builder: (_, box) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
          width: (box.maxWidth * .34).clamp(92.0, 150.0),
          child: Column(children: [
            SizedBox(height: headH),
            for (final (_, name, _) in table.rows)
              SizedBox(
                height: _cell + _gap,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Text(name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textScaler: TextScaler.linear(scale.clamp(1.0, 1.25)),
                        style: TextStyle(color: p.text, fontSize: 13, height: 1.15)),
                  ),
                ),
              ),
          ]),
        ),
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [for (final (k, name, _) in table.cols) head(k, name)]),
              for (var r = 0; r < table.rows.length; r++) Row(children: [for (var c = 0; c < table.cols.length; c++) cell(r, c)]),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _Pair extends StatelessWidget {
  final TagPair x;
  const _Pair(this.x);
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => openPage(context, ClassPage(ids: {x.a.id, x.b.id})),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(children: [
          FannedCovers(x.books.take(3).toList()),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${x.a.name} e ${x.b.name}', style: TextStyle(color: p.text, fontWeight: FontWeight.w600)),
              Text('Juntas em ${x.books.length} livros', style: TextStyle(color: p.muted, fontSize: 13)),
            ]),
          ),
          Icon(Icons.chevron_right, size: 20, color: p.muted),
        ]),
      ),
    );
  }
}

/// As mais bem avaliadas, sempre com o número de notas ao lado.
class BestCard extends StatefulWidget {
  final ClassPicture picture;
  const BestCard(this.picture, {super.key});
  @override
  State<BestCard> createState() => _BestCardState();
}

class _BestCardState extends State<BestCard> {
  int? _dim;
  bool _all = false;
  @override
  Widget build(BuildContext context) {
    final pic = widget.picture, s = pic.s;
    final by = {for (final d in s.dimensions) d: ratedTags(pic, d)}..removeWhere((_, l) => l.length < 2);
    if (by.isEmpty) return const SizedBox.shrink();
    final dims = by.keys.toList();
    final dim = dims.where((d) => d.id == _dim).firstOrNull ?? dims.where((d) => d.code == kDimTheme).firstOrNull ?? dims.first;
    final list = by[dim]!, shown = _all ? list : list.take(6).toList();
    return StatCard(
      title: 'O que você avalia melhor',
      says: 'Só com três notas ou mais. Entre médias parecidas, vem antes a que tem mais livros avaliados',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _Dimensions(dims, dim, (d) => setState(() => (_dim = d.id, _all = false))),
        const SizedBox(height: 6),
        for (final r in shown)
          BarRow(
            label: r.count.tag.name,
            value: decimal(r.mean),
            fraction: r.mean / 5,
            detail: '${r.rated.length} avaliados${r.count.books.length > r.rated.length ? ' de ${r.count.books.length}' : ''}',
            onTap: () => openPage(context, ClassPage(ids: {r.count.tag.id})),
          ),
        if (list.length > 6) TextButton(onPressed: () => setState(() => _all = !_all), child: Text(_all ? 'Mostrar menos' : 'Ver as ${list.length}')),
      ]),
    );
  }
}

/// Do que é feita uma meta: as mesmas classificações, sobre os livros dela.
class GoalPortrait extends StatelessWidget {
  final List<BookRow> books;
  final int year;
  const GoalPortrait(this.books, {super.key, required this.year});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final pic = classPicture(s, books);
    final o = originsOfBooks(books), n = pic.classified.length;
    final fresh = newCountries(s, books, year);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (n > 0)
        RankingCard(pic,
            title: 'Do que é feita esta meta',
            only: 'na meta de $year',
            says: [?portrait(pic), if (n < books.length) '$n de ${books.length} livros classificados.', 'Toque para ver os livros da meta.'].join(' ').trim()),
      if (o.countries.isNotEmpty)
        WorldCard(
          o,
          title: 'O mapa desta meta',
          about: (l) => plural(l.length, 'livro na meta', 'livros na meta'),
          fresh: fresh,
          freshText: fresh.length == 1 ? 'Um país novo: você nunca tinha lido nada dele antes de $year.' : '${fresh.length} países novos: você nunca tinha lido nada deles antes de $year.',
        ),
    ]);
  }
}
