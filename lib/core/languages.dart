import 'text.dart';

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
  'grc': 'Grego antigo',
  'el': 'Grego',
  'sv': 'Sueco',
  'no': 'Norueguês',
  'da': 'Dinamarquês',
  'fi': 'Finlandês',
  'is': 'Islandês',
  'pl': 'Polonês',
  'cs': 'Tcheco',
  'sk': 'Eslovaco',
  'hu': 'Húngaro',
  'ro': 'Romeno',
  'hr': 'Croata',
  'sr': 'Sérvio',
  'bg': 'Búlgaro',
  'ca': 'Catalão',
  'gl': 'Galego',
  'eu': 'Basco',
  'he': 'Hebraico',
  'yi': 'Iídiche',
  'fa': 'Persa',
  'hi': 'Hindi',
  'sa': 'Sânscrito',
  'vi': 'Vietnamita',
  'th': 'Tailandês',
  'eo': 'Esperanto',
};

String languageLabel(String? code) =>
    code == null ? 'Idioma não informado' : (kLanguageNames[code] ?? code.toUpperCase());

/// Como os outros apps escrevem os idiomas (em português, inglês e no próprio).
const _otherNames = <String, String>{
  'portuguese': 'pt', 'portugues brasileiro': 'pt', 'brazilian portuguese': 'pt',
  'english': 'en', 'spanish': 'es', 'espanol': 'es', 'castellano': 'es', 'french': 'fr', 'francais': 'fr',
  'german': 'de', 'deutsch': 'de', 'italian': 'it', 'japanese': 'ja', 'korean': 'ko', 'chinese': 'zh',
  'russian': 'ru', 'arabic': 'ar', 'turkish': 'tr', 'ukrainian': 'uk', 'indonesian': 'id', 'dutch': 'nl',
  'neerlandes': 'nl', 'nederlands': 'nl', 'latin': 'la', 'ancient greek': 'grc', 'greek': 'el', 'swedish': 'sv', 'norwegian': 'no',
  'danish': 'da', 'finnish': 'fi', 'icelandic': 'is', 'polish': 'pl', 'polaco': 'pl', 'czech': 'cs', 'slovak': 'sk',
  'hungarian': 'hu', 'romanian': 'ro', 'croatian': 'hr', 'serbian': 'sr', 'bulgarian': 'bg', 'catalan': 'ca',
  'galician': 'gl', 'basque': 'eu', 'hebrew': 'he', 'yiddish': 'yi', 'persian': 'fa', 'farsi': 'fa', 'sanskrit': 'sa',
  'vietnamese': 'vi', 'thai': 'th', //
};

const _threeLetters = <String, String>{
  'por': 'pt', 'eng': 'en', 'spa': 'es', 'fre': 'fr', 'fra': 'fr', 'ger': 'de', 'deu': 'de', 'ita': 'it', 'jpn': 'ja',
  'kor': 'ko', 'chi': 'zh', 'zho': 'zh', 'rus': 'ru', 'lat': 'la', 'dut': 'nl', 'nld': 'nl', 'swe': 'sv', 'pol': 'pl',
  'cze': 'cs', 'ces': 'cs', 'gre': 'el', 'ell': 'el', 'hun': 'hu', 'tur': 'tr', 'ara': 'ar', 'heb': 'he', 'cat': 'ca', //
};

/// Código do idioma a partir de um nome ou código ("Português", "eng", "pt-BR").
String? languageFromName(String raw) {
  final s = fold(raw.trim());
  if (s.isEmpty) return null;
  if (RegExp(r'^[a-z]{2}([-_][a-z0-9]+)*$').hasMatch(s)) return s.substring(0, 2);
  if (_threeLetters[s] case final c?) return c;
  if (kLanguageNames.containsKey(s)) return s;
  if (_otherNames[s] case final c?) return c;
  for (final e in kLanguageNames.entries) {
    if (fold(e.value) == s) return e.key;
  }
  return null;
}
