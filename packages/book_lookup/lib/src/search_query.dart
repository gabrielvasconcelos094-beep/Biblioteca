import 'tidy_text.dart';

/// Uma palavra que quase todo livro de um idioma tem. O feed do Google procura
/// no texto e ignora o filtro de idioma: com "uma" na consulta, "1984 orwell"
/// passa de nenhuma para 19 edições em português entre as 20 primeiras
/// (conferido em dezembro de 2026). Só entram idiomas em que isso funcionou.
const _everyBookSays = {
  'pt': 'uma', 'en': 'the', 'es': 'los', 'fr': 'les', 'de': 'eine', 'it': 'della', //
  'ca': 'amb', 'nl': 'een', 'sv': 'och', 'pl': 'jest',
};

String? everyBookSays(String? language) => _everyBookSays[language];

/// Palavras que dizem em que idioma a pessoa escreveu a consulta.
const _telling = {
  'the': 'en', 'of': 'en', 'and': 'en', 'les': 'fr', 'et': 'fr', 'une': 'fr', 'du': 'fr', 'der': 'de', 'die': 'de', //
  'und': 'de', 'los': 'es', 'el': 'es', 'las': 'es', 'y': 'es', 'il': 'it', 'della': 'it', 'gli': 'it', //
  'uma': 'pt', 'do': 'pt', 'dos': 'pt', 'os': 'pt', 'ao': 'pt', 'um': 'pt',
};

/// Artigos que se perdem ou sobram no começo de um título.
const _articles = {'o', 'a', 'os', 'as', 'um', 'uma', 'the', 'an', 'el', 'la', 'los', 'las', 'le', 'les', 'der', 'die', 'das', 'il'};

/// Editoras que se escrevem junto do título ("fausto 34", "dom casmurro
/// antofágica"), e a palavra que o Google entende em `inpublisher:`.
const _houses = {
  '34': '34', 'penguin': 'penguin', 'penguin companhia': 'penguin', 'companhia das letras': 'companhia', 'cia das letras': 'companhia', //
  'companhia de bolso': 'companhia', 'autentica': 'autêntica', 'antofagica': 'antofágica', 'martin claret': 'claret', 'l pm': 'l&pm', 'lpm': 'l&pm', //
  'nova fronteira': 'nova fronteira', 'cosac naify': 'cosac', 'cosac': 'cosac', 'intrinseca': 'intrínseca', 'rocco': 'rocco', 'zahar': 'zahar', //
  'record': 'record', 'jose olympio': 'olympio', 'darkside': 'darkside', 'todavia': 'todavia', 'sextante': 'sextante', 'arqueiro': 'arqueiro', //
  'harpercollins': 'harpercollins', 'iluminuras': 'iluminuras', 'hedra': 'hedra', 'estacao liberdade': 'liberdade', 'carambaia': 'carambaia', //
  'tordesilhas': 'tordesilhas', 'ubu': 'ubu', 'boitempo': 'boitempo', 'alfaguara': 'alfaguara', 'objetiva': 'objetiva', 'principis': 'principis', //
  'panini': 'panini', 'jbc': 'jbc', 'novo seculo': 'novo século', 'vozes': 'vozes', 'edipro': 'edipro', 'bertrand': 'bertrand', //
  'civilizacao brasileira': 'civilização', 'paz e terra': 'paz e terra', 'globo livros': 'globo', 'biblioteca azul': 'azul', 'aleph': 'aleph', //
  'galera': 'galera', 'verus': 'verus', 'planeta': 'planeta', 'leya': 'leya', 'saraiva': 'saraiva', 'atica': 'ática', 'scipione': 'scipione', //
  'relogio d agua': 'água', 'cotovia': 'cotovia', 'fosforo': 'fósforo', 'bazar do tempo': 'bazar', 'mundareu': 'mundaréu', 'dublinense': 'dublinense', //
  'tag': 'tag', 'suma': 'suma', 'seguinte': 'seguinte', 'garnier': 'garnier', 'wish': 'wish', 'pipoca e nanquim': 'nanquim', 'sm': 'sm', //
  'pinard': 'pinard', 'mandacaru': 'mandacaru', 'morro branco': 'morro branco', 'trama': 'trama', 'atelie editorial': 'ateliê', 'atelie': 'ateliê', //
  'unesp': 'unesp', 'ayine': 'âyiné', 'perspectiva': 'perspectiva', 'nos': 'nós', 'jandaira': 'jandaíra', 'polen': 'pólen', 'harper collins': 'harpercollins', //
  'harper': 'harpercollins', 'dark side': 'darkside', 'darkseid': 'darkside', 'lpm pocket': 'l&pm', 'l pm pocket': 'l&pm', 'bertrand brasil': 'bertrand', //
  'bestbolso': 'bestbolso', 'martins fontes': 'martins fontes', 'wmf martins fontes': 'martins fontes', 'wmf': 'martins fontes', 'global': 'global', //
  'instante': 'instante', 'landmark': 'landmark', 'setimo selo': 'sétimo selo', 'edusp': 'edusp', 'claret': 'claret', 'liberdade': 'liberdade', //
  'clube de literatura classica': 'clube de literatura clássica', 'clube literatura classica': 'clube de literatura clássica', //
};

/// Editoras com nome de palavra comum ou de gente: "o dia seguinte" e "borges o
/// aleph" são títulos. Só valem como editora com "editora" escrito antes.
const _alsoWords = {
  'record', 'aleph', 'galera', 'planeta', 'saraiva', 'arqueiro', 'cotovia', 'fosforo', 'mundareu', 'tag', 'suma', 'seguinte', 'wish', 'vozes', //
  'nos', 'trama', 'perspectiva', 'instante', 'global', 'atelie', 'liberdade', 'polen', 'mandacaru', 'landmark', 'harper', //
  'objetiva', 'ubu', 'sm', 'bertrand', 'todavia', 'clube',
};

/// O começo dos ISBNs de cada editora: o Google deixa a editora em branco em boa
/// parte das fichas delas, e o número diz de quem é a edição. Conferidos com livros
/// de cada uma (dezembro de 2026). A chave é a palavra de [_houses].
const _registered = <String, (String, List<String>)>{
  '34': ('Editora 34', ['978857326', '978655525']),
  'penguin': ('Penguin-Companhia', ['9788563560', '978858285']),
  'companhia': ('Companhia das Letras', ['97885359', '978857164', '978655921']),
  'nova fronteira': ('Nova Fronteira', ['97885209', '978655640']),
  'record': ('Record', ['9788501', '978655587']),
  'olympio': ('José Olympio', ['9788503', '978655847']),
  'bertrand': ('Bertrand Brasil', ['97885286', '978655838']),
  'civilização': ('Civilização Brasileira', ['97885200', '978655802']),
  'bestbolso': ('BestBolso', ['978857799']),
  'paz e terra': ('Paz e Terra', ['978857753', '978655548']),
  'verus': ('Verus', ['978857686', '978655924']),
  'rocco': ('Rocco', ['97885325', '978655595']),
  'autêntica': ('Autêntica', ['978857526', '978858217', '97885513', '978655928']),
  'antofágica': ('Antofágica', ['9786580210', '9786586490']),
  'aleph': ('Aleph', ['978857657', '9786586064']),
  'darkside': ('DarkSide', ['9788566636', '9788594540', '9788594541', '978655598']),
  'claret': ('Martin Claret', ['978857232', '978854400', '978655910']),
  'harpercollins': ('HarperCollins Brasil', ['978859508', '978655511', '978656005']),
  'intrínseca': ('Intrínseca', ['978858057', '97885510', '978655560']),
  'fósforo': ('Fósforo', ['9786589733', '978656000']),
  'globo': ('Globo Livros', ['97885250', '978655830']),
  'liberdade': ('Estação Liberdade', ['978857448', '9786586068']),
  'pinard': ('Pinard', ['9786583919']),
  'mandacaru': ('Editora Mandacaru', ['9788585148']),
  'morro branco': ('Morro Branco', ['9788592795', '9786586015', '978656099']),
  'trama': ('Trama', ['9786589132', '9786581339']),
  'carambaia': ('Carambaia', ['9788569002', '9786586398', '978655461']),
  'l&pm': ('L&PM', ['97885254', '978655666']),
  'ateliê': ('Ateliê Editorial', ['978857480', '978655580']),
  'vozes': ('Vozes', ['97885326', '978655713']),
  'ubu': ('Ubu', ['9788592886', '978857126', '9786586497']),
  'boitempo': ('Boitempo', ['978857559', '978655717']),
  'zahar': ('Zahar', ['978857110', '97885378', '978655979']),
  'unesp': ('Editora Unesp', ['978857139', '97885393', '978655714', '978655711']),
  'âyiné': ('Âyiné', ['9788592649']),
  'perspectiva': ('Perspectiva', ['97885273', '978655505']),
  'jandaíra': ('Jandaíra', ['9788598349', '9786587113', '978655094']),
  'nós': ('Editora Nós', ['9788569020', '9786586135', '9786585832']),
  'todavia': ('Todavia', ['9788593828', '9788588808', '9786580309', '978655692']),
  'cosac': ('Cosac Naify', ['978857503', '978854050']),
  'hedra': ('Hedra', ['978857715']),
  'iluminuras': ('Iluminuras', ['978857321', '978655519']),
  'tordesilhas': ('Tordesilhas', ['9788564406', '978857881', '978655568']),
  'alfaguara': ('Alfaguara', ['978857962', '978855652']),
  'martins fontes': ('Martins Fontes', ['97885336', '978857827', '97885469']),
  'global': ('Global', ['97885260', '978655612']),
  'principis': ('Principis', ['978655552', '978655097']),
  'instante': ('Instante', ['9788552994', '9786587342']),
  'dublinense': ('Dublinense', ['978858318', '978655553']),
  'mundaréu': ('Mundaréu', ['9788568259', '9786587955']),
  'bazar': ('Bazar do Tempo', ['9788569924', '9786586719', '9786584515']),
  'edusp': ('Edusp', ['97885314']),
  'landmark': ('Landmark', ['9788588781', '978858070']),
  'sétimo selo': ('Sétimo Selo', ['978655227']),
};

/// A editora dona do começo deste ISBN, quando se sabe.
String? houseOf(String? isbn) => isbn == null ? null : _registered.values.where((e) => e.$2.any(isbn.startsWith)).firstOrNull?.$1;

List<String> tokensOf(String s) => foldText(s).split(RegExp(r'[^\p{L}\p{N}]+', unicode: true)).where((w) => w.isNotEmpty).toList();

List<String> withoutArticle(List<String> t) => t.length > 1 && _articles.contains(t.first) ? t.sublist(1) : t;

/// O que a pessoa escreveu, entendido: palavras de peso, idioma e, se ela disse,
/// de que editora é a edição que procura.
final class SearchQuery {
  /// Como foi escrita.
  final String text;

  /// Sem a editora.
  final String rest;

  /// Como perguntar pela editora ao Google; nulo se ela não foi dita.
  final String? publisher;

  /// A editora como foi escrita, em palavras simples ("companhia das letras").
  final List<String> publisherWords;

  /// "O lugar fósforo": o fim é nome de editora e também uma palavra. A busca vale como
  /// foi escrita, e a editora é perguntada à parte: (sem ela, como se pergunta por ela).
  final (String, String)? perhaps;

  /// Idioma em que foi escrita, quando dá para saber.
  final String? language;

  /// Palavras que valem para comparar, sem as muito comuns.
  final List<String> words;
  final List<String> restTokens;

  SearchQuery._(this.text, this.rest, this.publisher, this.publisherWords, [this.perhaps])
      : language = [for (final w in tokensOf(text)) ?_telling[w]].firstOrNull,
        words = _strong([rest, ...publisherWords].join(' ')),
        restTokens = tokensOf(rest);

  /// [name] é o de uma editora conhecida, e não o de uma gráfica qualquer.
  static bool knownHouse(String? name, String? isbn) {
    if (houseOf(isbn) != null) return true;
    if (name == null) return false;
    final plain = ' ${tokensOf(name).join(' ')} ';
    return _houses.keys.any((h) => plain.contains(' $h '));
  }

  /// [word], escrita na consulta, pode ser o nome da editora desta ficha.
  static bool isHouseIn(String word, String? publisher) => publisher != null && _alsoWords.contains(word) && tokensOf(publisher).contains(word);

  /// Este ISBN é da editora que se pediu.
  bool registered(String? isbn) => isbn != null && (_registered[publisher]?.$2 ?? const []).any(isbn.startsWith);

  static List<String> _strong(String s) {
    final all = tokensOf(s);
    final strong = all.where((w) => w.length >= 3 && !_telling.containsKey(w)).toList();
    return strong.isEmpty ? all : strong;
  }

  factory SearchQuery(String raw) {
    final text = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
    final words = text.split(' ');
    (String, String)? perhaps;
    SearchQuery? cut(int at, {bool said = false}) {
      final rest = words.sublist(0, at).join(' ').replaceAll(RegExp(r'[\s,;:/–—-]+$'), '');
      // "O aleph" e "a planeta" não são editoras: tem de sobrar um título.
      if (tokensOf(rest).every((w) => w.length < 3 || _telling.containsKey(w))) return null;
      final name = words.sublist(said ? at + 1 : at).join(' ');
      final key = tokensOf(name).join(' ');
      if (!said && _alsoWords.contains(key)) {
        if (_houses[key] case final h?) perhaps = (rest, h);
        return null;
      }
      final term = _houses[key] ?? (said && key.isNotEmpty ? name : null);
      return term == null ? null : SearchQuery._(text, rest, term, key.split(' '));
    }

    for (var i = 1; i < words.length; i++) {
      final said = const {'editora', 'ed'}.contains(tokensOf(words[i]).join()) && i + 1 < words.length;
      if (cut(i, said: said) case final q?) return q;
    }
    return SearchQuery._(text, text, null, const [], perhaps);
  }

  String get _quoted => '"${rest.replaceAll('"', '')}"';

  /// As perguntas ao feed do Google. Uma só esconde quase tudo: para 35 edições
  /// brasileiras conhecidas, a consulta como foi escrita acha 10 e o conjunto, 28
  /// (dezembro de 2026). [plain]: inclui a consulta livre (a API já a fez).
  List<String> feedQueries(String? language, {bool plain = true, bool anyLanguage = true}) {
    final hint = _everyBookSays[language];
    return {
      if (plain && (anyLanguage || hint == null)) text,
      if (plain && hint != null) '$text $hint',
      if (publisher case final p?) ...[
        '$rest inpublisher:"$p"',
        'intitle:$_quoted inpublisher:"$p"',
      ],
      if (perhaps case (final t, final p)) 'intitle:"${t.replaceAll('"', '')}" inpublisher:"$p"',
      'intitle:$_quoted',
      // "Ilíada" sozinha traz edições em toda língua e só 5 daqui; assim, mais 16.
      if (hint != null) ...['intitle:$_quoted $hint', 'intitle:$_quoted subject:fiction $hint'],
      // As fichas brasileiras escrevem "Editora 34", "Autêntica Editora".
      if (language == 'pt') ...[
        '$rest inpublisher:editora',
        'intitle:$_quoted inpublisher:editora',
        'intitle:$_quoted inpublisher:companhia',
      ],
    }.toList();
  }
}
