import 'package:isbn_core/isbn_core.dart';

import 'club_table.dart';
import 'search_query.dart' show tokensOf;

/// Capas dos clubes do livro, que nenhuma das outras fontes tem.
///
/// [sure]: o ISBN ou a editora dizem que o exemplar é do clube.
/// [likely]: a TAG também distribui o livro com o ISBN da editora parceira. O título, o
/// autor e o ano combinam, mas pode ser a edição da livraria: só vale se nenhuma outra
/// fonte tiver a capa.
({List<String> sure, List<String> likely}) clubCovers({Isbn13? isbn, String? title, List<String> authors = const [], String? publisher, int? year}) {
  final code = isbn?.value ?? '', house = tokensOf(publisher ?? '');
  final sure = <String>[], likely = <String>[];

  if (code.startsWith(_clubePrefix)) {
    final tail = code.substring(10);
    for (final e in clubeTable) {
      if (e.$4.split(' ').contains(tail)) return (sure: [_clubePhoto(e)], likely: const []);
    }
  }
  if (title == null || title.trim().isEmpty) return (sure: sure, likely: likely);

  if (code.startsWith(_clubePrefix) || _has(house, const ['clube', 'literatura', 'classica'])) {
    for (final e in clubeTable) {
      if (_title(title, e.$2) != _Match.none && _author(authors, e.$3)) sure.add(_clubePhoto(e));
    }
  }
  final tag = code.startsWith(_tagPrefix) || house.contains('tag');
  for (final (t, a, url, box) in tagTable) {
    final m = _title(title, t);
    if (m == _Match.none) continue;
    final by = authors.isNotEmpty && _author(authors, a);
    // Na ficha da própria TAG, o autor às vezes é quem organizou a edição.
    if (tag && (by || m == _Match.whole)) {
      sure.add(url);
    } else if (by && m == _Match.whole && year != null && (year - box).abs() <= 1) {
      likely.add(url);
    }
  }
  return (sure: sure, likely: likely);
}

/// As capas dos clubes para este título e autor, seja qual for a edição: entram na
/// escolha feita à mão ("Outras edições").
List<String> clubCoversByTitle(String title, String? author) {
  final by = [if (author != null && author.trim().isNotEmpty) author];
  return [
    for (final e in clubeTable)
      if (_title(title, e.$2) == _Match.whole && _author(by, e.$3)) _clubePhoto(e),
    for (final (t, a, url, _) in tagTable)
      if (_title(title, t) == _Match.whole && _author(by, a)) url,
  ];
}

const _clubePrefix = '9786587036', _tagPrefix = '9786588526';

/// O Clube só publica a foto da caixa inteira. Os cantos da frente do livro vão no fim
/// do endereço (`#cantos=`), e quem baixa recorta e endireita a capa.
String _clubePhoto((String, String, String, String, String) e) => 'https://literaturaclassica.com.br/images/catalogo/${e.$1}.webp#cantos=${e.$5}';

bool _has(List<String> all, List<String> words) => words.every(all.contains);

enum _Match { none, starts, whole }

const _articles = {'o', 'a', 'os', 'as', 'e'};
List<String> _words(String s) => tokensOf(s.replaceAll(RegExp('[ūŪ]'), 'u').replaceAll(RegExp('[ōŌ]'), 'o'));

/// "Trabalhadores do Mar" = "Os Trabalhadores do Mar"; "Frankenstein ou o Prometeu
/// Moderno" começa por "Frankenstein".
_Match _title(String book, String entry) {
  final b = [for (final w in _words(book)) if (!_articles.contains(w)) w], e = [for (final w in _words(entry)) if (!_articles.contains(w)) w];
  if (e.isEmpty || b.length < e.length) return _Match.none;
  for (var i = 0; i < e.length; i++) {
    if (b[i] != e[i]) return _Match.none;
  }
  return b.length == e.length ? _Match.whole : _Match.starts;
}

/// O mesmo autor, ainda que uma das fontes traga o nome mais completo. Sem autor de um
/// dos lados, não há o que contradizer.
bool _author(List<String> authors, String entry) {
  final e = _words(entry);
  if (e.isEmpty || authors.isEmpty) return true;
  return authors.any((a) {
    final w = _words(a);
    return w.isNotEmpty && (w.contains(e.last) || e.contains(w.last));
  });
}
