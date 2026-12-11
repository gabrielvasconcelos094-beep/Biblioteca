/// Idiomas selecionáveis no cadastro (ISO 639-1). O campo é sempre editável.
const kLanguageNames = <String, String>{
  'pt': 'Português',
  'en': 'Inglês',
  'es': 'Espanhol',
  'fr': 'Francês',
  'de': 'Alemão',
  'it': 'Italiano',
  'ja': 'Japonês',
  'ko': 'Coreano',
  'zh': 'Chinês',
  'ru': 'Russo',
  'ar': 'Árabe',
  'tr': 'Turco',
  'uk': 'Ucraniano',
  'id': 'Indonésio',
  'nl': 'Holandês',
  'la': 'Latim',
};

String languageLabel(String? code) =>
    code == null ? 'Idioma não informado' : (kLanguageNames[code] ?? code.toUpperCase());
