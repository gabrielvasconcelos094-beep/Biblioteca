import '../data/app_database.dart';
import 'days.dart';
import 'reading_events.dart';
import 'snapshot.dart';

export 'days.dart';

/// Intervalo [start, end) — `null` em qualquer ponta = aberto.
class DateRange {
  final DateTime? start;
  final DateTime? end;
  const DateRange(this.start, this.end);
  const DateRange.all() : this(null, null);
  bool contains(DateTime d) =>
      (start == null || !d.isBefore(start!)) && (end == null || d.isBefore(end!));

  /// Só se sabe o ano de [d]: o período tem de conter esse ano inteiro.
  bool containsYearOf(DateTime d) =>
      (start == null || !start!.isAfter(DateTime(d.year))) && (end == null || !end!.isBefore(DateTime(d.year + 1)));

  /// A leitura [r] terminou neste período?
  /// A que não tem data de término só entra na conta de todos os tempos.
  bool finished(ReadRow r) =>
      r.status == 'done' &&
      switch (r.finishedAt) {
        null => start == null && end == null,
        final at => r.yearOnly ? containsYearOf(at) : contains(at),
      };

  /// As páginas de [e] foram lidas neste período?
  bool hasEvent(PageEvent e) => e.yearOnly ? containsYearOf(e.at) : contains(e.at);
  static DateRange year(int y) => DateRange(DateTime(y), DateTime(y + 1));
  static DateRange month(int y, int m) => DateRange(DateTime(y, m), DateTime(y, m + 1));
  static DateRange day(DateTime d) => DateRange(dayOf(d), addDays(d, 1));
}

/// Métricas de um grupo (idioma, mês…). Definições:
/// - **livros**: leituras concluídas (`done`) com `finishedAt` no período; em todos os
///   tempos, também as que não têm data de término;
/// - **páginas**: avanços das leituras no período ([Snapshot.eventsOf]: sessões,
///   "estou na página…" e o que faltava registrar quando o livro foi concluído),
///   sem contar duas vezes a mesma página;
/// - **segundos**: soma das sessões do período.
class Metrics {
  int books = 0;
  int pages = 0;
  int seconds = 0;
  double get hours => seconds / 3600;
  Metrics operator +(Metrics o) => Metrics()
    ..books = books + o.books
    ..pages = pages + o.pages
    ..seconds = seconds + o.seconds;
}

class LangStat {
  final String? code; // null = idioma não informado
  final Metrics m;
  const LangStat(this.code, this.m);
}

/// Contribuição de cada livro no período.
Metrics bookMetrics(Snapshot s, BookRow b, DateRange r) {
  final m = Metrics();
  for (final read in s.readsOf(b.id)) {
    if (r.finished(read)) m.books++;
    for (final e in s.eventsOf(read)) {
      if (r.hasEvent(e)) m.pages += e.pages;
    }
  }
  if (m.pages < 0) m.pages = 0; // correção para trás num mês, avanço em outro
  for (final ses in s.sessionsOf(b.id)) {
    if (r.contains(ses.startedAt)) m.seconds += ses.seconds;
  }
  return m;
}

/// Totais por idioma no período, ordenados por livros (depois páginas).
List<LangStat> languageStats(Snapshot s, DateRange r) {
  final by = <String?, Metrics>{};
  for (final b in s.books) {
    final m = bookMetrics(s, b, r);
    if (m.books == 0 && m.pages == 0 && m.seconds == 0) continue;
    by[b.languageCode] = (by[b.languageCode] ?? Metrics()) + m;
  }
  final l = [for (final e in by.entries) LangStat(e.key, e.value)];
  l.sort((a, b) {
    final c = b.m.books.compareTo(a.m.books);
    return c != 0 ? c : b.m.pages.compareTo(a.m.pages);
  });
  return l;
}

/// Distribuição mensal de um ano: mês (1–12) → idioma → métricas.
Map<int, Map<String?, Metrics>> monthlyByLanguage(Snapshot s, int year) {
  final out = <int, Map<String?, Metrics>>{for (var m = 1; m <= 12; m++) m: {}};
  for (var month = 1; month <= 12; month++) {
    final r = DateRange.month(year, month);
    for (final b in s.books) {
      final m = bookMetrics(s, b, r);
      if (m.books == 0 && m.pages == 0 && m.seconds == 0) continue;
      out[month]![b.languageCode] = (out[month]![b.languageCode] ?? Metrics()) + m;
    }
  }
  return out;
}

/// Distribuição anual: ano → idioma → métricas (todos os anos com atividade).
Map<int, Map<String?, Metrics>> yearlyByLanguage(Snapshot s) {
  final years = activityYears(s);
  return {
    for (final y in years)
      y: {for (final l in languageStats(s, DateRange.year(y))) l.code: l.m},
  };
}

/// Anos com alguma atividade, do mais recente ao mais antigo.
List<int> activityYears(Snapshot s) {
  final ys = <int>{};
  for (final ses in s.sessions) {
    ys.add(ses.startedAt.year);
  }
  for (final e in s.allEvents) {
    if (e.pages > 0 && isKnownDate(e.at)) ys.add(e.at.year);
  }
  for (final r in s.reads) {
    if (r.status == 'done' && r.finishedAt != null) ys.add(r.finishedAt!.year);
  }
  return ys.toList()..sort((a, b) => b.compareTo(a));
}

/// Totais gerais no período.
Metrics totals(Snapshot s, DateRange r) => s.once(('totais', r.start, r.end), () {
      if (r.start case final a? when r.end == DateTime(a.year, a.month + 1) && a == DateTime(a.year, a.month)) {
        return s.once('por mês', () => _byMonth(s))[(a.year, a.month)] ?? Metrics();
      }
      var t = Metrics();
      for (final b in s.books) {
        t = t + bookMetrics(s, b, r);
      }
      return t;
    });

/// O mesmo que [totals] de cada mês, numa passada só: o Feed e a meta pedem dezenas deles.
Map<(int, int), Metrics> _byMonth(Snapshot s) {
  final out = <(int, int), Metrics>{};
  Metrics at(DateTime d) => out[(d.year, d.month)] ??= Metrics();
  for (final b in s.books) {
    final pages = <(int, int), int>{};
    for (final read in s.readsOf(b.id)) {
      if (read.status == 'done' && !read.yearOnly) {
        if (read.finishedAt case final d?) at(d).books++;
      }
      for (final e in s.eventsOf(read)) {
        if (!e.yearOnly) pages.update((e.at.year, e.at.month), (n) => n + e.pages, ifAbsent: () => e.pages);
      }
    }
    for (final e in pages.entries) {
      if (e.value > 0) (out[e.key] ??= Metrics()).pages += e.value;
    }
    for (final x in s.sessionsOf(b.id)) {
      at(x.startedAt).seconds += x.seconds;
    }
  }
  return out;
}

/// Um avanço em % num livro de que não se sabe o número de páginas: o dia foi de
/// leitura, mesmo sem dizer quantas.
bool readWithoutPages(Snapshot s, BookRow b, PageMarkRow m) =>
    m.readId != null && !m.undated && (m.percent ?? 0) > 0 && b.pageCount == null && !yearOnlyMark(s.readsOf(b.id), m);

/// Dias com leitura: sessão, página registrada naquele dia ou livro concluído.
/// Quem só anota "estou na página 142" também mantém a sequência.
Set<DateTime> activeDays(Snapshot s) => s.once('dias', () => Set.unmodifiable(_activeDays(s)));

Set<DateTime> _activeDays(Snapshot s) {
  final d = <DateTime>{};
  for (final ses in s.sessions) {
    d.add(dayOf(ses.startedAt));
  }
  for (final e in s.allEvents) {
    if (e.dated && e.pages > 0) d.add(dayOf(e.at));
  }
  for (final m in s.marks) {
    if (s.book(m.bookId) case final b? when readWithoutPages(s, b, m)) d.add(dayOf(m.at));
  }
  for (final r in s.reads) {
    if (finishDay(r) case final day?) d.add(day);
  }
  return d;
}

class Streak {
  final int current;
  final int best;
  const Streak(this.current, this.best);
}

/// Sequência atual (válida se a última atividade foi hoje ou ontem) e a melhor.
Streak streak(Snapshot s, DateTime now) {
  final days = activeDays(s).toList()..sort();
  if (days.isEmpty) return const Streak(0, 0);
  var best = 1, run = 1;
  for (var i = 1; i < days.length; i++) {
    run = daysBetween(days[i - 1], days[i]) == 1 ? run + 1 : 1;
    if (run > best) best = run;
  }
  final gap = daysBetween(days.last, now);
  var cur = 0;
  if (gap <= 1) {
    cur = 1;
    for (var i = days.length - 1; i > 0; i--) {
      if (daysBetween(days[i - 1], days[i]) == 1) {
        cur++;
      } else {
        break;
      }
    }
  }
  return Streak(cur, best);
}

/// Segundos lidos por dia dentro do intervalo.
Map<DateTime, int> secondsPerDay(Snapshot s, DateRange r) {
  final m = <DateTime, int>{};
  for (final ses in s.sessions) {
    if (r.contains(ses.startedAt)) {
      final d = dayOf(ses.startedAt);
      m[d] = (m[d] ?? 0) + ses.seconds;
    }
  }
  return m;
}

/// Páginas lidas por dia (só as que têm dia conhecido).
Map<DateTime, int> pagesPerDay(Snapshot s, DateRange r) {
  final m = <DateTime, int>{};
  for (final e in s.allEvents) {
    if (e.dated && r.contains(e.at)) {
      final d = dayOf(e.at);
      m[d] = (m[d] ?? 0) + e.pages;
    }
  }
  m.removeWhere((_, v) => v <= 0);
  return m;
}

/// Livros concluídos por dia (para o calendário com capas).
Map<DateTime, List<BookRow>> finishedByDay(Snapshot s, DateRange r) {
  final m = <DateTime, List<BookRow>>{};
  for (final rd in s.reads) {
    final day = finishDay(rd);
    if (day != null && r.contains(rd.finishedAt!)) {
      final b = s.book(rd.bookId);
      if (b != null) m.putIfAbsent(day, () => []).add(b);
    }
  }
  return m;
}

/// Metas: segundos lidos hoje e livros concluídos no ano.
int secondsToday(Snapshot s, DateTime now) => secondsPerDay(s, DateRange.day(now))[dayOf(now)] ?? 0;
int pagesToday(Snapshot s, DateTime now) => pagesPerDay(s, DateRange.day(now))[dayOf(now)] ?? 0;

int booksDoneInYear(Snapshot s, int year) => totals(s, DateRange.year(year)).books;
