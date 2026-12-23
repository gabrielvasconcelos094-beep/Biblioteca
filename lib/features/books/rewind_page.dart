import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:provider/provider.dart';

import '../../core/book_tint.dart';
import '../../core/languages.dart';
import '../../core/poster.dart';
import '../../core/prefs.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/goals.dart';
import '../../domain/insights.dart';
import '../../domain/rewind.dart';
import '../../domain/snapshot.dart';
import '../../domain/stats.dart';
import '../goals/goals_page.dart';
import '../shelves/spines.dart';
import '../stats/charts.dart' show decimal, languageColor, number;

const _paper = Color(0xFFFFFBF3);
const _gold = Color(0xFFFDC500);
Color get _soft => _paper.withValues(alpha: .74);

/// O ano em cartazes, feitos com os livros da pessoa. Toque nos lados para andar;
/// cada um pode ser compartilhado como imagem.
class RewindPage extends StatefulWidget {
  final int year;
  final DateTime? now;
  const RewindPage({super.key, required this.year, this.now});
  @override
  State<RewindPage> createState() => _RewindPageState();
}

class _RewindPageState extends State<RewindPage> {
  final _pages = PageController();
  final List<GlobalKey> _keys = [for (var i = 0; i < 12; i++) GlobalKey()];
  int _at = 0;
  bool _sharing = false;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _step(int by, int n) {
    final to = _at + by;
    if (to < 0 || to >= n) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _pages.jumpToPage(to);
    } else {
      _pages.animateToPage(to, duration: const Duration(milliseconds: 260), curve: Curves.easeOut);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final p = context.pal;
    final now = widget.now ?? DateTime.now();
    final year = widget.year;
    final story = yearStory(s, year);
    if (story.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text('Retrospectiva de $year')),
        body: EmptyState(icon: Icons.auto_awesome_outlined, text: 'Ainda não há leituras registradas em $year.'),
      );
    }

    // Um fundo por cartaz, tirado das capas do ano.
    Color inkOf(BookRow? b) => b == null ? p.primaryDark : bookInk(b, p);
    final inks = [for (final b in story.books) bookInk(b, p)];
    Color ink(int i) => inks.isEmpty ? p.primaryDark : inks[(i * 5) % inks.length];
    final goal = store.yearGoal(year);
    final verdict = yearRecap(s, s.settings, year, now).goalVerdict;
    final running = year == now.year;
    final st = streak(s, now);

    final posters = <(String, Color, Widget)>[
      if (story.books.isNotEmpty) ('pilha', p.dark ? Color.lerp(p.primaryDark, Colors.black, .25)! : p.primaryDark, _PilePoster(story, running: running)),
      if (story.totals.pages > 0) ('paginas', ink(1), _PagesPoster(story, bestStreak: running ? st.best : null, today: now)),
      if (story.languages.length > 1) ('idiomas', const Color(0xFF23201C), _LanguagesPoster(story)),
      if (story.bestMonth != null && story.books.length > 2) ('mes', inkOf(story.bestMonthBooks.first), _MonthPoster(story)),
      if (story.favorites.isNotEmpty) ('favoritos', inkOf(story.favorites.first), _FavoritesPoster(story)),
      if (story.longest != null || story.fastest != null) ('folego', inkOf(story.longest ?? story.fastest?.book), _StaminaPoster(story)),
      if (story.author != null) ('autor', inkOf(story.author!.books.first), _AuthorPoster(story)),
      if (story.quote != null) ('trecho', inkOf(s.book(story.quote!.bookId)), _QuotePoster(story.quote!, s.book(story.quote!.bookId)!, s)),
      if (goal != null) ('meta', p.dark ? Color.lerp(p.primaryDark, Colors.black, .25)! : p.primaryDark, _GoalPoster(year, story.totals.books, goal.books, running ? null : verdict)),
    ];
    final at = _at.clamp(0, posters.length - 1);
    final last = at == posters.length - 1;
    final askGoal = last && year >= now.year && store.yearGoal(year + 1) == null;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: posters[at].$2,
        body: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 4, 0),
              child: Row(children: [
                for (var i = 0; i < posters.length; i++)
                  Expanded(
                    child: Container(
                      height: 3,
                      margin: const EdgeInsets.only(right: 4),
                      decoration: BoxDecoration(color: _paper.withValues(alpha: i <= at ? .95 : .3), borderRadius: BorderRadius.circular(2)),
                    ),
                  ),
                IconButton(
                  tooltip: 'Fechar',
                  onPressed: () => Navigator.maybePop(context),
                  icon: const Icon(Icons.close, color: _paper),
                ),
              ]),
            ),
            Expanded(
              child: PageView.builder(
                controller: _pages,
                onPageChanged: (i) => setState(() => _at = i),
                itemCount: posters.length,
                itemBuilder: (_, i) => LayoutBuilder(
                  builder: (_, box) => GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (d) => _step(d.localPosition.dx < box.maxWidth * .32 ? -1 : 1, posters.length),
                    child: Center(child: Poster(boundary: _keys[i], color: posters[i].$2, child: posters[i].$3)),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
              child: OverflowBar(
                alignment: MainAxisAlignment.center,
                overflowAlignment: OverflowBarAlignment.center,
                spacing: 10,
                overflowSpacing: 4,
                children: [
                  TextButton.icon(
                    style: TextButton.styleFrom(foregroundColor: _paper),
                    onPressed: _sharing
                        ? null
                        : () async {
                            setState(() => _sharing = true);
                            await sharePoster(context, _keys[at], 'leitura-$year-${posters[at].$1}', text: _summary(story));
                            if (mounted) setState(() => _sharing = false);
                          },
                    icon: const Icon(Icons.ios_share),
                    label: const Text('Compartilhar imagem'),
                  ),
                  if (askGoal)
                    FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: _gold, foregroundColor: const Color(0xFF1E1E1E)),
                      onPressed: () => openGoalCeremony(context, year + 1),
                      icon: const Icon(Icons.approval),
                      label: Text('Definir a meta de ${year + 1}'),
                    ),
                ],
              ),
            ),
          ]),
        ),
      ),
    );
  }

  static String _summary(YearStory y) => [
        'Minha leitura em ${y.year}: ${plural(y.totals.books, 'livro', 'livros')}',
        if (y.totals.pages > 0) ', ${number(y.totals.pages)} páginas',
        if (y.languages.length > 1) ', em ${y.languages.length} idiomas',
        '.',
      ].join();
}

Widget _page({required List<Widget> children, Widget? bottom}) => Padding(
      padding: const EdgeInsets.fromLTRB(26, 26, 26, 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [...children, if (bottom != null) Expanded(child: bottom)]),
    );

Widget _big(BuildContext context, String t, {double size = 58, Color color = _paper}) => FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(t, style: context.display(TextStyle(fontSize: size, height: 1.08, fontWeight: FontWeight.w600, color: color))),
    );

Widget _say(String t, {double size = 17}) => Text(t, style: TextStyle(fontSize: size, height: 1.4, color: _soft));

/// Capa a proporção certa, com sombra, para os cartazes.
Widget _cover(BookRow b, double width) => DecoratedBox(
      decoration: const BoxDecoration(boxShadow: [BoxShadow(color: Color(0x66000000), blurRadius: 14, offset: Offset(0, 6))]),
      child: CoverImage(b, width: width, radius: 5),
    );

class _PilePoster extends StatelessWidget {
  final YearStory y;
  final bool running;
  const _PilePoster(this.y, {required this.running});
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(26, 26, 26, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${y.year}', style: context.display(const TextStyle(fontSize: 76, height: 1, fontWeight: FontWeight.w600, color: _paper))),
            const SizedBox(height: 6),
            Text(
              '${plural(y.books.length, 'livro', 'livros')}${running ? ' até agora' : ''}',
              style: context.display(const TextStyle(fontSize: 24, color: _gold, fontWeight: FontWeight.w600)),
            ),
          ]),
        ),
        const SizedBox(height: 18),
        Expanded(child: Align(alignment: Alignment.bottomCenter, child: _TitlePile(y.books))),
        const Plank(height: 12),
        Container(height: 26, color: Colors.black.withValues(alpha: .18)),
      ]);
}

/// Os livros deitados, um sobre o outro, com o título na lombada e a grossura
/// das páginas. Muitos livros viram duas ou três pilhas.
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
        final scale = math.min((box.maxHeight - per) / tallest, .1);
        final width = (box.maxWidth - 40 - (n - 1) * 10) / n;
        return Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (final (i, c) in columns.indexed) ...[
            if (i > 0) const SizedBox(width: 10),
            SizedBox(
              width: width,
              // o primeiro livro do ano fica embaixo, o último no topo
              child: Column(mainAxisSize: MainAxisSize.min, children: [for (final b in c.reversed) _slab(context, b, _pages(b) * scale, width)]),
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

class _PagesPoster extends StatelessWidget {
  final YearStory y;
  final int? bestStreak;
  final DateTime today;
  const _PagesPoster(this.y, {required this.bestStreak, required this.today});
  @override
  Widget build(BuildContext context) {
    final best = y.heat.best;
    final cm = stackHeightCm(y.totals.pages);
    return _page(
      children: [
        const SizedBox(height: 10),
        _big(context, number(y.totals.pages), size: 92),
        Text('páginas', style: context.display(const TextStyle(fontSize: 34, height: 1.1, color: _gold, fontWeight: FontWeight.w600))),
        const SizedBox(height: 16),
        if (cm >= 5) _say('Uma pilha de papel de uns ${cm >= 100 ? '${decimal(cm / 100)} m' : '${cm.round()} cm'}.'),
      ],
      bottom: Column(mainAxisAlignment: MainAxisAlignment.end, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        CustomPaint(size: const Size(308, 46), painter: _YearStrip(y.heat, dayOf(today))),
        const SizedBox(height: 22),
        _say('${plural(y.heat.activeDays, 'dia', 'dias')} com leitura'),
        if (y.totals.seconds >= 3600) _say('${Fmt.span(y.totals.seconds)} no cronômetro'),
        if (bestStreak != null && bestStreak! > 2) _say('$bestStreak dias seguidos sem falhar'),
        if (best != null) _say('${number(best.$2)} páginas só em ${DateFormat("d 'de' MMMM", 'pt_BR').format(best.$1)}'),
      ]),
    );
  }
}

/// O ano inteiro em uma faixa: 53 semanas por 7 dias.
class _YearStrip extends CustomPainter {
  final YearHeat heat;
  final DateTime today;
  const _YearStrip(this.heat, this.today);
  @override
  void paint(Canvas canvas, Size size) {
    final first = mondayOf(DateTime(heat.year));
    final weeks = daysBetween(first, DateTime(heat.year, 12, 31)) ~/ 7 + 1;
    final step = size.width / weeks;
    final paint = Paint();
    for (var d = DateTime(heat.year); d.year == heat.year; d = addDays(d, 1)) {
      final n = daysBetween(first, d);
      final level = heat.level(d);
      paint.color = d.isAfter(today)
          ? _paper.withValues(alpha: .06)
          : (level == 0 ? _paper.withValues(alpha: .16) : Color.lerp(_paper.withValues(alpha: .3), _gold, const [0.0, .25, .5, .75, 1.0][level])!);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(n ~/ 7 * step, n % 7 * step, step - 1, step - 1), const Radius.circular(1.2)),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_YearStrip o) => o.heat != heat;
}

class _LanguagesPoster extends StatelessWidget {
  final YearStory y;
  const _LanguagesPoster(this.y);
  @override
  Widget build(BuildContext context) {
    final l = y.languages.take(6).toList();
    final top = l.first.m.books;
    return _page(
      children: [
        Text('Um ano em ${l.length < y.languages.length ? y.languages.length : l.length} idiomas',
            style: context.display(const TextStyle(fontSize: 30, height: 1.15, color: _paper, fontWeight: FontWeight.w600))),
        const SizedBox(height: 18),
      ],
      bottom: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.topLeft,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final x in l)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                // a palavra cresce com o quanto se leu naquele idioma
                Text(kBookWord[x.code] ?? languageLabel(x.code).toLowerCase(),
                    style: context.display(TextStyle(
                        fontSize: 34 + 58 * math.sqrt(x.m.books / top), height: 1, fontWeight: FontWeight.w600, color: languageColor(x.code, dark: true)))),
                const SizedBox(height: 2),
                _say(
                    '${plural(x.m.books, 'livro', 'livros')} em ${languageLabel(x.code).toLowerCase()}'
                    '${x.m.pages > 0 ? ', ${number(x.m.pages)} páginas' : ''}',
                    size: 14.5),
              ]),
            ),
        ]),
      ),
    );
  }
}

class _MonthPoster extends StatelessWidget {
  final YearStory y;
  const _MonthPoster(this.y);
  @override
  Widget build(BuildContext context) {
    final name = toBeginningOfSentenceCase(DateFormat.MMMM('pt_BR').format(DateTime(2000, y.bestMonth!)));
    final n = y.bestMonthBooks.length;
    return _page(
      children: [
        _say('O seu mês de leitura foi'),
        const SizedBox(height: 4),
        _big(context, name, size: 70, color: _gold),
        const SizedBox(height: 6),
        _say('${plural(n, 'livro concluído', 'livros concluídos')} em um mês só', size: 18),
      ],
      bottom: Align(alignment: Alignment.bottomCenter, child: _covers(y.bestMonthBooks)),
    );
  }
}

/// Capas do tamanho que couber: uma grande, duas ou três lado a lado, ou grade.
Widget _covers(List<BookRow> books) {
  final l = books.take(9).toList();
  final per = l.length <= 2 ? l.length : (l.length == 4 ? 2 : 3);
  final width = switch (per) { 1 => 200.0, 2 => 142.0, _ => 92.0 };
  return Wrap(
    alignment: WrapAlignment.center,
    spacing: 14,
    runSpacing: 14,
    children: [for (final b in l) _cover(b, l.length == 4 ? 118 : width)],
  );
}

class _FavoritesPoster extends StatelessWidget {
  final YearStory y;
  const _FavoritesPoster(this.y);
  @override
  Widget build(BuildContext context) {
    final l = y.favorites;
    final s = context.watch<LibraryStore>().snap;
    return _page(
      children: [
        Text(l.length == 1 ? 'O livro do ano' : 'Os livros do ano',
            style: context.display(const TextStyle(fontSize: 40, height: 1.1, color: _paper, fontWeight: FontWeight.w600))),
        const SizedBox(height: 6),
        _say(l.length == 1 ? 'A sua maior nota' : 'As suas maiores notas'),
      ],
      bottom: l.length > 3
          ? Align(alignment: Alignment.bottomCenter, child: _covers(l))
          : Column(mainAxisAlignment: MainAxisAlignment.end, children: [
              for (final b in l)
                Padding(
                  padding: const EdgeInsets.only(top: 18),
                  child: Row(children: [
                    _cover(b, l.length == 1 ? 130 : 84),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(b.title,
                            maxLines: 4,
                            overflow: TextOverflow.ellipsis,
                            style: context.display(const TextStyle(fontSize: 20, height: 1.2, color: _paper, fontWeight: FontWeight.w600))),
                        const SizedBox(height: 3),
                        _say(s.authorsOf(b).join(', '), size: 14),
                        const SizedBox(height: 6),
                        Row(children: [
                          for (var i = 1; i <= 5; i++)
                            Icon(b.rating! >= i ? Icons.star : (b.rating! >= i - .5 ? Icons.star_half : Icons.star_border), color: _gold, size: 18),
                        ]),
                      ]),
                    ),
                  ]),
                ),
            ]),
    );
  }
}

class _StaminaPoster extends StatelessWidget {
  final YearStory y;
  const _StaminaPoster(this.y);

  Widget _row(BuildContext context, BookRow b, String what, String value) => Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        _cover(b, 118),
        const SizedBox(width: 18),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _say(what, size: 15),
            _big(context, value, size: 34, color: _gold),
            const SizedBox(height: 4),
            Text(b.title,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: context.display(const TextStyle(fontSize: 18, height: 1.2, color: _paper, fontWeight: FontWeight.w600))),
          ]),
        ),
      ]);

  @override
  Widget build(BuildContext context) => _page(
        children: [
          Text('Fôlego de leitura', style: context.display(const TextStyle(fontSize: 34, height: 1.1, color: _paper, fontWeight: FontWeight.w600))),
        ],
        bottom: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
          if (y.longest case final b?) _row(context, b, 'O mais longo', '${number(b.pageCount!)} páginas'),
          if (y.longest != null && y.fastest != null) const SizedBox(height: 28),
          if (y.fastest case final f?) _row(context, f.book, 'O mais rápido', f.days == 1 ? 'em um dia' : 'em ${f.days} dias'),
        ]),
      );
}

class _AuthorPoster extends StatelessWidget {
  final YearStory y;
  const _AuthorPoster(this.y);
  @override
  Widget build(BuildContext context) {
    final a = y.author!;
    return _page(
      children: [
        _say('Quem mais lhe fez companhia'),
        const SizedBox(height: 8),
        Text(a.name,
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            style: context.display(const TextStyle(fontSize: 46, height: 1.08, color: _gold, fontWeight: FontWeight.w600))),
        const SizedBox(height: 10),
        _say('${a.books.length} livros${a.pages > 0 ? ', ${number(a.pages)} páginas' : ''}', size: 18),
      ],
      bottom: Align(alignment: Alignment.bottomCenter, child: _covers(a.books)),
    );
  }
}

class _QuotePoster extends StatelessWidget {
  final NoteRow n;
  final BookRow b;
  final Snapshot s;
  const _QuotePoster(this.n, this.b, this.s);
  @override
  Widget build(BuildContext context) {
    final t = n.body.trim();
    final size = t.length < 80 ? 32.0 : (t.length < 150 ? 26.0 : 21.0);
    return _page(
      children: [_say('Um trecho para guardar'), const SizedBox(height: 14)],
      bottom: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: SingleChildScrollView(
              physics: const NeverScrollableScrollPhysics(),
              child: Text(t, style: context.display(TextStyle(fontSize: size, height: 1.35, color: _paper))),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Row(children: [
          _cover(b, 48),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(b.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _gold, fontWeight: FontWeight.w600, fontSize: 16)),
              _say([s.authorsOf(b).join(', '), if (n.page != null) 'página ${n.page}'].where((x) => x.isNotEmpty).join(', '), size: 14),
            ]),
          ),
        ]),
      ]),
    );
  }
}

class _GoalPoster extends StatelessWidget {
  final int year, done, goal;
  final String? verdict;
  const _GoalPoster(this.year, this.done, this.goal, this.verdict);
  @override
  Widget build(BuildContext context) {
    final reached = done >= goal;
    return _page(
      children: [
        Text('A meta de $year', style: context.display(const TextStyle(fontSize: 34, height: 1.1, color: _paper, fontWeight: FontWeight.w600))),
        const SizedBox(height: 6),
        _say(verdict ?? (reached ? 'Já cumprida!' : '${goal - done == 1 ? 'Falta 1' : 'Faltam ${goal - done}'} para chegar lá.'), size: 18),
      ],
      bottom: Column(mainAxisAlignment: MainAxisAlignment.end, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _big(context, '$done', size: 150, color: reached ? _gold : _paper),
        _say('de $goal livros', size: 24),
        const SizedBox(height: 22),
        // uma lombada por livro da meta; em ouro, as que já foram lidas
        Wrap(spacing: 4, runSpacing: 6, children: [
          for (var i = 0; i < math.min(math.max(goal, done), 120); i++)
            Container(
              width: 9,
              height: 26 + (i * 7 % 4) * 2.0,
              decoration: BoxDecoration(color: i < done ? _gold : _paper.withValues(alpha: .2), borderRadius: BorderRadius.circular(1.5)),
            ),
        ]),
      ]),
    );
  }
}
