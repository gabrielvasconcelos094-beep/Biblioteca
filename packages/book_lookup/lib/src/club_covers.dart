import 'package:isbn_core/isbn_core.dart';

import 'club_facts.dart';
import 'club_table.dart';
import 'lookup_orchestrator.dart' show titlesAgree;
import 'metadata.dart';
import 'search_query.dart' show tokensOf;
import 'search_ranking.dart' show SearchRanking;

/// Capas dos clubes do livro, que nenhuma das outras fontes tem.
///
/// [sure]: o ISBN ou a editora dizem que o exemplar é do clube.
/// [likely]: a TAG também distribui o livro com o ISBN da editora parceira. O título, o
/// autor e o ano (se a ficha o tem) combinam, mas pode ser a edição da livraria: só vale
/// se nenhuma outra fonte tiver a capa.
({List<String> sure, List<String> likely}) clubCovers({Isbn13? isbn, String? title, List<String> authors = const [], String? publisher, int? year}) {
  final code = isbn?.value ?? '', house = tokensOf(publisher ?? '');
  final sure = <String>[], likely = <String>[];

  if (code.startsWith(_clubePrefixes.first)) {
    final tail = code.substring(10);
    for (final e in clubeTable) {
      if (e.$4.split(' ').contains(tail)) return (sure: [_clubePhoto(e)], likely: const []);
    }
  }
  // O ISBN da editora parceira, quando se sabe que é o da caixinha.
  if (code.isNotEmpty) {
    for (final e in clubEditions) {
      if (e.has(code)) return (sure: [e.cover], likely: const []);
    }
  }
  if (title == null || title.trim().isEmpty) return (sure: sure, likely: likely);

  if (_clubePrefixes.any(code.startsWith) || _has(house, const ['clube', 'literatura', 'classica'])) {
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
    } else if (by && m == _Match.whole && (year == null || (year - box).abs() <= 1)) {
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

/// As edições dos clubes. Elas não estão nas outras fontes, ou estão sem capa: na busca
/// pelo nome, saem daqui, e nem precisam de internet.
///
/// [otherIsbns]: outros códigos da mesma edição, como os dos volumes de uma caixa.
/// [country], [written]: país (duas letras) e ano da obra.
typedef ClubEdition = ({
  String club,
  String title,
  String? author,
  Isbn13? isbn,
  List<String> otherIsbns,
  int? year,
  String cover,
  String edition,
  int? pages,
  List<String> translators,
  String originalLanguage,
  String country,
  int? written,
  String? synopsis,
});

extension on ClubEdition {
  bool has(String code) => isbn?.value == code || otherIsbns.contains(code);
}

const clubeName = 'Clube de Literatura Clássica', tagName = 'TAG - Experiências Literárias';

final List<ClubEdition> clubEditions = [
  for (final (i, e) in clubeTable.indexed) _edition(clubeName, e.$2, e.$3, _clubePhoto(e), clubFacts[i]),
  for (final (i, (t, a, url, _)) in tagTable.indexed) _edition(tagName, t, a, url, clubFacts[clubeTable.length + i]),
];

ClubEdition _edition(String club, String title, String author, String cover, (String, int?, int?, String, String, String, String, int?, String) f) => (
      club: club,
      title: title,
      author: author.isEmpty ? null : author,
      isbn: switch (parseManual(f.$4.split(' ').first)) { IsbnAccepted(:final isbn) => isbn, _ => null },
      otherIsbns: f.$4.split(' ').sublist(1),
      year: f.$2,
      cover: cover,
      edition: f.$1,
      pages: f.$3,
      translators: f.$5.isEmpty ? const [] : f.$5.split(';'),
      originalLanguage: f.$6,
      country: f.$7,
      written: f.$8,
      synopsis: f.$9.isEmpty ? null : f.$9,
    );

/// O livro de clube que tem este código.
ClubEdition? clubEditionByIsbn(Isbn13 isbn) => clubEditions.where((e) => e.has(isbn.value)).firstOrNull;

/// A ficha da edição de um clube, no formato das outras fontes.
BookMetadata clubMetadata(ClubEdition e, Isbn13 isbn) => BookMetadata.from(
      SearchRanking.clubs,
      isbn,
      title: e.title,
      authors: [?e.author],
      publisher: e.club,
      publishedYear: e.year,
      pageCount: e.pages,
      languageCode: 'pt',
      description: e.synopsis,
      coverUrls: [e.cover],
      originalLanguage: e.originalLanguage,
      translators: e.translators,
      edition: e.edition,
    );

/// [m] com o que se sabe da edição de clube que tem o código [isbn]. Num código do
/// próprio clube, a ficha dele manda; no de uma editora parceira, só completa.
BookMetadata? withClub(Isbn13 isbn, BookMetadata? m) {
  final e = clubEditionByIsbn(isbn);
  if (e == null) return m;
  final club = clubMetadata(e, isbn);
  if (m == null) return club;
  if (m.title case final t? when !titlesAgree(t, e.title)) return m;
  return [..._clubePrefixes, _tagPrefix].any(isbn.value.startsWith) ? club.filledFrom(m) : m.filledFrom(club);
}

/// O título sem artigos, acentos nem pontuação: igual para "Os Trabalhadores do Mar" e
/// "Trabalhadores do mar".
String titleKey(String title) => _words(title).where((w) => !_articles.contains(w)).join(' ');

/// Um dos [authors] é [other], ainda que escrito de outro jeito. Sem autor de um dos
/// lados, não há o que contradizer.
bool sameAuthor(List<String> authors, String? other) => _author(authors, other ?? '');

const _clubePrefixes = ['9786587036', '9786585968'], _tagPrefix = '9786588526';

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
    if (w.isEmpty) return false;
    if (w.contains(e.last) || e.contains(w.last)) return true;
    // "Dostoiévski", "Dostoyevsky".
    return w.last.length > 5 && e.last.length > 5 && w.last.substring(0, 4) == e.last.substring(0, 4);
  });
}
