import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../../core/book_tint.dart';
import '../../core/countries.dart';
import '../../core/country_field.dart';
import '../../core/languages.dart';
import '../../core/prefs.dart';
import '../../core/stars.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/when.dart';
import '../../core/world_map.dart';
import '../../data/app_database.dart';
import '../../domain/insights.dart';
import '../../domain/origins.dart';
import '../../domain/rewind.dart';
import '../../domain/year_style.dart';
import '../../domain/snapshot.dart';
import '../../domain/stats.dart';
import '../shelves/spines.dart';
import '../stats/charts.dart' show decimal, kLanguageSlots, languageColor, number;
import 'epoch_art.dart';
import 'scenes_classes.dart';
import 'scenes_more.dart';
import 'stage.dart';

/// Um quadro: as cores, quanto tempo fica e o que mostra.
class Scene {
  final String id;
  final Color ground, ink, pop;
  final double seconds;
  final PaperMarble? marble;
  final Widget child;
  const Scene(this.id, this.ground, this.child, {this.ink = paper, this.pop = gold, this.seconds = 7, this.marble});
}

/// O quadro que ainda pergunta pelos favoritos: não vai para as imagens do ano.
const kAskFavorites = 'escolher';

/// Os quadros que os dados do ano sustentam, na ordem em que passam.
List<Scene> scenesOf({
  required YearStory y,
  required Snapshot s,
  required DateTime now,
  required int? goal,
  required String reader,
  required PaperMarble marble,
  required ValueChanged<PaperMarble>? onMarble,

  /// Abre a escolha dos favoritos; nulo quando o quadro vira imagem.
  required VoidCallback? onFavorites,
}) {
  final running = y.year == now.year;
  final o = y.origins, c = y.classes;
  final span = o.dated.length < 3 ? 0 : o.dated.last.originalYear! - o.dated.first.originalYear!;
  return [
    if (y.books.length > 2) Scene('abertura', const Color(0xFFA8301B), _Opening(y), pop: const Color(0xFFFFD98A), seconds: 6),
    if (y.books.isNotEmpty) Scene('pilha', const Color(0xFF0D4A4A), _Pile(y, running: running)),
    if (y.totals.pages > 0) Scene('paginas', const Color(0xFFFBF3E1), _Pages(y, now: now), ink: night, pop: const Color(0xFFA8301B), seconds: 9),
    if (y.heat.activeDays > 2) Scene('dias', const Color(0xFF15204A), _Windows(y, s, today: dayOf(now), running: running), seconds: 8),
    if (y.mediums.isNotEmpty) Scene('exemplares', const Color(0xFF3F4A2E), MediumScene(y), pop: const Color(0xFFF5D67E), seconds: 8),
    if (c.shelves.isNotEmpty) Scene('estante', const Color(0xFF7A3F22), ShelvesScene(y), pop: const Color(0xFFFFD27A), seconds: 8),
    if (y.languages.length > 1) Scene('idiomas', const Color(0xFF23201C), _Languages(y), seconds: 8),
    if (o.countries.length > 1) Scene('mundo', const Color(0xFF0A3B52), _World(o), pop: const Color(0xFFFFB454), seconds: 8),
    if (span >= 30) Scene('epocas', const Color(0xFFEBCB8B), _Ages(o), ink: const Color(0xFF33200D), pop: const Color(0xFF8E2A14)),
    if (y.epoch case final x?) Scene('epoca', epochInk(x.epoch).sky, EpochScene(y), pop: epochInk(x.epoch).star, seconds: 11),
    if (c.currents.isNotEmpty) Scene('correntes', const Color(0xFF0B3C49), CurrentsScene(y), pop: const Color(0xFFF6CE6B), seconds: 8),
    if (y.bestMonth != null && y.books.length > 2) Scene('mes', const Color(0xFF4C1A45), _Months(y), pop: const Color(0xFFFFB199)),
    if (y.books.isNotEmpty) Scene(y.favorites.isEmpty ? kAskFavorites : 'favoritos', const Color(0xFFF2B5AA), _Favorites(y, s, reader, onFavorites), ink: const Color(0xFF3A0F16), pop: const Color(0xFF9C1F31), seconds: 9),
    if (y.rated.length >= 5) Scene('notas', const Color(0xFFF4BE3A), _Ratings(y), ink: night, pop: const Color(0xFF9C1F31)),
    if (y.longest != null || y.fastest != null) Scene('folego', const Color(0xFF14532F), _Stamina(y)),
    if (y.swing != null) Scene('virada', const Color(0xFF3D1B57), SwingScene(y, s), pop: const Color(0xFFFFC86B), seconds: 9),
    if (y.reunion != null) Scene('reencontro', const Color(0xFF17475A), ReunionScene(y, s), pop: const Color(0xFFFFCF9C), seconds: 8),
    if (y.author != null) Scene('autor', const Color(0xFF213C94), _Author(y), pop: const Color(0xFFFFC2D1)),
    if (c.thread != null)
      Scene('fio', const Color(0xFFEADFCB), ThreadScene(y), ink: const Color(0xFF2B211A), pop: const Color(0xFFB2202F), seconds: 9)
    else if (y.tags.length > 2)
      Scene('etiquetas', const Color(0xFF6B3410), _Tags(y), pop: const Color(0xFFFFD27A)),
    if (c.encounter != null) Scene('conversa', const Color(0xFFCDBBEA), EncounterScene(y), ink: const Color(0xFF261540), pop: const Color(0xFF6A1B7A), seconds: 9),
    if (c.voices.isNotEmpty) Scene('vozes', const Color(0xFFD5DE6B), VoicesScene(y), ink: night, pop: const Color(0xFF9A2A12), seconds: 9),
    if (c.doors.isNotEmpty) Scene('portas', const Color(0xFF1C1636), DoorsScene(y), pop: const Color(0xFFFFCB62), seconds: 8),
    if (y.quote != null) Scene('trecho', kMarbles[5].ground, _Quote(y.quote!, s.book(y.quote!.bookId)!, s), marble: kMarbles[5], seconds: 10),
    if (goal != null) Scene('meta', const Color(0xFF6E1A2B), _Goal(y, goal, running: running), seconds: 8),
    if (c.card != null) Scene('ficha', const Color(0xFF55552F), CardScene(y, s, reader: reader), pop: const Color(0xFFE9D8A0), seconds: 11),
    if (y.style case final x?) Scene('jeito', marble.ground, _Style(x, y.year), marble: marble),
    Scene('resumo', marble.ground, _Summary(y, goal: goal, reader: reader, marble: marble, onMarble: onMarble, now: now), marble: marble, seconds: 12),
  ];
}

TextStyle _title(BuildContext c, double size, Color color, {double height = 1.15}) =>
    c.display(TextStyle(fontSize: size, height: height, fontWeight: FontWeight.w600, color: color));

String _day(DateTime d) => '${d.day == 1 ? '1º' : d.day} de ${DateFormat.MMMM('pt_BR').format(d)}';

/// Três fileiras de capas que passam devagar, e o ano por cima.
class _Opening extends StatelessWidget {
  final YearStory y;
  const _Opening(this.y);
  @override
  Widget build(BuildContext context) {
    final st = Stage.of(context);
    const w = 92.0, gap = 12.0, h = w * 1.46;
    // Poucas capas se repetem até encher a fileira.
    final rows = [for (var r = 0; r < 4; r++) <BookRow>[]];
    for (var i = 0; i < math.max(28, y.books.length); i++) {
      rows[i % 4].add(y.books[(i + i ~/ y.books.length * 3) % y.books.length]);
    }
    return Stack(fit: StackFit.expand, children: [
      Positioned.fill(
        child: ClipRect(
          child: OverflowBox(
            maxWidth: 560,
            maxHeight: 900,
            alignment: const Alignment(0, -.9),
            child: Transform.rotate(
              angle: -.13,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                for (final (i, row) in rows.indexed)
                  Enter(
                    from: i * .12,
                    dur: 1.1,
                    shift: Offset(i.isEven ? 260 : -260, 0),
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: gap),
                      child: SizedBox(
                        height: h,
                        width: 560,
                        child: AnimatedBuilder(
                          animation: st.drift,
                          child: Row(children: [
                            for (final b in [...row, ...row]) Padding(padding: const EdgeInsets.only(right: gap), child: Cover(b, w)),
                          ]),
                          builder: (_, c) {
                            final len = row.length * (w + gap);
                            final at = (st.drift.value * (12 + i * 3)) % len;
                            return OverflowBox(
                              maxWidth: double.infinity,
                              alignment: Alignment.centerLeft,
                              child: Transform.translate(offset: Offset(i.isEven ? -at : at - len, 0), child: c),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
              ]),
            ),
          ),
        ),
      ),
      const Positioned.fill(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xE6A8301B), Color(0x00A8301B), Color(0x00A8301B), Color(0xFFA8301B), Color(0xFFA8301B)],
              stops: [0, .2, .34, .66, 1],
            ),
          ),
        ),
      ),
      Inside(
        child: Column(mainAxisAlignment: MainAxisAlignment.end, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Enter(
            from: .7,
            dur: .8,
            shift: const Offset(0, 46),
            child: Fit(child: Text('${y.year}', style: context.display(const TextStyle(fontSize: 132, height: .95, fontWeight: FontWeight.w700, letterSpacing: -5, color: paper)))),
          ),
          const SizedBox(height: 8),
          Enter(from: 1.2, child: Text('O seu ano, contado pelos livros', style: _title(context, 26, st.pop))),
        ]),
      ),
    ]);
  }
}

class _Pile extends StatelessWidget {
  final YearStory y;
  final bool running;
  const _Pile(this.y, {required this.running});
  @override
  Widget build(BuildContext context) {
    final st = Stage.of(context);
    final n = y.books.length, more = n - y.before;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: EdgeInsets.fromLTRB(26, st.insets.top, 26, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            CountUp(n, from: .2, dur: 1.9, text: (v) => '$v', style: context.display(const TextStyle(fontSize: 112, height: .95, letterSpacing: -4, fontWeight: FontWeight.w700, color: paper))),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 13),
                child: Enter(from: .4, child: Text(n == 1 ? 'livro${running ? '\naté agora' : ''}' : 'livros${running ? '\naté agora' : ''}', style: _title(context, 27, st.pop, height: 1.1))),
              ),
            ),
          ]),
          const SizedBox(height: 6),
          if (y.before > 0)
            Say(
              more == 0 ? 'O mesmo tanto de ${y.year - 1}.' : '${more.abs()} ${more > 0 ? 'a mais' : 'a menos'} do que em ${y.year - 1}, que teve ${y.before}.',
              from: 1.9,
            ),
        ]),
      ),
      const SizedBox(height: 14),
      if (n < 4) ...[Expanded(flex: 3, child: _CoverFan(y.books, from: .4)), const SizedBox(height: 16)],
      Expanded(child: Align(alignment: Alignment.bottomCenter, child: _TitlePile(y.books))),
      const Plank(height: 12),
      Container(height: math.max(20, st.insets.bottom - 14), color: Colors.black.withValues(alpha: .2)),
    ]);
  }
}

/// Os livros deitados, um sobre o outro, com o título na lombada e a grossura
/// das páginas. Muitos livros viram duas ou três pilhas. Caem um a um.
class _TitlePile extends StatelessWidget {
  final List<BookRow> books;
  const _TitlePile(this.books);

  static double _pages(BookRow b) => (b.pageCount ?? 220).clamp(60, 1100).toDouble();

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final n = books.length <= 26 ? 1 : (books.length <= 60 ? 2 : 3);
        final per = (books.length / n).ceil();
        final columns = [for (var i = 0; i < books.length; i += per) books.sublist(i, math.min(books.length, i + per))];
        final tallest = columns.fold(0.0, (a, c) => math.max(a, c.fold(0.0, (t, b) => t + _pages(b))));
        final scale = math.min((box.maxHeight - per - 4) / tallest, .1);
        final width = (box.maxWidth - 40 - (n - 1) * 10) / n;
        final step = math.min(.16, 1.9 / books.length);
        return Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (final (i, c) in columns.indexed) ...[
            if (i > 0) const SizedBox(width: 10),
            SizedBox(
              width: width,
              // o primeiro livro do ano fica embaixo, o último no topo
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                for (final (k, b) in c.indexed.toList().reversed)
                  Beat(
                    from: .2 + (i * per + k) * step,
                    dur: .42,
                    curve: Curves.easeInQuad,
                    child: _slab(context, b, _pages(b) * scale, width),
                    builder: (_, v, w) => Opacity(opacity: v == 0 ? 0 : 1, child: Transform.translate(offset: Offset(0, -260 * (1 - v)), child: w)),
                  ),
              ]),
            ),
          ],
        ]);
      });

  Widget _slab(BuildContext context, BookRow b, double h, double width) {
    final color = bookColor(b);
    final ink = inkOn(color);
    final font = math.min(h * .62, 16.0).toDouble();
    // deslocamento fixo por livro: a pilha não é uma torre perfeita
    final jitter = ((b.id * 37) % 11 - 5) * width / 240;
    final w = width * (.86 + (b.id * 53 % 12) / 100);
    return Transform.translate(
      offset: Offset(jitter, 0),
      child: Container(
        height: math.max(2, h),
        width: w,
        margin: const EdgeInsets.only(top: 1),
        padding: EdgeInsets.symmetric(horizontal: w * .06),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(2.5),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color.lerp(color, Colors.white, .16)!, color, Color.lerp(color, Colors.black, .24)!],
            stops: const [0, .35, 1],
          ),
        ),
        child: font < 7
            ? null
            : Text(b.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.display(TextStyle(fontSize: font, height: 1.1, color: ink, fontWeight: FontWeight.w600))),
      ),
    );
  }
}

/// Uma página de livro que conta o ano, com os números marcados a caneta.
class _Pages extends StatelessWidget {
  final YearStory y;
  final DateTime now;
  const _Pages(this.y, {required this.now});

  /// Uma comparação que dá para imaginar, para a altura do papel empilhado.
  static String? _tall(double cm) => switch (cm) {
        >= 480 => 'mais do que uma girafa',
        >= 210 => 'mais do que uma porta',
        >= 100 => 'mais do que uma mesa',
        >= 75 => 'a altura de uma mesa',
        >= 45 => 'a altura de uma cadeira',
        >= 28 => 'a altura de uma garrafa',
        _ => null,
      };

  @override
  Widget build(BuildContext context) {
    final st = Stage.of(context);
    const pens = [Color(0xFFFFD640), Color(0xFFFFA8A0), Color(0xFF9DE0C3), Color(0xFFABD2FA), Color(0xFFFFC27D), Color(0xFFD9BEF5)];
    final body = context.display(TextStyle(fontSize: 25, height: 1.62, color: st.ink, fontWeight: FontWeight.w400));
    var k = 0;
    // [tail] é a pontuação: anda colada no número, fora da tinta.
    InlineSpan mark(String t, {double size = 31, String tail = ''}) {
      final i = k++;
      return WidgetSpan(
        alignment: PlaceholderAlignment.baseline,
        baseline: TextBaseline.alphabetic,
        child: FittedBox(fit: BoxFit.scaleDown, child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
          Beat(
            from: .5 + i * .42,
            dur: .5,
            builder: (_, v, w) => CustomPaint(painter: MarkerPainter(pens[i % pens.length], v, i + 3), child: w),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(t.replaceAll(' ', '\u00A0'), style: body.copyWith(fontSize: size, height: 1.2, fontWeight: FontWeight.w700)),
            ),
          ),
          if (tail.isNotEmpty) Text(tail, style: body.copyWith(height: 1.2)),
        ])),
      );
    }

    final end = y.year == now.year ? addDays(dayOf(now), 1) : DateTime(y.year + 1);
    final perDay = (y.totals.pages / math.max(1, daysBetween(DateTime(y.year), end))).round();
    final best = y.heat.best;
    final cm = stackHeightCm(y.totals.pages);
    final each = y.books.length > 1 ? y.pagesPerBook : null;
    return Inside(
      side: 30,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Enter(
          shift: Offset.zero,
          child: Text('Capítulo de ${y.year}', textAlign: TextAlign.center, style: context.display(TextStyle(fontSize: 14, fontStyle: FontStyle.italic, color: st.soft))),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: SizedBox(
              width: 300,
              // já é letra de cartaz; crescida, não caberia na linha
              child: MediaQuery.withNoTextScaling(child: Text.rich(TextSpan(style: body, children: [
                const TextSpan(text: 'Neste ano você leu '),
                mark('${number(y.totals.pages)} páginas', size: y.totals.pages < 10000 ? 38 : 34, tail: '.'),
                if (perDay > 0) ...[const TextSpan(text: ' São '), mark('${number(perDay)} por dia', tail: each == null ? ',' : '')],
                if (each != null) ...[TextSpan(text: perDay > 0 ? ' e ' : ' São '), mark('${number(each)} por livro', tail: ',')],
                if (perDay > 0 || each != null) const TextSpan(text: ' em média.'),
                if (best != null) ...[const TextSpan(text: ' Só em '), mark(_day(best.$1)), const TextSpan(text: ' foram '), mark(number(best.$2), tail: '.')],
                if (y.totals.seconds >= 3600) ...[const TextSpan(text: ' O cronômetro contou '), mark(Fmt.span(y.totals.seconds ~/ 3600 * 3600), tail: '.')],
                if (cm >= 5) ...[
                  const TextSpan(text: ' Todo esse papel empilhado daria '),
                  mark(cm >= 100 ? '${decimal(cm / 100)} m' : '${cm.round()} cm', tail: _tall(cm) == null ? '.' : ','),
                  if (_tall(cm) case final x?) TextSpan(text: ' $x.'),
                ],
              ]))),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Enter(from: .3, shift: Offset.zero, child: Text(number(y.totals.pages), textAlign: TextAlign.center, style: context.display(TextStyle(fontSize: 14, color: st.soft)))),
      ]),
    );
  }
}

/// O ano como um prédio à noite: 12 colunas (os meses) de até 31 janelas. Dia
/// com leitura é janela acesa.
class _Windows extends StatelessWidget {
  final YearStory y;
  final Snapshot s;
  final DateTime today;
  final bool running;
  const _Windows(this.y, this.s, {required this.today, required this.running});
  @override
  Widget build(BuildContext context) {
    final st = Stage.of(context);
    final week = pagesByWeekday(s, DateRange.year(y.year));
    var top = 0;
    for (var i = 1; i < 7; i++) {
      if (week[i] > week[top]) top = i;
    }
    final days = y.heat.activeDays;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: EdgeInsets.fromLTRB(26, st.insets.top, 26, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          CountUp(days, dur: 2, text: (v) => '$v', style: context.display(TextStyle(fontSize: 86, height: .95, letterSpacing: -3, fontWeight: FontWeight.w700, color: st.pop))),
          Enter(from: .3, child: Fit(child: Text('dias com a luz de leitura acesa', maxLines: 1, style: _title(context, 23, paper)))),
          const SizedBox(height: 8),
          if (y.longestStreak > 2) Say('A maior sequência teve ${y.longestStreak} dias seguidos.', size: 16, from: 2),
          if (week[top] > 0) Say('O dia mais forte foi ${weekdayNames[top]}.', size: 16, from: 2.2),
        ]),
      ),
      const SizedBox(height: 14),
      Expanded(
        child: Beat(
          dur: 2.2,
          curve: Curves.linear,
          builder: (_, v, _) => CustomPaint(painter: _Building(y.heat, today, v, st.pop), size: Size.infinite),
        ),
      ),
      Container(
        height: st.insets.bottom + 16,
        color: const Color(0xFF0A1029),
        padding: const EdgeInsets.fromLTRB(34, 5, 34, 0),
        alignment: Alignment.topCenter,
        child: Row(children: [
          for (final m in const ['J', 'F', 'M', 'A', 'M', 'J', 'J', 'A', 'S', 'O', 'N', 'D'])
            Expanded(child: Text(m, textAlign: TextAlign.center, style: TextStyle(fontSize: 11.5, color: st.soft))),
        ]),
      ),
    ]);
  }
}

class _Building extends CustomPainter {
  final YearHeat heat;
  final DateTime today;
  final double t;
  final Color light;
  const _Building(this.heat, this.today, this.t, this.light);
  @override
  void paint(Canvas canvas, Size size) {
    final r = math.Random(11);
    final star = Paint()..color = const Color(0xCCF4F1DE);
    for (var i = 0; i < 26; i++) {
      canvas.drawCircle(Offset(r.nextDouble() * size.width, r.nextDouble() * 12 - 6), .5 + r.nextDouble() * .9, star);
    }
    const side = 26.0, roof = 14.0;
    final wall = Rect.fromLTRB(side, roof, size.width - side, size.height);
    final stone = Paint()..color = const Color(0xFF0A1029);
    canvas
      ..drawRect(wall, stone)
      ..drawRect(Rect.fromLTRB(side - 6, roof - 5, size.width - side + 6, roof + 3), stone)
      ..drawRect(Rect.fromLTWH(size.width * .68, -4, 20, 16), stone);
    final cw = (wall.width - 16) / 12, ch = (wall.height - 16) / 31;
    final paint = Paint(), glow = Paint()..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
    for (var m = 1; m <= 12; m++) {
      final n = DateTime(heat.year, m + 1, 0).day;
      for (var d = 1; d <= n; d++) {
        final day = DateTime(heat.year, m, d);
        // O dia 1 fica no alto; os meses acendem um depois do outro.
        final box = Rect.fromLTWH(wall.left + 8 + (m - 1) * cw + 2, wall.top + 12 + (d - 1) * ch, cw - 4, ch - math.min(3, ch * .34));
        final level = heat.level(day);
        final on = level > 0 && t * 13 >= m - 1 + d / 31;
        if (on) {
          final c = Color.lerp(const Color(0xFFB9772C), light, const [0.0, .15, .5, .8, 1.0][level])!;
          if (level > 2) canvas.drawRect(box, glow..color = light.withValues(alpha: .35));
          paint.color = c;
        } else {
          paint.color = day.isAfter(today) ? const Color(0xFF111A3C) : const Color(0xFF1E2A57);
        }
        canvas.drawRect(box, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_Building o) => o.t != t || o.heat != heat;
}

/// "Um ano em 4 idiomas": a palavra livro em cada um, do tamanho do quanto se leu.
class _Languages extends StatelessWidget {
  final YearStory y;
  const _Languages(this.y);

  /// Idiomas fora da paleta dos gráficos também têm cor aqui: em cartaz, cinza é
  /// ausência.
  static const _more = [Color(0xFFE8B04A), Color(0xFF63C7D8), Color(0xFFD98BE0), Color(0xFFB7C95A), Color(0xFFF08A6B)];

  static List<Color> colors(List<LangStat> l) {
    var k = 0;
    return [for (final x in l) kLanguageSlots.contains(x.code) ? Color.lerp(languageColor(x.code, dark: true), Colors.white, .08)! : _more[k++ % _more.length]];
  }

  @override
  Widget build(BuildContext context) {
    final l = y.languages.take(6).toList();
    final top = l.first.m.books;
    final ink = colors(l);
    return Inside(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Headline('Um ano em ${y.languages.length} idiomas', size: 32),
        const SizedBox(height: 14),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final (i, x) in l.indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    // a palavra cresce com o quanto se leu naquele idioma
                    Enter(
                      from: .5 + i * .4,
                      dur: .7,
                      shift: const Offset(-60, 0),
                      child: Text(kBookWord[x.code] ?? languageLabel(x.code).toLowerCase(),
                          style: context.display(TextStyle(fontSize: 38 + 72 * math.sqrt(x.m.books / top), height: 1.1, letterSpacing: -1.5, fontWeight: FontWeight.w700, color: ink[i]))),
                    ),
                    const SizedBox(height: 3),
                    Say(
                      '${plural(x.m.books, 'livro', 'livros')} em ${languageLabel(x.code).toLowerCase()}'
                      '${x.m.pages > 0 ? ', ${number(x.m.pages)} páginas' : ''}',
                      size: l.length > 4 ? 20 : 15.5,
                      from: .8 + i * .4,
                    ),
                  ]),
                ),
            ]),
          ),
        ),
      ]),
    );
  }
}

/// Os países de onde vieram as histórias, acendendo no mapa.
class _World extends StatelessWidget {
  final Origins o;
  const _World(this.o);
  @override
  Widget build(BuildContext context) {
    final st = Stage.of(context);
    final l = o.countries;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: EdgeInsets.fromLTRB(26, st.insets.top, 26, 0),
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          CountUp(l.length, text: (v) => '$v', style: context.display(TextStyle(fontSize: 96, height: .95, letterSpacing: -4, fontWeight: FontWeight.w700, color: st.pop))),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Enter(from: .3, child: Text('países contaram histórias para você', style: _title(context, 22, paper))),
            ),
          ),
        ]),
      ),
      Expanded(
        child: Center(
          child: _NearMap(
            [for (final c in l) c.code],
            child: Beat(
              from: .4,
              dur: 2,
              curve: Curves.linear,
              builder: (_, v, _) => IgnorePointer(
                child: WorldMapView(
                  counts: {for (final c in l) c.code: c.books.length},
                  land: const Color(0xFF1F5871),
                  lit: st.pop,
                  edge: const Color(0xFF0A3B52),
                  reveal: v,
                  least: .72,
                ),
              ),
            ),
          ),
        ),
      ),
      Padding(
        padding: EdgeInsets.fromLTRB(26, 0, 26, st.insets.bottom),
        child: Column(children: [
          for (final (i, c) in l.take(4).indexed)
            Enter(
              from: 1.6 + i * .2,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(children: [
                  Flag(c.code, size: 34),
                  const SizedBox(width: 12),
                  Expanded(child: Text(countryName(c.code), maxLines: 1, overflow: TextOverflow.ellipsis, style: _title(context, 20, paper))),
                  Text(plural(c.books.length, 'livro', 'livros'), style: TextStyle(fontSize: 16, color: st.soft)),
                ]),
              ),
            ),
        ]),
      ),
    ]);
  }
}

/// O mapa aproximado dos países que importam, sumindo nas beiradas.
class _NearMap extends StatelessWidget {
  final List<String> codes;
  final Widget child;
  const _NearMap(this.codes, {required this.child});
  @override
  Widget build(BuildContext context) {
    final m = WorldMap.ready;
    const core = WorldMapView.core;
    final xs = [for (final c in codes) ?m?.countries[c]?.center.dx]..sort();
    final range = xs.isEmpty ? core.width : xs.last - xs.first;
    final wide = (Stage.width * core.width / (range + 800)).clamp(Stage.width, 700.0);
    // Onde fica o meio dos países, de -1 a 1, na folga que sobra dos lados.
    final mid = xs.isEmpty ? .5 : ((xs.last + xs.first) / 2 - core.left) / core.width;
    final slack = wide - Stage.width;
    final at = slack <= 0 ? 0.0 : (((mid * wide - Stage.width / 2) / slack).clamp(0.0, 1.0) * 2 - 1);
    final map = SizedBox(
      width: Stage.width,
      height: wide * core.height / core.width,
      child: OverflowBox(maxWidth: wide, minWidth: wide, alignment: Alignment(at, 0), child: child),
    );
    if (slack <= 0) return map;
    return ClipRect(
      child: ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: (r) => const LinearGradient(colors: [Color(0x00000000), Color(0xFF000000), Color(0xFF000000), Color(0x00000000)], stops: [0, .1, .9, 1]).createShader(r),
        child: map,
      ),
    );
  }
}

/// Do livro mais antigo ao mais novo, com um risco para cada um no caminho.
class _Ages extends StatelessWidget {
  final Origins o;
  const _Ages(this.o);
  @override
  Widget build(BuildContext context) {
    final st = Stage.of(context);
    final a = o.dated.first, b = o.dated.last;
    final from = a.originalYear!, span = b.originalYear! - from;
    Widget end(BookRow x, double at, double w, {required bool right}) => Enter(
          from: at,
          shift: Offset(right ? 50 : -50, 0),
          child: Row(children: [
            if (!right) ...[Cover(x, w), const SizedBox(width: 16)],
            Expanded(
              child: Column(crossAxisAlignment: right ? CrossAxisAlignment.end : CrossAxisAlignment.start, children: [
                Fit(
                  align: right ? Alignment.centerRight : Alignment.centerLeft,
                  child: Text(originalYearText(x.originalYear!), style: context.display(TextStyle(fontSize: 58, height: 1, letterSpacing: -2, fontWeight: FontWeight.w700, color: st.pop))),
                ),
                const SizedBox(height: 4),
                Text(x.title, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: right ? TextAlign.end : null, style: _title(context, 18, st.ink)),
              ]),
            ),
            if (right) ...[const SizedBox(width: 16), Cover(x, w)],
          ]),
        );
    return Inside(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Headline('${number(span)} anos de histórias', size: 36),
        const SizedBox(height: 4),
        const Say('Do livro mais antigo ao mais novo que você leu.'),
        Expanded(
          child: LayoutBuilder(builder: (context, box) {
            final w = math.min(112.0, (box.maxHeight - 80) / 2 / 1.46);
            return Column(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
              end(a, .6, w, right: false),
            SizedBox(
              height: 54,
              width: double.infinity,
              child: Beat(from: 1, dur: 1.6, curve: Curves.easeInOut, builder: (_, v, _) => CustomPaint(painter: _Ticks([for (final x in o.dated) (x.originalYear! - from) / span], v, st.ink, st.pop))),
            ),
              end(b, 2.2, w, right: true),
            ]);
          }),
        ),
      ]),
    );
  }
}

class _Ticks extends CustomPainter {
  final List<double> at;
  final double t;
  final Color ink, pop;
  const _Ticks(this.at, this.t, this.ink, this.pop);
  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final line = Paint()
      ..color = ink
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(0, y), Offset(size.width * t, y), line);
    for (final x in at) {
      if (x > t) continue;
      final edge = x == 0 || x == 1;
      canvas.drawLine(Offset(x * size.width, y - (edge ? 25 : 15)), Offset(x * size.width, y + (edge ? 25 : 15)), Paint()
        ..color = edge ? pop : ink
        ..strokeWidth = edge ? 5 : 3
        ..strokeCap = StrokeCap.round);
    }
  }

  @override
  bool shouldRepaint(_Ticks o) => o.t != t;
}

/// Colunas de livros deitados: um por livro, na cor da capa.
class _BookColumns extends StatelessWidget {
  final List<(String, List<BookRow>)> columns;
  final int? best;
  const _BookColumns(this.columns, {this.best});
  @override
  Widget build(BuildContext context) {
    final st = Stage.of(context);
    final most = columns.fold(1, (a, c) => math.max(a, c.$2.length));
    return LayoutBuilder(builder: (context, box) {
      final h = math.min(30.0, (box.maxHeight - 24) / most);
      return Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        for (final (i, c) in columns.indexed)
          Expanded(
            child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
              for (final (k, b) in c.$2.indexed.toList().reversed)
                Enter(
                  from: .6 + i * .08 + k * .1,
                  dur: .4,
                  shift: const Offset(0, -50),
                  child: Container(
                    height: math.max(2, h - 2),
                    margin: const EdgeInsets.fromLTRB(2, 0, 2, 2),
                    decoration: BoxDecoration(
                      color: Color.lerp(bookColor(b), Colors.white, .12),
                      borderRadius: BorderRadius.circular(math.min(3, h / 4)),
                      border: Border.all(color: i == best ? st.pop : st.ink.withValues(alpha: .25), width: i == best ? 1.5 : .6),
                    ),
                  ),
                ),
              const SizedBox(height: 3),
              SizedBox(
                height: 19,
                child: Text(c.$1, softWrap: false, overflow: TextOverflow.visible, style: TextStyle(fontSize: 12.5, color: i == best ? st.pop : st.soft, fontWeight: i == best ? FontWeight.w800 : FontWeight.w500)),
              ),
            ]),
          ),
      ]);
    });
  }
}

class _Months extends StatelessWidget {
  final YearStory y;
  const _Months(this.y);
  @override
  Widget build(BuildContext context) {
    final st = Stage.of(context);
    final m = y.bestMonth!;
    final n = y.bestMonthBooks.length;
    return Inside(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Say('O seu mês de leitura foi', from: .1, size: 19),
        Enter(
          from: .3,
          scale: .8,
          curve: Curves.easeOutBack,
          child: Fit(child: Text(toBeginningOfSentenceCase(DateFormat.MMMM('pt_BR').format(DateTime(2000, m))), style: context.display(TextStyle(fontSize: 82, height: 1.32, letterSpacing: -2.5, fontWeight: FontWeight.w700, color: st.pop)))),
        ),
        Say('com ${plural(n, 'livro', 'livros')} até a última página.', size: 19),
        const SizedBox(height: 18),
        Expanded(flex: 5, child: _CoverFan(y.bestMonthBooks, from: 1.6)),
        const SizedBox(height: 14),
        Expanded(
          flex: 4,
          child: _BookColumns([for (final (i, l) in y.months.indexed) (const ['J', 'F', 'M', 'A', 'M', 'J', 'J', 'A', 'S', 'O', 'N', 'D'][i], l)], best: m - 1),
        ),
      ]),
    );
  }
}

/// Até cinco capas abertas em leque, como cartas na mão.
class _CoverFan extends StatelessWidget {
  final List<BookRow> books;
  final double from;
  const _CoverFan(this.books, {this.from = .8});
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final l = books.take(5).toList();
        final n = l.length;
        final w = math.min(box.maxHeight / (n == 1 ? 1.5 : 1.72), n == 1 ? 190.0 : 150.0);
        final step = n == 1 ? 0.0 : math.min(w * .62, (box.maxWidth - w * 1.25) / (n - 1));
        return Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
          for (final (i, b) in l.indexed)
            Beat(
              from: from + i * .12,
              dur: .7,
              curve: Curves.easeOutBack,
              child: Cover(b, w),
              builder: (_, v, c) {
                final k = i - (n - 1) / 2;
                return Opacity(
                  opacity: v.clamp(0.0, 1.0),
                  child: Transform.translate(
                    offset: Offset(k * step * v, k * k * 5 * v + (1 - v) * 60),
                    child: Transform.rotate(angle: k * .085 * v, child: c),
                  ),
                );
              },
            ),
        ]);
      });
}

Widget _stars(double r, Color c, {double size = 17}) => MiniStars(r, color: c, size: size);

/// Os cinco mais, do quinto ao primeiro.
class _Favorites extends StatelessWidget {
  final YearStory y;
  final Snapshot s;
  final String reader;
  final VoidCallback? onChoose;
  const _Favorites(this.y, this.s, this.reader, this.onChoose);
  @override
  Widget build(BuildContext context) {
    final st = Stage.of(context);
    final l = y.favorites.take(5).toList();
    Widget choose(String label) => Enter(
          from: 1.2,
          child: Center(
            child: TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: st.pop, minimumSize: const Size(48, 48)),
              onPressed: onChoose,
              icon: const Icon(Icons.emoji_events_outlined, size: 21),
              label: Text(label, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
            ),
          ),
        );
    if (l.isEmpty) {
      final one = y.books.length == 1;
      return Inside(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Headline(one ? 'Foi o livro do ano?' : 'Quais foram os livros do ano?', size: 40),
          Expanded(child: _CoverFan(y.books.reversed.take(5).toList())),
          if (onChoose != null) choose('Escolher os favoritos'),
        ]),
      );
    }
    if (l.length == 1) {
      final b = l.first;
      return Inside(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Headline('O livro do ano', size: 44),
          Expanded(child: _CoverFan(l)),
          const SizedBox(height: 18),
          Enter(from: 1.4, child: Text(b.title, textAlign: TextAlign.center, maxLines: 3, overflow: TextOverflow.ellipsis, style: _title(context, 25, st.ink))),
          Say(s.authorsOf(b).join(', '), from: 1.5, align: TextAlign.center),
          const SizedBox(height: 6),
          if (b.rating != null) Enter(from: 1.6, child: Center(child: _stars(b.rating!, st.pop, size: 28))),
          if (onChoose != null) choose(y.picked ? 'Trocar os favoritos' : 'Escolher os favoritos'),
        ]),
      );
    }
    return Inside(
      side: 22,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Headline('Os livros do ano', size: 38),
        Say(y.picked ? (reader.isEmpty ? 'Escolhidos por quem leu.' : 'A escolha de ${reader.split(RegExp(r'\s+')).first}.') : 'Pelas notas que você deu.', from: .2, size: 16),
        const SizedBox(height: 8),
        Expanded(
          child: LayoutBuilder(builder: (context, box) {
            final h = math.min(box.maxHeight / l.length, 128.0);
            final cover = (h - 14) / 1.46;
            return Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (final (i, b) in l.indexed)
                SizedBox(
                  height: h,
                  child: Enter(
                    from: .4 + (l.length - 1 - i) * .4,
                    shift: const Offset(70, 0),
                    child: Row(children: [
                      // O numeral fica meio escondido pela capa.
                      SizedBox(
                        width: 58,
                        child: OverflowBox(
                          maxWidth: 90,
                          maxHeight: h + 30,
                          alignment: Alignment.centerRight,
                          child: ExcludeSemantics(
                            child: Text('${i + 1}',
                                style: context.display(TextStyle(
                                  fontSize: h * .98,
                                  height: 1,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -4,
                                  foreground: Paint()
                                    ..style = i == 0 ? PaintingStyle.fill : PaintingStyle.stroke
                                    ..strokeWidth = 2.6
                                    ..color = st.pop,
                                ))),
                          ),
                        ),
                      ),
                      Cover(b, cover),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(b.title, maxLines: h < 72 ? 1 : 2, overflow: TextOverflow.ellipsis, style: _title(context, h < 88 ? 16 : 18.5, st.ink)),
                          Text(s.authorsOf(b).join(', '), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, height: 1.35, color: st.soft)),
                          const SizedBox(height: 2),
                          if (b.rating != null && h >= 62) _stars(b.rating!, st.pop, size: 16),
                        ]),
                      ),
                    ]),
                  ),
                ),
            ]);
          }),
        ),
        if (onChoose != null) choose(y.picked ? 'Trocar os favoritos' : 'Escolher os meus favoritos'),
      ]),
    );
  }
}

/// Como as notas se espalharam.
class _Ratings extends StatelessWidget {
  final YearStory y;
  const _Ratings(this.y);
  @override
  Widget build(BuildContext context) {
    final st = Stage.of(context);
    final avg = y.rating!;
    int slot(double r) => (r * 2).round();
    final low = slot(y.rated.last.rating!), first = math.min(low, 6);
    final columns = [for (var k = first; k <= 10; k++) (decimal(k / 2), [for (final b in y.rated) if (slot(b.rating!) == k) b])];
    var best = 0;
    for (var i = 1; i < columns.length; i++) {
      if (columns[i].$2.length >= columns[best].$2.length) best = i;
    }
    final fives = y.rated.where((b) => b.rating! >= 5).length;
    return Inside(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Say('A sua nota média foi', from: .1, size: 19),
        Beat(
          from: .2,
          dur: 1.4,
          builder: (_, v, _) => Text(decimal(avg * v), semanticsLabel: decimal(avg), style: context.display(TextStyle(fontSize: 116, height: 1.22, letterSpacing: -5, fontWeight: FontWeight.w700, color: st.pop))),
        ),
        Enter(from: 1, child: _stars((avg * 2).round() / 2, st.pop, size: 32)),
        const SizedBox(height: 10),
        Say(
          fives == 0 ? 'Entre ${y.rated.length} livros com nota.' : '${fives == 1 ? 'Um livro levou' : '$fives livros levaram'} nota 5, entre ${y.rated.length} avaliados.',
          from: 1.2,
        ),
        const SizedBox(height: 20),
        Expanded(child: _BookColumns(columns, best: best)),
      ]),
    );
  }
}

class _Stamina extends StatelessWidget {
  final YearStory y;
  const _Stamina(this.y);

  Widget _side(BuildContext context, BookRow b, String what, String big, String unit, double at) {
    final st = Stage.of(context);
    return Expanded(
      child: Row(children: [
        Enter(from: at, turn: -.2, shift: const Offset(-80, 0), curve: Curves.easeOutBack, child: Cover(b, 122)),
        const SizedBox(width: 20),
        Expanded(
          child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Say(what, from: at + .2, size: 17),
            Enter(from: at + .3, child: Fit(child: Text(big, style: context.display(TextStyle(fontSize: 62, height: 1.05, letterSpacing: -2, fontWeight: FontWeight.w700, color: st.pop))))),
            Enter(from: at + .35, child: Text(unit, style: _title(context, 20, st.pop))),
            const SizedBox(height: 6),
            Enter(from: at + .5, child: Text(b.title, maxLines: 3, overflow: TextOverflow.ellipsis, style: _title(context, 18, st.ink))),
          ]),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) => Inside(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Headline('Fôlego de leitura'),
          if (y.longest case final b?) _side(context, b, 'O mais longo', number(b.pageCount!), 'páginas', .4),
          if (y.fastest case final f?) _side(context, f.book, 'O mais rápido', f.days == 1 ? '1' : '${f.days}', f.days == 1 ? 'dia' : 'dias', 1.4),
        ]),
      );
}

class _Author extends StatelessWidget {
  final YearStory y;
  const _Author(this.y);
  @override
  Widget build(BuildContext context) {
    final st = Stage.of(context);
    final a = y.author!;
    return Inside(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Say('Quem mais lhe fez companhia', from: .1, size: 19),
        const SizedBox(height: 6),
        // Uma palavra por linha: o nome enche o quadro.
        if (a.name.split(' ').length > 4)
          Enter(
            from: .3,
            shift: const Offset(-70, 0),
            child: Text(a.name, maxLines: 5, overflow: TextOverflow.ellipsis, style: context.display(TextStyle(fontSize: 37, height: 1.1, letterSpacing: -1, fontWeight: FontWeight.w700, color: st.pop))),
          )
        else for (final (i, w) in a.name.split(' ').indexed)
          Enter(
            from: .3 + i * .18,
            shift: const Offset(-70, 0),
            child: Fit(child: Text(w, style: context.display(TextStyle(fontSize: a.name.split(' ').length > 3 ? 48 : 62, height: 1.04, letterSpacing: -1.8, fontWeight: FontWeight.w700, color: st.pop)))),
          ),
        const SizedBox(height: 10),
        Say('${a.books.length} livros${a.pages > 0 ? ' e ${number(a.pages)} páginas' : ''}', from: 1, size: 19),
        const SizedBox(height: 14),
        Expanded(child: _CoverFan(a.books, from: 1.1)),
      ]),
    );
  }
}

/// As etiquetas que a própria pessoa criou, das mais usadas.
class _Tags extends StatelessWidget {
  final YearStory y;
  const _Tags(this.y);
  @override
  Widget build(BuildContext context) {
    final st = Stage.of(context);
    final l = y.tags.take(6).toList();
    final top = l.first.books.length;
    return Inside(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Say('As etiquetas que você mais leu', from: .1, size: 19),
        const SizedBox(height: 12),
        Expanded(
          child: Column(mainAxisAlignment: MainAxisAlignment.spaceEvenly, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final (i, t) in l.indexed)
              Flexible(
                child: Enter(
                  from: .4 + i * .25,
                  shift: const Offset(0, 40),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                    Expanded(
                      child: Fit(
                        child: Text(t.name.length > 12 ? t.name.replaceFirst(' ', '\n') : t.name, maxLines: 2, style: context.display(TextStyle(fontSize: 30 + 28 * t.books.length / top, height: 1.12, letterSpacing: -1, fontWeight: FontWeight.w700, color: i == 0 ? st.pop : st.ink))),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Text(plural(t.books.length, 'livro', 'livros'), style: TextStyle(fontSize: 16, color: st.soft)),
                  ]),
                ),
              ),
          ]),
        ),
      ]),
    );
  }
}

/// Uma folha solta sobre o papel marmorizado.
class _Leaf extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  const _Leaf({required this.child, this.padding = const EdgeInsets.fromLTRB(24, 26, 24, 22)});
  @override
  Widget build(BuildContext context) => Enter(
        dur: .8,
        shift: const Offset(0, 90),
        turn: .05,
        child: DecoratedBox(
          decoration: const BoxDecoration(color: Color(0xFFFCF6E8), boxShadow: [BoxShadow(color: Color(0x73000000), blurRadius: 26, offset: Offset(0, 12))]),
          child: Padding(padding: padding, child: child),
        ),
      );
}

class _Quote extends StatelessWidget {
  final NoteRow n;
  final BookRow b;
  final Snapshot s;
  const _Quote(this.n, this.b, this.s);
  @override
  Widget build(BuildContext context) {
    final t = n.body.trim();
    final size = t.length < 80 ? 32.0 : (t.length < 150 ? 27.0 : 22.0);
    const ink = night;
    return Inside(
      child: Center(
        child: _Leaf(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('Um trecho para guardar', style: TextStyle(fontSize: 15, color: Color(0xFF6B5A47))),
            const SizedBox(height: 14),
            Flexible(
              child: SingleChildScrollView(
                physics: const NeverScrollableScrollPhysics(),
                child: Enter(from: .6, shift: Offset.zero, dur: 1, child: Text(t, style: context.display(TextStyle(fontSize: size, height: 1.36, color: ink)))),
              ),
            ),
            const SizedBox(height: 22),
            Enter(
              from: 1.3,
              child: Row(children: [
                Cover(b, 50),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(b.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: _title(context, 16.5, ink)),
                    Text([s.authorsOf(b).join(', '), if (n.page != null) 'página ${n.page}'].where((x) => x.isNotEmpty).join(', '),
                        style: const TextStyle(fontSize: 14, height: 1.35, color: Color(0xFF6B5A47))),
                  ]),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

/// As vagas da meta, e as capas que foram ocupando cada uma.
class _Goal extends StatelessWidget {
  final YearStory y;
  final int goal;
  final bool running;
  const _Goal(this.y, this.goal, {required this.running});
  @override
  Widget build(BuildContext context) {
    final st = Stage.of(context);
    final done = y.totals.books, left = goal - done;
    final slots = math.max(goal, y.books.length).clamp(1, 120);
    return Inside(
      side: 24,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text.rich(TextSpan(children: [
          WidgetSpan(
            alignment: PlaceholderAlignment.baseline,
            baseline: TextBaseline.alphabetic,
            child: CountUp(done, dur: 2, text: (v) => '$v', style: context.display(TextStyle(fontSize: 82, height: 1, letterSpacing: -3, fontWeight: FontWeight.w700, color: st.pop))),
          ),
          TextSpan(text: '  de $goal livros', style: _title(context, 25, st.ink)),
        ])),
        Say(
          left > 0
              ? running
                  ? '${left == 1 ? 'Falta 1' : 'Faltam $left'} para a meta de ${y.year}.'
                  : 'Foi ${(done * 100 / goal).round()}% da meta de ${y.year}.'
              : left == 0
                  ? 'Meta de ${y.year} cumprida na conta certa!'
                  : 'Meta de ${y.year} cumprida, com ${-left} além dela!',
          size: 18,
          from: 1.9,
          strong: true,
        ),
        const SizedBox(height: 16),
        Expanded(
          child: LayoutBuilder(builder: (context, box) {
            const gap = 7.0;
            // O menor número de colunas em que todas as vagas cabem.
            var cols = 4;
            double w() => (box.maxWidth - (cols - 1) * gap) / cols;
            while (cols < 14 && (slots / cols).ceil() * (w() * 1.46 + gap) > box.maxHeight + gap) {
              cols++;
            }
            final cw = math.min(w(), 96.0), step = math.min(.12, 2 / math.max(1, y.books.length));
            return Center(
              child: Wrap(alignment: WrapAlignment.center, spacing: gap, runSpacing: gap, children: [
                for (var i = 0; i < slots; i++)
                  SizedBox(
                    width: cw,
                    height: cw * 1.46,
                    child: i < y.books.length
                        ? Enter(from: .3 + i * step, dur: .45, scale: 1.7, turn: i.isEven ? .3 : -.3, shift: const Offset(0, -40), child: Cover(y.books[i], cw))
                        : CustomPaint(painter: DashedSlot(st.ink.withValues(alpha: .55), cw * .05)),
                  ),
              ]),
            );
          }),
        ),
      ]),
    );
  }
}

const yearStyleIcons = {
  'poliglota': Icons.translate_rounded,
  'original': Icons.record_voice_over_rounded,
  'viajante': Icons.public_rounded,
  'continentes': Icons.sailing_rounded,
  'seculos': Icons.hourglass_bottom_rounded,
  'milenar': Icons.temple_hindu_rounded,
  'classica': Icons.account_balance_rounded,
  'folego': Icons.landscape_rounded,
  'monumental': Icons.fort_rounded,
  'constante': Icons.wb_twilight_rounded,
  'meses': Icons.calendar_month_rounded,
  'fiel': Icons.favorite_rounded,
  'saga': Icons.castle_rounded,
  'reencontros': Icons.replay_rounded,
  'descobertas': Icons.explore_rounded,
  'atenta': Icons.edit_note_rounded,
  'palavra': Icons.verified_rounded,
  'maratona': Icons.bolt_rounded,
  'exigente': Icons.balance_rounded,
  'noturna': Icons.nightlight_round,
  'curiosa': Icons.lightbulb_rounded,
};

class _Style extends StatelessWidget {
  final YearStyle x;
  final int year;
  const _Style(this.x, this.year);
  @override
  Widget build(BuildContext context) => Inside(
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: _Leaf(
            padding: const EdgeInsets.fromLTRB(26, 34, 26, 32),
            child: SizedBox(width: 256, child: Column(mainAxisSize: MainAxisSize.min, children: [
              Enter(
                from: .6,
                dur: .8,
                scale: .3,
                turn: 1.2,
                curve: Curves.easeOutBack,
                child: Container(
                  width: 124,
                  height: 124,
                  decoration: const BoxDecoration(color: night, shape: BoxShape.circle),
                  foregroundDecoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0xFFFCF6E8), width: 3)),
                  child: Icon(yearStyleIcons[x.key], size: 66, color: gold),
                ),
              ),
              const SizedBox(height: 24),
              Enter(from: 1, child: Text('$year foi um ano de', style: const TextStyle(fontSize: 18, color: Color(0xFF6B5A47)))),
              const SizedBox(height: 4),
              Enter(
                from: 1.3,
                child: Text('leitura ${x.title}', textAlign: TextAlign.center, style: context.display(const TextStyle(fontSize: 44, height: 1.05, letterSpacing: -1.4, fontWeight: FontWeight.w700, color: night))),
              ),
              const SizedBox(height: 16),
              Enter(from: 1.8, child: Text(x.reason, textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, height: 1.4, color: Color(0xFF4A3B2C)))),
            ])),
          )),
        ),
      );
}

/// O ano em uma ficha só: é a que se compartilha.
class _Summary extends StatelessWidget {
  final YearStory y;
  final int? goal;
  final String reader;
  final PaperMarble marble;
  final ValueChanged<PaperMarble>? onMarble;
  final DateTime now;
  const _Summary(this.y, {required this.goal, required this.reader, required this.marble, required this.onMarble, required this.now});
  @override
  Widget build(BuildContext context) {
    const ink = night, soft = Color(0xFF6B5A47);
    final accent = marble.ground;
    final top = (y.favorites.length >= 3 ? y.favorites : {...y.favorites, ...y.books.reversed}.toList()).take(5).toList();
    final end = y.year == now.year ? addDays(dayOf(now), 1) : DateTime(y.year + 1);
    final perDay = (y.totals.pages / math.max(1, daysBetween(DateTime(y.year), end))).round();
    final facts = <(String, String)>[
      (number(y.totals.books), goal != null && goal! > 0 ? '${y.totals.books == 1 ? 'livro' : 'livros'}, ${(y.totals.books * 100 / goal!).round()}% da meta' : (y.totals.books == 1 ? 'livro' : 'livros')),
      if (y.totals.pages > 0) (number(y.totals.pages), perDay > 0 ? 'páginas, $perDay por dia' : 'páginas'),
      if (y.heat.activeDays > 0) ('${y.heat.activeDays}', y.heat.activeDays == 1 ? 'dia com leitura' : 'dias com leitura'),
      if (y.languages.length > 1) ('${y.languages.length}', 'idiomas'),
      if (y.origins.countries.length > 1) ('${y.origins.countries.length}', 'países'),
      if (y.rating != null) (decimal(y.rating!), 'de nota média'),
      if (y.totals.seconds >= 3600) (Fmt.span(y.totals.seconds ~/ 3600 * 3600), 'no cronômetro'),
    ].take(6).toList();
    Widget line(String what, String value) => Padding(
          padding: const EdgeInsets.only(top: 9),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(what, style: const TextStyle(fontSize: 13, color: soft)),
            Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: _title(context, 18, ink)),
          ]),
        );
    final card = _Leaf(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      child: SizedBox(
        width: 268,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text('${y.year}', style: context.display(TextStyle(fontSize: 52, height: .95, letterSpacing: -2, fontWeight: FontWeight.w700, color: accent))),
            const SizedBox(width: 10),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Text(reader.isEmpty ? 'O meu ano\nde leitura' : 'O ano de leitura\nde $reader', maxLines: 3, overflow: TextOverflow.ellipsis, style: _title(context, 15, ink, height: 1.2)),
              ),
            ),
          ]),
          const SizedBox(height: 14),
          if (top.isNotEmpty)
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              for (final (i, b) in top.indexed)
                Padding(
                  padding: EdgeInsets.only(left: i == 0 ? 0 : 6),
                  child: Enter(from: .7 + i * .12, child: Cover(b, top.length > 3 ? (i == 0 ? 68 : 44) : 78)),
                ),
            ]),
          const SizedBox(height: 14),
          Wrap(spacing: 12, runSpacing: 9, children: [
            for (final (i, f) in facts.indexed)
              SizedBox(
                width: 128,
                child: Enter(
                  from: 1.2 + i * .1,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Fit(child: Text(f.$1, style: context.display(TextStyle(fontSize: 27, height: 1.05, letterSpacing: -.6, fontWeight: FontWeight.w700, color: accent)))),
                    Text(f.$2, style: const TextStyle(fontSize: 13, height: 1.25, color: soft)),
                  ]),
                ),
              ),
          ]),
          if (y.favorites.isNotEmpty) line('Livro do ano', y.favorites.first.title),
          if (y.author != null) line('Quem mais fez companhia', y.author!.name),
          if (y.style != null) line('O jeito do ano', 'Leitura ${y.style!.title}'),
        ]),
      ),
    );
    return Inside(
      side: 20,
      child: Column(children: [
        Expanded(child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: Padding(padding: const EdgeInsets.all(6), child: card)))),
        if (onMarble != null) ...[
          const SizedBox(height: 14),
          _MarblePicker(marble, onMarble!),
        ],
      ]),
    );
  }
}

/// As cores do papel, em bolinhas.
class _MarblePicker extends StatelessWidget {
  final PaperMarble at;
  final ValueChanged<PaperMarble> onPick;
  const _MarblePicker(this.at, this.onPick);
  @override
  Widget build(BuildContext context) => Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        for (final m in kMarbles)
          Semantics(
            button: true,
            selected: m == at,
            label: 'Papel ${m.name.toLowerCase()}',
            excludeSemantics: true,
            onTap: () => onPick(m),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onPick(m),
              child: SizedBox(
                width: 38,
                height: 44,
                child: Center(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    width: m == at ? 34 : 27,
                    height: m == at ? 34 : 27,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: m.ground,
                      border: Border.all(color: paper, width: m == at ? 3.5 : 1.5),
                      boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 5, offset: Offset(0, 2))],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ]);
}
