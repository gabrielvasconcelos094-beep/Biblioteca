import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/language_field.dart';
import '../../core/languages.dart';
import '../../core/prefs.dart';
import '../../core/poster.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/undo.dart';
import '../../core/widgets.dart';
import '../../data/library_store.dart';
import '../../domain/goals.dart';
import '../../domain/reading_plan.dart';
import '../../domain/stats.dart';
import 'goal_widgets.dart';
import 'plan_forecast.dart' show ReadingDaysPicker;
import 'plan_page.dart';
import 'plan_widgets.dart';
import 'year_shelf.dart';

/// A cerimônia de definir a meta de leitura de um ano, em passos de tela cheia:
/// o ano que termina, quantos livros, quais livros, metas extras, a ficha de
/// compromisso (segurar para selar) e a comemoração. A prateleira do ano passa
/// por todos: cheia no primeiro, vazia no segundo, e se enche no terceiro.
class GoalCeremonyPage extends StatefulWidget {
  final int year;

  /// Edição de uma meta existente: começa direto no número.
  final bool editing;

  /// Relógio injetável (testes).
  final DateTime? now;
  const GoalCeremonyPage({super.key, required this.year, this.editing = false, this.now});

  @override
  State<GoalCeremonyPage> createState() => _GoalCeremonyPageState();
}

class _GoalCeremonyPageState extends State<GoalCeremonyPage> with WidgetsBindingObserver {
  late final DateTime _now = widget.now ?? DateTime.now();
  late final LibraryStore _store = context.read<LibraryStore>();
  late final PageController _pager;
  late int _step;

  /// O número marcado: uma base. A meta nunca pede menos livros do que os da lista.
  late int _base;
  int get _inList => _list.where((x) => _store.snap.book(x) != null).length;
  int get _books => math.max(_base, _inList);
  late List<GoalSuggestion> _suggestions;
  bool _pagesOn = false, _hoursOn = false, _langOn = false;
  int _pages = 0, _hours = 0;
  late Map<String, int> _langs;
  late final TextEditingController _motto;
  late final TextEditingController _name;
  bool _sealed = false;
  late List<int> _list;
  late ReadingDays _days;

  /// A lista não tem ordem de leitura.
  late bool _free;
  YearGoal? _existing;

  /// Mudou algo que ainda não foi guardado, e se já se guardou algo nesta visita.
  bool _dirty = false, _kept = false;
  Timer? _soon;

  /// As gravações em fila: a última a sair é a última pedida.
  Future<void> _writing = Future.value();
  final _ticketKey = GlobalKey();
  final _fmtN = NumberFormat.decimalPattern('pt_BR');

  @override
  void initState() {
    super.initState();
    final store = context.read<LibraryStore>();
    final s = store.snap;
    final existing = _existing = store.yearGoal(widget.year, now: _now);
    final draft = store.goalDraft(widget.year, now: _now);
    _days = existing?.days ?? draft?.days ?? const ReadingDays();
    _free = existing?.free ?? draft?.free ?? false;
    _suggestions = suggestGoals(s, s.settings, widget.year, _now);
    _base = existing?.base ?? existing?.books ?? draft?.books ?? defaultGoal(_suggestions);
    // Livros levados do ano anterior esperam aqui, mesmo antes de haver meta.
    _list = existing?.bookIds.toList() ?? parseIdList(s.settings[goalKey('list', widget.year)]);
    _langOn = (existing?.langs.isNotEmpty ?? false) || (draft?.langOn ?? false);
    _langs = {...?existing?.langs, if (existing == null) ...?draft?.langs};
    if (_langs.isEmpty) _langs = {_suggestLanguage(): (_books ~/ 4).clamp(1, _books)};
    final sum = summarizeSelection(s, _list, _books, widget.year, store.goalSpeed, _days, _now);
    _pagesOn = existing?.pages != null || (draft?.pagesOn ?? false);
    _pages = existing?.pages ?? draft?.pages ?? _round(sum.yearPages, 500);
    _hoursOn = existing?.hours != null || (draft?.hoursOn ?? false);
    _hours = existing?.hours ?? draft?.hours ?? _round(_yearHours(store, sum), 10);
    _motto = TextEditingController(text: existing?.motto ?? draft?.motto ?? '');
    _name = TextEditingController(text: store.readerName);
    _step = widget.editing ? 1 : draft?.step ?? 0;
    WidgetsBinding.instance.addObserver(this);
    _pager = PageController(initialPage: _step);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _keep();
    _pager.dispose();
    _motto.dispose();
    _name.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _keep();
  }

  /// Muda uma escolha. Nada espera o fim da cerimônia para ser guardado: a meta por
  /// fazer fica à espera de quem volta, e a que já existe muda na hora.
  void _set(VoidCallback change) {
    setState(change);
    _touched();
  }

  void _touched() {
    _dirty = true;
    _soon?.cancel();
    _soon = Timer(const Duration(milliseconds: 600), _keep);
  }

  /// Guarda o que mudou, sem selar.
  Future<void> _keep() {
    _soon?.cancel();
    if (!_dirty || _sealed) return _writing;
    _dirty = false;
    _kept = true;
    final goal = _existing == null ? null : _goal();
    final ids = [..._list], name = _name.text;
    final draft = GoalDraft(
      year: widget.year,
      step: _step.clamp(1, 4),
      books: _base,
      pages: _pages,
      hours: _hours,
      langs: {..._langs},
      pagesOn: _pagesOn,
      hoursOn: _hoursOn,
      langOn: _langOn,
      free: _free,
      motto: _motto.text,
      days: _days,
    );
    return _writing = _writing.then((_) async {
      if (goal == null) {
        await _store.saveGoalDraft(draft, ids);
      } else {
        await _store.saveYearGoal(goal);
      }
      if (name.trim() != _store.readerName) await _store.setReaderName(name);
    });
  }

  /// Sai deixando tudo guardado, e diz isso.
  Future<void> _leave() async {
    final messenger = ScaffoldMessenger.of(context), nav = Navigator.of(context);
    await _keep();
    if (!mounted) return;
    final before = _existing;
    if (before != null && _kept) {
      undoSnack(messenger, 'Meta de ${widget.year} atualizada.', () async {
        await _store.saveYearGoal(before);
      });
    } else if (before == null && _kept) {
      messenger
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text('A meta de ${widget.year} ficou guardada. Continue quando quiser.')));
    }
    nav.pop();
  }

  /// "Salvar e continuar depois": guarda mesmo sem nada ter mudado.
  void _later() {
    if (_existing == null) _dirty = true;
    _leave();
  }

  /// A meta diária de antes desta visita.

  /// As horas do ano inteiro: as que faltam e as já registradas nele, que são as
  /// que a barra da meta soma.
  int _yearHours(LibraryStore store, SelectionSummary sum) => sum.hours + secondsPerDay(store.snap, DateRange.year(widget.year)).values.fold(0, (a, x) => a + x) ~/ 3600;

  static int _round(int v, int step) => v <= step ? step : ((v / step).round() * step);

  /// Idioma sugerido para a meta extra: o 2º mais lido; senão inglês.
  String _suggestLanguage() {
    final s = context.read<LibraryStore>().snap;
    final count = <String, int>{};
    for (final b in s.books) {
      if (b.languageCode != null) count[b.languageCode!] = (count[b.languageCode!] ?? 0) + 1;
    }
    final sorted = count.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    if (sorted.length >= 2) return sorted[1].key;
    if (sorted.length == 1 && sorted.first.key != 'pt') return sorted.first.key;
    return sorted.isNotEmpty && sorted.first.key == 'en' ? 'es' : 'en';
  }

  void _go(int step) {
    FocusScope.of(context).unfocus();
    setState(() => _step = step);
    if (MediaQuery.of(context).disableAnimations) {
      _pager.jumpToPage(step);
    } else {
      _pager.animateToPage(step, duration: const Duration(milliseconds: 420), curve: Curves.easeInOutCubic);
    }
  }

  void _back() {
    if (_sealed) {
      Navigator.of(context).pop();
    } else if (_first) {
      _leave();
    } else {
      _go(_step - 1);
    }
  }

  /// O primeiro passo desta visita: dali, voltar é sair.
  bool get _first => _step == 0 || (widget.editing && _step == 1);

  YearGoal _goal() => YearGoal(
        year: widget.year,
        books: _books,
        base: _base < _books ? _base : null,
        bookIds: [..._list],
        free: _free,
        pages: _pagesOn ? _pages : null,
        hours: _hoursOn ? _hours : null,
        langs: _langOn ? {..._langs} : const {},
        motto: _motto.text,
        // Ajustar a meta não recomeça o plano: o atraso de verdade continua lá.
        setAt: _existing == null ? _now : _existing!.setAt,
        days: _days,
      );

  Future<void> _seal() async {
    final store = _store;
    _soon?.cancel();
    _dirty = false;
    await _writing; // o que estava em fila não pode chegar depois do selo
    await store.saveYearGoal(_goal());
    await store.setReaderName(_name.text);
    if (!mounted) return;
    setState(() => _sealed = true);
    _go(5);
  }

  Future<void> _share() =>
      sharePoster(context, _ticketKey, 'meta-de-leitura-${widget.year}', text: 'Minha meta de leitura para ${widget.year}: ${plural(_books, 'livro', 'livros')}.');

  @override
  Widget build(BuildContext context) {
    context.watch<LibraryStore>(); // os passos só leem; quem escuta é a página
    final p = context.pal;
    final steps = [_retro, _number, _listStep, _extras, _commit, _celebration];
    return PopScope(
      canPop: _sealed,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        backgroundColor: p.primaryDark,
        body: Stack(
          children: [
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [p.primary, Color.lerp(p.primaryDark, Colors.black, .25)!],
                ),
              ),
            ),
            SafeArea(
              child: Column(
                children: [
                  _topBar(),
                  Expanded(
                    // Só o passo à vista é montado: cada um refaz as contas do ano.
                    child: PageView.builder(
                      controller: _pager,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: steps.length,
                      itemBuilder: (_, i) => steps[i](),
                    ),
                  ),
                ],
              ),
            ),
            if (_sealed) const Positioned.fill(child: ConfettiBurst()),
          ],
        ),
      ),
    );
  }

  Widget _topBar() => Padding(
    padding: const EdgeInsets.fromLTRB(4, 4, 16, 0),
    child: Row(
      children: [
        IconButton(
          tooltip: _first || _sealed ? 'Fechar' : 'Voltar',
          icon: Icon(
            _first || _sealed ? Icons.close : Icons.arrow_back,
            color: Colors.white,
          ),
          onPressed: _back,
        ),
        const SizedBox(width: 4),
        Expanded(
          child: _sealed
              ? const SizedBox.shrink()
              : Row(
                  children: [
                    for (var i = 0; i < 5; i++)
                      Expanded(
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 300),
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          height: 4,
                          decoration: BoxDecoration(
                            color: i <= _step ? GoalColors.gold : Colors.white24,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                  ],
                ),
        ),
      ],
    ),
  );

  // ── passos ─────────────────────────────────────────────────────────────

  /// A página já está dentro da área segura: a barra do celular não se desconta de novo.
  Widget _scroll(List<Widget> children, {Widget? bottom}) => Column(
    children: [
      Expanded(
        child: _FadeBelow(child: ListView(padding: const EdgeInsets.fromLTRB(24, 18, 24, 24), children: children)),
      ),
      if (bottom != null) Padding(padding: const EdgeInsets.fromLTRB(24, 4, 24, 12), child: bottom),
    ],
  );

  /// O botão do passo; [quiet] quando seguir adiante não é o que o passo propõe.
  Widget _primary(String label, VoidCallback onTap, {bool quiet = false}) => SizedBox(
    width: double.infinity,
    height: 56,
    child: FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: quiet ? Colors.white.withValues(alpha: .12) : GoalColors.gold,
        foregroundColor: quiet ? Colors.white : GoalColors.ink,
        textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(fontSize: 17, fontWeight: FontWeight.w800),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      ),
      onPressed: onTap,
      child: Text(label),
    ),
  );

  /// O botão do passo e, embaixo, a saída que guarda tudo como está.
  Widget _next(Widget button) => Column(mainAxisSize: MainAxisSize.min, children: [
    button,
    TextButton(
      style: TextButton.styleFrom(foregroundColor: Colors.white),
      onPressed: _later,
      child: Text(_existing == null ? 'Salvar e continuar depois' : 'Salvar e sair'),
    ),
  ]);

  TextStyle get _h1 => context.display(const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w600, height: 1.15));
  TextStyle get _body => TextStyle(color: context.pal.soft, fontSize: 15, height: 1.4);

  Widget _retro() {
    final store = context.read<LibraryStore>();
    final s = store.snap;
    final prev = widget.year - 1;
    final r = yearRecap(s, s.settings, prev, _now);
    final fmt = Fmt.of(store);
    if (r.empty) {
      return _scroll([
        const SizedBox(height: 40),
        Icon(Icons.auto_stories, size: 72, color: GoalColors.gold.withValues(alpha: .9)),
        const SizedBox(height: 24),
        Text('${widget.year}: uma página em branco.', style: _h1),
        const SizedBox(height: 12),
        Text(
          'Ainda não há leituras registradas em $prev, então vamos começar do jeito certo: '
          'escolhendo quantos livros você quer ler em ${widget.year}.',
          style: _body,
        ),
      ], bottom: _primary('Escolher minha meta', () => _go(1)));
    }
    final unfinished = _now.year == prev;
    final fav = r.favorite == null ? null : s.book(r.favorite!.id);
    final ring = r.goal == null ? null : (r.totals.books / r.goal!).clamp(0.0, 1.0);
    return _scroll([
      Text('Antes de olhar para ${widget.year}, um brinde a $prev.', style: _body),
      const SizedBox(height: 18),
      Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CountUp(
                  r.totals.books,
                  style: context.display(const TextStyle(color: Colors.white, fontSize: 92, fontWeight: FontWeight.w600, height: 1)),
                ),
                Text(
                  r.totals.books == 1 ? 'livro lido em $prev' : 'livros lidos em $prev',
                  style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
          if (ring != null)
            SizedBox(
              width: 96,
              height: 96,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: ring),
                    duration: MediaQuery.of(context).disableAnimations ? Duration.zero : const Duration(milliseconds: 1600),
                    curve: Curves.easeOutCubic,
                    builder: (_, v, _) => SizedBox.expand(
                      child: CircularProgressIndicator(
                        value: v,
                        strokeWidth: 8,
                        strokeCap: StrokeCap.round,
                        backgroundColor: Colors.white12,
                        color: r.totals.books >= r.goal! ? GoalColors.gold : const Color(0xFF7FD1CF),
                      ),
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${(r.totals.books / r.goal! * 100).round()}%',
                        style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800),
                      ),
                      Text('de ${r.goal}', style: TextStyle(color: context.pal.soft, fontSize: 12)),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
      if (r.goalVerdict case final said?) ...[
        const SizedBox(height: 14),
        Text(
          unfinished && r.totals.books < r.goal! ? '${r.goal! - r.totals.books == 1 ? 'Falta 1' : 'Faltam ${r.goal! - r.totals.books}'} para a meta de ${r.goal}.' : said,
          style: TextStyle(
            color: r.totals.books >= r.goal! ? GoalColors.gold : Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
      if (r.totals.books > 0) ...[
        const SizedBox(height: 20),
        // Só os lidos, na ordem em que terminaram.
        YearShelf(
          buildPlan(s, YearGoal(year: prev, books: r.totals.books), _now, pagesPerHour: store.goalSpeed),
          onDark: true,
          markers: false,
        ),
      ],
      const SizedBox(height: 18),
      Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: .09), borderRadius: BorderRadius.circular(18)),
        child: Row(
          children: [
            _fact(_fmtN.format(r.totals.pages), 'páginas'),
            if (r.totals.seconds > 0) _fact(Fmt.span(r.totals.seconds), 'de leitura'),
            _fact('${r.activeDays}', r.activeDays == 1 ? 'dia de leitura' : 'dias de leitura'),
          ],
        ),
      ),
      const SizedBox(height: 18),
      if (r.bestMonth > 0)
        _line(
          Icons.local_fire_department,
          'Seu mês mais forte foi ${DateFormat('MMMM', 'pt_BR').format(DateTime(prev, r.bestMonth))}, com ${r.bestMonthBooks} ${r.bestMonthBooks == 1 ? 'livro' : 'livros'}.',
        ),
      if (r.topLanguage != null) _line(Icons.translate, 'Idioma mais lido: ${languageLabel(r.topLanguage)}.'),
      if (fav != null) ...[
        const SizedBox(height: 10),
        Row(
          children: [
            Container(
              decoration: const BoxDecoration(
                boxShadow: [BoxShadow(color: Colors.black38, blurRadius: 10, offset: Offset(0, 4))],
              ),
              child: CoverImage(fav, width: 64, radius: 6),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    r.picked || (fav.rating ?? 0) > 0 ? 'O favorito do ano' : 'O último que você terminou',
                    style: TextStyle(color: context.pal.soft, fontSize: 13),
                  ),
                  Text(
                    fav.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                  if ((fav.rating ?? 0) > 0)
                    MiniStars(fav.rating!, size: 18, color: GoalColors.gold),
                ],
              ),
            ),
          ],
        ),
      ],
      if (unfinished) ...[
        const SizedBox(height: 18),
        Text(
          'Contado até ${fmt.date(_now)}: $prev ainda não acabou.',
          style: TextStyle(color: context.pal.soft, fontSize: 13),
        ),
      ],
    ], bottom: _primary('Planejar ${widget.year}', () => _go(1)));
  }

  Widget _fact(String v, String l) => Expanded(
    child: Column(
      children: [
        Text(
          v,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: context.display(const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w600)),
        ),
        const SizedBox(height: 2),
        Text(
          l,
          textAlign: TextAlign.center,
          style: TextStyle(color: context.pal.soft, fontSize: 13),
        ),
      ],
    ),
  );

  Widget _line(IconData i, String t) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(i, color: GoalColors.gold, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Text(t, style: const TextStyle(color: Colors.white, fontSize: 15, height: 1.35)),
        ),
      ],
    ),
  );

  Widget _number() {
    final store = context.read<LibraryStore>();
    final plan = planFor(store.snap, _books, widget.year, store.goalSpeed, _days, _now, _list);
    final shelf = buildPlan(store.snap, YearGoal(year: widget.year, books: _books, bookIds: _list, days: _days), _now, pagesPerHour: store.goalSpeed);
    final max = (_books * 1.5).clamp(60, 500).toDouble();
    // Abaixo dos livros já escolhidos não há o que marcar: a meta é, no mínimo, a lista.
    final least = math.max(1, _inList);
    void set(int v) => _set(() => _base = v.clamp(least, 999));
    return _scroll([
      Text('Quantos livros você quer ler em ${widget.year}?', style: _h1),
      const SizedBox(height: 26),
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          RepeatButton(icon: Icons.remove, tooltip: 'Menos um', onStep: _books > least ? () => set(_books - 1) : null),
          Expanded(
            child: Column(
              children: [
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 160),
                  transitionBuilder: (c, a) => ScaleTransition(
                    scale: Tween(begin: .85, end: 1.0).animate(a),
                    child: FadeTransition(opacity: a, child: c),
                  ),
                  child: Text(
                    '$_books',
                    key: ValueKey(_books),
                    style: context.display(const TextStyle(color: Colors.white, fontSize: 100, fontWeight: FontWeight.w600, height: 1)),
                  ),
                ),
                Text(_books == 1 ? 'livro' : 'livros', style: TextStyle(color: context.pal.soft, fontSize: 18)),
              ],
            ),
          ),
          RepeatButton(icon: Icons.add, tooltip: 'Mais um', onStep: () => set(_books + 1)),
        ],
      ),
      SliderTheme(
        data: SliderTheme.of(context).copyWith(
          activeTrackColor: GoalColors.gold,
          inactiveTrackColor: Colors.white24,
          thumbColor: GoalColors.gold,
          overlayColor: GoalColors.gold.withValues(alpha: .2),
        ),
        child: Slider(value: _books.toDouble().clamp(1, max), min: 1, max: max, onChanged: (v) => set(v.round())),
      ),
      if (_inList > 0)
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
          child: Text(
            _base < _inList
                ? 'Você tinha marcado $_base e já escolheu ${plural(_inList, 'livro', 'livros')}: a meta sobe junto com a lista.'
                : '${plural(_inList, 'livro já escolhido', 'livros já escolhidos')}. Este número é só uma base: se a lista passar dele, a meta sobe junto.',
            textAlign: TextAlign.center,
            style: TextStyle(color: context.pal.soft, fontSize: 14, height: 1.35),
          ),
        ),
      // A prateleira ganha uma vaga a cada livro da meta.
      YearShelf(shelf, onDark: true, markers: false),
      const SizedBox(height: 14),
      Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [for (final g in _suggestions) _SuggestionChip(g: g, selected: g.value == _books, onTap: g.value < least ? null : () => set(g.value))],
      ),
      const SizedBox(height: 22),
      Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: .09), borderRadius: BorderRadius.circular(18)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Na prática', style: context.display(const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w600))),
            const SizedBox(height: 12),
            _line(Icons.menu_book_outlined, '${plural(plan.pagesPerDay, 'página', 'páginas')} ${_days.everyDay ? 'por dia' : 'em cada dia de leitura'}, cerca de ${Fmt.span(plan.minutesPerDay * 60)}'),
            _line(Icons.event_repeat, plan.everyText),
            _line(Icons.calendar_month_outlined, plan.perMonthText),
            const SizedBox(height: 4),
            const Text('Em que dias você lê?', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            ReadingDaysPicker(days: _days, onToggle: _toggleDay, onDark: true),
            const SizedBox(height: 8),
            Text(
              '${_days.everyDay ? '' : 'Nos outros dias o plano não cobra nada. '}${_basis(shelf)}',
              style: TextStyle(color: context.pal.soft, fontSize: 13, height: 1.35),
            ),
          ],
        ),
      ),
    ], bottom: _next(_primary('Continuar', () => _go(2))));
  }

  /// De onde saem as páginas da conta: dos livros já escolhidos e, só para as vagas que
  /// ainda não têm livro, da média.
  String _basis(YearPlan plan) {
    final known = plan.queue.length + plan.taken.length, empty = plan.emptySlots;
    final speed = 'O tempo é a ${plan.pagesPerHour} páginas por hora.';
    final mean = '${plan.avgPages} páginas${empty == 1 && known > 0 ? '' : ' cada'}, ${plan.avgBasis.text}';
    if (known == 0) return empty == 0 ? speed : 'Sem livros escolhidos ainda, cada um conta com ${plan.avgPages} páginas, ${plan.avgBasis.text}. $speed';
    final real = 'A conta soma as páginas ${known == 1 ? 'do livro que já está' : 'dos $known livros que já estão'} na meta';
    return empty == 0 ? '$real. $speed' : '$real. ${empty == 1 ? 'A vaga livre conta' : 'As $empty vagas livres contam'} com $mean. $speed';
  }

  void _toggleDay(int d) {
    final now = _days.everyDay ? {1, 2, 3, 4, 5, 6, 7} : {..._days.week};
    now.contains(d) ? now.remove(d) : now.add(d);
    if (now.isNotEmpty) _set(() => _days = ReadingDays(now.length == 7 ? const {} : now));
  }

  /// Passo 2: os livros da meta, em ordem.
  Widget _listStep() {
    return _scroll(
      [
        Text('Quais livros vão fazer parte de ${widget.year}?', style: _h1),
        const SizedBox(height: 8),
        Text(
          'Em ordem, cada livro ganha as suas datas. Sem ordem, você escolhe na hora.',
          style: _body,
        ),
        const SizedBox(height: 18),
        PlanListEditor(
          year: widget.year,
          ids: _list,
          goalBooks: _books,
          now: _now,
          days: _days,
          langs: _langOn ? {..._langs.keys} : const {},
          free: _free,
          onFree: (v) => _set(() => _free = v),
          onChanged: (l) {
            if (!mounted) return; // "Desfazer" depois de sair
            _set(() => _list = l);
          },
        ),
      ],
      bottom: _next(_primary(_list.isEmpty ? 'Continuar sem lista' : 'Continuar', () {
        // As metas extras acompanham o plano enquanto estão desligadas.
        final store = context.read<LibraryStore>();
        final sum = summarizeSelection(store.snap, _list, _books, widget.year, store.goalSpeed, _days, _now);
        setState(() {
          if (!_pagesOn) _pages = _round(sum.yearPages, 500);
          if (!_hoursOn) _hours = _round(_yearHours(store, sum), 10);
          if (!_langOn && _langs.length == 1) _langs = {_langs.keys.single: (_books ~/ 4).clamp(1, _books)};
        });
        _go(3);
      }, quiet: _list.isEmpty)),
    );
  }

  Widget _extras() {
    return _scroll([
      Text('Quer ir além dos livros?', style: _h1),
      const SizedBox(height: 8),
      Text('Tudo aqui é opcional. Cada meta ligada ganha sua própria barra de progresso ao longo do ano.', style: _body),
      const SizedBox(height: 20),
      _ExtraTile(
        icon: Icons.menu_book_outlined,
        title: 'Páginas no ano',
        on: _pagesOn,
        onToggle: (v) => _set(() => _pagesOn = v),
        value: '${_fmtN.format(_pages)} páginas',
        onMinus: _pages > 500 ? () => _set(() => _pages -= 500) : null,
        onPlus: () => _set(() => _pages += 500),
      ),
      // Sem horas registradas ela não teria como andar.
      if (_hoursOn || _store.snap.sessions.any((x) => x.seconds >= 60 && x.startedAt.year >= _now.year - 1))
        _ExtraTile(
        icon: Icons.timer_outlined,
        title: 'Horas de leitura',
        on: _hoursOn,
        onToggle: (v) => _set(() => _hoursOn = v),
        value: '$_hours horas',
        onMinus: _hours > 10 ? () => _set(() => _hours -= 10) : null,
        onPlus: () => _set(() => _hours += 10),
      ),
      _ExtraTile(
        icon: Icons.translate,
        title: 'Livros em outro idioma',
        on: _langOn,
        onToggle: (v) => _set(() => _langOn = v),
        extra: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final e in _langs.entries)
            _LangRow(
              key: ValueKey(e.key),
              code: e.key,
              books: e.value,
              onPick: () => _pickLang(e.key),
              onMinus: e.value > 1 ? () => _set(() => _langs[e.key] = e.value - 1) : null,
              onPlus: _langs.values.fold(0, (a, n) => a + n) < _books ? () => _set(() => _langs[e.key] = e.value + 1) : null,
              onRemove: _langs.length > 1 ? () => _set(() => _langs.remove(e.key)) : null,
            ),
          TextButton.icon(
            onPressed: () => _pickLang(null),
            style: TextButton.styleFrom(foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 8)),
            icon: const Icon(Icons.add),
            label: const Text('Mais um idioma'),
          ),
        ]),
      ),
    ], bottom: _next(_primary('Continuar', () => _go(4))));
  }

  /// Troca o idioma [old] por outro, no mesmo lugar; sem ele, acrescenta um.
  Future<void> _pickLang(String? old) async {
    final r = await pickLanguage(context, current: old, title: old == null ? 'Mais um idioma' : 'Ler mais em qual idioma?', none: null);
    final code = r?.$1;
    if (code == null || code == old || !mounted) return;
    if (_langs.containsKey(code)) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text('${languageLabel(code)} já está na meta.')));
      return;
    }
    _set(() => _langs = {for (final e in _langs.entries) e.key == old ? code : e.key: e.value, if (old == null) code: 1});
  }

  Widget _ticket({bool stamped = false}) {
    final store = context.read<LibraryStore>();
    final extras = ticketExtras(
      pages: _pagesOn ? _pages : null,
      hours: _hoursOn ? _hours : null,
      langs: _langOn ? _langs : const {},
    );
    return GoalTicket(
      year: widget.year,
      books: _books,
      reader: _name.text,
      lines: ticketLines(store, _list, _books, widget.year, _days, extras, now: _now),
      titles: [for (final id in _list) ?store.snap.book(id)?.title],
      motto: _motto.text,
      stamped: stamped,
      sealedOn: DateFormat('dd/MM/yy').format(_now),
    );
  }

  Widget _commit() {
    InputDecoration deco(String label, String hint) => InputDecoration(
      labelText: label,
      hintText: hint,
      labelStyle: TextStyle(color: context.pal.soft),
      hintStyle: const TextStyle(color: Colors.white38),
      counterStyle: const TextStyle(color: Colors.white38),
      filled: true,
      fillColor: Colors.white.withValues(alpha: .08),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
    );
    return _scroll([
      Text('Seu compromisso', style: _h1),
      const SizedBox(height: 6),
      Text('Confira a ficha e segure o botão para selar a meta de ${widget.year}.', style: _body),
      const SizedBox(height: 20),
      _ticket(),
      const SizedBox(height: 22),
      TextField(
        controller: _name,
        style: const TextStyle(color: Colors.white),
        textCapitalization: TextCapitalization.words,
        decoration: deco('Seu nome (opcional)', 'Como deve aparecer na ficha'),
        onChanged: (_) => _set(() {}),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _motto,
        style: const TextStyle(color: Colors.white),
        maxLength: 70,
        textCapitalization: TextCapitalization.sentences,
        decoration: deco('Por que essa meta importa? (opcional)', 'Ex.: ler mais clássicos'),
        onChanged: (_) => _set(() {}),
      ),
    ], bottom: _next(HoldToConfirm(label: 'Segure para selar a meta', onConfirmed: _seal)));
  }

  Widget _celebration() {
    if (!_sealed) return const SizedBox.shrink();
    final store = context.read<LibraryStore>();
    final plan = planFor(store.snap, _books, widget.year, store.goalSpeed, _days, _now, _list);
    return _scroll(
      [
        const SizedBox(height: 4),
        Text('Meta de ${widget.year} selada!', style: _h1, textAlign: TextAlign.center),
        const SizedBox(height: 8),
        Text(
          _list.isEmpty
              ? '${plural(_books, 'livro', 'livros')}, ${plan.everyText.toLowerCase()}. O plano acompanha o ritmo com você.'
              : '${plural(_books, 'livro', 'livros')}, começando por ${context.read<LibraryStore>().snap.book(_list.first)?.title ?? 'sua lista'}. '
                    'Todo dia o plano mostra até que página ir.',
          style: _body,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 22),
        RepaintBoundary(
          key: _ticketKey,
          child: Padding(padding: const EdgeInsets.all(12), child: _ticket(stamped: true)),
        ),
      ],
      bottom: Column(
        children: [
          SizedBox(
            width: double.infinity,
            height: 52,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: const BorderSide(color: Colors.white54),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
              ),
              onPressed: _share,
              icon: const Icon(Icons.ios_share),
              label: const Text('Compartilhar a ficha'),
            ),
          ),
          const SizedBox(height: 10),
          _primary(
            'Ver meu plano',
            () => Navigator.of(context).pushReplacement(
              MaterialPageRoute<void>(
                builder: (_) => ReadingPlanPage(year: widget.year, now: widget.now),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SuggestionChip extends StatelessWidget {
  final GoalSuggestion g;
  final bool selected;
  final VoidCallback? onTap;
  const _SuggestionChip({required this.g, required this.selected, required this.onTap});
  @override
  Widget build(BuildContext context) => Opacity(opacity: onTap == null ? .45 : 1, child: Material(
    color: selected ? GoalColors.gold : Colors.white.withValues(alpha: .1),
    borderRadius: BorderRadius.circular(16),
    child: InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 16, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  '${g.value}',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: selected ? GoalColors.ink : Colors.white),
                ),
                const SizedBox(width: 6),
                Text(
                  g.title,
                  style: TextStyle(fontWeight: FontWeight.w700, color: selected ? GoalColors.ink : Colors.white),
                ),
              ],
            ),
            Text(
              g.detail,
              style: TextStyle(fontSize: 13, color: selected ? GoalColors.ink.withValues(alpha: .8) : context.pal.soft),
            ),
          ],
        ),
      ),
    ),
  ));
}

class _ExtraTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final bool on;
  final ValueChanged<bool>? onToggle;

  /// O número, entre o menos e o mais; nulo quando [extra] cuida disso.
  final String? value;
  final VoidCallback? onMinus, onPlus;
  final Widget? extra;
  const _ExtraTile({
    required this.icon,
    required this.title,
    required this.on,
    this.onToggle,
    this.value,
    this.onMinus,
    this.onPlus,
    this.extra,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: on ? .13 : .06),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: on ? GoalColors.gold.withValues(alpha: .7) : Colors.transparent),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: on ? GoalColors.gold : Colors.white54),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
              if (onToggle != null)
                Switch(
                  value: on,
                  onChanged: onToggle,
                  activeTrackColor: GoalColors.gold,
                  activeThumbColor: GoalColors.ink,
                  inactiveTrackColor: Colors.white12,
                  inactiveThumbColor: Colors.white70,
                  trackOutlineColor: WidgetStatePropertyAll(on ? GoalColors.gold : Colors.white54),
                ),
            ],
          ),
          if (on) ...[
            if (extra != null) Padding(padding: const EdgeInsets.only(left: 36), child: extra!),
            if (value case final value?) Row(
              children: [
                const SizedBox(width: 26),
                IconButton(
                  onPressed: onMinus,
                  icon: const Icon(Icons.remove_circle_outline),
                  color: Colors.white,
                  disabledColor: Colors.white24,
                  tooltip: 'Diminuir',
                ),
                Expanded(
                  child: Text(
                    value,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                ),
                IconButton(
                  onPressed: onPlus,
                  icon: const Icon(Icons.add_circle_outline),
                  color: Colors.white,
                  disabledColor: Colors.white24,
                  tooltip: 'Aumentar',
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Um idioma da meta: tocar no nome troca, e o número tem o seu menos e o seu mais.
class _LangRow extends StatelessWidget {
  final String code;
  final int books;
  final VoidCallback onPick;
  final VoidCallback? onMinus, onPlus, onRemove;
  const _LangRow({super.key, required this.code, required this.books, required this.onPick, this.onMinus, this.onPlus, this.onRemove});

  @override
  Widget build(BuildContext context) {
    final name = languageLabel(code);
    IconButton button(IconData i, String tip, VoidCallback? go) => IconButton(
          onPressed: go,
          icon: Icon(i),
          color: Colors.white,
          disabledColor: Colors.white24,
          visualDensity: VisualDensity.compact,
          tooltip: '$tip ${name.toLowerCase()}',
        );
    return Row(children: [
      Expanded(
        child: Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: onPick,
            style: TextButton.styleFrom(foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 8)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Flexible(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis)),
              const Icon(Icons.expand_more, size: 20),
            ]),
          ),
        ),
      ),
      if (onRemove != null) button(Icons.close, 'Tirar', onRemove),
      button(Icons.remove_circle_outline, 'Menos livros em', onMinus),
      ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 26),
        child: Text('$books', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700)),
      ),
      button(Icons.add_circle_outline, 'Mais livros em', onPlus),
    ]);
  }
}

/// Rolagem que se apaga embaixo enquanto há mais para ver: sobre o botão do
/// passo, o que continua não parece cortado.
class _FadeBelow extends StatefulWidget {
  final Widget child;
  const _FadeBelow({required this.child});
  @override
  State<_FadeBelow> createState() => _FadeBelowState();
}

class _FadeBelowState extends State<_FadeBelow> {
  static const _height = 28.0;

  /// Quanto ainda há abaixo, até [_height]: chegando ao fim, a faixa some aos poucos.
  final _below = ValueNotifier(0.0);

  bool _measure(ScrollMetrics m) {
    if (m.axis == Axis.vertical) _below.value = m.extentAfter.clamp(0, _height);
    return false;
  }

  @override
  void dispose() {
    _below.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => NotificationListener<ScrollMetricsNotification>(
    onNotification: (n) => n.depth == 0 && _measure(n.metrics),
    child: NotificationListener<ScrollUpdateNotification>(
      onNotification: (n) => n.depth == 0 && _measure(n.metrics),
      child: ValueListenableBuilder(
        valueListenable: _below,
        child: widget.child,
        builder: (_, below, child) => ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (r) => LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.black, Colors.black, Colors.black.withValues(alpha: 1 - below / _height)],
            stops: [0, 1 - _height / math.max(r.height, _height * 2), 1],
          ).createShader(r),
          child: child,
        ),
      ),
    ),
  );
}
