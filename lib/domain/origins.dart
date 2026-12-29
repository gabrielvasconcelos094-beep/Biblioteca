import '../core/countries.dart';
import '../core/text.dart';
import '../data/app_database.dart';
import 'insights.dart';
import 'snapshot.dart';
import 'stats.dart';

/// De onde e de quando vêm os livros: o país em que cada obra foi escrita e o
/// ano. Tudo preenchido à mão ([Books.originCountry], [Books.originalYear]);
/// livro sem a informação é contado à parte, nunca adivinhado.

/// "1899", "800 a.C.".
String originalYearText(int y) => y < 0 ? '${-y} a.C.' : '$y';

/// Século de um ano: 1899 → 19, 1900 → 19, 1901 → 20; 800 a.C. → -8.
int centuryOf(int y) => y > 0 ? (y - 1) ~/ 100 + 1 : -((-y - 1) ~/ 100 + 1);

const _romans = [(10, 'X'), (9, 'IX'), (5, 'V'), (4, 'IV'), (1, 'I')];
String _roman(int n) {
  final b = StringBuffer();
  var left = n;
  for (final (v, s) in _romans) {
    while (left >= v) {
      b.write(s);
      left -= v;
    }
  }
  return b.toString();
}

/// "Século XIX", "Século VIII a.C.".
String centuryLabel(int c) => 'Século ${_roman(c.abs())}${c < 0 ? ' a.C.' : ''}';

/// O país mais comum entre os outros livros destes autores: só uma sugestão, que
/// a pessoa aceita com um toque. [except] tira o próprio livro da conta.
({String country, String author})? countryLike(Snapshot s, Iterable<String> authors, {int? except}) {
  for (final a in authors) {
    final n = <String, int>{};
    for (final b in s.books) {
      final c = b.originCountry;
      if (c == null || b.id == except || !s.authorsOf(b).contains(a)) continue;
      n[c] = (n[c] ?? 0) + 1;
    }
    if (n.isEmpty) continue;
    final top = n.keys.toList()..sort((x, y) => n[y] != n[x] ? n[y]!.compareTo(n[x]!) : x.compareTo(y));
    return (country: top.first, author: a);
  }
  return null;
}

/// O país dos autores de um livro, quando não há dúvida: os outros livros do
/// primeiro que já tem algum ([known], de [Snapshot.authorCountry]) são todos do
/// mesmo. Quem tem livros de dois países fica para a pessoa decidir.
String? sureCountry(Map<String, Set<String>> known, Iterable<String> authors) {
  for (final a in authors) {
    if (known[a] case final c?) return c.length == 1 ? c.single : null;
  }
  return null;
}

/// Os livros a que falta o país ou o ano da obra. Os lidos primeiro (são os que
/// entram nas contas); dentro de cada grupo, os do mesmo autor ficam juntos. Livro
/// de que só se conhece o ISBN espera ter título.
List<BookRow> withoutOrigin(Snapshot s) {
  int rank(BookRow b) => switch (s.statusOf(b)) { BookStatus.done => 0, BookStatus.reading || BookStatus.paused => 1, BookStatus.wishlist => 3, _ => 2 };
  final l = [
    for (final b in s.books)
      if ((b.originCountry == null || b.originalYear == null) && b.metadataStatus != MetadataStatus.pending.name) (rank(b), fold(s.authorsOf(b).join(', ')), fold(b.title), b),
  ]..sort((a, b) {
      if (a.$1 != b.$1) return a.$1.compareTo(b.$1);
      return a.$2 != b.$2 ? a.$2.compareTo(b.$2) : a.$3.compareTo(b.$3);
    });
  return [for (final e in l) e.$4];
}

/// Um país e os livros lidos dele.
class CountryStat {
  final String code;
  final List<BookRow> books;
  const CountryStat(this.code, this.books);
  String get name => countryName(code);
}

/// Um continente: os livros e de quantos países eles vêm.
class ContinentStat {
  final String name;
  final List<BookRow> books;
  final int countries;
  const ContinentStat(this.name, this.books, this.countries);
}

class Origins {
  /// Do país mais lido ao menos.
  final List<CountryStat> countries;

  /// Livros com o ano da obra, do mais antigo ao mais novo.
  final List<BookRow> dated;

  /// Livros lidos no período, cada um uma vez.
  final List<BookRow> all;
  const Origins(this.countries, this.dated, this.all);

  int get withCountry => countries.fold(0, (a, c) => a + c.books.length);
  int get withoutCountry => all.length - withCountry;
  int get withoutYear => all.length - dated.length;

  /// Do continente mais lido ao menos.
  List<ContinentStat> get continents {
    final by = <String, List<CountryStat>>{};
    for (final c in countries) {
      if (continentOf(c.code) case final n?) (by[n] ??= []).add(c);
    }
    return [for (final e in by.entries) ContinentStat(e.key, [for (final c in e.value) ...c.books], e.value.length)]
      ..sort((a, b) => a.books.length != b.books.length ? b.books.length.compareTo(a.books.length) : a.name.compareTo(b.name));
  }

  CountryStat? country(String code) => countries.where((c) => c.code == code).firstOrNull;
}

/// Origens dos livros lidos no período (releitura não conta duas vezes).
Origins originsOf(Snapshot s, DateRange r) => originsOfBooks([...finishedBooks(s, r).values]);

/// Os países de [books] de que nada tinha sido lido até o ano [year]: os que a meta dele
/// abre. Leitura sem data conhecida também conta como de antes.
Set<String> newCountries(Snapshot s, Iterable<BookRow> books, int year) {
  final first = DateTime(year);
  final known = {
    for (final r in s.reads)
      if (r.status == 'done' && (r.finishedAt == null || r.finishedAt!.isBefore(first))) ?s.book(r.bookId)?.originCountry,
  };
  // Sem nada lido antes, tudo seria novo, e a cor não diria nada.
  if (known.isEmpty) return {};
  return {for (final b in books) ?b.originCountry}.difference(known);
}

Origins originsOfBooks(List<BookRow> books) {
  final by = <String, List<BookRow>>{};
  for (final b in books) {
    if (b.originCountry case final c?) (by[c] ??= []).add(b);
  }
  final countries = [for (final e in by.entries) CountryStat(e.key, e.value)]
    ..sort((a, b) => a.books.length != b.books.length ? b.books.length.compareTo(a.books.length) : a.name.compareTo(b.name));
  final dated = [for (final b in books) if (b.originalYear != null) b]
    ..sort((a, b) => a.originalYear != b.originalYear ? a.originalYear!.compareTo(b.originalYear!) : a.title.compareTo(b.title));
  return Origins(countries, dated, books);
}

/// Um trecho da linha do tempo: um século ou, no século XIX em diante, uma
/// década, onde os livros costumam se acumular.
class Era {
  /// Primeiro e último ano, inclusive.
  final int from, to;
  final List<BookRow> books;
  const Era(this.from, this.to, this.books);

  bool get decade => to - from == 9;
  String get label => decade ? 'Anos $from' : centuryLabel(centuryOf(from));

  /// Para o eixo: "1890", "XVI", "VIII a.C.".
  String get short => decade ? '$from' : centuryLabel(centuryOf(from)).substring(7);
}

/// Os trechos com livros, em ordem. Décadas a partir de 1800; antes, séculos.
List<Era> eras(List<BookRow> dated) {
  final out = <Era>[];
  for (final b in dated) {
    final y = b.originalYear!;
    final int from, to;
    if (y >= 1800) {
      from = y ~/ 10 * 10;
      to = from + 9;
    } else {
      final c = centuryOf(y);
      from = c > 0 ? (c - 1) * 100 + 1 : c * 100;
      to = c > 0 ? c * 100 : (c + 1) * 100 - 1;
    }
    if (out.isNotEmpty && out.last.from == from) {
      out.last.books.add(b);
    } else {
      out.add(Era(from, to, [b]));
    }
  }
  return out;
}

/// O trecho com mais livros; no empate, o mais antigo.
Era? busiestEra(List<Era> l) => l.isEmpty ? null : l.reduce((a, b) => b.books.length > a.books.length ? b : a);

/// "Entre 1899 e 2001", "De 1605"; vazio sem nenhum ano.
String yearsSpan(Iterable<BookRow> books) {
  final y = [for (final b in books) ?b.originalYear]..sort();
  if (y.isEmpty) return '';
  return y.first == y.last ? 'De ${originalYearText(y.first)}' : 'Entre ${originalYearText(y.first)} e ${originalYearText(y.last)}';
}

/// Os idiomas em que as obras foram escritas, do mais comum ao menos: só o que
/// está anotado nos livros.
List<(String, List<BookRow>)> originalLanguages(Iterable<BookRow> books) {
  final by = <String, List<BookRow>>{};
  for (final b in books) {
    if (b.originalLanguage case final l?) (by[l] ??= []).add(b);
  }
  return [for (final e in by.entries) (e.key, e.value)]
    ..sort((a, b) => a.$2.length != b.$2.length ? b.$2.length.compareTo(a.$2.length) : a.$1.compareTo(b.$1));
}
