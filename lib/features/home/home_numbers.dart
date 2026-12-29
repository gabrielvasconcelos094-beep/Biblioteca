import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/prefs.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/library_store.dart';
import '../../domain/goals.dart';
import '../../domain/reading_plan.dart';
import '../../domain/stats.dart';
import '../books/calendar_page.dart';
import '../goals/goals_page.dart';
import '../goals/plan_page.dart';
import '../timer/timer_state.dart';

void _open(BuildContext c, Widget page) => Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => page));

/// O dia: semana em pontos, minutos contra a meta diária e páginas contra o que
/// o plano do ano pede.
class TodayCard extends StatelessWidget {
  final DateTime now;
  const TodayCard({super.key, required this.now});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final p = context.pal;
    final st = streak(s, now);
    final days = activeDays(s);
    final monday = mondayOf(now);
    final secs = secondsToday(s, now);
    final goal = store.dailyGoalMinutes;
    final month = addDays(now, -30);
    final timed = store.timer != null || s.sessions.any((x) => x.seconds >= 60 && x.startedAt.isAfter(month));
    final pages = pagesToday(s, now);
    final yg = store.yearGoal(now.year, now: now);
    final plan = yg == null ? null : buildPlan(s, yg, now);
    final need = plan == null || !plan.started || plan.finished || plan.restToday || plan.outOfReach ? 0 : plan.neededPerDay;
    const names = ['S', 'T', 'Q', 'Q', 'S', 'S', 'D'];
    const full = ['segunda', 'terça', 'quarta', 'quinta', 'sexta', 'sábado', 'domingo'];
    final accent = p.accent;
    final readToday = days.contains(dayOf(now));

    return SoftCard(
      onTap: () => _open(context, const CalendarPage()),
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Hoje', style: context.display(TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: p.text))),
        if (st.current > 0)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Row(children: [
              Icon(Icons.local_fire_department, size: 20, color: readToday ? const Color(0xFFE2622B) : p.muted),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  readToday
                      ? '${plural(st.current, 'dia', 'dias')} ${st.current == 1 ? 'seguido' : 'seguidos'} de leitura'
                      : 'Leia hoje e chegue a ${plural(st.current + 1, 'dia', 'dias')} seguidos',
                  style: TextStyle(color: p.muted, fontWeight: FontWeight.w500),
                ),
              ),
            ]),
          ),
        const SizedBox(height: 12),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          for (var i = 0; i < 7; i++)
            Builder(builder: (_) {
              final d = addDays(monday, i);
              final on = days.contains(d), today = d == dayOf(now), future = d.isAfter(dayOf(now));
              return Semantics(
                label: '${full[i]}: ${on ? 'você leu' : (future ? 'ainda não chegou' : 'sem leitura')}',
                excludeSemantics: true,
                child: Container(
                  width: 32,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: on ? p.primary : (future ? Colors.transparent : p.sunken),
                    border: Border.all(color: today ? accent : (on ? p.primary : p.hairline), width: today ? 2 : 1),
                  ),
                  child: on
                      ? const Icon(Icons.check, size: 17, color: Colors.white)
                      : Text(names[i],
                          textScaler: TextScaler.noScaling,
                          style: TextStyle(fontSize: 13, color: today ? accent : p.muted, fontWeight: today ? FontWeight.w800 : FontWeight.w500)),
                ),
              );
            }),
        ]),
        const SizedBox(height: 16),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // Os minutos vêm do cronômetro: para quem não o usa, seriam sempre zero.
          if (timed) ...[
            Expanded(child: _Meter(value: secs ~/ 60, target: goal, one: 'minuto', many: 'minutos')),
            const SizedBox(width: 20),
          ],
          Expanded(child: _Meter(value: pages, target: need, one: 'página', many: 'páginas')),
        ]),
      ]),
    );
  }
}

class _Meter extends StatelessWidget {
  final int value, target;
  final String one, many;
  const _Meter({required this.value, required this.target, required this.one, required this.many});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final done = target > 0 && value >= target;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text.rich(TextSpan(children: [
        TextSpan(text: '$value', style: context.display(TextStyle(fontSize: 24, fontWeight: FontWeight.w600, color: p.text, height: 1.1))),
        TextSpan(text: target > 0 ? ' de $target $many' : ' ${value == 1 ? one : many}', style: TextStyle(color: p.muted)),
      ])),
      if (target > 0) ...[
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: (value / target).clamp(0.0, 1.0),
            minHeight: 6,
            backgroundColor: p.muted.withValues(alpha: .2),
            color: done ? BibliotecaColors.ok : p.mark,
          ),
        ),
      ],
    ]);
  }
}

/// O ano: quantos livros, a meta, se o ritmo dá e os meses em barrinhas.
class YearCard extends StatelessWidget {
  final DateTime now;
  const YearCard({super.key, required this.now});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final p = context.pal;
    final year = now.year;
    final done = booksDoneInYear(s, year);
    final g = store.yearGoal(year, now: now);
    final plan = g == null ? null : buildPlan(s, g, now);
    final pace = g == null ? null : goalPace(s, year, g.books, now);
    final months = [for (var m = 1; m <= 12; m++) totals(s, DateRange.month(year, m)).books];
    final top = months.reduce(math.max);
    final accent = p.mark;
    final yearDays = daysBetween(DateTime(year), DateTime(year + 1));
    final passed = daysBetween(DateTime(year), now) + 1;

    return SoftCard(
      onTap: () => g == null ? _open(context, const GoalsPage()) : openReadingPlan(context, year),
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Text(g == null ? 'Seu $year' : 'Meta de $year',
                style: context.display(TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: p.text))),
          ),
          if (g != null) Text('${(done / g.books * 100).round()}%', style: TextStyle(color: p.muted, fontWeight: FontWeight.w600)),
        ]),
        const SizedBox(height: 8),
        Text.rich(TextSpan(children: [
          TextSpan(text: '$done', style: context.display(TextStyle(fontSize: 32, fontWeight: FontWeight.w600, color: p.text, height: 1.05))),
          TextSpan(
              text: g == null ? ' ${done == 1 ? 'livro lido' : 'livros lidos'}' : ' de ${plural(g.books, 'livro', 'livros')}',
              style: TextStyle(color: p.muted, fontSize: 16)),
        ])),
        if (g != null) ...[
          const SizedBox(height: 10),
          SizedBox(
            height: 14,
            child: LayoutBuilder(
              builder: (_, box) => Stack(alignment: Alignment.centerLeft, children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(5),
                  child: LinearProgressIndicator(
                    value: (done / g.books).clamp(0.0, 1.0),
                    minHeight: 9,
                    backgroundColor: p.muted.withValues(alpha: .2),
                    color: done >= g.books ? BibliotecaColors.ok : accent,
                  ),
                ),
                // Onde o ano está: a barra devia ter chegado até aqui.
                if (done < g.books)
                  Positioned(
                    left: (passed / yearDays).clamp(0.0, 1.0) * (box.maxWidth - 3),
                    child: Tooltip(message: 'Hoje', child: Container(width: 3, height: 14, color: p.text)),
                  ),
              ]),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            [
              if (plan != null && plan.started && !plan.finished) ...[if (!plan.outOfReach) plan.statusLabel, plan.todayShort] else ?pace?.label,
            ].map((x) => x.endsWith('.') ? x : '$x.').join(' '),
            style: TextStyle(color: p.text, height: 1.35),
          ),
        ],
        const SizedBox(height: 14),
        SizedBox(
          height: 46,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (var m = 1; m <= 12; m++)
              Expanded(
                child: Semantics(
                  label: '${DateFormat.MMMM('pt_BR').format(DateTime(year, m))}: ${plural(months[m - 1], 'livro', 'livros')}',
                  excludeSemantics: true,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                      Container(
                        height: months[m - 1] == 0 ? 2 : 6 + 22 * months[m - 1] / top,
                        decoration: BoxDecoration(
                          color: months[m - 1] == 0 ? p.hairline : (m == now.month ? accent : accent.withValues(alpha: .5)),
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text('JFMAMJJASOND'[m - 1],
                          textScaler: TextScaler.noScaling,
                          style: TextStyle(
                              fontSize: 10.5, height: 1, color: m == now.month ? p.text : p.muted, fontWeight: m == now.month ? FontWeight.w700 : FontWeight.w400)),
                    ]),
                  ),
                ),
              ),
          ]),
        ),
        if (g == null)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
                style: TextButton.styleFrom(padding: EdgeInsets.zero),
                onPressed: () => openGoalCeremony(context, year),
                child: Text(store.goalDraft(year, now: now) == null ? 'Definir a meta de $year' : 'Continuar a meta de $year')),
          ),
      ]),
    );
  }
}

/// O mês: páginas por dia. Leva ao calendário.
class MonthCard extends StatelessWidget {
  final DateTime now;
  const MonthCard({super.key, required this.now});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final p = context.pal;
    final per = pagesPerDay(s, DateRange.month(now.year, now.month));
    final days = DateTime(now.year, now.month + 1, 0).day;
    final v = [for (var d = 1; d <= days; d++) math.max(0, per[DateTime(now.year, now.month, d)] ?? 0)];
    final total = v.fold<int>(0, (a, b) => a + b);
    final active = v.where((x) => x > 0).length;
    final top = v.reduce(math.max);
    final accent = p.mark;
    final name = toBeginningOfSentenceCase(DateFormat.MMMM('pt_BR').format(now));
    return SoftCard(
      onTap: () => _open(context, const CalendarPage()),
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(name, style: context.display(TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: p.text))),
        Text(
          total == 0 ? 'Nenhuma página registrada neste mês' : '${plural(total, 'página', 'páginas')} em ${plural(active, 'dia', 'dias')}, até $top num dia só',
          style: TextStyle(color: p.muted),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 58,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (var d = 1; d <= days; d++)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 1),
                  child: Container(
                    height: v[d - 1] == 0 ? 2 : 4 + 54 * v[d - 1] / top,
                    decoration: BoxDecoration(
                      color: v[d - 1] == 0 ? (d <= now.day ? p.muted.withValues(alpha: .35) : p.hairline) : (d == now.day ? BibliotecaColors.secondary : accent),
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(2)),
                    ),
                  ),
                ),
              ),
          ]),
        ),
        const SizedBox(height: 4),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          for (final d in ['1', '${days ~/ 2}', '$days']) Text(d, style: TextStyle(color: p.muted, fontSize: 11)),
        ]),
      ]),
    );
  }
}
