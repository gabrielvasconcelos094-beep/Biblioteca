import 'package:flutter/material.dart';

import '../../core/prefs.dart';
import '../../core/theme.dart';
import '../../data/app_database.dart';
import '../../domain/days.dart';

/// Quando o livro foi terminado. [date] nulo = "não lembro"; com [yearOnly], só
/// o ano de [date] vale.
class FinishDate {
  final DateTime? date;
  final bool yearOnly;
  const FinishDate(this.date, {this.yearOnly = false});

  /// Um ano, sem dia. A data guardada só serve para ordenar: o último dia dele,
  /// ou hoje, no ano que ainda corre.
  factory FinishDate.year(int y, {DateTime? now}) {
    final t = now ?? DateTime.now(), end = DateTime(y, 12, 31, 12);
    return FinishDate(end.isAfter(t) ? t : end, yearOnly: true);
  }
  factory FinishDate.of(ReadRow r) => FinishDate(r.finishedAt, yearOnly: r.yearOnly);

  bool isYear(int y) => yearOnly && date?.year == y;
  bool isDay(DateTime d) => !yearOnly && date != null && daysBetween(date!, d) == 0;
}

extension FinishText on Fmt {
  /// "24/03/2025" ou, de quem só sabe o ano, "2025".
  String finished(DateTime at, {required bool yearOnly}) => yearOnly ? '${at.year}' : date(at);
}

/// Um ano, do atual para trás. `null` = desistiu.
Future<int?> askYear(BuildContext context, {int? selected, String title = 'Em que ano você terminou?'}) {
  final now = DateTime.now();
  return showDialog<int>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      contentPadding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
      content: SizedBox(
        width: 300,
        height: 300,
        child: YearPicker(
          firstDate: DateTime(1920),
          lastDate: now,
          currentDate: now,
          selectedDate: DateTime(selected ?? now.year),
          onChanged: (d) => Navigator.pop(ctx, d.year),
        ),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar'))],
    ),
  );
}

/// Quando terminou, em botões: o ano num toque só, para quem não guarda o dia.
class FinishDateChips extends StatelessWidget {
  final FinishDate value;
  final ValueChanged<FinishDate> onChanged;
  const FinishDateChips({super.key, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final v = value, at = v.date;
    final near = [for (var y = now.year; y > now.year - 4; y--) y];
    final otherYear = at != null && v.yearOnly && !near.contains(at.year);
    final otherDay = at != null && !v.yearOnly && !v.isDay(now);
    final fmt = MaterialLocalizations.of(context);
    Widget chip(String label, bool on, VoidCallback pick) =>
        ChoiceChip(label: Text(label), selected: on, showCheckmark: false, onSelected: (_) => pick());
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Quando terminou?', style: TextStyle(color: context.pal.muted, fontSize: 13)),
      const SizedBox(height: 4),
      Wrap(spacing: 8, runSpacing: 2, children: [
        chip('Hoje', v.isDay(now), () => onChanged(FinishDate(now))),
        for (final y in near) chip('Em $y', v.isYear(y), () => onChanged(FinishDate.year(y))),
        chip(otherYear ? 'Em ${at.year}' : 'Outro ano', otherYear, () async {
          final y = await askYear(context, selected: at?.year);
          if (y != null) onChanged(FinishDate.year(y));
        }),
        chip(otherDay ? fmt.formatCompactDate(at) : 'Dia certo', otherDay, () async {
          final d = await showDatePicker(
              context: context, initialDate: at ?? now, firstDate: DateTime(1920), lastDate: now, helpText: 'Data de término');
          if (d != null) onChanged(FinishDate(d.add(const Duration(hours: 12))));
        }),
        chip('Não lembro', at == null, () => onChanged(const FinishDate(null))),
      ]),
    ]);
  }
}
