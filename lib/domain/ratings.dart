import '../core/countries.dart';
import '../core/languages.dart';
import '../data/app_database.dart';
import 'origins.dart';
import 'snapshot.dart';

/// Avaliações por grupo. Livro sem nota nunca é zero: fica fora da média e é
/// contado à parte.

double? meanRating(Iterable<BookRow> books) {
  final r = [for (final b in books) ?b.rating];
  return r.isEmpty ? null : r.reduce((a, b) => a + b) / r.length;
}

enum RatingBy {
  country('País'),
  continent('Continente'),
  era('Época'),
  language('Idioma'),
  author('Autor');

  final String label;
  const RatingBy(this.label);

  /// Os grupos deste livro: chave e nome.
  Iterable<(String, String)> of(Snapshot s, BookRow b) => switch (this) {
        country => [if (b.originCountry case final c?) (c, countryName(c))],
        continent => [if (continentOf(b.originCountry) case final c?) (c, c)],
        era => [if (b.originalYear case final y?) ('${centuryOf(y)}', centuryLabel(centuryOf(y)))],
        language => [if (b.languageCode case final l?) (l, languageLabel(l))],
        author => [for (final a in s.authorsOf(b)) (a, a)],
      };
}

class RatingGroup {
  final String key, name;

  /// Todos os livros do grupo e, deles, os que têm nota.
  final List<BookRow> books = [], rated = [];
  RatingGroup(this.key, this.name);
  double get mean => meanRating(rated)!;

  /// Com menos do que isto, uma nota só muda tudo: mostra-se, mas à parte.
  static const enough = 3;
  bool get solid => rated.length >= enough;
}

/// Os grupos com alguma nota, da maior média à menor; em empate, o que tem mais
/// livros avaliados.
List<RatingGroup> ratingGroups(Snapshot s, Iterable<BookRow> books, RatingBy by) {
  final all = <String, RatingGroup>{};
  for (final b in books) {
    for (final (key, name) in by.of(s, b)) {
      final g = all[key] ??= RatingGroup(key, name);
      g.books.add(b);
      if (b.rating != null) g.rated.add(b);
    }
  }
  return [for (final g in all.values) if (g.rated.isNotEmpty) g]
    ..sort((a, b) {
      final m = b.mean.compareTo(a.mean);
      if (m != 0) return m;
      return a.rated.length != b.rated.length ? b.rated.length.compareTo(a.rated.length) : a.name.compareTo(b.name);
    });
}

/// Os de maior e os de menor nota. Sem diferença entre as notas, não há "menos
/// bem avaliado".
({List<BookRow> best, List<BookRow> worst}) ratingEnds(Iterable<BookRow> books) {
  final rated = [for (final b in books) if (b.rating != null) b];
  if (rated.isEmpty) return (best: const [], worst: const []);
  final top = rated.map((b) => b.rating!).reduce((a, b) => a > b ? a : b);
  final low = rated.map((b) => b.rating!).reduce((a, b) => a < b ? a : b);
  return (
    best: [for (final b in rated) if (b.rating == top) b],
    worst: [if (low < top) for (final b in rated) if (b.rating == low) b],
  );
}
