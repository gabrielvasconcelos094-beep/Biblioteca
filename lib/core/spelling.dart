import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// O corretor do Android sublinha o que não reconhece, no idioma [language]
/// (nulo: o do aparelho). Serve para achar as letras que a foto de uma página
/// trocou. Sem o idioma instalado no aparelho, nada é sublinhado.
SpellCheckConfiguration? bookSpelling(String? language) {
  if (!WidgetsBinding.instance.platformDispatcher.nativeSpellCheckServiceDefined) return null;
  return SpellCheckConfiguration(
      spellCheckService: _InLanguage(language),
      misspelledTextStyle: TextField.materialMisspelledTextStyle,
      spellCheckSuggestionsToolbarBuilder: correctionBar);
}

class _InLanguage implements SpellCheckService {
  final String? language;
  _InLanguage(this.language);
  final _system = DefaultSpellCheckService();

  @override
  Future<List<SuggestionSpan>?> fetchSpellCheckSuggestions(Locale locale, String text) =>
      _system.fetchSpellCheckSuggestions(language == null ? locale : Locale(language!), text);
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
