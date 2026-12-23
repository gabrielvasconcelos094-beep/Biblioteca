import 'package:flutter/material.dart';

import 'text.dart';

/// Campo de texto que sugere o que a biblioteca já tem (autores, editoras,
/// séries): menos digitação e nada de nomes quase iguais. As sugestões ficam
/// numa fileira logo abaixo, enquanto se escreve.
class SuggestField extends StatefulWidget {
  final TextEditingController controller;
  final String label;
  final String? helper;

  /// Os mais usados primeiro.
  final List<String> options;

  /// Vários nomes separados por vírgula: a sugestão completa o último.
  final bool many;
  const SuggestField({
    super.key,
    required this.controller,
    required this.label,
    required this.options,
    this.helper,
    this.many = false,
  });
  @override
  State<SuggestField> createState() => _SuggestFieldState();
}

class _SuggestFieldState extends State<SuggestField> {
  final _focus = FocusNode();
  static final _comma = RegExp('[,;]');

  @override
  void initState() {
    super.initState();
    _focus.addListener(_again);
    widget.controller.addListener(_again);
  }

  void _again() => setState(() {});

  @override
  void dispose() {
    widget.controller.removeListener(_again);
    _focus.dispose();
    super.dispose();
  }

  /// O que já está decidido e o pedaço que se está escrevendo.
  (String, String) get _parts {
    final t = widget.controller.text;
    final i = widget.many ? t.lastIndexOf(_comma) : -1;
    return (t.substring(0, i + 1), t.substring(i + 1).trimLeft());
  }

  List<String> get _matches {
    if (!_focus.hasFocus) return const [];
    final (before, typed) = _parts;
    final q = fold(typed.trim());
    if (q.length < 2) return const [];
    final taken = {for (final x in before.split(_comma)) fold(x.trim())};
    final hits = [
      for (final o in widget.options)
        if (fold(o) case final f when f != q && !taken.contains(f) && (f.startsWith(q) || f.contains(' $q'))) o,
    ];
    return hits.take(6).toList();
  }

  void _take(String o) {
    final (before, _) = _parts;
    final t = before.isEmpty ? o : '${before.trimRight()} $o';
    widget.controller.value = TextEditingValue(text: t, selection: TextSelection.collapsed(offset: t.length));
  }

  @override
  Widget build(BuildContext context) {
    final l = _matches;
    return TextFieldTapRegion(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        TextFormField(
          controller: widget.controller,
          focusNode: _focus,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(labelText: widget.label, helperText: widget.helper),
        ),
        if (l.isNotEmpty)
          SizedBox(
            height: 44,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              for (final o in l)
                Padding(
                  padding: const EdgeInsets.only(right: 8, top: 4),
                  child: ActionChip(label: Text(o), visualDensity: VisualDensity.compact, onPressed: () => _take(o)),
                ),
            ]),
          ),
      ]),
    );
  }
}
