import 'dart:async';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/device.dart';

/// Um campo de texto com o corretor do aparelho, no idioma do texto. Serve para
/// achar as letras que a foto de uma página trocou. Sem esse idioma no corretor
/// do aparelho, nada é sublinhado.
///
/// O do Flutter não basta: usa sempre o primeiro idioma que recebe e só confere
/// o que vem do teclado, não o que a foto trouxe nem uma nota antiga.
class Spelled extends StatefulWidget {
  final TextEditingController text;

  /// Em que idiomas o texto pode estar, a começar pelo mais provável. Nulo: o do
  /// app.
  final List<String?> languages;
  final Widget Function(BuildContext context, SpellCheckConfiguration? spelling) builder;
  const Spelled({super.key, required this.text, required this.languages, required this.builder});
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
    _phone.languages = widget.languages;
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
    if (listEquals(_phone.languages, widget.languages) && old.text == widget.text) return;
    _phone.languages = widget.languages;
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
    if (field == null || text.trim().isEmpty || _phone.knows(text)) return;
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
  List<String?> languages = const [];
  (List<String?>, String)? _answered;
  Future<void>? _busy;
  int _turn = 0;

  /// Já respondeu sobre este texto, nestes idiomas.
  bool knows(String text) => _answered != null && _answered!.$2 == text && listEquals(_answered!.$1, languages);

  @override
  Future<List<SuggestionSpan>?> fetchSpellCheckSuggestions(Locale locale, String text) async {
    // Uma pergunta por vez. Das que esperam, só a mais nova interessa.
    final turn = ++_turn;
    while (_busy != null) {
      await _busy;
      if (turn != _turn) return null;
    }
    final asked = languages;
    final job = _odd(asked, locale, text);
    _busy = job;
    final odd = await job;
    _busy = null;
    if (!listEquals(asked, languages)) return null;
    _answered = (asked, text);
    return odd;
  }

  /// As palavras estranhas no primeiro idioma em que o texto parece estar: quem
  /// traduz um trecho ou escreve na língua do livro não vê tudo sublinhado.
  Future<List<SuggestionSpan>> _odd(List<String?> languages, Locale locale, String text) async {
    final words = _word.allMatches(text).length;
    final tags = <String, String>{};
    for (final l in languages) {
      final tag = l ?? locale.toLanguageTag();
      tags.putIfAbsent(tag.split('-').first, () => tag);
    }
    for (final tag in tags.values) {
      final found = await Device.spelling(tag, text);
      if (found == null) break; // não há corretor deste idioma para dizer
      final odd = [for (final o in found) ?_mark(text, o)]..sort((a, b) => a.range.start.compareTo(b.range.start));
      // Mais da metade: é de outro idioma. Com três palavras não dá para dizer.
      if (words < 4 || odd.length * 2 <= words) return odd;
    }
    return const [];
  }

  static final _word = RegExp(r"[\p{L}\p{N}][\p{L}\p{N}'’-]*", unicode: true), _edge = RegExp(r'[^\p{L}\p{N}]', unicode: true);

  /// Só a palavra, sem a pontuação que às vezes vem junto. Nulo se ela está certa.
  static SuggestionSpan? _mark(String text, Object? odd) {
    if (odd case {'at': final int at, 'length': final int length, 'words': final List<Object?> words} when at >= 0 && at + length <= text.length) {
      var start = at, end = at + length;
      while (end > start && _edge.hasMatch(text[end - 1])) {
        end--;
      }
      while (start < end && _edge.hasMatch(text[start])) {
        start++;
      }
      final word = text.substring(start, end);
      if (word.isEmpty || words.any((w) => '$w'.trim() == word)) return null;
      return SuggestionSpan(TextRange(start: start, end: end), words.cast<String>());
    }
    return null;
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
