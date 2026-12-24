import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/cloth.dart';
import '../../core/countries.dart';
import '../../core/country_field.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../core/world_map.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/origins.dart';
import '../../domain/ratings.dart';
import '../books/book_detail_page.dart';
import '../books/book_list_page.dart';
import 'charts.dart';
import 'fill_origins_page.dart';
import 'stats_page.dart';
import 'stats_reading.dart' show CoverStrip;

/// De onde e de quando vêm os livros lidos: mapa, ranking e linha do tempo.
class OriginsSection extends StatefulWidget {
  final Period period;
  const OriginsSection({super.key, required this.period});
  @override
  State<OriginsSection> createState() => _OriginsSectionState();
}

class _OriginsSectionState extends State<OriginsSection> {
  String? _country;
  int? _era;
  bool _allCountries = false, _byContinent = false;

  @override
  void didUpdateWidget(OriginsSection old) {
    super.didUpdateWidget(old);
    if (old.period.label != widget.period.label) {
      _country = null;
      _era = null;
    }
  }

  void _open(List<BookRow> books, String title) => Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => BookListPage(filter: BookFilter(only: {for (final b in books) b.id}), title: title)));

  void _fill() => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const FillOriginsPage()));

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final p = context.pal;
    final o = originsOf(s, widget.period.range);
    final counts = {for (final c in o.countries) c.code: c.books.length};
    final line = eras(o.dated);
    final busy = busiestEra(line);
    final where = widget.period.kind == PeriodKind.all ? '' : ' em ${widget.period.label.toLowerCase()}';

    if (o.countries.isEmpty && line.isEmpty) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        StatCard(
          title: 'O mundo que você leu',
          says: o.all.isEmpty
              ? 'Nenhum livro terminado$where. Quando houver, o país de cada um acende aqui.'
              : 'Diga em que país e em que ano cada obra foi escrita, e ela acende neste mapa. São dois campos na ficha do livro.',
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const WorldMapView(counts: {}),
            if (s.books.isNotEmpty) ...[const SizedBox(height: 16), FilledButton(onPressed: _fill, child: const Text('Preencher os livros'))],
          ]),
        ),
      ]);
    }

    final picked = _country;
    final continents = o.continents;
    final top = o.countries.isEmpty ? 1 : o.countries.first.books.length;
    final shown = _allCountries ? o.countries : o.countries.take(6).toList();
    final missing = [for (final b in o.all) if (b.originCountry == null || b.originalYear == null) b];
    final era = _era == null || _era! >= line.length ? null : line[_era!];

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
        child: Text.rich(TextSpan(children: [
          TextSpan(text: '${o.countries.length}', style: context.display(TextStyle(fontSize: 56, height: 1.05, fontWeight: FontWeight.w600, color: p.text))),
          TextSpan(text: o.countries.length == 1 ? '  país' : '  países', style: TextStyle(fontSize: 18, color: p.text)),
        ])),
      ),
      if (o.countries.isNotEmpty) ...[
        StatCard(
          title: 'O mundo que você leu',
          says: picked == null ? 'Toque num país para ver os livros' : null,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            WorldMapView(counts: counts, selected: picked, onSelect: (c) => setState(() => _country = c == picked ? null : c)),
            AnimatedSize(
              duration: const Duration(milliseconds: 220),
              alignment: Alignment.topCenter,
              child: picked == null
                  ? _Scale(top)
                  : _CountryBooks(picked, o.country(picked)?.books ?? const [], where: where),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => WorldMapPage(origins: o, where: where))),
                icon: const Icon(Icons.zoom_in, size: 20),
                label: const Text('Ampliar o mapa'),
              ),
            ),
          ]),
        ),
        StatCard(
          title: _byContinent ? 'Continentes mais lidos' : 'Países mais lidos',
          says: _byContinent
              ? '${plural(o.withCountry, 'livro', 'livros')} de ${plural(continents.length, 'continente', 'continentes')}'
              : '${plural(o.withCountry, 'livro', 'livros')} de ${plural(o.countries.length, 'país', 'países')}',
          trailing: SeeButton(() => setState(() => _byContinent = !_byContinent), label: _byContinent ? 'Países' : 'Continentes'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (_byContinent)
              for (final c in continents)
                BarRow(
                  label: c.name,
                  value: '${(c.books.length * 100 / o.withCountry).round()}%',
                  fraction: c.books.length / continents.first.books.length,
                  detail: '${plural(c.books.length, 'livro', 'livros')} de ${plural(c.countries, 'país', 'países')}',
                  onTap: () => _open(c.books, c.name),
                )
            else for (final c in shown)
              BarRow(
                leading: Flag(c.code, size: 32),
                label: c.name,
                value: plural(c.books.length, 'livro', 'livros'),
                fraction: c.books.length / top,
                onTap: () => Navigator.of(context)
                    .push(MaterialPageRoute<void>(builder: (_) => BookListPage(filter: BookFilter(country: c.code), title: c.name))),
              ),
            if (!_byContinent && o.countries.length > 6)
              TextButton(
                onPressed: () => setState(() => _allCountries = !_allCountries),
                child: Text(_allCountries ? 'Mostrar menos' : 'Ver os ${o.countries.length} países'),
              ),
          ]),
        ),
      ],
      if (line.isNotEmpty)
        StatCard(
          title: 'Linha do tempo',
          says: [
            if (line.length > 1 && busy!.books.length > 1)
              '${busy.decade ? 'A década de ${busy.from}' : 'O s${busy.label.substring(1)}'} é a época que mais aparece, com ${busy.books.length} livros.',
            'O mais antigo é ${o.dated.first.title}, de ${originalYearText(o.dated.first.originalYear!)}.',
          ].join(' '),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            BookTimeline(eras: line, selected: _era, onSelect: (i) => setState(() => _era = i == _era ? null : i)),
            AnimatedSize(
              duration: const Duration(milliseconds: 220),
              alignment: Alignment.topCenter,
              child: era == null
                  ? const SizedBox(width: double.infinity)
                  : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      const SizedBox(height: 12),
                      Text(era.label, style: TextStyle(fontWeight: FontWeight.w600, color: p.text)),
                      if (ratingText(era.books) case final x?) Text(x, style: TextStyle(color: p.muted, fontSize: 13)),
                      for (final b in era.books) _DatedBook(b),
                    ]),
            ),
          ]),
        ),
      if (missing.isNotEmpty)
        StatCard(
          title: missing.length == 1 ? 'Falta 1 livro' : 'Faltam ${missing.length} livros',
          says: 'Sem o país ou o ano em que foram escritos, não entram nestas contas.',
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            CoverStrip(missing, width: 48),
            const SizedBox(height: 14),
            OutlinedButton(onPressed: _fill, child: const Text('Preencher agora')),
          ]),
        ),
    ]);
  }
}

/// "Nota média 4,2 em 3 avaliados"; nulo se nenhum tem nota.
String? ratingText(Iterable<BookRow> books) {
  final m = meanRating(books);
  final n = books.where((b) => b.rating != null).length;
  return m == null ? null : n == 1 ? 'Nota ${decimal(m)}, de 1 avaliado' : 'Nota média ${decimal(m)}, de $n avaliados';
}

/// Do mais claro ao mais forte: quantos livros cada tom quer dizer.
class _Scale extends StatelessWidget {
  final int most;
  const _Scale(this.most);
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    if (most < 2) return const SizedBox(width: double.infinity);
    final land = Color.lerp(p.card, p.muted, p.dark ? .34 : .28)!;
    final steps = most < 5 ? [for (var i = 1; i <= most; i++) i] : [1, (most / 3).round(), (most * 2 / 3).round(), most];
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(children: [
        for (final n in steps.toSet()) ...[
          Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(color: Color.lerp(land, p.mark, WorldMapView.strength(n, most)), borderRadius: BorderRadius.circular(4)),
          ),
          const SizedBox(width: 5),
          Text(n == most ? plural(n, 'livro', 'livros') : '$n', style: TextStyle(color: p.muted, fontSize: 12.5), semanticsLabel: 'até $n livros'),
          const SizedBox(width: 14),
        ],
      ]),
    );
  }
}

class _CountryBooks extends StatelessWidget {
  final String code;
  final List<BookRow> books;
  final String where;
  const _CountryBooks(this.code, this.books, {required this.where});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final s = context.watch<LibraryStore>().snap;
    final authors = {for (final b in books) ...s.authorsOf(b)}.toList();
    final span = yearsSpan(books);
    final facts = [
      if (authors.length == 1) authors.single else if (authors.length > 1) '${authors.length} autores',
      ?ratingText(books),
      if (span.isNotEmpty) 'Escrito${books.length == 1 ? '' : 's'} ${span.replaceFirst('Entre', 'entre').replaceFirst('De', 'em')}',
    ];
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Flag(code, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(countryName(code), style: context.display(TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: p.text))),
              Text([?continentOf(code), books.isEmpty ? 'nenhum livro lido$where' : '${plural(books.length, 'livro lido', 'livros lidos')}$where'].join(', '), style: TextStyle(color: p.muted)),
            ]),
          ),
        ]),
        if (facts.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text('${facts.join('. ')}.', style: TextStyle(color: p.text, height: 1.35))),
        if (books.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: CoverStrip(books, width: 56)),
      ]),
    );
  }
}

class _DatedBook extends StatelessWidget {
  final BookRow b;
  const _DatedBook(this.b);
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final s = context.watch<LibraryStore>().snap;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => BookDetailPage(bookId: b.id))),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          CoverImage(b, width: 34, radius: 4),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(b.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.text, fontWeight: FontWeight.w600)),
              Text(s.authorsOf(b).join(', '), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.muted, fontSize: 13)),
            ]),
          ),
          const SizedBox(width: 10),
          Text(originalYearText(b.originalYear!), style: context.display(TextStyle(fontSize: 17, color: p.text))),
        ]),
      ),
    );
  }
}

/// A história em capas: cada época é uma pilha sobre a linha, na ordem do tempo.
class BookTimeline extends StatefulWidget {
  final List<Era> eras;
  final int? selected;
  final ValueChanged<int> onSelect;
  const BookTimeline({super.key, required this.eras, required this.selected, required this.onSelect});

  /// Capas à mostra em cada pilha; as outras viram "mais 3".
  static const most = 4;
  @override
  State<BookTimeline> createState() => _BookTimelineState();
}

class _BookTimelineState extends State<BookTimeline> {
  static const _w = 62.0, _cover = 46.0, _step = 25.0;
  late final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    // Abre onde há mais livros: é a época que se quer ver primeiro.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final i = widget.eras.indexOf(busiestEra(widget.eras)!);
      final at = i * _w + _w / 2 - _scroll.position.viewportDimension / 2;
      _scroll.jumpTo(at.clamp(0.0, _scroll.position.maxScrollExtent));
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final tall = widget.eras.fold(1, (a, e) => e.books.length > a ? e.books.length : a).clamp(1, BookTimeline.most);
    final more = widget.eras.any((e) => e.books.length > BookTimeline.most);
    final h = _cover * 1.5 + (tall - 1) * _step + (more ? 20 : 0);
    return SizedBox(
      height: h + 44,
      child: ListView.builder(
        controller: _scroll,
        scrollDirection: Axis.horizontal,
        itemExtent: _w,
        itemCount: widget.eras.length,
        itemBuilder: (_, i) {
          final e = widget.eras[i];
          final on = i == widget.selected;
          final shown = e.books.take(BookTimeline.most).toList();
          final over = e.books.length - shown.length;
          // Um salto no tempo entre esta época e a seguinte: a linha fica pontilhada.
          final gap = i + 1 < widget.eras.length && widget.eras[i + 1].from > e.to + 1;
          return Semantics(
            button: true,
            selected: on,
            label: '${e.label}: ${plural(e.books.length, 'livro', 'livros')}',
            excludeSemantics: true,
            onTap: () => widget.onSelect(i),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => widget.onSelect(i),
              child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                if (over > 0) Text('mais $over', textScaler: TextScaler.noScaling, style: TextStyle(fontSize: 11.5, height: 1.6, color: p.muted)),
                SizedBox(
                  height: _cover * 1.5 + (shown.length - 1) * _step,
                  width: _w,
                  child: Stack(clipBehavior: Clip.none, children: [
                    // A de cima tapa o pé da de baixo, como livros em degrau.
                    for (final (k, b) in shown.reversed.indexed)
                      Positioned(
                        top: k * _step,
                        left: (_w - _cover) / 2,
                        child: DecoratedBox(
                          decoration: const BoxDecoration(boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 4, offset: Offset(0, 1))]),
                          child: CoverImage(b, width: _cover, radius: 3),
                        ),
                      ),
                  ]),
                ),
                const SizedBox(height: 7),
                SizedBox(height: 12, width: _w, child: CustomPaint(painter: _LinePainter(first: i == 0, last: i == widget.eras.length - 1, gap: gap, on: on, line: p.muted, dot: p.mark, ground: p.card))),
                const SizedBox(height: 3),
                Text(e.short,
                    maxLines: 1,
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(fontSize: 12, height: 1.3, color: on ? p.text : p.muted, fontWeight: on ? FontWeight.w700 : FontWeight.w400)),
              ]),
            ),
          );
        },
      ),
    );
  }
}

class _LinePainter extends CustomPainter {
  final bool first, last, gap, on;
  final Color line, dot, ground;
  _LinePainter({required this.first, required this.last, required this.gap, required this.on, required this.line, required this.dot, required this.ground});
  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2, x = size.width / 2;
    final paint = Paint()
      ..color = line.withValues(alpha: .55)
      ..strokeWidth = 2;
    if (!first) canvas.drawLine(Offset(0, y), Offset(x, y), paint);
    if (!last) {
      if (gap) {
        for (var d = x + 8; d < size.width; d += 6) {
          canvas.drawCircle(Offset(d, y), 1, paint);
        }
      } else {
        canvas.drawLine(Offset(x, y), Offset(size.width, y), paint);
      }
    }
    canvas
      ..drawCircle(Offset(x, y), on ? 6 : 5, Paint()..color = ground)
      ..drawCircle(Offset(x, y), on ? 5.5 : 3.6, Paint()..color = dot);
  }

  @override
  bool shouldRepaint(_LinePainter o) => o.on != on || o.gap != gap || o.first != first || o.last != last || o.dot != dot;
}

/// O mapa em tela cheia: aproxima com dois dedos, toca e vê os livros.
class WorldMapPage extends StatefulWidget {
  final Origins origins;
  final String where;
  const WorldMapPage({super.key, required this.origins, required this.where});
  @override
  State<WorldMapPage> createState() => _WorldMapPageState();
}

class _WorldMapPageState extends State<WorldMapPage> {
  late String? _country = widget.origins.countries.firstOrNull?.code;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final o = widget.origins;
    final counts = {for (final c in o.countries) c.code: c.books.length};
    return Scaffold(
      appBar: ClothBar(title: const Text('O mundo que você leu')),
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(
          child: ColoredBox(
            color: p.card,
            child: LayoutBuilder(builder: (context, box) {
              // Começa do tamanho da altura, com o mundo mais largo que a tela.
              final w = (box.maxHeight * .72 * 4000 / 1729).clamp(box.maxWidth, box.maxWidth * 3.2);
              return InteractiveViewer(
                constrained: false,
                minScale: box.maxWidth / w,
                maxScale: 6,
                boundaryMargin: EdgeInsets.symmetric(vertical: box.maxHeight / 3, horizontal: 40),
                transformationController: _view ??= TransformationController(
                  Matrix4.translationValues(-(w - box.maxWidth) * .38, (box.maxHeight - w * 1729 / 4000) / 2, 0),
                ),
                child: SizedBox(width: w, child: WorldMapView(counts: counts, selected: _country, whole: true, onSelect: (c) => setState(() => _country = c))),
              );
            }),
          ),
        ),
        Container(
          color: p.background,
          padding: EdgeInsets.fromLTRB(20, 0, 20, bottomGap(context, 16)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            if (_country case final c?)
              _CountryBooks(c, o.country(c)?.books ?? const [], where: widget.where)
            else
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Text('Toque num país. Com dois dedos dá para aproximar.', style: TextStyle(color: p.muted)),
              ),
            const SizedBox(height: 12),
            SizedBox(
              height: 44,
              child: ListView(scrollDirection: Axis.horizontal, children: [
                for (final c in o.countries)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      avatar: Flag(c.code, size: 20),
                      label: CountLabel(c.name, c.books.length),
                      selected: c.code == _country,
                      showCheckmark: false,
                      onSelected: (_) => setState(() => _country = c.code),
                    ),
                  ),
              ]),
            ),
          ]),
        ),
      ]),
    );
  }

  TransformationController? _view;
  @override
  void dispose() {
    _view?.dispose();
    super.dispose();
  }
}
