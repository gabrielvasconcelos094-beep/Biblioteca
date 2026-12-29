import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../books/pace_sheet.dart';
import '../../core/book_tint.dart';
import '../../core/prefs.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/undo.dart';
import '../../core/when.dart';
import '../../core/widgets.dart';
import '../../data/library_store.dart';
import '../../domain/days.dart';
import '../../domain/goals.dart';
import '../../domain/reading_plan.dart';
import 'goal_widgets.dart' show paceColor;

/// "E se eu ler tantas páginas por dia?": quando o plano termina, quantos livros
/// cabem no ano e, se não couberem todos, como fechar o ano sem mentir.
class ForecastCard extends StatefulWidget {
  final YearPlan plan;
  const ForecastCard(this.plan, {super.key});
  @override
  State<ForecastCard> createState() => _ForecastCardState();
}

class _ForecastCardState extends State<ForecastCard> {
  /// O que a pessoa experimentou. Sem isso vale o que a meta pede hoje, que sobe
  /// quando se lê devagar e desce quando se lê depressa; se ela já não cabe no ano,
  /// o ritmo de verdade.
  int? _picked;

  YearPlan get plan => widget.plan;
  int get _own => plan.pace.round();
  int get _needed => math.max(1, plan.neededPerDay);
  int? get _recover => plan.catchUpDays == 14 ? plan.catchUpPerDay() : null;
  int get _max => ((math.max(math.max(_own, _needed), _recover ?? 0) * 1.3).ceil() / 10).ceil() * 10 + 10;
  int get _perDay => (_picked ?? (plan.outOfReach && _own > 0 ? _own : _needed)).clamp(1, _max);

  void _set(int v) {
    final to = v.clamp(1, _max);
    if (to == _perDay) return;
    HapticFeedback.selectionClick();
    setState(() => _picked = to);
  }

  Future<void> _close(int books, List<PlanEntry> later) async {
    final store = context.read<LibraryStore>();
    final messenger = ScaffoldMessenger.of(context);
    // Nenhum livro muda de ano sem a pessoa dizer que sim.
    final carry = later.isEmpty ? false : await _askLater(books, later);
    if (carry == null) return;
    final undo = await store.closeYearWith(plan.year, books, [for (final e in later) e.book.id], carry: carry);
    if (mounted) setState(() => _picked = null);
    undoSnack(
      messenger,
      later.isEmpty
          ? 'A meta de ${plan.year} agora é de ${plural(books, 'livro', 'livros')}.'
          : 'Meta de ${plural(books, 'livro', 'livros')}. ${carry ? '${later.length == 1 ? 'O outro foi' : 'Os outros ${later.length} foram'} para a lista de ${plan.year + 1}.' : '${later.length == 1 ? 'O outro saiu' : 'Os outros ${later.length} saíram'} da lista.'}',
      undo,
    );
  }

  /// O que fazer com os que não cabem: só tirar da lista, ou levar para o ano
  /// seguinte, dizendo o que isso muda na meta dele. Nulo = desistiu.
  Future<bool?> _askLater(int books, List<PlanEntry> later) {
    final y = plan.year + 1;
    final settings = context.read<LibraryStore>().snap.settings;
    final next = readGoal(settings, y);
    final list = {...?next?.bookIds, for (final e in later) e.book.id}.length;
    final one = later.length == 1;
    return showSheet<bool>(
      context: context,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 4),
              child: Text(one ? 'E o livro que não cabe em ${plan.year}?' : 'E os ${later.length} livros que não cabem em ${plan.year}?',
                  style: ctx.display(TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: ctx.pal.text))),
            ),
            ListTile(
              leading: const Icon(Icons.playlist_remove),
              title: Text('Só tirar da lista de ${plan.year}'),
              subtitle: Text(one ? 'Continua na biblioteca, fora de qualquer meta' : 'Continuam na biblioteca, fora de qualquer meta'),
              onTap: () => Navigator.pop(ctx, false),
            ),
            ListTile(
              leading: const Icon(Icons.redo),
              title: Text('Levar para a lista de $y'),
              subtitle: Text(next == null
                  ? '$y ainda não tem meta: ${one ? 'ele já entra escolhido' : 'eles já entram escolhidos'} quando você a criar'
                  : list > next.books
                      ? 'A meta de $y sobe de ${next.books} para $list'
                      : 'A meta de $y continua de ${plural(next.books, 'livro', 'livros')}'),
              onTap: () => Navigator.pop(ctx, true),
            ),
            const SizedBox(height: 8),
          ]),
        ),
      ),
    );
  }

  Future<void> _raise(int books) async {
    final store = context.read<LibraryStore>();
    final messenger = ScaffoldMessenger.of(context);
    final before = plan.goal;
    await store.setYearGoalBooks(plan.year, books);
    undoSnack(messenger, 'A meta de ${plan.year} subiu para ${plural(books, 'livro', 'livros')}.', () => store.saveYearGoal(before));
  }

  void _toggleDay(int d) {
    final now = plan.days.everyDay ? {1, 2, 3, 4, 5, 6, 7} : {...plan.days.week};
    now.contains(d) ? now.remove(d) : now.add(d);
    if (now.isEmpty) return; // sobra sempre um dia
    HapticFeedback.selectionClick();
    context.read<LibraryStore>().saveYearGoal(plan.goal.copyWith(days: ReadingDays(now.length == 7 ? const {} : now)));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final v = _perDay;
    final finish = plan.finishAt(v);
    final last = addDays(plan.end, -1);
    final slack = finish == null ? 0 : daysBetween(finish, last);
    final n = plan.booksBy(v), goal = plan.goal.books;
    final later = plan.leftOver(v);
    final minutes = (v / plan.pagesPerHour * 60).round();
    final big = context.display(TextStyle(fontSize: 40, fontWeight: FontWeight.w600, height: 1, color: p.text));

    return SoftCard(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Previsão', style: context.display(TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: p.text))),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: Text.rich(TextSpan(children: [
              TextSpan(text: '$v', style: big),
              TextSpan(text: ' ${v == 1 ? 'página' : 'páginas'} por dia', style: TextStyle(color: p.text, fontSize: 16, fontWeight: FontWeight.w600)),
            ])),
          ),
          _Step(icon: Icons.remove, tooltip: 'Uma página a menos', onTap: v > 1 ? () => _set(v - 1) : null),
          const SizedBox(width: 8),
          _Step(icon: Icons.add, tooltip: 'Uma página a mais', onTap: v < _max ? () => _set(v + 1) : null),
        ]),
        const SizedBox(height: 4),
        Row(children: [
          Expanded(
            child: Text('Cerca de ${Fmt.span(minutes * 60)} de leitura${plan.days.everyDay ? '' : ' em cada dia de leitura'}, a ${Fmt.perPage(3600 / plan.pagesPerHour)} por página.',
                style: TextStyle(color: p.muted, height: 1.35)),
          ),
          TextButton(onPressed: () => showPaceSheet(context), child: const Text('Meu ritmo')),
        ]),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(trackHeight: 5, overlayShape: const RoundSliderOverlayShape(overlayRadius: 20)),
          child: Slider(
            value: v.toDouble(),
            min: 1,
            max: _max.toDouble(),
            semanticFormatterCallback: (x) => '${x.round()} páginas por dia',
            onChanged: (x) => _set(x.round()),
          ),
        ),
        Wrap(spacing: 8, runSpacing: 8, children: [
          _Preset(label: 'Para cumprir a meta', value: _needed, on: v == _needed, onTap: () => _set(_needed)),
          if (_own > 0 && _own != _needed) _Preset(label: 'Seu ritmo', value: _own, on: v == _own, onTap: () => _set(_own)),
          if (_recover case final r? when r != _needed && r != _own) _Preset(label: 'Zerar o atraso em 2 semanas', value: r, on: v == r, onTap: () => _set(r)),
        ]),
        const SizedBox(height: 16),
        if (slack < -366)
          Text('Nesse ritmo, a lista levaria ${-slack ~/ 365 + 1} anos.',
              style: TextStyle(color: paceColor(p, -1), fontSize: 16, height: 1.35, fontWeight: FontWeight.w700))
        else if (finish != null)
          Text.rich(
            TextSpan(children: [
              TextSpan(text: 'Você termina ${onDay(finish, now: plan.now)}', style: TextStyle(color: p.text, fontWeight: FontWeight.w700)),
              TextSpan(
                text: slack == 0
                    ? ', no último dia do ano.'
                    : slack > 0
                    ? ', ${plural(slack, 'dia', 'dias')} antes do fim do ano.'
                    : ', ${plural(-slack, 'dia', 'dias')} depois do fim do ano.',
                style: TextStyle(color: paceColor(p, slack < 0 ? -1 : 1), fontWeight: FontWeight.w700),
              ),
            ]),
            style: const TextStyle(fontSize: 16, height: 1.35),
          ),
        const SizedBox(height: 4),
        Text(_fits(n, goal, later), style: TextStyle(color: p.muted, height: 1.4)),
        if (plan.started && n < goal && n >= 1) ...[
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: () => _close(n, later),
            child: Text('Fechar ${plan.year} com ${plural(n, 'livro', 'livros')}', textAlign: TextAlign.center),
          ),
          if (later.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Você escolhe se ${later.length == 1 ? 'o livro que não cabe vai' : 'os ${later.length} que não cabem vão'} para ${plan.year + 1}.',
                textAlign: TextAlign.center,
                style: TextStyle(color: p.muted, fontSize: 13),
              ),
            ),
        ] else if (plan.started && n > goal && v <= _own) ...[
          const SizedBox(height: 12),
          OutlinedButton(onPressed: () => _raise(n), child: Text('Subir a meta para ${plural(n, 'livro', 'livros')}', textAlign: TextAlign.center)),
        ],
        Padding(padding: const EdgeInsets.symmetric(vertical: 14), child: Divider(height: 1, color: p.hairline)),
        Text('Dias de leitura', style: TextStyle(color: p.text, fontWeight: FontWeight.w700)),
        const SizedBox(height: 2),
        Text(
          plan.days.everyDay ? 'Toque num dia para descansar nele. A conta por dia muda na hora.' : '${plural(plan.days.perWeek, 'dia', 'dias')} por semana. Nos outros, o plano não cobra nada.',
          style: TextStyle(color: p.muted, fontSize: 13, height: 1.35),
        ),
        const SizedBox(height: 10),
        ReadingDaysPicker(days: plan.days, onToggle: _toggleDay),
      ]),
    );
  }

  String _fits(int n, int goal, List<PlanEntry> later) {
    if (n > goal) return '${goal == 1 ? 'O livro da meta cabe' : 'Os $goal livros da meta cabem'}, e ainda sobra tempo para mais ${n - goal}.';
    if (n == goal) return goal == 1 ? 'O livro da meta cabe no ano.' : 'Os $goal livros da meta cabem no ano.';
    final names = [for (final e in later.take(2)) e.book.title], more = later.length - names.length;
    final left = later.isEmpty
        ? ''
        : more > 0
        ? ' ${later.length == 1 ? 'Fica' : 'Ficam'} para depois ${names.join(', ')} e mais $more.'
        : ' ${later.length == 1 ? 'Fica' : 'Ficam'} para depois ${names.join(' e ')}.';
    return 'Até 31 de dezembro ${n == 1 ? 'cabe' : 'cabem'} $n de $goal livros.$left';
  }
}

/// Os sete dias da semana, ligados ou desligados.
class ReadingDaysPicker extends StatelessWidget {
  final ReadingDays days;
  final ValueChanged<int> onToggle;

  /// Sobre o fundo escuro da cerimônia.
  final bool onDark;
  const ReadingDaysPicker({super.key, required this.days, required this.onToggle, this.onDark = false});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final accent = onDark ? BibliotecaColors.secondary : p.mark;
    return Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      for (var d = 1; d <= 7; d++)
        Builder(builder: (_) {
          final on = days.everyDay || days.week.contains(d);
          return Semantics(
            button: true,
            selected: on,
            label: weekdayNames[d - 1],
            excludeSemantics: true,
            onTap: () => onToggle(d),
            child: InkResponse(
              onTap: () => onToggle(d),
              radius: 26,
              child: SizedBox(
                width: 40,
                height: 44,
                child: Center(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    width: 36,
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: on ? accent : Colors.transparent,
                      border: Border.all(color: on ? accent : (onDark ? Colors.white38 : p.muted.withValues(alpha: .5)), width: 1.4),
                    ),
                    child: Text(
                      const ['S', 'T', 'Q', 'Q', 'S', 'S', 'D'][d - 1],
                      textScaler: TextScaler.noScaling,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: on ? inkOn(accent) : (onDark ? p.soft : p.muted),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        }),
    ]);
  }
}

class _Step extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  const _Step({required this.icon, required this.tooltip, required this.onTap});
  @override
  Widget build(BuildContext context) => IconButton.outlined(tooltip: tooltip, onPressed: onTap, icon: Icon(icon, size: 20));
}

class _Preset extends StatelessWidget {
  final String label;
  final int value;
  final bool on;
  final VoidCallback onTap;
  const _Preset({required this.label, required this.value, required this.on, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final accent = p.mark;
    return Semantics(
      button: true,
      selected: on,
      child: Material(
        color: on ? accent.withValues(alpha: .14) : Colors.transparent,
        shape: StadiumBorder(side: BorderSide(color: on ? accent : p.hairline, width: on ? 1.4 : 1)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
            child: Text('$label: $value', style: TextStyle(color: p.text, fontSize: 13.5, fontWeight: on ? FontWeight.w700 : FontWeight.w500)),
          ),
        ),
      ),
    );
  }
}
