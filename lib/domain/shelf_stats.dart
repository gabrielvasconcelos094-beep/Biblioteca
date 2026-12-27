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

/// O acervo inteiro e os dois de que ele é feito. Um livro que se tem no papel e na tela
/// está nos dois, e conta uma vez só no inteiro; os emprestados, os alugados e os que não
/// se tem, em nenhum.
enum Holdings {
  all('Acervo inteiro', 'Todos'),
  print('Acervo físico', 'Físico'),
  digital('Acervo digital', 'Digital');

  final String label, short;
  const Holdings(this.label, this.short);

  bool has(BookRow b) => switch (this) { all => isOwned(b), print => hasPrint(b), digital => hasDigital(b) };

  /// As compras deste acervo: o preço e o dia em que entrou. O livro comprado no papel
  /// e na tela são duas.
  Iterable<(double, DateTime?)> buys(BookRow b) sync* {
    if (this != digital && hasPrint(b) && (b.price ?? 0) > 0) yield (b.price!, b.acquiredAt);
    if (this != print && hasDigital(b) && (b.digitalPrice ?? 0) > 0) yield (b.digitalPrice!, b.digitalAt);
  }

  /// Quando o livro entrou neste acervo, se a pessoa disse: nos dois, o primeiro dia.
  DateTime? since(BookRow b) {
    final paper = this != digital && hasPrint(b) ? b.acquiredAt : null, screen = this != print && hasDigital(b) ? b.digitalAt : null;
    return paper == null || (screen != null && screen.isBefore(paper)) ? screen : paper;
  }
}

/// Em que pé está cada livro do acervo. O já lido é lido, também se está sendo relido.
enum ShelfState {
  read('Lidos'),
  reading('Lendo'),
  paused('Pausados'),
  gaveUp('Abandonados'),
  waiting('Por ler');

  final String label;
  const ShelfState(this.label);

  /// "lidos", "abandonado": o rótulo ao lado de um número.
  String counted(int n) => switch (this) {
        read || paused || gaveUp when n == 1 => label.substring(0, label.length - 1).toLowerCase(),
        _ => label.toLowerCase(),
      };

  static ShelfState of(Snapshot s, BookRow b) => s.wasRead(b)
      ? read
      : switch (s.statusOf(b)) {
          BookStatus.reading => reading,
          BookStatus.paused => paused,
          BookStatus.gaveUp => gaveUp,
          _ => waiting,
        };
}

/// Os livros por tamanho, dos finos aos grossos; só os que têm número de páginas.
List<ShelfSlice> shelfSizes(Snapshot s, List<BookRow> books) {
  const steps = [(150, 'Até 150 páginas'), (300, 'De 151 a 300'), (500, 'De 301 a 500'), (800, 'De 501 a 800'), (1 << 30, 'Mais de 800')];
  final by = {for (final (top, _) in steps) top: <BookRow>[]};
  for (final b in books) {
    if (b.pageCount case final n? when n > 0) by[steps.firstWhere((x) => n <= x.$1).$1]!.add(b);
  }
  return [for (final (top, name) in steps) if (by[top]!.isNotEmpty) ShelfSlice('$top', name, by[top]!, by[top]!.where(s.wasRead).length)];
}

/// Quantos livros entraram em cada ano, sem pular os vazios do meio, e quantos deles já
/// foram lidos. Só conta o que tem data de chegada.
List<({int year, int came, int read})> shelfArrivals(Snapshot s, List<BookRow> books, Holdings kind) {
  final by = <int, List<BookRow>>{};
  for (final b in books) {
    if (kind.since(b) case final d? when d.year > 1900) (by[d.year] ??= []).add(b);
  }
  if (by.isEmpty) return const [];
  final years = by.keys.toList()..sort();
  return [
    for (var y = years.first; y <= years.last; y++) (year: y, came: by[y]?.length ?? 0, read: by[y]?.where(s.wasRead).length ?? 0),
  ];
}

enum ShelfRecordKind { longest, shortest, oldest, waiting, reread }

/// Os livros que se destacam no acervo; um empate não destaca ninguém no tamanho.
List<(ShelfRecordKind, BookRow)> shelfRecords(Snapshot s, List<BookRow> books, Holdings kind) {
  BookRow? most(num? Function(BookRow) of, {bool alone = false}) {
    BookRow? best;
    num? top;
    var ties = 0;
    for (final b in books) {
      final v = of(b);
      if (v == null || (top != null && v < top)) continue;
      ties = v == top ? ties + 1 : 0;
      if (top == null || v > top) (best, top) = (b, v);
    }
    return alone && ties > 0 ? null : best;
  }

  int times(BookRow b) => s.readsOf(b.id).where((r) => r.status == 'done').length;
  final sized = books.where((b) => (b.pageCount ?? 0) > 0).length > 1;
  return [
    if (sized)
      for (final (k, of) in <(ShelfRecordKind, num? Function(BookRow))>[
        (ShelfRecordKind.longest, (b) => (b.pageCount ?? 0) > 0 ? b.pageCount : null),
        (ShelfRecordKind.shortest, (b) => (b.pageCount ?? 0) > 0 ? -b.pageCount! : null),
      ])
        if (most(of, alone: true) case final b?) (k, b),
    if (books.where((b) => b.originalYear != null).length > 1)
      if (most((b) => b.originalYear == null ? null : -b.originalYear!) case final b?) (ShelfRecordKind.oldest, b),
    if (most((b) => s.isWaiting(b) && !s.wasRead(b) && kind.since(b) != null ? -kind.since(b)!.millisecondsSinceEpoch : null) case final b?)
      (ShelfRecordKind.waiting, b),
    if (most((b) => times(b) > 1 ? times(b) : null) case final b?) (ShelfRecordKind.reread, b),
  ];
}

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
  return [for (final e in by.entries) if (e.value.$2.length >= least) ShelfSlice(e.key, e.value.$1, e.value.$2, e.value.$2.where((b) => s.wasRead(b)).length)]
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

/// O que faz de duas edições o mesmo livro: o título principal (o subtítulo muda de uma
/// para a outra) e alguém em comum na autoria. Duas fichas são da mesma obra quando
/// dividem uma destas chaves.
Set<String> workKeys(Snapshot s, BookRow b) {
  final title = sortTitle(b.title.split(RegExp(r'[:(]| [-–—] ')).first.trim(), b.languageCode);
  return {for (final a in s.authorsOf(b)) '$title|${fold(a)}'};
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
  final loved = [for (final b in classified) if (s.wasRead(b) && ((b.rating ?? 0) >= 4 || rereadOf(s, b) == Reread.again)) (b, says(b))];
  final out = <(double, ShelfMatch)>[];
  final read = {for (final b in s.books) if (s.wasRead(b)) ...workKeys(s, b)};
  for (final b in owned) {
    // Quem leu outra edição não está esperando por este: ele só se pareceria consigo.
    if (!s.isWaiting(b) || s.wasRead(b) || workKeys(s, b).any(read.contains)) continue;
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
