import 'dart:math' as math;

import '../core/countries.dart';
import '../core/languages.dart';
import '../core/text.dart';
import '../data/app_database.dart';
import 'origins.dart';
import 'ratings.dart';
import 'reread.dart';
import 'snapshot.dart';
import 'vocabulary.dart';

/// O que as classificações contam sobre um conjunto de livros. Em todas as contas,
/// quem tem Soneto tem Poesia: valem as marcadas e as mais amplas de que fazem
/// parte.

/// Nome curto de uma dimensão, para chips. Se a pessoa trocou o nome, vale o dela.
String shortName(TagCategoryRow c) {
  final d = seedDimension(c.code);
  return d != null && d.name == c.name ? d.short : c.name;
}

bool isPending(BookRow b) => b.metadataStatus == MetadataStatus.pending.name;

/// Sem nenhuma classificação: os lidos primeiro, os do mesmo autor juntos. Livro
/// de que só se conhece o ISBN espera ter título.
List<BookRow> withoutClasses(Snapshot s) => inShelfOrder(s, [for (final b in s.books) if (!isPending(b) && s.classesOf(b.id).isEmpty) b]);

List<BookRow> inShelfOrder(Snapshot s, List<BookRow> books) {
  int rank(BookRow b) => switch (s.statusOf(b)) { BookStatus.done => 0, BookStatus.reading || BookStatus.paused => 1, BookStatus.wishlist => 3, _ => 2 };
  final l = [for (final b in books) (rank(b), fold(s.authorsOf(b).join(', ')), fold(b.title), b)]
    ..sort((a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2 != b.$2 ? a.$2.compareTo(b.$2) : a.$3.compareTo(b.$3));
  return [for (final e in l) e.$4];
}

/// Uma classificação e os livros que a têm.
class TagCount {
  final TagRow tag;
  final List<BookRow> books;
  const TagCount(this.tag, this.books);
}

class ClassPicture {
  final Snapshot s;

  /// Todos os do conjunto e, deles, os que têm alguma classificação.
  final List<BookRow> books, classified;

  /// Por dimensão, da mais presente à menos.
  final Map<int, List<TagCount>> by;

  /// Quantos livros têm alguma da dimensão: é sobre eles que valem as
  /// porcentagens, e não sobre quem ainda não foi classificado.
  final Map<int, int> covered;
  const ClassPicture._(this.s, this.books, this.classified, this.by, this.covered);

  List<TagCount> of(TagCategoryRow d) => by[d.id] ?? const [];
  Iterable<TagCount> get all => by.values.expand((l) => l);
  TagCount? withCode(String code) => all.where((t) => t.tag.code == code).firstOrNull;
}

ClassPicture classPicture(Snapshot s, Iterable<BookRow> books) {
  final list = books.toList(), tagged = <BookRow>[];
  final by = <int, List<BookRow>>{}, covered = <int, int>{};
  for (final b in list) {
    final ids = s.allClassesOf(b.id);
    if (ids.isEmpty) continue;
    tagged.add(b);
    for (final id in ids) {
      (by[id] ??= []).add(b);
    }
    for (final d in {for (final id in ids) ?s.rootOf(s.tag(id)!)?.id}) {
      covered[d] = (covered[d] ?? 0) + 1;
    }
  }
  final out = <int, List<TagCount>>{};
  for (final e in by.entries) {
    final t = s.tag(e.key)!, d = s.rootOf(t);
    if (d != null) (out[d.id] ??= []).add(TagCount(t, e.value));
  }
  for (final l in out.values) {
    l.sort((a, b) => a.books.length != b.books.length ? b.books.length.compareTo(a.books.length) : fold(a.tag.name).compareTo(fold(b.tag.name)));
  }
  return ClassPicture._(s, list, tagged, out, covered);
}

/// O conjunto em uma ou duas frases; nulo enquanto há pouco a dizer.
String? portrait(ClassPicture p) {
  if (p.classified.length < 3) return null;
  final fic = p.withCode(kFiction)?.books.length ?? 0, non = p.withCode(kNonFiction)?.books.length ?? 0;
  final out = <String>[];
  if (fic + non > 0) {
    final most = math.max(fic, non), share = (most * 100 / (fic + non)).round();
    out.add(fic == non
        ? 'Ficção e não-ficção dividem a estante ao meio.'
        : '${fic > non ? 'A ficção' : 'A não-ficção'} é ${share == 100 ? 'tudo o que há aqui' : '$share% do que há aqui'}.');
  }
  // Só o que se repete e se destaca: empate não é preferência.
  final best = <String>[];
  for (final (code, word) in const [(kDimForm, 'o gênero'), (kDimMovement, 'o movimento'), (kDimTheme, 'o tema')]) {
    final d = p.s.dimensions.where((d) => d.code == code).firstOrNull;
    final l = d == null ? const <TagCount>[] : p.of(d);
    if (l.isEmpty || l.first.books.length < 2) continue;
    final tied = [for (final t in l) if (t.books.length == l.first.books.length) t];
    if (tied.length > 2) continue;
    best.add('${tied.length == 1 ? word : '${word.replaceFirst('o ', 'os ')}s'} ${joinWords([for (final t in tied) t.tag.name])} (${l.first.books.length})');
  }
  if (best.isNotEmpty) out.add('Aparecem mais ${joinWords(best)}.');
  return out.isEmpty ? null : out.join(' ');
}

/// Duas que aparecem nos mesmos livros mais do que o acaso explicaria.
class TagPair {
  final TagRow a, b;
  final List<BookRow> books;

  /// Quantas vezes mais do que se nada as ligasse.
  final double lift;
  const TagPair(this.a, this.b, this.books, this.lift);
  double get weight => books.length * math.log(lift);
}

/// Uma faz parte da outra? Então andam juntas por definição, e não por gosto.
bool related(Snapshot s, TagRow a, TagRow b) => s.withBroader(a.id).contains(b.id) || s.withBroader(b.id).contains(a.id);

double _lift(int both, int a, int b, int all) => both * all / (a * b);

/// Os pares mais fortes. Não entram Natureza e área (ficção combina com tudo) nem
/// duas da mesma dimensão, a não ser temas.
List<TagPair> strongPairs(ClassPicture p, {int max = 8}) {
  final s = p.s, n = p.classified.length;
  final least = n >= 40 ? 3 : 2;
  final l = [
    for (final t in p.all)
      if (t.books.length >= least && t.books.length <= n * .8 && s.rootOf(t.tag)?.code != kDimNature) t,
  ];
  final out = <TagPair>[];
  for (var i = 0; i < l.length; i++) {
    final ids = {for (final b in l[i].books) b.id};
    final d = s.rootOf(l[i].tag)!;
    for (var j = i + 1; j < l.length; j++) {
      final e = s.rootOf(l[j].tag)!;
      if ((d.id == e.id && d.code != kDimTheme) || related(s, l[i].tag, l[j].tag)) continue;
      final both = [for (final b in l[j].books) if (ids.contains(b.id)) b];
      if (both.length < least) continue;
      final lift = _lift(both.length, l[i].books.length, l[j].books.length, n);
      if (lift > 1.15) out.add(TagPair(l[i].tag, l[j].tag, both, lift));
    }
  }
  out.sort((a, b) {
    final c = b.weight.compareTo(a.weight);
    return c != 0 ? c : (a.a.name + a.b.name).compareTo(b.a.name + b.b.name);
  });
  // Cada uma aparece no máximo duas vezes: variedade diz mais que insistência.
  final seen = <int, int>{}, chosen = <TagPair>[];
  for (final x in out) {
    if ((seen[x.a.id] ?? 0) >= 2 || (seen[x.b.id] ?? 0) >= 2) continue;
    // Literatura brasileira com Memória já diz latino-americana com Memória.
    bool near(TagRow a, TagRow b) => related(s, a, b);
    if (chosen.any((y) => (near(x.a, y.a) && near(x.b, y.b)) || (near(x.a, y.b) && near(x.b, y.a)))) continue;
    seen[x.a.id] = (seen[x.a.id] ?? 0) + 1;
    seen[x.b.id] = (seen[x.b.id] ?? 0) + 1;
    chosen.add(x);
    if (chosen.length == max) break;
  }
  return chosen;
}

/// As que mais aparecem nos livros de [tag], fora ela e as que a contêm.
List<TagCount> companions(ClassPicture ofTag, TagRow tag, {int max = 10}) {
  final s = ofTag.s;
  // A mais ampla só entra se reúne mais livros que a parte dela.
  bool said(TagCount t) => ofTag.all.any((u) => u.tag.id != t.tag.id && u.books.length == t.books.length && s.withBroader(u.tag.id).contains(t.tag.id));
  final l = [for (final t in ofTag.all) if (!related(s, t.tag, tag) && s.rootOf(t.tag)?.code != kDimNature && !said(t)) t]
    ..sort((a, b) => a.books.length != b.books.length ? b.books.length.compareTo(a.books.length) : a.tag.name.compareTo(b.tag.name));
  return l.take(max).toList();
}

/// Uma média com poucas notas pesa menos na ordem, mas o número mostrado é o dela.
class RatedTag {
  final TagCount count;
  final List<BookRow> rated;
  const RatedTag(this.count, this.rated);
  double get mean => meanRating(rated)!;
  double steady(double overall) => (mean * rated.length + overall * 3) / (rated.length + 3);
}

/// Só com três notas ou mais: com menos, uma nota sozinha decide.
List<RatedTag> ratedTags(ClassPicture p, TagCategoryRow d) {
  final overall = meanRating(p.classified);
  if (overall == null) return const [];
  return [
    for (final t in p.of(d))
      if ([for (final b in t.books) if (b.rating != null) b] case final r when r.length >= RatingGroup.enough) RatedTag(t, r),
  ]..sort((a, b) {
      final c = b.steady(overall).compareTo(a.steady(overall));
      return c != 0 ? c : a.count.tag.name.compareTo(b.count.tag.name);
    });
}

/// Nos livros que a pessoa quer reler: a classificação, quantos dela quer reler e
/// quantos há. Só o que se repete e pesa mais ali do que no conjunto.
List<({TagCount count, List<BookRow> again})> rereadTags(ClassPicture p, {int max = 6}) {
  final want = {for (final b in p.classified) if (rereadOf(p.s, b) == Reread.again) b.id};
  if (want.length < 2) return const [];
  final share = want.length / p.classified.length;
  final out = [
    for (final t in p.all)
      if (p.s.rootOf(t.tag)?.code != kDimNature)
        if ([for (final b in t.books) if (want.contains(b.id)) b] case final again when again.length >= 2 && again.length / t.books.length > share)
          (count: t, again: again),
  ]..sort((a, b) {
      double w(({TagCount count, List<BookRow> again}) x) => x.again.length * math.log(x.again.length / x.count.books.length / share);
      final c = w(b).compareTo(w(a));
      return c != 0 ? c : a.count.tag.name.compareTo(b.count.tag.name);
    });
  return out.take(max).toList();
}

/// Um lado de um cruzamento: uma dimensão, ou um dado da ficha do livro.
class CrossAxis {
  final String key, name;
  final TagCategoryRow? dimension;
  const CrossAxis._(this.key, this.name, [this.dimension]);
  CrossAxis.dimension(TagCategoryRow d) : this._('d${d.id}', shortName(d), d);
  static const country = CrossAxis._('country', 'País'),
      century = CrossAxis._('century', 'Século'),
      language = CrossAxis._('language', 'Idioma'),
      author = CrossAxis._('author', 'Autor'),
      readYear = CrossAxis._('readYear', 'Ano de leitura');
  static const facts = [country, century, language, author, readYear];

  /// Tem ordem própria, no tempo.
  bool get timed => key == 'century' || key == 'readYear';

  /// Onde o livro entra: chave e nome.
  Iterable<(String, String)> of(Snapshot s, BookRow b) => switch (key) {
        'country' => [if (b.originCountry case final c?) (c, countryName(c))],
        'century' => [if (b.originalYear case final y?) ('${centuryOf(y)}', centuryLabel(centuryOf(y)).replaceFirst('Século ', ''))],
        // O idioma em que a obra foi escrita diz mais do que o da tradução.
        'language' => [if (b.originalLanguage ?? b.languageCode case final l?) (l, languageLabel(l))],
        'author' => [for (final a in s.authorsOf(b)) (a, a)],
        'readYear' => {
            for (final r in s.readsOf(b.id))
              if (r.status == 'done' && r.finishedAt != null) ('${r.finishedAt!.year}', '${r.finishedAt!.year}'),
          },
        _ => [
            for (final id in s.allClassesOf(b.id))
              if (s.tag(id) case final t? when s.rootOf(t)?.id == dimension?.id) ('$id', t.name),
          ],
      };

  @override
  bool operator ==(Object other) => other is CrossAxis && other.key == key;
  @override
  int get hashCode => key.hashCode;
}

class CrossTable {
  /// Chave, nome e quantos livros ao todo.
  final List<(String, String, int)> rows, cols;
  final Map<(String, String), List<BookRow>> _cells;
  const CrossTable._(this.rows, this.cols, this._cells);
  List<BookRow> at(int r, int c) => _cells[(rows[r].$1, cols[c].$1)] ?? const [];
  int get most => _cells.values.fold(0, (a, l) => math.max(a, l.length));
  bool get isEmpty => rows.isEmpty || cols.isEmpty;

  /// O encontro que mais foge do esperado, se há algum com três livros ou mais.
  ({int row, int col})? standout(int all) {
    ({int row, int col})? best;
    var top = 0.0;
    for (var r = 0; r < rows.length; r++) {
      for (var c = 0; c < cols.length; c++) {
        final n = at(r, c).length;
        if (n < 3) continue;
        final lift = _lift(n, rows[r].$3, cols[c].$3, all);
        final w = lift <= 1.3 ? 0.0 : n * math.log(lift);
        if (w > top) (top, best) = (w, (row: r, col: c));
      }
    }
    return best;
  }
}

/// Quantos livros em cada encontro de [row] com [col]. Entram as linhas e as
/// colunas mais cheias; as do tempo, em ordem.
CrossTable crossTable(Snapshot s, Iterable<BookRow> books, CrossAxis row, CrossAxis col, {int maxRows = 8, int maxCols = 10}) {
  final cells = <(String, String), List<BookRow>>{};
  final r = <String, (String, int)>{}, c = <String, (String, int)>{};
  for (final b in books) {
    final x = row.of(s, b).toList(), y = col.of(s, b).toList();
    if (x.isEmpty || y.isEmpty) continue;
    for (final (k, n) in x) {
      r[k] = (n, (r[k]?.$2 ?? 0) + 1);
    }
    for (final (k, n) in y) {
      c[k] = (n, (c[k]?.$2 ?? 0) + 1);
    }
    for (final (i, _) in x) {
      for (final (j, _) in y) {
        if (i != j) (cells[(i, j)] ??= []).add(b);
      }
    }
  }
  List<(String, String, int)> pick(Map<String, (String, int)> m, int max, bool timed) {
    final l = [for (final e in m.entries) (e.key, e.value.$1, e.value.$2)]
      ..sort((a, b) => a.$3 != b.$3 ? b.$3.compareTo(a.$3) : fold(a.$2).compareTo(fold(b.$2)));
    final top = l.take(max).toList();
    if (timed) top.sort((a, b) => int.parse(a.$1).compareTo(int.parse(b.$1)));
    return top;
  }

  return CrossTable._(pick(r, maxRows, row.timed), pick(c, maxCols, col.timed), cells);
}

/// O que propor para um livro, para um toque só: a tradição do país da ficha e o
/// que se repete nos outros livros do mesmo autor. São ideias, nunca gravadas
/// sozinhas.
({List<TagRow> country, List<TagRow> author, String? who}) classIdeas(Snapshot s, BookRow b) {
  final has = s.allClassesOf(b.id);
  final codes = kTraditionOf[b.originCountry] ?? const <String>{};
  final country = [for (final t in s.classes) if (codes.contains(t.code) && !has.contains(t.id)) t];
  for (final a in s.authorsOf(b)) {
    final others = [for (final x in s.books) if (x.id != b.id && s.authorsOf(x).contains(a)) s.classesOf(x.id)].where((l) => l.isNotEmpty).toList();
    if (others.isEmpty) continue;
    final n = <int, int>{};
    for (final l in others) {
      for (final t in l) {
        n[t.id] = (n[t.id] ?? 0) + 1;
      }
    }
    // Na maioria dos livros; com um só, tudo o que ele tem serve de ideia.
    final l = [for (final t in s.classes) if ((n[t.id] ?? 0) * 2 > others.length && !has.contains(t.id) && !country.contains(t)) t]
      ..sort((x, y) => n[y.id]!.compareTo(n[x.id]!));
    return (country: country, author: l.take(12).toList(), who: a);
  }
  return (country: country, author: const [], who: null);
}

/// As que não fazem parte de outra do conjunto: com Soneto, Poesia já está dita.
Set<int> mostSpecific(Snapshot s, Set<int> ids) => {
      for (final id in ids)
        if (!ids.any((o) => o != id && s.withBroader(o).contains(id))) id,
    };

/// Uma tag com este nome, sem contar acento, maiúscula nem "#", também entre as
/// desativadas.
TagRow? tagNamed(Snapshot s, String name) {
  final f = fold(name.trim().replaceFirst(RegExp('^#+'), '').trim());
  return f.isEmpty ? null : s.allTags.where((t) => fold(t.name) == f).firstOrNull;
}

/// Os livros que têm todas as de [ids].
List<BookRow> withAll(Snapshot s, Iterable<BookRow> books, Set<int> ids) =>
    [for (final b in books) if (ids.every((id) => s.bookIdsWithTag(id).contains(b.id))) b];

/// Em quantos destes livros está cada uma.
Map<int, int> classCounts(Snapshot s, Iterable<BookRow> books) {
  final n = <int, int>{};
  for (final b in books) {
    for (final id in s.allClassesOf(b.id)) {
      n[id] = (n[id] ?? 0) + 1;
    }
  }
  return n;
}
