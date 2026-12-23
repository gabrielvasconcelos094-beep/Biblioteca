import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/device.dart';

/// Um campo de texto com o corretor do aparelho, no idioma [language] (nulo: o
/// do app). Serve para achar as letras que a foto de uma página trocou. Sem esse
/// idioma no corretor do aparelho, nada é sublinhado.
///
/// O do Flutter não basta: usa sempre o primeiro idioma que recebe e só confere
/// o que vem do teclado, não o que a foto trouxe nem uma nota antiga.
class Spelled extends StatefulWidget {
  final TextEditingController text;
  final String? language;
  final Widget Function(BuildContext context, SpellCheckConfiguration? spelling) builder;
  const Spelled({super.key, required this.text, required this.language, required this.builder});
  @override
  State<Spelled> createState() => _SpelledState();
}

class _SpelledState extends State<Spelled> {
  final _phone = _PhoneChecker();
  late final _spelling = SpellCheckConfiguration(
      spellCheckService: _phone, misspelledTextStyle: TextField.materialMisspelledTextStyle, spellCheckSuggestionsToolbarBuilder: correctionBar);

  /// Falso onde não há corretor, ou se a pessoa o desligou no Android.
  final _on = WidgetsBinding.instance.platformDispatcher.nativeSpellCheckServiceDefined;
  Timer? _later;

  @override
  void initState() {
    super.initState();
    _phone.language = widget.language;
    if (!_on) return;
    widget.text.addListener(_soon);
    _soon();
  }

  @override
  void didUpdateWidget(Spelled old) {
    super.didUpdateWidget(old);
    if (!_on) return;
    if (old.text != widget.text) {
      old.text.removeListener(_soon);
      widget.text.addListener(_soon);
    }
    if (_phone.language == widget.language && old.text == widget.text) return;
    _phone.language = widget.language;
    _soon();
  }

  @override
  void dispose() {
    _later?.cancel();
    widget.text.removeListener(_soon);
    super.dispose();
  }

  /// Quando o texto sossega.
  void _soon() {
    _later?.cancel();
    _later = Timer(const Duration(milliseconds: 500), _check);
  }

  Future<void> _check() async {
    final text = widget.text.text;
    final field = _field();
    if (field == null || text.trim().isEmpty || _phone.answered == (widget.language, text)) return;
    final odd = await _phone.fetchSpellCheckSuggestions(Localizations.localeOf(context), text);
    if (odd == null || !field.mounted || widget.text.text != text) return;
    field.spellCheckResults = SpellCheckResults(text, odd);
    field.renderEditable.text = field.buildTextSpan();
  }

  EditableTextState? _field() {
    EditableTextState? found;
    void look(Element e) {
      if (e is StatefulElement && e.state is EditableTextState) found = e.state as EditableTextState;
      if (found == null) e.visitChildElements(look);
    }

    context.visitChildElements(look);
    return found;
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _on ? _spelling : null);
}

class _PhoneChecker implements SpellCheckService {
  String? language;

  /// Idioma e texto da última resposta.
  (String?, String)? answered;
  Future<List<Object?>?>? _asking;
  int _turn = 0;

  @override
  Future<List<SuggestionSpan>?> fetchSpellCheckSuggestions(Locale locale, String text) async {
    // Uma pergunta por vez. Das que esperam, só a mais nova interessa.
    final turn = ++_turn;
    while (_asking != null) {
      await _asking;
      if (turn != _turn) return null;
    }
    final asked = language;
    final odd = await (_asking = Device.spelling(asked ?? locale.toLanguageTag(), text));
    _asking = null;
    if (asked != language) return null;
    answered = (asked, text);
    final spans = [
      for (final o in odd ?? const [])
        if (o case {'at': final int at, 'length': final int length, 'words': final List<Object?> words})
          if (at >= 0 && at + length <= text.length) SuggestionSpan(TextRange(start: at, end: at + length), words.cast<String>()),
    ];
    return spans..sort((a, b) => a.range.start.compareTo(b.range.start));
  }
}

/// As sugestões para a palavra tocada, na mesma barra de copiar e colar, ao lado
/// dela. A caixa padrão do Flutter cobria a palavra que se quer corrigir. Sem
/// sugestão (um nome de personagem), não aparece nada.
Widget correctionBar(BuildContext context, EditableTextState field) {
  final word = field.findSuggestionSpanAtCursorIndex(field.textEditingValue.selection.baseOffset);
  if (word == null || word.suggestions.isEmpty) return const SizedBox.shrink();
  void put(TextRange range, String text) {
    if (!field.mounted) return;
    field.userUpdateTextEditingValue(field.textEditingValue.replaced(range, text), SelectionChangedCause.toolbar);
    field.hideToolbar();
  }

  return AdaptiveTextSelectionToolbar.buttonItems(anchors: field.contextMenuAnchors, buttonItems: [
    for (final s in word.suggestions.take(3)) ContextMenuButtonItem(label: s, onPressed: () => put(word.range, s)),
    ContextMenuButtonItem(label: 'Apagar', onPressed: () => put(_withSpace(field.textEditingValue.text, word.range), '')),
  ]);
}

/// A palavra e o espaço que sobraria sem ela.
TextRange _withSpace(String text, TextRange r) {
  if (r.start > 0 && text[r.start - 1] == ' ') return TextRange(start: r.start - 1, end: r.end);
  if (r.start == 0 && r.end < text.length && text[r.end] == ' ') return TextRange(start: 0, end: r.end + 1);
  return r;
}
