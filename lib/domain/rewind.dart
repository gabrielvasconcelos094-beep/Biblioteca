import '../data/app_database.dart';
import 'epochs.dart';
import 'favorites.dart';
import 'insights.dart';
import 'liking.dart';
import 'origins.dart';
import 'possession.dart';
import 'snapshot.dart';
import 'rewind_classes.dart';
import 'vocabulary.dart';
import 'reread.dart';
import 'stats.dart';
import 'year_style.dart';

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

  /// O que as classificações contam do ano.
  final YearClasses classes;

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

  /// A época da humanidade que mais marcou as leituras, e a do ano anterior.
  final EpochPick? epoch;
  final Epoch? epochBefore;

  /// Livros do ano por exemplar lido: `print`, `digital` e `both`. Vazio se tudo foi
  /// no papel, ou se não se sabe.
  final Map<String, List<BookRow>> mediums;

  /// A leitura que mais mexeu com o Gostômetro.
  final ({BookRow book, LikingCurve curve})? swing;

  /// O livro relido no ano cuja nota mais mudou, com a leitura avaliada antes.
  final ({BookRow book, ReadRow before, ReadRow now})? reunion;
  const YearStory({
    required this.year,
    required this.style,
    required this.months,
    required this.origins,
    required this.rated,
    required this.before,
    required this.tags,
    this.classes = const YearClasses(),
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
    this.epoch,
    this.epochBefore,
    this.mediums = const {},
    this.swing,
    this.reunion,
  });

  double? get rating => rated.isEmpty ? null : rated.fold(0.0, (a, b) => a + b.rating!) / rated.length;

  /// Páginas por livro, entre os que têm o número.
  int? get pagesPerBook {
    final sized = [for (final b in books) ?b.pageCount];
    return sized.isEmpty ? null : (sized.fold(0, (a, b) => a + b) / sized.length).round();
  }

  bool get isEmpty => totals.books == 0 && totals.pages == 0 && totals.seconds == 0;
}

/// A retrospectiva de um ano abre em 1º de dezembro dele e fica aberta para sempre.
/// Antes disso não há versão antecipada; as estatísticas, sim, valem o ano todo.
bool rewindOpen(int year, DateTime now) => !now.isBefore(DateTime(year, 12));

/// Os anos com leitura cuja retrospectiva já abriu, do mais novo ao mais antigo.
List<int> openRewinds(Snapshot s, DateTime now) =>
    [for (final y in activityYears(s)) if (rewindOpen(y, now)) y]..sort((a, b) => b.compareTo(a));

/// [now] só importa no ano em curso: o que ainda não passou não conta como dia
/// sem leitura.
YearStory yearStory(Snapshot s, int year, {DateTime? now}) {
  final r = DateRange.year(year);
  final done = finishedIn(s, r);
  final books = {for (final f in done) f.book.id: f.book}.values.toList();

  // De quem só sabe o ano não se inventa o mês.
  final months = [
    for (var m = 1; m <= 12; m++) {for (final f in done) if (!f.read.yearOnly && f.at.month == m) f.book.id: f.book}.values.toList(),
  ];

  int? best;
  var bestScore = (0, 0);
  for (var m = 1; m <= 12; m++) {
    final l = months[m - 1];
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
  final streak = heat.longestStreak;
  final languages = [for (final x in languageStats(s, r)) if (x.code != null && x.m.books > 0) x];
  final origins = originsOfBooks(books);
  final author = authors.isNotEmpty && authors.first.books.length > 1 ? authors.first : null;
  final end = now != null && now.year == year ? addDays(dayOf(now), 1) : DateTime(year + 1);
  final byTag = <String, List<BookRow>>{};
  for (final b in books) {
    // Os assuntos do ano: temas e tags livres. "Romance" em quase todos não conta nada.
    for (final t in {for (final id in s.allClassesOf(b.id)) if (s.rootOf(s.tag(id)!)?.code == kDimTheme) s.tag(id)!, ...s.freeTagsOf(b.id)}) {
      (byTag[t.name] ??= []).add(b);
    }
  }

  return YearStory(
    year: year,
    style: yearStyle(s, year, done, languages: languages, heat: heat, elapsed: daysBetween(DateTime(year), end), streak: streak),
    months: months,
    origins: origins,
    rated: rated,
    before: {for (final f in finishedIn(s, DateRange.year(year - 1))) f.book.id}.length,
    tags: [for (final e in byTag.entries) if (e.value.length > 1 && !isRereadName(e.key)) (name: e.key, books: e.value)]
      ..sort((a, b) => a.books.length != b.books.length ? b.books.length.compareTo(a.books.length) : a.name.compareTo(b.name)),
    classes: yearClasses(s, year, books),
    longestStreak: streak,
    totals: totals(s, r),
    heat: heat,
    books: books,
    languages: languages,
    bestMonth: best,
    bestMonthBooks: best == null ? const [] : months[best - 1],
    favorites: picked.isEmpty ? favoritesByRating(favoriteCandidates(s, year)) : picked,
    picked: picked.isNotEmpty,
    longest: longest,
    fastest: quick.length < 2 ? null : quick.first,
    author: author,
    quote: quotes.firstOrNull,
    notes: s.notes.where((n) => r.contains(n.createdAt)).length,
    epoch: epochOf(books),
    epochBefore: epochOf({for (final f in finishedIn(s, DateRange.year(year - 1))) f.book.id: f.book}.values)?.epoch,
    mediums: switch (mediumsOf(done)) { final m when m.keys.every((k) => k == 'print') => const {}, final m => m },
    swing: _swing(s, done),
    reunion: _reunion(s, done),
  );
}

/// Cada livro uma vez: relido no outro exemplar, conta como lido nos dois.
Map<String, List<BookRow>> mediumsOf(List<Finished> done) {
  final by = <int, ({BookRow book, Set<String> how})>{};
  for (final f in done) {
    if (mediumOf(f.book, f.read) case final m?) (by[f.book.id] ??= (book: f.book, how: {})).how.add(m);
  }
  final out = <String, List<BookRow>>{};
  for (final x in by.values) {
    (out[x.how.length > 1 ? 'both' : x.how.single] ??= []).add(x.book);
  }
  return out;
}

/// Só vale contar quando a opinião andou ao menos dois níveis dos cinco.
({BookRow book, LikingCurve curve})? _swing(Snapshot s, List<Finished> done) {
  ({BookRow book, LikingCurve curve})? best;
  var top = 1, points = 0;
  for (final f in done) {
    final c = likingCurve(s, f.book, f.read);
    if (!c.draws) continue;
    final levels = [for (final p in c.points) p.liking.level]..sort();
    final range = levels.last - levels.first;
    if (range > top || (range == top && best != null && c.points.length > points)) {
      best = (book: f.book, curve: c);
      top = range;
      points = c.points.length;
    }
  }
  return best;
}

({BookRow book, ReadRow before, ReadRow now})? _reunion(Snapshot s, List<Finished> done) {
  ({BookRow book, ReadRow before, ReadRow now})? best;
  double change(({BookRow book, ReadRow before, ReadRow now}) x) => (x.now.rating! - x.before.rating!).abs();
  for (final f in done) {
    if (f.read.rating == null) continue;
    final earlier = [
      for (final r in s.readsOf(f.book.id))
        if (r.id != f.read.id && r.status == 'done' && r.rating != null && (r.finishedAt ?? kUnknownDate).isBefore(f.at)) r,
    ]..sort((a, b) => (a.finishedAt ?? kUnknownDate).compareTo(b.finishedAt ?? kUnknownDate));
    if (earlier.isEmpty) continue;
    final x = (book: f.book, before: earlier.last, now: f.read);
    if (best == null || change(x) > change(best)) best = x;
  }
  return best;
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
