/// Normaliza para busca e ordenação: minúsculas e sem acentos. Títulos, autores e
/// tags passam por aqui a cada tela: os já vistos ficam guardados.
String fold(String s) {
  if (s.length > 160) return _fold(s);
  final known = _folded[s];
  if (known != null) return known;
  if (_folded.length >= 30000) _folded.clear();
  return _folded[s] = _fold(s);
}

final _folded = <String, String>{};

String _fold(String s) {
  const from = 'áàâãäåāéèêëēěíìîïīóòôõöøōúùûüūůñńňçćčśšžźżýÿřłđðţť';
  const to = 'aaaaaaaeeeeeeiiiiiooooooouuuuuunnncccsszzzyyrlddtt';
  final b = StringBuffer();
  for (final r in s.toLowerCase().runes) {
    final c = String.fromCharCode(r);
    final i = from.indexOf(c);
    if (i >= 0) {
      b.write(to[i]);
    } else {
      b.write(switch (c) {
        'ß' => 'ss',
        'œ' => 'oe',
        'æ' => 'ae',
        '’' || '‘' || 'ʼ' => "'",
        _ => c,
      });
    }
  }
  return b.toString();
}

/// Título sem o artigo do começo, como nas fichas de biblioteca: "O Cortiço"
/// fica em C, "Der Prozess" em P. Artigos conforme o idioma da edição.
String sortTitle(String title, String? language) {
  final t = fold(title).replaceFirst(RegExp(r'^[^a-z0-9\u0370-\u{10ffff}]+', unicode: true), '');
  final articles = switch (language) {
    'pt' => const ['o ', 'a ', 'os ', 'as ', 'um ', 'uma '],
    'es' => const ['el ', 'la ', 'los ', 'las ', 'un ', 'una '],
    'fr' => const ['le ', 'la ', 'les ', "l'", 'un ', 'une '],
    'de' => const ['der ', 'die ', 'das ', 'ein ', 'eine '],
    'en' => const ['the ', 'a ', 'an '],
    'it' => const ['il ', 'lo ', 'la ', 'i ', 'gli ', 'le ', "l'", 'un ', 'una '],
    'nl' => const ['de ', 'het ', 'een '],
    _ => const <String>[],
  };
  for (final a in articles) {
    if (t.length > a.length && t.startsWith(a)) return t.substring(a.length);
  }
  return t;
}

/// 4159 → "4.159".
String thousands(int n) => '$n'.replaceAllMapped(RegExp(r'(?<=\d)(?=(\d{3})+$)'), (_) => '.');

/// "1 livro", "3 livros", "4.159 páginas".
String plural(int n, String one, String many) => '${thousands(n)} ${n == 1 ? one : many}';

/// "Falta 1 página", "Faltam 4.159 páginas".
String remaining(int n, String one, String many) => '${n == 1 ? 'Falta' : 'Faltam'} ${plural(n, one, many)}';

/// Dinheiro como as pessoas escrevem: "39,90", "39.90", "1.250,00", "1.250".
double? parseMoney(String s) {
  final t = s.trim();
  if (t.contains(',')) return double.tryParse(t.replaceAll('.', '').replaceAll(',', '.'));
  return double.tryParse(RegExp(r'^\d{1,3}(\.\d{3})+$').hasMatch(t) ? t.replaceAll('.', '') : t);
}

/// "a", "a e b", "a, b e c".
String joinWords(List<String> l) =>
    l.length < 2 ? l.join() : '${l.sublist(0, l.length - 1).join(', ')} e ${l.last}';

/// Rótulo de quem não é autor. Um nome só costuma ser quem traduziu; vários
/// podem incluir prefácio e organização, que as fontes não separam.
String helpersLabel(int n) => n == 1 ? 'Tradução' : 'Tradução e colaboração';

/// Só a primeira letra maiúscula, sem mexer no resto.
String toSentence(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// "Bom dia, Ana": pela hora, com o primeiro nome se ele foi dito.
String greeting(DateTime now, String name) {
  final g = now.hour < 5 ? 'Boa noite' : (now.hour < 12 ? 'Bom dia' : (now.hour < 18 ? 'Boa tarde' : 'Boa noite'));
  final first = name.trim().split(RegExp(r'\s+')).first;
  return first.isEmpty ? g : '$g, $first';
}
