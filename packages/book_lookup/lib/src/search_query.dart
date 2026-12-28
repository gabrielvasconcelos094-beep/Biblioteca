import 'tidy_text.dart';

/// Uma palavra que quase todo livro de um idioma tem. O feed do Google procura
/// no texto e ignora o filtro de idioma: com "uma" na consulta, "1984 orwell"
/// passa de nenhuma para 19 edições em português entre as 20 primeiras
/// (conferido em dezembro de 2026). Só entram idiomas em que isso funcionou.
const _everyBookSays = {
  'pt': 'uma', 'en': 'the', 'es': 'los', 'fr': 'les', 'de': 'eine', 'it': 'della', //
  'ca': 'amb', 'nl': 'een', 'sv': 'och', 'pl': 'jest',
};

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
  'clube de literatura classica': 'clube de literatura clássica', 'clube literatura classica': 'clube de literatura clássica', //
};

/// Editoras com nome de palavra comum ou de gente: "o dia seguinte" e "borges o
/// aleph" são títulos. Só valem como editora com "editora" escrito antes.
const _alsoWords = {
  'record', 'aleph', 'galera', 'planeta', 'saraiva', 'arqueiro', 'cotovia', 'fosforo', 'mundareu', 'tag', 'suma', 'seguinte', 'wish', 'vozes', //
  'objetiva', 'ubu', 'sm', 'bertrand', 'todavia', 'clube',
};

/// O começo dos ISBNs das editoras que mais se procuram pelo nome: o Google
/// deixa a editora em branco em boa parte das fichas delas.
const _registered = {
  '34': ['978857326', '978858549', '978655525', '9788569841'],
  'penguin': ['9788563560', '978858285', '978655782'],
  'companhia': ['97885359', '978857164', '978655921', '97885545', '97885438', '97885808', '9788563560', '978858285', '978655782', '978858166'],
  'autêntica': ['9788551', '9788582170', '9788582171', '9788582172', '978857526', '978655928'],
};

/// Editora 34 (978-85-7326, 978-65-5525) e Companhia das Letras (978-85-359): os
/// números são só delas, e dizem de quem é a edição quando a ficha não diz.
const _numbered = {'978857326': 'Editora 34', '978655525': 'Editora 34', '97885359': 'Companhia das Letras'};

/// A editora dona do começo deste ISBN, quando se sabe.
String? houseOf(String? isbn) => isbn == null ? null : _numbered.entries.where((e) => isbn.startsWith(e.key)).firstOrNull?.value;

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

  /// Idioma em que foi escrita, quando dá para saber.
  final String? language;

  /// Palavras que valem para comparar, sem as muito comuns.
  final List<String> words;
  final List<String> restTokens;

  SearchQuery._(this.text, this.rest, this.publisher, this.publisherWords)
      : language = [for (final w in tokensOf(text)) ?_telling[w]].firstOrNull,
        words = _strong(text),
        restTokens = tokensOf(rest);

  /// [name] é o de uma editora conhecida, e não o de uma gráfica qualquer.
  static bool knownHouse(String? name, String? isbn) {
    if (isbn != null && _registered.values.any((l) => l.any(isbn.startsWith))) return true;
    if (name == null) return false;
    final plain = ' ${tokensOf(name).join(' ')} ';
    return _houses.keys.any((h) => plain.contains(' $h '));
  }

  /// [word], escrita na consulta, pode ser o nome da editora desta ficha.
  static bool isHouseIn(String word, String? publisher) => publisher != null && _alsoWords.contains(word) && tokensOf(publisher).contains(word);

  /// Este ISBN é da editora que se pediu.
  bool registered(String? isbn) => isbn != null && (_registered[publisher] ?? const []).any(isbn.startsWith);

  static List<String> _strong(String s) {
    final all = tokensOf(s);
    final strong = all.where((w) => w.length >= 3 && !_telling.containsKey(w)).toList();
    return strong.isEmpty ? all : strong;
  }

  factory SearchQuery(String raw) {
    final text = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
    final words = text.split(' ');
    SearchQuery? cut(int at, {bool said = false}) {
      final rest = words.sublist(0, at).join(' ').replaceAll(RegExp(r'[\s,;:/–—-]+$'), '');
      // "O aleph" e "a planeta" não são editoras: tem de sobrar um título.
      if (tokensOf(rest).every((w) => w.length < 3 || _telling.containsKey(w))) return null;
      final name = words.sublist(said ? at + 1 : at).join(' ');
      final key = tokensOf(name).join(' ');
      if (!said && _alsoWords.contains(key)) return null;
      final term = _houses[key] ?? (said && key.isNotEmpty ? name : null);
      return term == null ? null : SearchQuery._(text, rest, term, key.split(' '));
    }

    for (var i = 1; i < words.length; i++) {
      final said = const {'editora', 'ed'}.contains(tokensOf(words[i]).join()) && i + 1 < words.length;
      if (cut(i, said: said) case final q?) return q;
    }
    return SearchQuery._(text, text, null, const []);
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
      'intitle:$_quoted',
      // As fichas brasileiras escrevem "Editora 34", "Autêntica Editora".
      if (language == 'pt') ...[
        '$rest inpublisher:editora',
        'intitle:$_quoted inpublisher:editora',
        'intitle:$_quoted inpublisher:companhia',
      ],
    }.toList();
  }
}
