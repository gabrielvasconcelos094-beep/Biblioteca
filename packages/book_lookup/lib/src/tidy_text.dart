/// Conserta textos como as bases de livros os entregam: tudo em maiúsculas,
/// entidades HTML escapadas duas vezes, título e subtítulo num campo só.
library;

final _word = RegExp(r"[\p{L}\p{N}]+(?:['’.][\p{L}\p{N}]+)*\.?", unicode: true);
final _letter = RegExp(r'\p{L}', unicode: true);
final _vowel = RegExp('[AEIOUYÀ-ÖØ-Ý]');
final _roman = RegExp(r'^(?=.)M{0,3}(CM|CD|D?C{0,3})(XC|XL|L?X{0,3})(IX|IV|V?I{0,3})$');

/// Palavras que ficam em minúsculas no meio de um título ou nome.
const _small = {
  'a', 'à', 'ao', 'aos', 'as', 'às', 'com', 'da', 'das', 'de', 'do', 'dos', 'e', 'em', 'na', 'nas', 'no', 'nos', //
  'o', 'os', 'ou', 'para', 'pela', 'pelo', 'por', 'que', 'se', 'sem', 'sob', 'sobre', 'um', 'uma', //
  'al', 'del', 'el', 'en', 'la', 'las', 'los', 'y', 'des', 'du', 'et', 'le', 'les', 'den', 'der', 'die', //
  'of', 'the', 'and', 'in', 'on', 'to', 'for', 'or', 'an', 'und', 'van', 'von',
};

/// O texto veio TODO EM MAIÚSCULAS (sem ser uma sigla como "LTC" ou "SPQR")?
bool isShouting(String s) {
  final letters = [for (final m in _letter.allMatches(s)) m[0]!];
  final low = letters.where((c) => c != c.toUpperCase()).length;
  // Uma letra solta não muda nada: "HOBBIT, O - 75 ANOS DA 1a EDIÇÃO".
  if (letters.length < 4 || low > letters.length ~/ 12 || letters.every((c) => c == c.toLowerCase())) return false;
  return _word.allMatches(s).any((w) => w[0]!.length >= 4 && _vowel.hasMatch(w[0]!) && !_roman.hasMatch(w[0]!));
}

/// "O ANDAR DO BÊBADO" → "O Andar do Bêbado"; "J. R. R. TOLKIEN" → "J. R. R.
/// Tolkien". Só mexe no que [isShouting]; siglas e algarismos romanos ficam.
String calm(String s) {
  if (!isShouting(s)) return s;
  var first = true;
  var end = 0;
  return s.replaceAllMapped(_word, (m) {
    final w = m[0]!, before = s.substring(end, m.start);
    end = m.end;
    // Recomeça depois de ":" e de travessão: "TÍTULO: O SUBTÍTULO".
    final opens = first || RegExp(r'[:–—!?(]|\s-\s').hasMatch(before);
    first = false;
    final low = w.toLowerCase();
    if (!opens && _small.contains(low)) return low;
    if (!opens && _roman.hasMatch(w)) return w;
    if (_letter.allMatches(w).length < 2 || (w.contains('.') && !RegExp(r'\p{L}{3}', unicode: true).hasMatch(w))) return w; // iniciais
    if (!_vowel.hasMatch(w)) return w; // "WMF", "LTC"
    return low.replaceAllMapped(RegExp(r"(^|['’.])(\p{L})", unicode: true), (x) => '${x[1]}${x[2]!.toUpperCase()}');
  });
}

/// Título como se lê na capa: sem gritar e com o artigo no lugar ("HOBBIT, O" →
/// "O Hobbit", forma das listas de livraria).
///
/// A Open Library também grava "ColeÇÃo": a letra acentuada escapou de quem
/// passou o título para minúsculas.
String tidyTitle(String raw) => calm(raw.trim().replaceFirstMapped(
    RegExp(r'^([^,]+), (os?|as?|uma?|the|an|el|la|los|las|les?|der|die|das)(?=$| [-–:])', caseSensitive: false),
    (m) => '${m[2]![0].toUpperCase()}${m[2]!.substring(1)} ${m[1]}')).replaceAllMapped(RegExp(r'(?<=[a-zà-öø-ÿ])[À-ÖØ-Þ]+'), (m) => m[0]!.toLowerCase());

/// "Crime e castigo: romance em seis partes" → título e subtítulo. Não separa
/// quando a primeira parte sozinha não diria que livro é ("2001: uma odisseia…").
({String title, String? subtitle}) splitTitle(String raw) {
  final m = RegExp(r'^(.+?)\s*:\s+(.{3,})$').firstMatch(raw.trim());
  if (m == null) return (title: raw.trim(), subtitle: null);
  final a = m[1]!.trim(), b = m[2]!.trim();
  final words = a.split(RegExp(r'\s+')).where(_letter.hasMatch).length;
  if (words < 2 && _letter.allMatches(a).length < 6) return (title: raw.trim(), subtitle: null);
  return (title: a, subtitle: b);
}

/// Tira marcação HTML e entidades (inclusive escapadas duas vezes:
/// `&amp;quot;`), mantendo as quebras de parágrafo.
String plainText(String raw) {
  var s = raw;
  for (var i = 0; i < 2 && s.contains('&'); i++) {
    s = s.replaceAllMapped(RegExp(r'&(#x?[0-9a-fA-F]+|[a-zA-Z]+);'), (m) {
      final n = m[1]!;
      if (n.startsWith('#')) {
        final code = n[1].toLowerCase() == 'x' ? int.tryParse(n.substring(2), radix: 16) : int.tryParse(n.substring(1));
        return code == null || code < 32 || code > 0x10FFFF ? ' ' : String.fromCharCode(code);
      }
      return switch (n) {
        'amp' => '&',
        'quot' => '"',
        'apos' => "'",
        'lt' => '<',
        'gt' => '>',
        'nbsp' => ' ',
        'ndash' => '–',
        'mdash' => '—',
        'hellip' => '…',
        'lsquo' => '‘',
        'rsquo' => '’',
        'ldquo' => '“',
        'rdquo' => '”',
        _ => m[0]!,
      };
    });
  }
  return s
      .replaceAll(RegExp(r'<br\s*/?>|</p>|</div>|</li>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'</?[a-zA-Z][^<>]*>'), '')
      .replaceAll(RegExp(r'[^\S\n]+'), ' ')
      .replaceAll(RegExp(r' ?\n ?'), '\n')
      .replaceAll(RegExp(r'\n{3,}'), '\n\n')
      .trim();
}

/// Sinopse que vale guardar: sem marcação, e que diga mais que o título.
String? synopsis(String? raw, {String? title}) {
  if (raw == null) return null;
  final s = plainText(raw);
  if (s.isEmpty || (title != null && s.length < 60 && s.toLowerCase().contains(title.toLowerCase()))) return null;
  return s;
}

const _common = {
  'pt': {'de', 'que', 'e', 'o', 'a', 'uma', 'um', 'não', 'em', 'do', 'da', 'com', 'os', 'para', 'é', 'dos', 'seu', 'sua'},
  'en': {'the', 'and', 'of', 'to', 'in', 'is', 'that', 'his', 'her', 'with', 'for', 'as', 'by', 'from', 'on'},
  'es': {'de', 'que', 'y', 'el', 'la', 'una', 'un', 'no', 'en', 'los', 'del', 'con', 'las', 'es', 'su', 'por'},
  'fr': {'de', 'et', 'le', 'la', 'les', 'des', 'une', 'un', 'est', 'dans', 'du', 'en', 'qui', 'que', 'au'},
  'de': {'der', 'die', 'und', 'das', 'ein', 'eine', 'ist', 'nicht', 'in', 'den', 'mit', 'von', 'zu', 'er', 'sie'},
  'it': {'di', 'e', 'il', 'la', 'che', 'una', 'un', 'non', 'in', 'del', 'della', 'per', 'con', 'è', 'gli'},
};

/// Idioma de um texto corrido, pelas palavras mais comuns. `null` se for curto
/// demais ou ambíguo.
String? textLanguage(String text) {
  final words = text.toLowerCase().split(RegExp(r'[^\p{L}]+', unicode: true)).where((w) => w.isNotEmpty).take(200).toList();
  if (words.length < 8) return null;
  final hits = [for (final e in _common.entries) (e.key, words.where(e.value.contains).length)]
    ..sort((a, b) => b.$2.compareTo(a.$2));
  return hits[0].$2 < words.length * .15 || hits[0].$2 < hits[1].$2 * 1.2 ? null : hits[0].$1;
}

/// Minúsculas e sem acentos.
String foldText(String s) {
  const from = 'àáâãäåçèéêëìíîïñòóôõöøùúûüýÿ', to = 'aaaaaaceeeeiiiinoooooouuuuyy';
  final b = StringBuffer();
  for (final c in s.toLowerCase().split('')) {
    final i = from.indexOf(c);
    b.write(i < 0 ? c : to[i]);
  }
  return b.toString();
}

/// Chave de comparação de nomes: "J. R. R. Tolkien" = "J.R.R. Tolkien".
String nameKey(String s) => foldText(s).replaceAll(RegExp(r'[^a-z0-9]'), '');

/// O subtítulo repete o que o título já diz: "Grande sertão: veredas" com
/// "veredas: o diabo na rua". Fontes diferentes cortam o nome em lugares diferentes.
bool repeatsTitle(String? title, String? subtitle) {
  if (title == null || subtitle == null) return false;
  final all = nameKey(title), sub = nameKey(subtitle);
  if (sub.isEmpty || all.isEmpty) return false;
  final tail = nameKey(RegExp(r'[:;–—]\s*(.+)$|\s-\s(.+)$').firstMatch(title)?[0] ?? '');
  return all == sub || all.endsWith(sub) && sub.length > 3 || tail.length > 3 && sub.startsWith(tail);
}
