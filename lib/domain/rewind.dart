import '../data/app_database.dart';
import 'insights.dart';
import 'snapshot.dart';
import 'stats.dart';

/// O ano contado: só fatos que os dados sustentam. O que falta fica vazio e a
/// retrospectiva pula aquele quadro.
class YearStory {
  final int year;
  final Metrics totals;
  final YearHeat heat;

  /// Livros concluídos, na ordem em que foram terminados (sem repetir releitura).
  final List<BookRow> books;
  final List<LangStat> languages;

  /// Mês (1–12) com mais livros; empate fica com o de mais páginas.
  final int? bestMonth;
  final List<BookRow> bestMonthBooks;
  final List<BookRow> favorites;
  final BookRow? longest;
  final ({BookRow book, int days})? fastest;
  final AuthorStat? author;
  final NoteRow? quote;
  final int notes;
  const YearStory({
    required this.year,
    required this.totals,
    required this.heat,
    required this.books,
    required this.languages,
    required this.bestMonth,
    required this.bestMonthBooks,
    required this.favorites,
    required this.longest,
    required this.fastest,
    required this.author,
    required this.quote,
    required this.notes,
  });

  bool get isEmpty => totals.books == 0 && totals.pages == 0 && totals.seconds == 0;
}

YearStory yearStory(Snapshot s, int year) {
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

  // Os que mais marcaram: nota 4,5 ou mais; sem nenhum, os de nota 4.
  final rated = [for (final b in books) if (b.rating != null) b]..sort((a, b) => b.rating!.compareTo(a.rating!));
  var favorites = [for (final b in rated) if (b.rating! >= 4.5) b];
  if (favorites.isEmpty) favorites = [for (final b in rated) if (b.rating! >= 4) b];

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

  return YearStory(
    year: year,
    totals: totals(s, r),
    heat: YearHeat.of(s, year),
    books: books,
    languages: [for (final x in languageStats(s, r)) if (x.code != null && x.m.books > 0) x],
    bestMonth: best,
    bestMonthBooks: best == null ? const [] : {for (final f in done) if (f.at.month == best) f.book.id: f.book}.values.toList(),
    favorites: favorites.take(6).toList(),
    longest: longest,
    fastest: quick.length < 2 ? null : quick.first,
    author: authors.isNotEmpty && authors.first.books.length > 1 ? authors.first : null,
    quote: quotes.firstOrNull,
    notes: s.notes.where((n) => r.contains(n.createdAt)).length,
  );
}

/// "Livro" em cada idioma, para o quadro dos idiomas.
const kBookWord = <String, String>{
  'pt': 'livro', 'en': 'book', 'es': 'libro', 'fr': 'livre', 'de': 'Buch', 'it': 'libro', 'la': 'liber', 'nl': 'boek',
  'ca': 'llibre', 'gl': 'libro', 'ro': 'carte', 'sv': 'bok', 'no': 'bok', 'da': 'bog', 'is': 'bók', 'fi': 'kirja',
  'pl': 'książka', 'cs': 'kniha', 'sk': 'kniha', 'hu': 'könyv', 'hr': 'knjiga', 'sr': 'књига', 'bg': 'книга', 'ru': 'книга',
  'uk': 'книга', 'el': 'βιβλίο', 'grc': 'βίβλος', 'tr': 'kitap', 'eu': 'liburu', 'eo': 'libro', 'id': 'buku', 'vi': 'sách',
  'ja': '本', 'zh': '书', 'ko': '책', 'ar': 'كتاب', 'fa': 'کتاب', 'he': 'ספר', 'yi': 'בוך', 'hi': 'किताब', 'sa': 'पुस्तकम्', 'th': 'หนังสือ',
};
