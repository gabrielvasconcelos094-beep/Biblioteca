import 'dart:math' as math;

import '../core/countries.dart';
import '../core/languages.dart';
import '../core/text.dart';
import '../data/app_database.dart';
import 'classes.dart';
import 'possession.dart';
import 'reread.dart';
import 'snapshot.dart';
import 'vocabulary.dart';

/// Os dois acervos, cada um por si. Um livro que se tem no papel e na tela está nos
/// dois; os emprestados, os alugados e os que não se tem, em nenhum.
enum Holdings {
  print('Acervo físico'),
  digital('Acervo digital');

  final String label;
  const Holdings(this.label);

  bool has(BookRow b) => this == print ? hasPrint(b) : hasDigital(b);
  double? price(BookRow b) => this == print ? b.price : b.digitalPrice;
  DateTime? since(BookRow b) => this == print ? b.acquiredAt : b.digitalAt;
}

/// Lido até o fim alguma vez.
bool wasRead(Snapshot s, BookRow b) => s.readsOf(b.id).any((r) => r.status == 'done');

/// Uma parte do acervo e quanto dela já foi lido.
class ShelfSlice {
  final String key, name;
  final List<BookRow> books;
  final int read;
  const ShelfSlice(this.key, this.name, this.books, this.read);
  bool get done => read == books.length;
}

/// Por onde se pode olhar o acervo.
class ShelfAxis {
  final String key, name;
  final TagCategoryRow? dimension;
  const ShelfAxis._(this.key, this.name, [this.dimension]);
  ShelfAxis.dimension(TagCategoryRow d) : this._('d${d.id}', shortName(d), d);
  static const country = ShelfAxis._('country', 'País'), language = ShelfAxis._('language', 'Idioma'), author = ShelfAxis._('author', 'Autor');

  /// Na ordem em que interessam; a Área fica de fora, que ficção em quase tudo não
  /// diz nada.
  static List<ShelfAxis> all(Snapshot s) {
    const order = [kDimTheme, kDimForm, kDimMovement, kDimTradition, kDimStyle];
    int at(TagCategoryRow d) => switch (order.indexOf(d.code ?? '')) { -1 => order.length, final i => i };
    final dims = [for (final d in s.dimensions) if (d.code != kDimNature) d];
    final sorted = [...dims]..sort((a, b) => at(a) != at(b) ? at(a).compareTo(at(b)) : dims.indexOf(a).compareTo(dims.indexOf(b)));
    return [for (final d in sorted) ShelfAxis.dimension(d), country, language, author];
  }

  @override
  bool operator ==(Object other) => other is ShelfAxis && other.key == key;
  @override
  int get hashCode => key.hashCode;
}

/// [books] repartidos por [axis], do maior ao menor. Autor de um livro só não conta
/// uma história: entram os que têm dois ou mais.
List<ShelfSlice> shelfSlices(Snapshot s, List<BookRow> books, ShelfAxis axis) {
  final by = <String, (String, List<BookRow>)>{};
  void put(String key, String name, BookRow b) => (by[key] ??= (name, [])).$2.add(b);
  for (final b in books) {
    if (axis == ShelfAxis.country) {
      if (b.originCountry case final c?) put(c, countryName(c), b);
    } else if (axis == ShelfAxis.language) {
      if (b.languageCode case final l?) put(l, languageLabel(l), b);
    } else if (axis == ShelfAxis.author) {
      for (final a in s.authorsOf(b).toSet()) {
        put(a, a, b);
      }
    } else {
      for (final id in s.allClassesOf(b.id)) {
        final t = s.tag(id)!;
        if (s.rootOf(t)?.id == axis.dimension?.id) put('$id', t.name, b);
      }
    }
  }
  final least = axis == ShelfAxis.author ? 2 : 1;
  return [for (final e in by.entries) if (e.value.$2.length >= least) ShelfSlice(e.key, e.value.$1, e.value.$2, e.value.$2.where((b) => wasRead(s, b)).length)]
    ..sort((a, b) => a.books.length != b.books.length ? b.books.length.compareTo(a.books.length) : fold(a.name).compareTo(fold(b.name)));
}

/// O que já foi lido de ponta a ponta e o que nem foi aberto, nas classificações.
({List<ShelfSlice> done, List<ShelfSlice> closed}) shelfEnds(Snapshot s, List<BookRow> books, {int max = 6}) {
  final all = [for (final a in ShelfAxis.all(s)) if (a.dimension != null) ...shelfSlices(s, books, a)];
  bool opened(BookRow b) => !s.isWaiting(b);
  List<ShelfSlice> pick(bool Function(ShelfSlice) fits) {
    final l = [for (final x in all) if (fits(x)) x]..sort((a, b) => b.books.length.compareTo(a.books.length));
    final out = <ShelfSlice>[];
    for (final x in l) {
      // Duas que são os mesmos livros dizem a mesma coisa.
      final ids = {for (final b in x.books) b.id};
      if (out.any((o) => o.books.length == ids.length && o.books.every((b) => ids.contains(b.id)))) continue;
      out.add(x);
      if (out.length == max) break;
    }
    return out;
  }

  return (done: pick((x) => x.books.length >= 3 && x.done), closed: pick((x) => x.books.length >= 2 && !x.books.any(opened)));
}

/// Um livro do acervo por ler, e o livro de que a pessoa gostou e com que ele se
/// parece.
class ShelfMatch {
  final BookRow book, like;

  /// O que os dois têm em comum, do mais raro na biblioteca ao mais comum.
  final List<TagRow> shared;
  const ShelfMatch(this.book, this.like, this.shared);
}

/// Dos que esperam na estante, os que mais se parecem com o que a pessoa avaliou
/// com quatro estrelas ou mais ou quer reler. Um autor por vez.
List<ShelfMatch> shelfMatches(Snapshot s, List<BookRow> owned, {int max = 3}) {
  final classified = [for (final b in s.books) if (s.classesOf(b.id).isNotEmpty) b];
  final n = classCounts(s, classified);
  double rare(int id) => math.log((classified.length + 1) / n[id]!);
  Set<int> says(BookRow b) => mostSpecific(s, {
        for (final id in s.allClassesOf(b.id))
          if (s.rootOf(s.tag(id)!)?.code != kDimNature) id,
      });
  final loved = [for (final b in classified) if (wasRead(s, b) && ((b.rating ?? 0) >= 4 || rereadOf(s, b) == Reread.again)) (b, says(b))];
  final out = <(double, ShelfMatch)>[];
  for (final b in owned) {
    if (!s.isWaiting(b) || wasRead(s, b)) continue;
    final mine = says(b);
    (double, ShelfMatch)? best;
    for (final (x, theirs) in loved) {
      final both = mine.intersection(theirs);
      // Uma coisa só em comum é coincidência.
      if (both.length < 2) continue;
      final w = both.fold(0.0, (a, id) => a + rare(id)) * (.6 + (x.rating ?? 4) / 10);
      if (best == null || w > best.$1) {
        final l = both.toList()..sort((p, q) => rare(p) != rare(q) ? rare(q).compareTo(rare(p)) : s.tag(p)!.name.compareTo(s.tag(q)!.name));
        best = (w, ShelfMatch(b, x, [for (final id in l) s.tag(id)!]));
      }
    }
    if (best != null) out.add(best);
  }
  out.sort((a, b) => a.$1 != b.$1 ? b.$1.compareTo(a.$1) : fold(a.$2.book.title).compareTo(fold(b.$2.book.title)));
  final authors = <String>{};
  return [
    for (final (_, m) in out)
      if (switch (s.authorsOf(m.book).firstOrNull) { null => true, final a => authors.add(a) }) m,
  ].take(max).toList();
}
