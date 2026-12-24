import '../core/languages.dart';
import '../core/text.dart' show plural;
import '../data/app_database.dart';
import 'goals.dart';
import 'insights.dart';
import 'origins.dart';
import 'series.dart';
import 'snapshot.dart';
import 'stats.dart';

/// O jeito do ano: **um** emblema, o da façanha mais difícil que a pessoa de fato
/// alcançou, com o fato que o sustenta.
///
/// Cada façanha é medida numa régua comum de dificuldade, de 0 a 100, e sobe por
/// degraus ([_climb]). A régua compara coisas diferentes: três idiomas num ano (60)
/// pedem mais do que oito países (46), porque país se atravessa em tradução e
/// idioma não. Referência dos valores:
///
/// - até 40: um traço do ano, coisa que acontece a quem lê com gosto;
/// - 40 a 60: exigiu intenção;
/// - 60 a 80: poucos anos são assim;
/// - acima de 80: excepcional (quatro idiomas, leitura quase todos os dias).
///
/// Quantidade de livros não vale nada aqui: ela já aparece no resto da
/// retrospectiva.
class YearStyle {
  final String key;

  /// Completa "Foi um ano de leitura…".
  final String title;
  final String reason;

  /// Na régua de 0 a 100.
  final double difficulty;
  const YearStyle(this.key, this.title, this.reason, this.difficulty);
}

/// Todos os emblemas que existem (cada um tem um desenho).
const kYearStyles = {
  'poliglota', 'original', 'viajante', 'continentes', 'seculos', 'milenar', 'classica', 'folego', 'monumental', 'constante', 'meses', //
  'fiel', 'saga', 'reencontros', 'descobertas', 'atenta', 'palavra', 'maratona', 'exigente', 'noturna', 'curiosa',
};

/// Dificuldade de [v] numa escada de (valor, dificuldade): abaixo do primeiro
/// degrau não há façanha; entre dois, sobe aos poucos; depois do último, para.
double? _climb(num v, List<(num, double)> steps) {
  if (v < steps.first.$1) return null;
  for (var i = 1; i < steps.length; i++) {
    final (a, da) = steps[i - 1];
    final (b, db) = steps[i];
    if (v < b) return da + (db - da) * (v - a) / (b - a);
  }
  return steps.last.$2;
}

/// Nulo com menos de cinco livros no ano: é pouco para falar em jeito.
YearStyle? yearStyle(Snapshot s, int year, List<Finished> done, {required List<LangStat> languages, required YearHeat heat, required int elapsed, required int streak}) {
  final books = {for (final f in done) f.book.id: f.book}.values.toList();
  final n = books.length;
  if (n < 5) return null;
  final all = yearStyles(s, year, done, languages: languages, heat: heat, elapsed: elapsed, streak: streak);
  if (all.isNotEmpty) return all.first;
  final authors = {for (final b in books) ...s.authorsOf(b)}.length;
  return YearStyle('curiosa', 'curiosa', authors == n ? 'Cada livro foi de um autor diferente.' : 'Foram ${plural(authors, 'autor', 'autores')} em $n livros.', 0);
}

/// As façanhas alcançadas, da mais difícil à menos.
List<YearStyle> yearStyles(Snapshot s, int year, List<Finished> done, {required List<LangStat> languages, required YearHeat heat, required int elapsed, required int streak}) {
  final books = {for (final f in done) f.book.id: f.book}.values.toList();
  final n = books.length;
  final out = <YearStyle>[];
  void say(double? difficulty, String key, String title, String reason) {
    if (difficulty != null) out.add(YearStyle(key, title, reason, difficulty));
  }

  // ── Idiomas ──
  if (languages.length >= 2) {
    final top = languages.first.m.books, sum = languages.fold(0, (a, l) => a + l.m.books);
    final other = 1 - top / sum;
    // com dois idiomas, um livro solto não faz um ano bilíngue
    if (languages.length > 2 || other >= .2) {
      say(
        _climb(languages.length, const [(2, 34), (3, 60), (4, 88), (6, 98)]),
        'poliglota',
        'poliglota',
        other > .5
            ? 'Os livros vieram em ${languages.length} idiomas, e nenhum passou da metade.'
            : 'Os livros vieram em ${languages.length} idiomas: ${(other * 100).round()}% não estavam em ${languageLabel(languages.first.code).toLowerCase()}.',
      );
    }
  }
  final home = languages.firstOrNull?.code;
  final original = [for (final b in books) if (b.originalLanguage != null && b.originalLanguage == b.languageCode && b.languageCode != home) b];
  say(_climb(original.length, const [(3, 54), (5, 70), (10, 84)]), 'original', 'no original',
      '${original.length} livros foram lidos na língua em que foram escritos, sem passar por tradução.');

  // ── Lugares e épocas ──
  final origins = originsOfBooks(books);
  final countries = origins.countries.length, continents = origins.continents.length;
  say(_climb(countries, const [(5, 30), (8, 46), (12, 64), (20, 84)]), 'viajante', 'viajante', 'As histórias saíram de $countries países.');
  if (continents >= 4) {
    say(continents == 4 ? 52 : 80, 'continentes', 'sem fronteiras',
        continents == 5 ? 'Teve livro dos cinco continentes.' : 'Os livros vieram de 4 dos 5 continentes.');
  }
  final dated = origins.dated;
  final centuries = {for (final b in dated) centuryOf(b.originalYear!)}.length;
  say(_climb(centuries, const [(4, 46), (5, 64), (7, 82)]), 'seculos', 'através dos séculos',
      'Os livros foram escritos em $centuries séculos diferentes, de ${originalYearText(dated.firstOrNull?.originalYear ?? 0)} a ${originalYearText(dated.lastOrNull?.originalYear ?? 0)}.');
  final ancient = [for (final b in dated) if (b.originalYear! < 1500) b];
  say(_climb(ancient.length, const [(1, 50), (2, 66), (4, 82)]), 'milenar', 'milenar',
      ancient.length == 1
          ? '${ancient.first.title} atravessou mais de cinco séculos para chegar até aqui.'
          : '${ancient.length} dos livros têm mais de cinco séculos.');
  if (dated.length >= 5 && dated.length >= n * .5) {
    final middle = dated[dated.length ~/ 2].originalYear!;
    say(_climb(1950 - middle, const [(1, 38), (50, 56), (150, 74)]), 'classica', 'de clássicos',
        dated.length == n ? 'Metade dos livros foi escrita até ${originalYearText(middle)}.' : 'Metade dos livros com data foi escrita até ${originalYearText(middle)}.');
  }

  // ── Fôlego ──
  final sized = [for (final b in books) if (b.pageCount != null) b]..sort((a, b) => b.pageCount!.compareTo(a.pageCount!));
  if (sized.length >= n * .6) {
    final avg = sized.fold(0, (a, b) => a + b.pageCount!) / sized.length;
    say(_climb(avg, const [(380, 38), (500, 58), (700, 78)]), 'folego', 'de fôlego', 'Os livros tinham, em média, ${avg.round()} páginas.');
  }
  if (sized.isNotEmpty) {
    final b = sized.first;
    say(_climb(b.pageCount!, const [(800, 48), (1000, 64), (1500, 80)]), 'monumental', 'monumental', '${b.title} tem ${b.pageCount} páginas, lidas até a última.');
  }

  // ── Constância ──
  final share = elapsed <= 0 ? 0.0 : heat.activeDays / elapsed;
  final daily = _climb(share, const [(.5, 40), (.7, 60), (.9, 84), (.98, 96)]);
  final run = _climb(streak, const [(45, 48), (100, 76), (200, 90)]);
  if ((daily ?? 0) >= (run ?? 0)) {
    say(daily, 'constante', 'constante', share > .98 ? 'Teve leitura todos os dias.' : 'Teve leitura em ${(share * 100).round()}% dos dias.');
  } else {
    say(run, 'constante', 'constante', 'Foram $streak dias seguidos com leitura.');
  }
  final months = {for (final f in done) if (!f.read.yearOnly) f.at.month}.length;
  if (months == 12) say(54, 'meses', 'de janeiro a janeiro', 'Nenhum mês passou sem um livro terminado.');

  // ── Profundidade ──
  // o autor com que mais se ficou, não só o mais lido em páginas
  final byAuthor = <String, int>{};
  for (final b in books) {
    for (final a in s.authorsOf(b)) {
      byAuthor[a] = (byAuthor[a] ?? 0) + 1;
    }
  }
  if (byAuthor.isNotEmpty) {
    final top = byAuthor.entries.reduce((a, b) => b.value > a.value ? b : a);
    if (top.value / n >= .25) {
      say(_climb(top.value, const [(3, 40), (5, 60), (8, 76)]), 'fiel', 'fiel', '${top.value} dos $n livros eram de ${top.key}.');
    }
  }
  final now = {for (final b in books) b.id};
  for (final e in s.series.entries) {
    final here = e.value.where((b) => now.contains(b.id)).length;
    // Completa no fim daquele ano, e não hoje: reler ou comprar um volume depois não
    // muda o que já se fez.
    bool readBy(BookRow b) => s.readsOf(b.id).any((r) => r.status == 'done' && (r.finishedAt == null || r.finishedAt!.year <= year));
    if (here < 3 || seriesView(s, e.key, e.value).missing > 0 || !e.value.every(readBy)) continue;
    say(_climb(here, const [(3, 52), (5, 68), (8, 80)]), 'saga', 'de saga', 'A série ${e.key} foi lida até o fim, com $here volumes neste ano.');
  }
  final again = {
    for (final f in done)
      if (s.readsOf(f.book.id).any((r) => r.id != f.read.id && r.status == 'done' && (r.finishedAt == null || r.finishedAt!.isBefore(f.at)))) f.book.id,
  };
  say(_climb(again.length, const [(2, 42), (4, 60), (7, 74)]), 'reencontros', 'de reencontros', '${again.length} livros já conhecidos ganharam uma nova leitura.');
  final noted = {
    for (final x in s.notes)
      if (now.contains(x.bookId) && x.createdAt.year == year) x.bookId,
  }.length;
  if (noted >= 5) {
    say(_climb(noted / n, const [(.5, 46), (.8, 62), (1, 70)]), 'atenta', 'atenta', noted == n ? 'Todos os livros ganharam notas suas.' : '$noted dos $n livros ganharam notas suas.');
  }

  // ── Escolhas ──
  final list = readGoal(s.settings, year)?.bookIds ?? const <int>[];
  if (list.length >= 6 && list.every(now.contains)) {
    say(_climb(list.length, const [(6, 48), (12, 62), (24, 74)]), 'palavra', 'de palavra', 'Os ${list.length} livros escolhidos para a meta foram todos lidos.');
  }
  final before = <String>{}, earlier = <int>{};
  for (final r in s.reads) {
    // sem data também é "antes": já se leu, só não se lembra quando
    if (r.status != 'done' || (r.finishedAt != null && r.finishedAt!.year >= year)) continue;
    if (s.book(r.bookId) case final b? when earlier.add(b.id)) before.addAll(s.authorsOf(b));
  }
  if (earlier.length >= 10 && n >= 8) {
    final fresh = [for (final b in books) if (s.authorsOf(b).isNotEmpty && !s.authorsOf(b).any(before.contains)) b].length;
    say(_climb(fresh / n, const [(.8, 40), (1, 52)]), 'descobertas', 'de descobertas',
        fresh == n ? 'Todos os livros foram de autores que você ainda não tinha lido.' : '$fresh dos $n livros foram de autores que você ainda não tinha lido.');
  }

  // ── Traços: contam quando não houve nada mais difícil ──
  final best = heat.best?.$2 ?? 0;
  say(_climb(best, const [(150, 32), (300, 52)]), 'maratona', 'em maratona', 'Teve um dia com $best páginas de uma vez.');
  final rated = [for (final b in books) if (b.rating != null) b];
  if (rated.length >= 8) {
    final top = rated.where((b) => b.rating! >= 5).length;
    if (top <= rated.length * .1) {
      say(30, 'exigente', 'exigente', top == 0 ? 'Nenhum dos ${rated.length} livros avaliados levou a nota máxima.' : 'De ${rated.length} livros avaliados, só ${top == 1 ? '1 levou' : '$top levaram'} a nota máxima.');
    }
  }
  final hours = secondsByHour(s, DateRange.year(year));
  final timed = hours.fold(0, (a, b) => a + b);
  if (timed >= 10 * 3600) {
    final night = [for (final (h, x) in hours.indexed) if (h >= 22 || h < 5) x].fold(0, (a, b) => a + b) / timed;
    say(_climb(night, const [(.5, 28), (.8, 38)]), 'noturna', 'noturna', '${(night * 100).round()}% do tempo de leitura foi entre as dez da noite e as cinco da manhã.');
  }
  return out..sort((a, b) => b.difficulty.compareTo(a.difficulty));
}
