import 'text.dart';

/// Países para "onde o livro foi escrito", pela sigla ISO 3166-1 de duas letras
/// (a mesma do mapa-múndi em `assets/world.txt`).
const kCountryNames = <String, String>{
  'AF': 'Afeganistão', 'ZA': 'África do Sul', 'AL': 'Albânia', 'DE': 'Alemanha', 'AD': 'Andorra', 'AO': 'Angola',
  'AG': 'Antígua e Barbuda', 'SA': 'Arábia Saudita', 'DZ': 'Argélia', 'AR': 'Argentina', 'AM': 'Armênia', 'AW': 'Aruba',
  'AU': 'Austrália', 'AT': 'Áustria', 'AZ': 'Azerbaijão', 'BS': 'Bahamas', 'BD': 'Bangladesh', 'BB': 'Barbados',
  'BH': 'Barein', 'BE': 'Bélgica', 'BZ': 'Belize', 'BJ': 'Benin', 'BM': 'Bermudas', 'BY': 'Bielorrússia', 'BO': 'Bolívia',
  'BA': 'Bósnia e Herzegovina', 'BW': 'Botsuana', 'BR': 'Brasil', 'BN': 'Brunei', 'BG': 'Bulgária', 'BF': 'Burquina Faso',
  'BI': 'Burundi', 'BT': 'Butão', 'CV': 'Cabo Verde', 'CM': 'Camarões', 'KH': 'Camboja', 'CA': 'Canadá', 'QA': 'Catar',
  'KZ': 'Cazaquistão', 'TD': 'Chade', 'CL': 'Chile', 'CN': 'China', 'CY': 'Chipre', 'VA': 'Cidade do Vaticano',
  'CO': 'Colômbia', 'KM': 'Comores', 'CG': 'Congo', 'KP': 'Coreia do Norte', 'KR': 'Coreia do Sul', 'CI': 'Costa do Marfim',
  'CR': 'Costa Rica', 'HR': 'Croácia', 'CU': 'Cuba', 'CW': 'Curaçao', 'DK': 'Dinamarca', 'DJ': 'Djibuti', 'DM': 'Dominica',
  'EG': 'Egito', 'SV': 'El Salvador', 'AE': 'Emirados Árabes Unidos', 'EC': 'Equador', 'ER': 'Eritreia', 'SK': 'Eslováquia',
  'SI': 'Eslovênia', 'ES': 'Espanha', 'US': 'Estados Unidos', 'EE': 'Estônia', 'SZ': 'Essuatíni', 'ET': 'Etiópia', 'FJ': 'Fiji',
  'PH': 'Filipinas', 'FI': 'Finlândia', 'FR': 'França', 'GA': 'Gabão', 'GM': 'Gâmbia', 'GH': 'Gana', 'GE': 'Geórgia',
  'GD': 'Granada', 'GR': 'Grécia', 'GL': 'Groenlândia', 'GT': 'Guatemala', 'GY': 'Guiana', 'GN': 'Guiné',
  'GQ': 'Guiné Equatorial', 'GW': 'Guiné-Bissau', 'HT': 'Haiti', 'HN': 'Honduras', 'HK': 'Hong Kong', 'HU': 'Hungria',
  'YE': 'Iêmen', 'FO': 'Ilhas Faroé', 'MH': 'Ilhas Marshall', 'SB': 'Ilhas Salomão', 'IN': 'Índia', 'ID': 'Indonésia',
  'IR': 'Irã', 'IQ': 'Iraque', 'IE': 'Irlanda', 'IS': 'Islândia', 'IL': 'Israel', 'IT': 'Itália', 'JM': 'Jamaica',
  'JP': 'Japão', 'JO': 'Jordânia', 'XK': 'Kosovo', 'KW': 'Kuwait', 'LA': 'Laos', 'LS': 'Lesoto', 'LV': 'Letônia',
  'LB': 'Líbano', 'LR': 'Libéria', 'LY': 'Líbia', 'LI': 'Liechtenstein', 'LT': 'Lituânia', 'LU': 'Luxemburgo', 'MO': 'Macau',
  'MK': 'Macedônia do Norte', 'MG': 'Madagascar', 'MY': 'Malásia', 'MW': 'Malaui', 'MV': 'Maldivas', 'ML': 'Mali',
  'MT': 'Malta', 'MA': 'Marrocos', 'MU': 'Maurício', 'MR': 'Mauritânia', 'MX': 'México', 'MM': 'Mianmar', 'FM': 'Micronésia',
  'MZ': 'Moçambique', 'MD': 'Moldávia', 'MC': 'Mônaco', 'MN': 'Mongólia', 'ME': 'Montenegro', 'NA': 'Namíbia', 'NR': 'Nauru',
  'NP': 'Nepal', 'NI': 'Nicarágua', 'NE': 'Níger', 'NG': 'Nigéria', 'NO': 'Noruega', 'NC': 'Nova Caledônia',
  'NZ': 'Nova Zelândia', 'OM': 'Omã', 'NL': 'Países Baixos', 'PW': 'Palau', 'PS': 'Palestina', 'PA': 'Panamá',
  'PG': 'Papua-Nova Guiné', 'PK': 'Paquistão', 'PY': 'Paraguai', 'PE': 'Peru', 'PF': 'Polinésia Francesa', 'PL': 'Polônia',
  'PR': 'Porto Rico', 'PT': 'Portugal', 'KE': 'Quênia', 'KG': 'Quirguistão', 'KI': 'Quiribati', 'GB': 'Reino Unido',
  'CF': 'República Centro-Africana', 'CD': 'República Democrática do Congo', 'DO': 'República Dominicana', 'RO': 'Romênia',
  'RW': 'Ruanda', 'RU': 'Rússia', 'EH': 'Saara Ocidental', 'WS': 'Samoa', 'SM': 'San Marino', 'LC': 'Santa Lúcia',
  'KN': 'São Cristóvão e Névis', 'ST': 'São Tomé e Príncipe', 'VC': 'São Vicente e Granadinas', 'SC': 'Seicheles',
  'SN': 'Senegal', 'SL': 'Serra Leoa', 'RS': 'Sérvia', 'SG': 'Singapura', 'SY': 'Síria', 'SO': 'Somália', 'LK': 'Sri Lanka',
  'SD': 'Sudão', 'SS': 'Sudão do Sul', 'SE': 'Suécia', 'CH': 'Suíça', 'SR': 'Suriname', 'TJ': 'Tadjiquistão',
  'TH': 'Tailândia', 'TW': 'Taiwan', 'TZ': 'Tanzânia', 'CZ': 'Tchéquia', 'TL': 'Timor-Leste', 'TG': 'Togo', 'TO': 'Tonga',
  'TT': 'Trinidad e Tobago', 'TN': 'Tunísia', 'TM': 'Turcomenistão', 'TR': 'Turquia', 'TV': 'Tuvalu', 'UA': 'Ucrânia',
  'UG': 'Uganda', 'UY': 'Uruguai', 'UZ': 'Uzbequistão', 'VU': 'Vanuatu', 'VE': 'Venezuela', 'VN': 'Vietnã', 'ZM': 'Zâmbia',
  'ZW': 'Zimbábue', //
};

/// Outros nomes pelos quais se procura um país, com os que a história trocou.
const _alsoCalled = <String, String>{
  'GB': 'inglaterra escocia pais de gales irlanda do norte gra-bretanha uk',
  'US': 'eua usa america estados unidos da america',
  'NL': 'holanda',
  'RU': 'uniao sovietica urss',
  'CZ': 'republica tcheca checa boemia tchecoslovaquia',
  'IR': 'persia',
  'TR': 'imperio otomano',
  'MM': 'birmania',
  'LK': 'ceilao',
  'CD': 'zaire',
  'KR': 'coreia',
  'KP': 'coreia',
  'CI': 'marfim',
  'SZ': 'suazilandia',
  'RS': 'iugoslavia',
  'IQ': 'mesopotamia babilonia sumeria',
  'IT': 'roma antiga imperio romano',
  'GR': 'grecia antiga',
  'BY': 'belarus',
  'TW': 'formosa',
  'DE': 'prussia',
  'AT': 'austria-hungria',
};

/// Nome em português; a própria sigla se for desconhecida.
String countryName(String code) => kCountryNames[code] ?? code;

/// Os países de cada continente, na divisão das Nações Unidas (M49): Rússia na Europa; Turquia, Chipre e Cáucaso na Ásia;
/// Egito na África. As Américas contam como uma só, como se aprende no Brasil.
const _byContinent = <String, String>{
  'África': 'ZA AO DZ BJ BW BF BI CV CM TD KM CG CD CI DJ EG ER SZ ET GA GM GH GN GQ GW KE LS LR LY MG MW ML MA MU MR MZ NA NE NG CF RW EH ST SC '
      'SN SL SO SD SS TZ TG TN UG ZM ZW',
  'América': 'AG AR AW BS BB BZ BM BO BR CA CL CO CR CU CW DM SV EC US GD GL GT GY HT HN JM MX NI PA PY PE PR DO LC KN VC SR TT UY VE',
  'Ásia': 'AF SA AM AZ BH BD BN BT KH QA KZ CN CY KP KR AE PH GE HK YE IN ID IR IQ IL JP JO KW LA LB MO MY MV MM MN NP OM PS PK KG SG SY LK TJ '
      'TH TW TL TM TR UZ VN',
  'Europa': 'AL DE AD AT BE BY BA BG VA HR DK SK SI ES EE FI FR GR HU FO IE IS IT XK LV LI LT LU MK MT MD MC ME NO NL PL PT GB CZ RO RU SM RS SE CH UA',
  'Oceania': 'AU FJ MH SB FM NR NC NZ PW PG PF KI WS TO TV VU',
};
final _continentOf = {for (final e in _byContinent.entries) for (final c in e.value.split(' ')) c: e.key};

/// Os continentes, em ordem alfabética.
List<String> get kContinents => _byContinent.keys.toList();

/// O continente de um país; `null` só para sigla desconhecida.
String? continentOf(String? code) => _continentOf[code];

const _feminine = 'ZA AL DE SA DZ AR AM AU AT BE BY BO BA BG CN VA KP KR CI HR DK DM SK SI ES EE ER ET FI FR GM GE GR GL GY GN GQ GW '
    'HU IN ID IE IS IT JM JO LV LR LY LT MK MY MR FM MD MN NA NI NG NO NC NZ PS PG PL PF CF CD DO RO RU RS SY SO SL SE CH TH TZ CZ '
    'TN TR UA VE ZM';
const _masculine = 'AF AZ BH BJ BR BF BI BT KH CA QA KZ TD CL CG EC EG GA HT YE IR IQ JP LA LS LB MW ML MX NP NE PK PY PE KE KG GB RW EH '
    'SN LK SD SS SR TJ TG TM UY UZ VN ZW KW VU';

/// "do Brasil", "da França", "dos Estados Unidos", "de Portugal".
String fromCountry(String code) {
  final n = countryName(code);
  if (_masculine.contains(code)) return 'do $n';
  if (_feminine.contains(code)) return 'da $n';
  if (const {'US', 'NL', 'AE', 'CM'}.contains(code)) return 'dos $n';
  if (const {'BS', 'PH', 'FO', 'MH', 'SB', 'KM', 'SC', 'MV'}.contains(code)) return 'das $n';
  return 'de $n';
}

/// O país responde por este texto (sem acento, em minúsculas)?
bool countryMatches(String code, String q) =>
    q.isEmpty || fold(countryName(code)).contains(q) || (_alsoCalled[code]?.contains(q) ?? false);

/// Sigla de um país pelo nome em português (ou pela própria sigla), sem ligar
/// para acento; `null` se não reconhecer.
String? countryFromName(String? name) {
  final raw = (name ?? '').trim();
  if (raw.isEmpty) return null;
  if (raw.length == 2 && kCountryNames.containsKey(raw.toUpperCase())) return raw.toUpperCase();
  final q = fold(raw);
  for (final e in kCountryNames.entries) {
    if (fold(e.value) == q) return e.key;
  }
  for (final e in _alsoCalled.entries) {
    if ((q.length > 3 || q == 'eua' || q == 'usa') && RegExp('(^| )${RegExp.escape(q)}( |\$)').hasMatch(e.value)) return e.key;
  }
  return null;
}
