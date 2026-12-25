import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/prefs.dart';
import '../../core/theme.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/days.dart';
import '../../domain/snapshot.dart' show startKnown;

/// O que a pessoa sabe das datas de uma leitura terminada, sem arredondar nada.
/// [date] é o término (nulo = não se sabe); com [yearOnly], só o ano dele vale.
/// [start] é o começo, se ela o disse: um não depende do outro.
class FinishDate {
  final DateTime? date, start;
  final bool yearOnly;
  const FinishDate(this.date, {this.yearOnly = false, this.start});

  /// Um ano, sem dia. A data guardada só serve para ordenar: o último dia dele,
  /// ou hoje, no ano que ainda corre.
  factory FinishDate.year(int y, {DateTime? now}) {
    final t = now ?? DateTime.now(), end = DateTime(y, 12, 31, 12);
    return FinishDate(end.isAfter(t) ? t : end, yearOnly: true);
  }
  factory FinishDate.of(ReadRow r) => FinishDate(r.finishedAt, yearOnly: r.yearOnly, start: startKnown(r) ? r.startedAt : null);

  /// O dia do calendário guardado ao meio-dia, para não esbarrar no começo.
  factory FinishDate.day(DateTime d, {DateTime? start}) => FinishDate(dayOf(d).add(const Duration(hours: 12)), start: start);

  /// "Lido em 2025.", "Começou em 02/03/2025; não se sabe quando terminou."
  String said(Fmt fmt) {
    final at = date, from = start;
    if (at == null) return from == null ? 'Marcado como lido, sem data.' : 'Lido. Começou em ${fmt.date(from)}.';
    return 'Lido ${from == null ? 'em' : 'de ${fmt.date(from)} a'} ${fmt.finished(at, yearOnly: yearOnly)}.';
  }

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

/// O que se sabe da data: cada opção guarda só o que a pessoa disse.
enum DatePrecision {
  today('Hoje', Icons.today, 'Terminado hoje'),
  day('Outro dia', Icons.calendar_month, 'Escolher no calendário'),
  year('Outro ano', Icons.event_repeat_outlined, 'Só o ano, sem entrar em nenhum mês'),
  exact('Dia certo', Icons.date_range_outlined, 'Início e término, um deles ou os dois'),
  unknown('Não lembro', Icons.help_outline, 'Conta como lido, sem entrar em nenhum mês ou ano');

  final String label, hint;
  final IconData icon;
  const DatePrecision(this.label, this.icon, this.hint);
}

/// Pergunta o que falta saber para cada opção. Nulo = desistiu.
Future<FinishDate?> pickPrecision(BuildContext context, DatePrecision p, {FinishDate? from}) async {
  final now = DateTime.now();
  switch (p) {
    case DatePrecision.today:
      return FinishDate(now);
    case DatePrecision.unknown:
      return const FinishDate(null);
    case DatePrecision.year:
      final y = await askYear(context, selected: from?.date?.year);
      return y == null ? null : FinishDate.year(y);
    case DatePrecision.day:
      final d = await showDatePicker(
          context: context,
          initialDate: from?.date ?? now,
          firstDate: DateTime(1920),
          lastDate: now,
          helpText: 'Data de término');
      return d == null ? null : FinishDate.day(d);
    case DatePrecision.exact:
      return showDialog<FinishDate>(context: context, builder: (_) => _ExactDialog(from));
  }
}

/// "Dia certo": os dois campos numa caixa.
class _ExactDialog extends StatefulWidget {
  final FinishDate? from;
  const _ExactDialog(this.from);
  @override
  State<_ExactDialog> createState() => _ExactDialogState();
}

class _ExactDialogState extends State<_ExactDialog> {
  late DateTime? _start = widget.from?.start;
  late DateTime? _end = widget.from?.yearOnly ?? false ? null : widget.from?.date;

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Datas da leitura'),
        scrollable: true,
        content: SizedBox(
          width: 340,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Preencha as duas ou só a que você souber.', style: TextStyle(color: context.pal.muted, height: 1.35)),
            const SizedBox(height: 14),
            DateFields(start: _start, end: _end, onChanged: (s, e) => setState(() {
              _start = s;
              _end = e;
            })),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
          FilledButton(
            onPressed: _start == null && _end == null
                ? null
                : () => Navigator.pop(context, _end == null ? FinishDate(null, start: _start) : FinishDate.day(_end!, start: _start)),
            child: const Text('Usar estas datas'),
          ),
        ],
      );
}

/// "Início da leitura" e "Término da leitura": cada um se preenche e se limpa por si.
class DateFields extends StatelessWidget {
  final DateTime? start, end;

  /// Do fim só se sabe o ano.
  final bool yearOnly;

  /// Leitura ainda aberta: não tem término.
  final bool open;
  final void Function(DateTime? start, DateTime? end) onChanged;
  const DateFields({super.key, required this.start, required this.end, required this.onChanged, this.yearOnly = false, this.open = false});

  @override
  Widget build(BuildContext context) {
    final fmt = Fmt.of(context.read<LibraryStore>());
    final now = DateTime.now();
    Future<DateTime?> pick(DateTime? at, String help, {DateTime? first, DateTime? last}) {
      final lo = first ?? DateTime(1920), hi = last ?? now;
      var d = at ?? hi;
      if (d.isBefore(lo)) d = lo;
      if (d.isAfter(hi)) d = hi;
      return showDatePicker(context: context, initialDate: d, firstDate: lo, lastDate: hi, helpText: help);
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      DateField(
        label: 'Início da leitura',
        value: start == null ? null : fmt.date(start!),
        onPick: () async {
          final d = await pick(start, 'Início da leitura', last: yearOnly ? null : end);
          if (d != null) onChanged(d, end);
        },
        onClear: open ? null : () => onChanged(null, end),
      ),
      if (!open) ...[
        const SizedBox(height: 10),
        DateField(
          label: 'Término da leitura',
          value: end == null ? null : fmt.finished(end!, yearOnly: yearOnly),
          onPick: () async {
            final d = await pick(end, 'Término da leitura', first: start == null ? null : dayOf(start!));
            if (d != null) onChanged(start, d);
          },
          onClear: () => onChanged(start, null),
        ),
      ],
    ]);
  }
}

/// Uma data que se escolhe no calendário e se pode deixar em branco.
class DateField extends StatelessWidget {
  final String label;
  final String? value;
  final VoidCallback onPick;
  final VoidCallback? onClear;
  const DateField({super.key, required this.label, required this.value, required this.onPick, this.onClear});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Semantics(
      button: true,
      label: '$label: ${value ?? 'sem data'}',
      excludeSemantics: value == null || onClear == null,
      onTap: value == null || onClear == null ? onPick : null,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onPick,
        child: InputDecorator(
          isEmpty: value == null,
          decoration: InputDecoration(
            labelText: label,
            suffixIcon: value == null || onClear == null
                ? Icon(Icons.event_outlined, color: p.muted)
                : IconButton(tooltip: 'Limpar: ${label.toLowerCase()}', icon: const Icon(Icons.close, size: 20), onPressed: onClear),
          ),
          child: value == null ? null : Text(value!, style: TextStyle(color: p.text, fontSize: 16)),
        ),
      ),
    );
  }
}

/// Quando terminou, em botões: o que se escolheu aparece no próprio botão.
class FinishDateChips extends StatefulWidget {
  final FinishDate value;
  final ValueChanged<FinishDate> onChanged;
  const FinishDateChips({super.key, required this.value, required this.onChanged});
  @override
  State<FinishDateChips> createState() => _FinishDateChipsState();
}

class _FinishDateChipsState extends State<FinishDateChips> {
  DatePrecision? _said;

  DatePrecision get _now {
    final v = widget.value;
    if (_said case final d?) return d;
    if (v.start != null) return DatePrecision.exact;
    if (v.date == null) return DatePrecision.unknown;
    return v.yearOnly ? DatePrecision.year : v.isDay(DateTime.now()) ? DatePrecision.today : DatePrecision.day;
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.value, now = _now;
    final fmt = Fmt.of(context.read<LibraryStore>());
    String label(DatePrecision d) => switch (d) {
          _ when d != now => d.label,
          DatePrecision.day => fmt.date(v.date!),
          DatePrecision.year => 'Em ${v.date!.year}',
          DatePrecision.exact => switch ((v.start, v.date)) {
              (final a?, final b?) => 'De ${fmt.date(a)} a ${fmt.date(b)}',
              (final a?, _) => 'Desde ${fmt.date(a)}',
              (_, final b?) => 'Até ${fmt.date(b)}',
              _ => d.label,
            },
          _ => d.label,
        };
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Quando terminou?', style: TextStyle(color: context.pal.muted, fontSize: 13)),
      const SizedBox(height: 4),
      Wrap(spacing: 8, runSpacing: 2, children: [
        for (final d in DatePrecision.values)
          ChoiceChip(
            label: Text(label(d)),
            tooltip: d.hint,
            selected: d == now,
            showCheckmark: false,
            onSelected: (_) async {
              final r = await pickPrecision(context, d, from: v);
              if (r == null || !mounted) return;
              setState(() => _said = d);
              widget.onChanged(r);
            },
          ),
      ]),
    ]);
  }
}
