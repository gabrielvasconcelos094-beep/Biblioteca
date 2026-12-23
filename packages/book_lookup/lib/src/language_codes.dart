/// Normaliza códigos de idioma de provedores para ISO 639-1.
///
/// Google Books já devolve ISO 639-1 (`pt`, `en`); Open Library e os catálogos
/// de biblioteca usam MARC (`por`, `ger`). Códigos desconhecidos devolvem
/// `null` (nunca inventamos). Exceção: `grc` (grego antigo) não tem código de
/// duas letras e é mantido — aparece como idioma ORIGINAL de clássicos.
String? normalizeLanguageCode(String? raw) {
  if (raw == null) return null;
  var s = raw.trim().toLowerCase();
  if (s.isEmpty) return null;
  if (s.startsWith('/languages/')) s = s.substring('/languages/'.length);
  if (s.contains('-') || s.contains('_')) s = s.split(RegExp(r'[-_]')).first;
  if (s.length == 2) return RegExp(r'^[a-z]{2}$').hasMatch(s) ? s : null;
  return _marcToIso1[s] ?? _names[s];
}

/// O código MARC (o dos catálogos) de um idioma: `pt` → `por`.
String? marcLanguage(String iso) => _marcToIso1.entries.where((e) => e.value == iso).firstOrNull?.key;

const _marcToIso1 = <String, String>{
  'por': 'pt', 'eng': 'en', 'spa': 'es', 'fre': 'fr', 'fra': 'fr', 'ger': 'de', 'deu': 'de', //
  'ita': 'it', 'jpn': 'ja', 'chi': 'zh', 'zho': 'zh', 'rus': 'ru', 'kor': 'ko', 'ara': 'ar',
  'tur': 'tr', 'ukr': 'uk', 'ind': 'id', 'dut': 'nl', 'nld': 'nl', 'pol': 'pl', 'lat': 'la',
  'gre': 'el', 'ell': 'el', 'grc': 'grc', 'heb': 'he', 'hin': 'hi', 'swe': 'sv', 'nor': 'no',
  'nob': 'no', 'nno': 'no', 'dan': 'da', 'fin': 'fi', 'cat': 'ca', 'glg': 'gl', 'baq': 'eu',
  'eus': 'eu', 'rum': 'ro', 'ron': 'ro', 'cze': 'cs', 'ces': 'cs', 'slo': 'sk', 'slk': 'sk',
  'hun': 'hu', 'bul': 'bg', 'srp': 'sr', 'hrv': 'hr', 'slv': 'sl', 'est': 'et', 'lav': 'lv',
  'lit': 'lt', 'per': 'fa', 'fas': 'fa', 'vie': 'vi', 'tha': 'th', 'ice': 'is', 'isl': 'is',
  'gle': 'ga', 'yid': 'yi', 'epo': 'eo', 'ben': 'bn', 'urd': 'ur', 'san': 'sa', 'swa': 'sw',
  'afr': 'af', 'alb': 'sq', 'sqi': 'sq', 'mac': 'mk', 'mkd': 'mk', 'geo': 'ka', 'kat': 'ka',
  'arm': 'hy', 'hye': 'hy', 'tib': 'bo', 'bod': 'bo', 'may': 'ms', 'msa': 'ms',
  'bos': 'bs', 'bel': 'be', 'gla': 'gd', 'wel': 'cy', 'cym': 'cy', 'bre': 'br', 'oci': 'oc',
  'ltz': 'lb', 'aze': 'az', 'kaz': 'kk', 'uzb': 'uz', 'mon': 'mn', 'kur': 'ku', 'pus': 'ps',
  'pan': 'pa', 'guj': 'gu', 'mar': 'mr', 'tam': 'ta', 'tel': 'te', 'kan': 'kn', 'mal': 'ml',
  'nep': 'ne', 'sin': 'si', 'bur': 'my', 'mya': 'my', 'khm': 'km', 'lao': 'lo', 'tgl': 'tl',
  'amh': 'am', 'som': 'so', 'hau': 'ha', 'ibo': 'ig', 'yor': 'yo', 'zul': 'zu', 'xho': 'xh',
  'grn': 'gn', 'que': 'qu', 'aym': 'ay',
  // formas antigas contam como o idioma moderno
  'enm': 'en', 'ang': 'en', 'frm': 'fr', 'fro': 'fr', 'gmh': 'de', 'goh': 'de', //
};

/// Nomes por extenso usados por fontes brasileiras.
const _names = <String, String>{
  'português': 'pt', 'portugues': 'pt', 'inglês': 'en', 'ingles': 'en', 'espanhol': 'es', //
  'francês': 'fr', 'frances': 'fr', 'alemão': 'de', 'alemao': 'de', 'italiano': 'it',
};
