import '../data/app_database.dart';
import 'reading_pace.dart';
import 'snapshot.dart';
import 'stats.dart';

/// Leituras do ano, dia a dia: quantas páginas, quanto tempo e a intensidade de
/// cada dia (0 a 4) comparada com os outros dias DESTE ano.
class YearHeat {
  final int year;
  final Map<DateTime, int> pages, seconds;

  /// Dias em que um livro terminou: são dias de leitura mesmo sem página anotada,
  /// como em [activeDays] das estatísticas.
  final Map<DateTime, List<BookRow>> finished;

  /// Os dias de leitura do ano, os mesmos de [activeDays] das estatísticas: também o
  /// de quem só anotou uma porcentagem.
  final Set<DateTime> days;
  final List<double> _cuts;
  const YearHeat._(this.year, this.pages, this.seconds, this.finished, this.days, this._cuts);

  factory YearHeat.of(Snapshot s, int year) {
    final r = DateRange.year(year);
    final pages = pagesPerDay(s, r), secs = secondsPerDay(s, r);
    final efforts = [
      for (final d in {...pages.keys, ...secs.keys})
        if (_effort(pages[d], secs[d]) case final e when e > 0) e,
    ]..sort();
    double cut(double q) => efforts.isEmpty ? 0 : efforts[((efforts.length - 1) * q).round()];
    return YearHeat._(year, pages, secs, finishedByDay(s, r), _daysIn(s, r), [cut(.25), cut(.5), cut(.75)]);
  }

  /// Dia só com tempo registrado, sem página anotada: o tempo entra como páginas a um
  /// ritmo médio (40 por hora), para o dia não sumir do mapa.
  static double _effort(int? pages, int? seconds) =>
      (pages ?? 0) > 0 ? pages!.toDouble() : (seconds ?? 0) / 90;

  int level(DateTime day) {
    final e = _effort(pages[day], seconds[day]);
    if (e <= 0) return days.contains(day) ? 1 : 0;
    return 1 + _cuts.where((c) => e > c).length;
  }

  int get activeDays => days.length;

  /// Maior sequência de dias seguidos com leitura, dentro do ano.
  int get longestStreak {
    var best = 0, run = 0;
    for (var d = DateTime(year); d.year == year; d = addDays(d, 1)) {
      run = level(d) > 0 ? run + 1 : 0;
      if (run > best) best = run;
    }
    return best;
  }

  /// Dia com mais páginas; `null` sem nenhuma.
  (DateTime, int)? get best {
    (DateTime, int)? b;
    pages.forEach((d, n) {
      if (n > 0 && (b == null || n > b!.$2)) b = (d, n);
    });
    return b;
  }
}

Set<DateTime> _daysIn(Snapshot s, DateRange r) => activeDays(s).where(r.contains).toSet();

/// Leitura concluída no período. [at] = [kUnknownDate] quando não se sabe o dia.
///
/// Num período, [book] traz a nota que ele teve naquela leitura, e não a de agora: o
/// que foi 5 em 2020 continua 5 em 2020, ainda que relido e avaliado de outro jeito
/// depois. Em todos os tempos vale a última nota.
typedef Finished = ({BookRow book, DateTime at, ReadRow read});

List<Finished> finishedIn(Snapshot s, DateRange r) {
  final all = r.start == null && r.end == null;
  final out = <Finished>[
    for (final x in s.reads)
      if (r.finished(x))
        if (s.book(x.bookId) case final b?) (book: b, at: x.finishedAt ?? kUnknownDate, read: x),
  ]..sort((a, b) => a.at.compareTo(b.at));
  if (all) return out;
  // Lido duas vezes no mesmo período, e só da primeira com nota: é a que vale nele.
  final last = <int, double?>{};
  return [
    for (final f in out)
      (book: ratedAs(f.book, last[f.book.id] = f.read.rating ?? last[f.book.id]), at: f.at, read: f.read),
  ];
}

/// Cada livro terminado no período uma vez, na ordem em que se terminou, com a última
/// nota que teve nele.
Map<int, BookRow> finishedBooks(Snapshot s, DateRange r) => {for (final f in finishedIn(s, r)) f.book.id: f.book};

/// Segundos de leitura em cada hora do dia. A sessão que atravessa horas (ou a
/// meia-noite) é repartida entre elas.
List<int> secondsByHour(Snapshot s, DateRange r) {
  final out = List.filled(24, 0);
  for (final x in s.sessions) {
    if (!r.contains(x.startedAt)) continue;
    var at = x.startedAt, left = x.seconds;
    // cronômetro esquecido ligado não vira "leio às 4 da manhã"
    if (left > 8 * 3600) continue;
    while (left > 0) {
      final toNext = 3600 - at.minute * 60 - at.second;
      final n = left < toNext ? left : toNext;
      out[at.hour] += n;
      left -= n;
      at = at.add(Duration(seconds: n));
    }
  }
  return out;
}

/// Páginas por dia da semana (0 = segunda).
List<int> pagesByWeekday(Snapshot s, DateRange r) {
  final out = List.filled(7, 0);
  pagesPerDay(s, r).forEach((d, n) => out[d.weekday - 1] += n < 0 ? 0 : n);
  return out;
}

class AuthorStat {
  final String name;
  final List<BookRow> books = [];
  int pages = 0;
  AuthorStat(this.name);

  double? get rating {
    final r = [for (final b in books) ?b.rating];
    return r.isEmpty ? null : r.reduce((a, b) => a + b) / r.length;
  }
}

/// Autores dos livros concluídos no período, do mais lido ao menos.
List<AuthorStat> authorStats(Snapshot s, DateRange r) {
  final by = <String, AuthorStat>{};
  final seen = <(int, String)>{};
  final books = finishedBooks(s, r);
  for (final f in finishedIn(s, r)) {
    for (final a in s.authorsOf(f.book)) {
      final x = by[a] ??= AuthorStat(a);
      x.pages += f.book.pageCount ?? 0;
      // releitura soma páginas, mas não repete o livro na lista
      if (seen.add((f.book.id, a))) x.books.add(books[f.book.id]!);
    }
  }
  return by.values.toList()
    ..sort((a, b) {
      final c = b.books.length.compareTo(a.books.length);
      return c != 0 ? c : (b.pages != a.pages ? b.pages.compareTo(a.pages) : a.name.compareTo(b.name));
    });
}

/// Livros lidos no idioma em que foram escritos e em tradução, cada um uma vez.
/// [unknown] = sem o idioma original anotado.
({int original, int translated, int unknown}) originalShare(Snapshot s, DateRange r, {String? language}) {
  var o = 0, t = 0, u = 0;
  for (final b in finishedBooks(s, r).values) {
    if (language != null && b.languageCode != language) continue;
    if (s.translatorsOf(b).isNotEmpty || (b.originalLanguage != null && b.originalLanguage != b.languageCode)) {
      t++;
    } else if (b.originalLanguage != null) {
      o++;
    } else {
      u++;
    }
  }
  return (original: o, translated: t, unknown: u);
}

/// Páginas por hora medidas em cada idioma, da maior amostra para a menor.
List<({String? code, double pagesPerHour, int pages})> speedByLanguage(Snapshot s, DateRange r) {
  final by = <String?, List<SessionRow>>{};
  for (final x in s.sessions) {
    if (r.contains(x.startedAt)) (by[s.book(x.bookId)?.languageCode] ??= []).add(x);
  }
  return [
    for (final e in by.entries)
      if (measuredSpeed(e.value, minPages: 40) case final v?)
        (code: e.key, pagesPerHour: v, pages: e.value.where(measurable).fold(0, (a, x) => a + x.endPage - x.startPage)),
  ]..sort((a, b) => b.pages.compareTo(a.pages));
}

/// Quantos dias cada livro concluído levou, do mais rápido ao mais demorado. Só
/// leituras com o dia do início e o do fim: do ano não se conta dia nenhum.
List<({BookRow book, int days})> finishTimes(Snapshot s, DateRange r) => [
      for (final f in finishedIn(s, r))
        if (startKnown(f.read) && !f.read.yearOnly && !f.read.startedAt.isAfter(f.at))
          (book: f.book, days: daysBetween(f.read.startedAt, f.at) + 1),
    ]..sort((a, b) => a.days.compareTo(b.days));

double median(List<num> sorted) {
  if (sorted.isEmpty) return 0;
  final m = sorted.length ~/ 2;
  return sorted.length.isOdd ? sorted[m].toDouble() : (sorted[m - 1] + sorted[m]) / 2;
}

/// O que ainda há para ler entre os livros que já se tem.
class UnreadPile {
  int books = 0, pages = 0, seconds = 0;

  /// Livros sem número de páginas: ficam fora das contas de páginas e tempo.
  int unsized = 0;
  final Map<String?, int> byLanguage = {};
}

/// Só os de [books], quando vem; se não, a biblioteca inteira.
UnreadPile unreadPile(Snapshot s, {required int fallback, Iterable<BookRow>? books}) {
  final out = UnreadPile();
  // a velocidade só depende do idioma para um livro ainda sem sessões
  final speeds = <String?, ReadingSpeed>{};
  for (final b in books ?? s.books) {
    if (!s.isWaiting(b)) continue;
    out.books++;
    out.byLanguage[b.languageCode] = (out.byLanguage[b.languageCode] ?? 0) + 1;
    final n = b.pageCount;
    if (n == null || n <= 0) {
      out.unsized++;
      continue;
    }
    out.pages += n;
    out.seconds += (speeds[b.languageCode] ??= speedFor(s, b, fallback: fallback)).secondsFor(n);
  }
  return out;
}

/// Mesmo trecho do período anterior: até 23 de dezembro de 2025, se hoje é 23 de
/// dezembro de 2026. Período já encerrado compara com o anterior inteiro.
DateRange previousRange(DateRange r, DateTime now) {
  final a = r.start!, b = r.end!;
  final yearly = b.year - a.year == 1 && a.month == 1 && b.month == 1;
  DateTime back(DateTime d) => yearly ? DateTime(d.year - 1, d.month, d.day) : DateTime(d.year, d.month - 1, d.day);
  final end = r.contains(now) ? back(addDays(now, 1)) : back(b);
  final start = back(a);
  // 31 de março comparado com fevereiro não pode entrar em março
  return DateRange(start, end.isAfter(a) ? a : end);
}

/// Páginas por dia nos últimos 90 dias. Quem começou a registrar há menos tempo divide
/// pelos dias que tem, contando os sem leitura.
double recentPace(Snapshot s, DateTime now) {
  final r = DateRange(addDays(now, -89), addDays(now, 1));
  final events = [for (final e in s.allEvents) if (!e.yearOnly && isKnownDate(e.at) && e.at.isBefore(r.end!)) e.at];
  if (events.isEmpty) return 0;
  final first = events.reduce((a, b) => a.isBefore(b) ? a : b);
  final days = daysBetween(first.isAfter(r.start!) ? first : r.start!, now) + 1;
  // Menos de duas semanas ainda não é um ritmo.
  return totals(s, r).pages / (days < 14 ? 14 : days);
}

/// Altura aproximada de uma pilha com essas páginas, em centímetros (papel comum
/// de livro: cerca de 0,11 mm por folha, duas páginas por folha).
double stackHeightCm(int pages) => pages * .0055;
