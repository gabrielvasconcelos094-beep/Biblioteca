/// Normaliza códigos de idioma de provedores para ISO 639-1.
///
/// Google Books já devolve ISO 639-1 (`pt`, `en`); Open Library usa MARC
/// (`/languages/por`). Códigos desconhecidos devolvem `null` (nunca inventamos).
String? normalizeLanguageCode(String? raw) {
  if (raw == null) return null;
  var s = raw.trim().toLowerCase();
  if (s.isEmpty) return null;
  if (s.startsWith('/languages/')) s = s.substring('/languages/'.length);
  if (s.contains('-') || s.contains('_')) s = s.split(RegExp(r'[-_]')).first;
  if (s.length == 2) return s;
  return _marcToIso1[s];
}

const _marcToIso1 = <String, String>{
  'por': 'pt',
  'eng': 'en',
  'spa': 'es',
  'fre': 'fr',
  'fra': 'fr',
  'ger': 'de',
  'deu': 'de',
  'ita': 'it',
  'jpn': 'ja',
  'chi': 'zh',
  'zho': 'zh',
  'rus': 'ru',
  'kor': 'ko',
  'ara': 'ar',
  'tur': 'tr',
  'ukr': 'uk',
  'ind': 'id',
  'dut': 'nl',
  'nld': 'nl',
  'pol': 'pl',
  'lat': 'la',
  'gre': 'el',
  'ell': 'el',
  'heb': 'he',
  'hin': 'hi',
  'swe': 'sv',
  'nor': 'no',
  'dan': 'da',
  'fin': 'fi',
  'cat': 'ca',
};
