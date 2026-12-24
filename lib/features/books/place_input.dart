import 'package:flutter/material.dart';

import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../domain/reading_events.dart' show pageAt;

/// Até onde a leitura chegou, na página ou na porcentagem que a pessoa informou.
class Place {
  final int page;

  /// Nulo = informado em páginas.
  final int? percent;

  /// Mudou em relação ao último registro?
  final bool moved;

  /// Passou do fim do livro (ou de 100%).
  final bool over;
  const Place(this.page, {this.percent, this.moved = false, this.over = false});

  bool atEnd(int? total) => percent != null ? percent! >= 100 : total != null && page >= total;
}

/// O número grande das folhas de progresso, em páginas ou em %: impresso ou
/// Kindle, a pessoa escolhe a cada registro.
class PlaceInput extends StatefulWidget {
  final int from;
  final int? fromPercent;
  final int? total;
  final bool percent, autofocus;
  final ValueChanged<Place> onChanged;
  final VoidCallback? onSubmitted;

  /// Página provável pelo ritmo, para aceitar com um toque.
  final int? guess;

  /// O que dizer embaixo do número, no lugar do padrão.
  final String? Function(Place)? says;
  final Key? inputKey;
  const PlaceInput({
    super.key,
    required this.from,
    required this.total,
    required this.onChanged,
    this.fromPercent,
    this.percent = false,
    this.autofocus = true,
    this.onSubmitted,
    this.guess,
    this.says,
    this.inputKey,
  });
  @override
  State<PlaceInput> createState() => _PlaceInputState();
}

class _PlaceInputState extends State<PlaceInput> {
  late bool _percent = widget.percent;
  late int _n = _start;
  late final _c = TextEditingController.fromValue(allSelected(_start == 0 ? '' : '$_start'));
  late final _focus = FocusNode();

  int get _startPercent => widget.fromPercent ?? (widget.total == null || widget.total == 0 ? 0 : (widget.from * 100 / widget.total!).round().clamp(0, 100));
  int get _start => _percent ? _startPercent : widget.from;
  int? get _max => _percent ? 100 : widget.total;

  @override
  void dispose() {
    _c.dispose();
    _focus.dispose();
    super.dispose();
  }

  Place get _place {
    final over = _max != null && (int.tryParse(_c.text.trim()) ?? 0) > _max!;
    final page = !_percent ? _n : (widget.total == null ? widget.from : pageAt(_n, widget.total!));
    return Place(page, percent: _percent ? _n : null, moved: _n != _start, over: over);
  }

  void _set(int v, {bool typed = false}) {
    setState(() => _n = v < 0 ? 0 : (_max != null && v > _max! ? _max! : v));
    if (!typed) _c.value = allSelected('$_n');
    widget.onChanged(_place);
  }

  void _mode(bool percent) {
    if (percent == _percent) return;
    final now = _place;
    setState(() {
      _percent = percent;
      // O que já estava digitado passa para a outra medida.
      _n = !now.moved || widget.total == null ? _start : (percent ? (now.page * 100 / widget.total!).round().clamp(0, 100) : now.page);
    });
    _c.value = allSelected(_n == 0 ? '' : '$_n');
    _focus.requestFocus();
    widget.onChanged(_place);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final now = _place;
    final total = widget.total;
    final diff = _n - _start;
    final max = _max;
    final guess = widget.guess;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Center(
        child: SegmentedButton<bool>(
          showSelectedIcon: false,
          style: const ButtonStyle(visualDensity: VisualDensity.compact),
          segments: const [
            ButtonSegment(value: false, label: Text('Página')),
            ButtonSegment(value: true, label: Text('Porcentagem')),
          ],
          selected: {_percent},
          onSelectionChanged: (v) => _mode(v.first),
        ),
      ),
      const SizedBox(height: 10),
      Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.center, children: [
        IconButton(tooltip: _percent ? 'Um por cento a menos' : 'Uma página a menos', onPressed: () => _set(_n - 1), icon: const Icon(Icons.remove_circle_outline)),
        SizedBox(
          width: 130,
          child: TextField(
            key: widget.inputKey,
            controller: _c,
            focusNode: _focus,
            autofocus: widget.autofocus,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            onChanged: (v) => _set(int.tryParse(v.trim()) ?? _start, typed: true),
            onSubmitted: widget.onSubmitted == null ? null : (_) => widget.onSubmitted!(),
            style: context.display(TextStyle(fontSize: 34, fontWeight: FontWeight.w600, color: p.text)),
            decoration: InputDecoration(hintText: '0', suffixText: _percent ? '%' : null),
          ),
        ),
        IconButton(tooltip: _percent ? 'Um por cento a mais' : 'Uma página a mais', onPressed: () => _set(_n + 1), icon: const Icon(Icons.add_circle_outline)),
      ]),
      const SizedBox(height: 4),
      Text(
        now.over
            ? (_percent ? 'Vai até 100%' : 'O livro tem ${thousands(total!)} páginas')
            : widget.says?.call(now) ??
                [
                  if (total != null) _percent ? 'perto da página ${now.page} de $total' : 'de ${thousands(total)} páginas (${(now.page * 100 / total).round()}%)',
                  if (_percent)
                    if (diff != 0) diff > 0 ? 'mais $diff%' : 'volta ${-diff}%' else ...[]
                  else if (diff > 0)
                    '$diff ${diff == 1 ? 'nova' : 'novas'}'
                  else if (diff < 0)
                    'volta ${-diff}',
                ].join(', '),
        textAlign: TextAlign.center,
        style: TextStyle(color: now.over ? p.danger : p.muted),
      ),
      if (max != null && max > 0)
        Slider(
          value: _n.toDouble().clamp(0, max.toDouble()),
          max: max.toDouble(),
          onChanged: (v) {
            FocusManager.instance.primaryFocus?.unfocus();
            _set(v.round());
          },
        ),
      Wrap(alignment: WrapAlignment.center, spacing: 8, children: [
        for (final k in _percent ? const [1, 5, 10] : const [5, 10, 25]) ActionChip(label: Text(_percent ? '+$k%' : '+$k'), onPressed: () => _set(_n + k)),
        if (guess != null)
          ActionChip(
            label: Text(_percent && total != null ? 'Perto de ${(guess * 100 / total).round()}%' : 'Perto da $guess'),
            tooltip: 'Pelo seu ritmo de leitura',
            onPressed: () => _set(_percent && total != null ? (guess * 100 / total).round() : guess),
          ),
      ]),
    ]);
  }
}
