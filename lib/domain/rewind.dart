import '../core/languages.dart';
import '../data/app_database.dart';
import 'favorites.dart';
import 'insights.dart';
import 'origins.dart';
import 'snapshot.dart';
import 'stats.dart';

/// O ano contado: só fatos que os dados sustentam. O que falta fica vazio e a
/// retrospectiva pula aquele quadro.
class YearStory {
  final int year;

  /// O jeito do ano, em uma palavra (nulo com menos de cinco livros).
  final YearStyle? style;

  /// Livros concluídos em cada mês, de janeiro a dezembro.
  final List<List<BookRow>> months;
  final Origins origins;

  /// Livros com nota, da maior para a menor.
  final List<BookRow> rated;

  /// Livros concluídos no ano anterior.
  final int before;

  /// Etiquetas com dois livros ou mais, da mais usada à menos.
  final List<({String name, List<BookRow> books})> tags;

  /// Maior sequência de dias com leitura dentro do ano.
  final int longestStreak;
  final Metrics totals;
  final YearHeat heat;

  /// Livros concluídos, na ordem em que foram terminados (sem repetir releitura).
  final List<BookRow> books;
  final List<LangStat> languages;

  /// Mês (1–12) com mais livros; empate fica com o de mais páginas.
  final int? bestMonth;
  final List<BookRow> bestMonthBooks;

  /// Até cinco, o primeiro é o livro do ano: os que a pessoa escolheu ([picked])
  /// ou, sem escolha, os de maior nota.
  final List<BookRow> favorites;
  final bool picked;
  final BookRow? longest;
  final ({BookRow book, int days})? fastest;
  final AuthorStat? author;
  final NoteRow? quote;
  final int notes;
  const YearStory({
    required this.year,
    required this.style,
    required this.months,
    required this.origins,
    required this.rated,
    required this.before,
    required this.tags,
    required this.longestStreak,
    required this.totals,
    required this.heat,
    required this.books,
    required this.languages,
    required this.bestMonth,
    required this.bestMonthBooks,
    required this.favorites,
    required this.picked,
    required this.longest,
    required this.fastest,
    required this.author,
    required this.quote,
    required this.notes,
  });

  double? get rating => rated.isEmpty ? null : rated.fold(0.0, (a, b) => a + b.rating!) / rated.length;

  /// Páginas por livro, entre os que têm o número.
  int? get pagesPerBook {
    final sized = [for (final b in books) ?b.pageCount];
    return sized.isEmpty ? null : (sized.fold(0, (a, b) => a + b) / sized.length).round();
  }

  bool get isEmpty => totals.books == 0 && totals.pages == 0 && totals.seconds == 0;
}

/// O traço que mais marcou o ano, com o fato que o sustenta.
class YearStyle {
  final String key;

  /// Completa "Foi um ano de leitura…".
  final String title;
  final String reason;
  const YearStyle(this.key, this.title, this.reason);
}

YearStyle? _styleOf(List<BookRow> books, List<LangStat> languages, Origins origins, AuthorStat? author, YearHeat heat, int elapsed, int authors) {
  final n = books.length;
  if (n < 5) return null;
  final out = <(double, YearStyle)>[];
  void say(double score, String key, String title, String reason) => out.add((score, YearStyle(key, title, reason)));

  if (languages.length >= 2) {
    final top = languages.first.m.books, all = languages.fold(0, (a, l) => a + l.m.books);
    final other = 1 - top / all;
    if (other >= .2) {
      say(
        languages.length / 3 + other,
        'poliglota',
        'poliglota',
        other > .5
            ? 'Os livros vieram em ${languages.length} idiomas, e nenhum passou da metade.'
            : 'Os livros vieram em ${languages.length} idiomas: ${(other * 100).round()}% não estavam em ${languageLabel(languages.first.code).toLowerCase()}.',
      );
    }
  }
  if (origins.countries.length >= 4) {
    say(origins.countries.length / 5, 'viajante', 'viajante', 'As histórias saíram de ${origins.countries.length} países.');
  }
  final share = elapsed <= 0 ? 0.0 : heat.activeDays / elapsed;
  if (share >= .5) {
    say(share / .55, 'constante', 'constante', share > .98 ? 'Teve leitura todos os dias.' : 'Teve leitura em ${(share * 100).round()}% dos dias.');
  }
  final sized = [for (final b in books) ?b.pageCount];
  if (sized.length >= n * .6) {
    final avg = sized.fold(0, (a, b) => a + b) / sized.length;
    if (avg >= 380) say(avg / 380, 'folego', 'de fôlego', 'Os livros tinham, em média, ${avg.round()} páginas.');
  }
  if (author != null && author.books.length >= 3 && author.books.length / n >= .25) {
    say(.7 + author.books.length / n, 'fiel', 'fiel', '${author.books.length} dos $n livros eram de ${author.name}.');
  }
  final dated = origins.dated;
  if (dated.length >= n * .5) {
    final middle = dated[dated.length ~/ 2].originalYear!;
    if (middle < 1950) {
      say(1 + (1950 - middle).clamp(0, 200) / 250, 'classica', 'de clássicos', 'Metade dos livros foi escrita até ${originalYearText(middle)}.');
    }
  }
  final best = heat.best?.$2 ?? 0;
  if (best >= 150) say(best / 220, 'maratona', 'em maratona', 'Teve um dia com $best páginas de uma vez.');
  if (out.isEmpty) {
    say(1, 'curiosa', 'curiosa', authors == n ? 'Cada livro foi de um autor diferente.' : 'Foram $authors autores em $n livros.');
  }
  return out.reduce((a, b) => b.$1 > a.$1 ? b : a).$2;
}

/// Maior sequência de dias seguidos com leitura.
int _longestStreak(YearHeat h) {
  var best = 0, run = 0;
  for (var d = DateTime(h.year); d.year == h.year; d = addDays(d, 1)) {
    run = h.level(d) > 0 ? run + 1 : 0;
    if (run > best) best = run;
  }
  return best;
}

/// [now] só importa no ano em curso: o que ainda não passou não conta como dia
/// sem leitura.
YearStory yearStory(Snapshot s, int year, {DateTime? now}) {
  final r = DateRange.year(year);
  final done = finishedIn(s, r);
  final books = {for (final f in done) f.book.id: f.book}.values.toList();

  int? best;
  var bestScore = (0, 0);
  for (var m = 1; m <= 12; m++) {
    final l = [for (final f in done) if (f.at.month == m) f.book];
    final score = (l.length, l.fold(0, (a, b) => a + (b.pageCount ?? 0)));
    if (score.$1 > bestScore.$1 || (score.$1 == bestScore.$1 && score.$2 > bestScore.$2)) {
      best = m;
      bestScore = score;
    }
  }

  final rated = [for (final b in books) if (b.rating != null) b]..sort((a, b) => b.rating!.compareTo(a.rating!));
  final picked = pickedFavorites(s, year);

  final sized = [for (final b in books) if (b.pageCount != null) b]..sort((a, b) => b.pageCount!.compareTo(a.pageCount!));
  final times = finishTimes(s, r);
  // livrinho terminado no dia não é façanha: só conta a partir de 100 páginas
  final longest = sized.length < 2 ? null : sized.first;
  final quick = [for (final t in times) if ((t.book.pageCount ?? 0) >= 100 && t.book.id != longest?.id) t]
    ..sort((a, b) => (b.book.pageCount! / b.days).compareTo(a.book.pageCount! / a.days));
  final authors = authorStats(s, r);

  // Trecho que cabe num cartaz; os marcados com coração vêm primeiro.
  final quotes = [
    for (final n in s.notes)
      if (n.kind == 'quote' && r.contains(n.createdAt) && n.body.trim().length >= 20 && n.body.trim().length <= 280) n,
  ]..sort((a, b) => a.liked != b.liked ? (a.liked ? -1 : 1) : b.createdAt.compareTo(a.createdAt));

  final heat = YearHeat.of(s, year);
  final languages = [for (final x in languageStats(s, r)) if (x.code != null && x.m.books > 0) x];
  final origins = originsOfBooks(books);
  final author = authors.isNotEmpty && authors.first.books.length > 1 ? authors.first : null;
  final end = now != null && now.year == year ? addDays(dayOf(now), 1) : DateTime(year + 1);
  final byTag = <String, List<BookRow>>{};
  for (final b in books) {
    for (final t in s.tagNamesOf(b.id)) {
      (byTag[t] ??= []).add(b);
    }
  }

  return YearStory(
    year: year,
    style: _styleOf(books, languages, origins, author, heat, daysBetween(DateTime(year), end), authors.length),
    months: [
      for (var m = 1; m <= 12; m++) {for (final f in done) if (f.at.month == m) f.book.id: f.book}.values.toList(),
    ],
    origins: origins,
    rated: rated,
    before: {for (final f in finishedIn(s, DateRange.year(year - 1))) f.book.id}.length,
    tags: [for (final e in byTag.entries) if (e.value.length > 1) (name: e.key, books: e.value)]
      ..sort((a, b) => a.books.length != b.books.length ? b.books.length.compareTo(a.books.length) : a.name.compareTo(b.name)),
    longestStreak: _longestStreak(heat),
    totals: totals(s, r),
    heat: heat,
    books: books,
    languages: languages,
    bestMonth: best,
    bestMonthBooks: best == null ? const [] : {for (final f in done) if (f.at.month == best) f.book.id: f.book}.values.toList(),
    favorites: picked.isEmpty ? favoritesByRating(favoriteCandidates(s, year)) : picked,
    picked: picked.isNotEmpty,
    longest: longest,
    fastest: quick.length < 2 ? null : quick.first,
    author: author,
    quote: quotes.firstOrNull,
    notes: s.notes.where((n) => r.contains(n.createdAt)).length,
  );
}

/// "Livro" em cada idioma, para o quadro dos idiomas.
const kBookWord = <String, String>{
  'pt': 'livro', 'en': 'book', 'es': 'libro', 'fr': 'livre', 'de': 'Buch', 'it': 'libro', 'la': 'liber', 'nl': 'boek',
  'ca': 'llibre', 'gl': 'libro', 'ast': 'llibru', 'oc': 'libre', 'ro': 'carte', 'rm': 'cudesch', 'co': 'libru', 'sc': 'libru', 'ht': 'liv',
  'sv': 'bok', 'no': 'bok', 'nb': 'bok', 'nn': 'bok', 'da': 'bog', 'is': 'bók', 'fo': 'bók', 'fi': 'kirja', 'et': 'raamat',
  'lv': 'grāmata', 'lt': 'knyga', 'pl': 'książka', 'cs': 'kniha', 'sk': 'kniha', 'sl': 'knjiga', 'hu': 'könyv',
  'hr': 'knjiga', 'bs': 'knjiga', 'sr': 'књига', 'mk': 'книга', 'bg': 'книга', 'ru': 'книга', 'uk': 'книга', 'be': 'кніга',
  'sq': 'libër', 'el': 'βιβλίο', 'grc': 'βίβλος', 'tr': 'kitap', 'az': 'kitab', 'eu': 'liburu', 'eo': 'libro',
  'ga': 'leabhar', 'gd': 'leabhar', 'cy': 'llyfr', 'br': 'levr', 'lb': 'Buch', 'fy': 'boek', 'af': 'boek', 'mt': 'ktieb',
  'hy': 'գիրք', 'ka': 'წიგნი', 'id': 'buku', 'ms': 'buku', 'tl': 'aklat', 'vi': 'sách', 'sw': 'kitabu',
  'ja': '本', 'zh': '书', 'ko': '책', 'ar': 'كتاب', 'fa': 'کتاب', 'ur': 'کتاب', 'he': 'ספר', 'yi': 'בוך', 'hi': 'किताब',
  'kk': 'кітап', 'uz': 'kitob', 'mn': 'ном', 'ku': 'pirtûk', 'ps': 'کتاب', 'pa': 'ਕਿਤਾਬ', 'gu': 'પુસ્તક', 'mr': 'पुस्तक', 'ne': 'किताब',
  'te': 'పుస్తకం', 'kn': 'ಪುಸ್ತಕ', 'ml': 'പുസ്തകം', 'si': 'පොත', 'km': 'សៀវភៅ', 'my': 'စာအုပ်', 'lo': 'ປື້ມ', 'am': 'መጽሐፍ',
  'so': 'buug', 'ha': 'littafi', 'ig': 'akwụkwọ', 'yo': 'ìwé', 'zu': 'incwadi', 'xh': 'incwadi',
  'bn': 'বই', 'ta': 'புத்தகம்', 'sa': 'पुस्तकम्', 'th': 'หนังสือ', 'gn': 'kuatiañe’ẽ',
};
