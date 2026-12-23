import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// O corretor do Android sublinha o que não reconhece, no idioma [language]
/// (nulo: o do aparelho). Serve para achar as letras que a foto de uma página
/// trocou. Sem o idioma instalado no aparelho, nada é sublinhado.
SpellCheckConfiguration? bookSpelling(String? language) {
  if (!WidgetsBinding.instance.platformDispatcher.nativeSpellCheckServiceDefined) return null;
  return SpellCheckConfiguration(spellCheckService: _InLanguage(language), misspelledTextStyle: TextField.materialMisspelledTextStyle);
}

class _InLanguage implements SpellCheckService {
  final String? language;
  _InLanguage(this.language);
  final _system = DefaultSpellCheckService();

  @override
  Future<List<SuggestionSpan>?> fetchSpellCheckSuggestions(Locale locale, String text) =>
      _system.fetchSpellCheckSuggestions(language == null ? locale : Locale(language!), text);
}
