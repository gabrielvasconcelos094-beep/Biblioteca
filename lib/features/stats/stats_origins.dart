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
import 'stats_page.dart';
import 'stats_reading.dart' show CoverStrip;

/// De onde e de quando vêm os livros lidos: mapa, ranking e linha do tempo.
class OriginsSection extends StatefulWidget {
  final Period period;

  /// Leva à relação dos livros sem país ou ano, logo abaixo.
  final VoidCallback onFill;
  const OriginsSection({super.key, required this.period, required this.onFill});
  @override
  State<OriginsSection> createState() => _OriginsSectionState();
}

class _OriginsSectionState extends State<OriginsSection> {
  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final p = context.pal;
    final o = originsOf(s, widget.period.range);
    final empty = withoutOrigin(s).length;
    final where = widget.period.kind == PeriodKind.all ? '' : ' em ${widget.period.label.toLowerCase()}';
    String about(List<BookRow> l) => '${l.isEmpty ? 'nenhum livro lido' : plural(l.length, 'livro lido', 'livros lidos')}$where';

    if (o.countries.isEmpty && o.dated.isEmpty) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        StatCard(
          title: 'O mundo que você leu',
          says: o.all.isEmpty
              ? 'Nenhum livro terminado$where. Quando houver, o país de cada um acende aqui.'
              : 'Diga em que país e em que ano cada obra foi escrita, e ela acende neste mapa.',
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const WorldMapView(counts: {}),
            if (empty > 0) ...[const SizedBox(height: 16), FilledButton(onPressed: widget.onFill, child: const Text('Preencher os livros'))],
          ]),
        ),
      ]);
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
        child: Text.rich(TextSpan(children: [
          TextSpan(text: '${o.countries.length}', style: context.display(TextStyle(fontSize: 56, height: 1.05, fontWeight: FontWeight.w600, color: p.text))),
          TextSpan(text: o.countries.length == 1 ? '  país' : '  países', style: TextStyle(fontSize: 18, color: p.text)),
        ])),
      ),
      if (empty > 0)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4)),
            onPressed: widget.onFill,
            icon: const Icon(Icons.edit_outlined, size: 18),
            label: Text('Completar ${plural(empty, 'livro', 'livros')} sem país ou ano'),
          ),
        ),
      if (o.countries.isNotEmpty) ...[
        WorldCard(o, key: ValueKey('mapa ${widget.period.label}'), title: 'O mundo que você leu', about: about),
        CountriesCard(o, title: 'Países mais lidos', continents: 'Continentes mais lidos'),
      ],
      if (o.dated.isNotEmpty) TimelineCard(o, key: ValueKey('linha ${widget.period.label}')),
    ]);
  }
}

/// O mapa-múndi com os países de um conjunto de livros acesos.
class WorldCard extends StatefulWidget {
  final Origins origins;
  final String title;

  /// O que dizer dos livros de um país ("3 livros lidos em 2026").
  final String Function(List<BookRow>) about;

  /// Os que ganham outra cor, e o que dizer deles.
  final Set<String> fresh;
  final String? freshText;
  const WorldCard(this.origins, {super.key, required this.title, required this.about, this.fresh = const {}, this.freshText});
  @override
  State<WorldCard> createState() => _WorldCardState();
}

class _WorldCardState extends State<WorldCard> {
  String? _country;

  @override
  Widget build(BuildContext context) {
    final o = widget.origins, picked = _country;
    return StatCard(
      title: widget.title,
      says: picked == null ? 'Toque num país para ver os livros' : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        WorldMapView(
            counts: {for (final c in o.countries) c.code: c.books.length}, selected: picked,
            fresh: widget.fresh,
            freshColor: freshInk(context.pal),
            onSelect: (c) => setState(() => _country = c == picked ? null : c)),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          alignment: Alignment.topCenter,
          child: picked == null
              ? _Scale(o.countries.isEmpty ? 1 : o.countries.first.books.length)
              : _CountryBooks(picked, o.country(picked)?.books ?? const [], about: widget.about),
        ),
        if (widget.fresh.isNotEmpty) ...[
          const SizedBox(height: 14),
          _FreshCountries(widget.fresh, text: widget.freshText ?? '', picked: picked, onPick: (c) => setState(() => _country = c == picked ? null : c)),
        ],
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: () => Navigator.of(context)
                .push(MaterialPageRoute<void>(builder: (_) => WorldMapPage(origins: o, title: widget.title, about: widget.about, fresh: widget.fresh))),
            icon: const Icon(Icons.zoom_in, size: 20),
            label: const Text('Ampliar o mapa'),
          ),
        ),
      ]),
    );
  }
}

/// A cor dos países novos: a de destaque do app, ou outra bem distante quando o próprio
/// tema já acende o mapa com um tom parecido.
Color freshInk(AppPalette p) {
  final mark = HSLColor.fromColor(p.mark);
  for (final c in [const Color(0xFFE08A1E), const Color(0xFF1F9E89), const Color(0xFFD6336C)]) {
    final far = (HSLColor.fromColor(c).hue - mark.hue).abs();
    if (mark.saturation < .12 || (far > 180 ? 360 - far : far) >= 45) return c;
  }
  return const Color(0xFFE08A1E);
}

/// Os países que a meta abre, um a um, com a cor que têm no mapa.
class _FreshCountries extends StatelessWidget {
  final Set<String> codes;
  final String text;
  final String? picked;
  final ValueChanged<String> onPick;
  const _FreshCountries(this.codes, {required this.text, required this.picked, required this.onPick});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final list = codes.toList()..sort((a, b) => fold(countryName(a)).compareTo(fold(countryName(b))));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 14,
          height: 14,
          margin: const EdgeInsets.only(top: 3, right: 8),
          decoration: BoxDecoration(color: freshInk(p), borderRadius: BorderRadius.circular(4)),
        ),
        Expanded(child: Text(text, style: TextStyle(color: p.text, height: 1.35))),
      ]),
      const SizedBox(height: 4),
      Wrap(spacing: 8, children: [
        for (final c in list)
          ChoiceChip(avatar: Flag(c, size: 20), label: Text(countryName(c)), selected: c == picked, showCheckmark: false, onSelected: (_) => onPick(c)),
      ]),
    ]);
  }
}

/// O ranking dos países, ou dos continentes, de um conjunto de livros.
class CountriesCard extends StatefulWidget {
  final Origins origins;
  final String title, continents;

  /// No acervo, a barra diz também quanto já foi lido.
  final bool Function(BookRow)? read;
  const CountriesCard(this.origins, {super.key, required this.title, required this.continents, this.read});
  @override
  State<CountriesCard> createState() => _CountriesCardState();
}

class _CountriesCardState extends State<CountriesCard> {
  bool _all = false, _byContinent = false;
  static const _few = 6;

  void _open(List<BookRow> books, String title) => Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => BookListPage(filter: BookFilter(only: {for (final b in books) b.id}), title: title)));

  @override
  Widget build(BuildContext context) {
    final o = widget.origins, continents = o.continents, read = widget.read;
    final shown = _all ? o.countries : o.countries.take(_few).toList();
    Widget row(String name, List<BookRow> books, int top, {Widget? leading, String? value, String? detail}) {
      final done = read == null ? books.length : books.where(read).length;
      return BarRow(
        leading: leading,
        label: name,
        value: value ?? plural(books.length, 'livro', 'livros'),
        fraction: done / top,
        whole: read == null ? null : books.length / top,
        detail: [?detail, if (read != null) readOf(done, books.length)].join(', ').ifNotEmpty,
        onTap: () => _open(books, name),
      );
    }

    return StatCard(
      title: _byContinent ? widget.continents : widget.title,
      says: _byContinent
          ? '${plural(o.withCountry, 'livro', 'livros')} de ${plural(continents.length, 'continente', 'continentes')}'
          : '${plural(o.withCountry, 'livro', 'livros')} de ${plural(o.countries.length, 'país', 'países')}',
      trailing: SeeButton(() => setState(() => _byContinent = !_byContinent), label: _byContinent ? 'Países' : 'Continentes'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (_byContinent)
          for (final c in continents)
            row(c.name, c.books, continents.first.books.length,
                value: '${(c.books.length * 100 / o.withCountry).round()}%', detail: '${plural(c.books.length, 'livro', 'livros')} de ${plural(c.countries, 'país', 'países')}')
        else
          for (final c in shown) row(c.name, c.books, o.countries.first.books.length, leading: Flag(c.code, size: 32)),
        if (!_byContinent && o.countries.length > _few)
          TextButton(onPressed: () => setState(() => _all = !_all), child: Text(_all ? 'Mostrar menos' : 'Ver os ${o.countries.length} países')),
      ]),
    );
  }
}

/// "3 já lidos", "nenhum lido", "todos lidos".
String readOf(int done, int all) => done == 0 ? (all == 1 ? 'por ler' : 'nenhum lido') : done == all ? (all == 1 ? 'já lido' : 'todos lidos') : done == 1 ? 'um já lido' : '$done já lidos';

extension on String {
  String? get ifNotEmpty => isEmpty ? null : this;
}

/// Os livros de um conjunto, da obra mais antiga à mais nova.
class TimelineCard extends StatefulWidget {
  final Origins origins;
  const TimelineCard(this.origins, {super.key});
  @override
  State<TimelineCard> createState() => _TimelineCardState();
}

class _TimelineCardState extends State<TimelineCard> {
  int? _era;

  @override
  Widget build(BuildContext context) {
    final p = context.pal, o = widget.origins;
    final line = eras(o.dated), busy = busiestEra(line);
    final era = _era == null || _era! >= line.length ? null : line[_era!];
    return StatCard(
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
                  // Um acervo grande tem épocas com dezenas: a lista inteira abre à parte.
                  for (final b in era.books.take(12)) _DatedBook(b),
                  if (era.books.length > 12)
                    TextButton(
                      onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(builder: (_) => BookListPage(filter: BookFilter(only: {for (final b in era.books) b.id}), title: era.label))),
                      child: Text('Ver os ${era.books.length} livros'),
                    ),
                ]),
        ),
      ]),
    );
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
      child: Wrap(spacing: 14, runSpacing: 6, children: [
        for (final n in steps.toSet())
          Row(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(color: Color.lerp(land, p.mark, WorldMapView.strength(n, most)), borderRadius: BorderRadius.circular(4)),
            ),
            const SizedBox(width: 5),
            Text(n == most ? plural(n, 'livro', 'livros') : '$n', style: TextStyle(color: p.muted, fontSize: 12.5), semanticsLabel: 'até $n livros'),
          ]),
      ]),
    );
  }
}

class _CountryBooks extends StatelessWidget {
  final String code;
  final List<BookRow> books;
  final String Function(List<BookRow>) about;
  const _CountryBooks(this.code, this.books, {required this.about});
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
              Text([?continentOf(code), about(books)].join(', '), style: TextStyle(color: p.muted)),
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
  final String title;
  final String Function(List<BookRow>) about;
  final Set<String> fresh;
  const WorldMapPage({super.key, required this.origins, required this.title, required this.about, this.fresh = const {}});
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
      appBar: ClothBar(title: Text(widget.title)),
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
                child: SizedBox(width: w, child: WorldMapView(counts: counts, selected: _country, fresh: widget.fresh, freshColor: freshInk(p), whole: true, onSelect: (c) => setState(() => _country = c))),
              );
            }),
          ),
        ),
        Container(
          color: p.background,
          padding: EdgeInsets.fromLTRB(20, 0, 20, bottomGap(context, 16)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            if (_country case final c?)
              _CountryBooks(c, o.country(c)?.books ?? const [], about: widget.about)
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
