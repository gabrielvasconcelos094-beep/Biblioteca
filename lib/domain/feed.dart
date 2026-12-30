import '../data/app_database.dart';
import 'book_history.dart';
import 'medals.dart';
import 'snapshot.dart';
import 'stats.dart';

/// O que se passou num dia com um livro, com medalhas ou com o acervo: um cartão do
/// Feed. Tudo sai do que já está registrado; nada é guardado à parte.
sealed class FeedItem {
  final DateTime day;
  const FeedItem(this.day);
}

/// Um livro num dia: o que andou, o que se escreveu, se começou ou terminou.
final class FeedBook extends FeedItem {
  final BookRow book;

  /// Do primeiro acontecimento do dia ao último.
  final List<HistoryEntry> entries;
  final List<NoteRow> notes;
  final int pages, seconds;
  const FeedBook(super.day, this.book, this.entries, this.notes, {required this.pages, required this.seconds});

  ReadEnded? get ended => entries.whereType<ReadEnded>().lastOrNull;
  bool get finished => ended?.read.status == 'done';
  ReadStarted? get started => entries.whereType<ReadStarted>().lastOrNull;
  List<HistoryEntry> get written => [for (final e in entries) if (e.written) e];
  bool get read => entries.any((e) => e is SessionDone || e is PageMarked || e is ReadEnded || e is ReadStarted);
}

/// Medalhas ganhas no dia.
final class FeedMedals extends FeedItem {
  final List<MedalState> medals;
  const FeedMedals(super.day, this.medals);
}

/// Livros que entraram na biblioteca no dia.
final class FeedAdded extends FeedItem {
  final List<BookRow> books;
  const FeedAdded(super.day, this.books);
}

/// O fecho de um mês que já acabou, no alto dele.
final class FeedMonth extends FeedItem {
  final Metrics total;

  /// Dias do mês com leitura.
  final int days;
  const FeedMonth(super.day, this.total, this.days);
}

enum FeedFilter {
  all('Tudo'),
  finished('Terminados'),
  written('Anotações'),
  medals('Medalhas');

  final String label;
  const FeedFilter(this.label);
}

/// Toda a atividade, do dia mais recente ao mais antigo.
List<FeedItem> feed(Snapshot s, DateTime now, {FeedFilter only = FeedFilter.all}) {
  final today = dayOf(now);
  final by = <DateTime, List<FeedItem>>{};
  void put(FeedItem i) {
    if (isKnownDate(i.day) && !i.day.isAfter(today)) (by[i.day] ??= []).add(i);
  }

  if (only != FeedFilter.medals) {
    final pages = <(int, DateTime), int>{};
    for (final e in s.allEvents) {
      if (e.dated && !e.yearOnly) pages.update((e.bookId, dayOf(e.at)), (n) => n + e.pages, ifAbsent: () => e.pages);
    }
    for (final b in s.books) {
      final days = <DateTime, (List<HistoryEntry>, List<NoteRow>)>{};
      for (final e in bookHistory(s, b.id).reversed) {
        final at = e.at;
        if (at == null || !isKnownDate(at) || e is ReadEnded && e.read.yearOnly || e is PageMarked && e.yearOnly) continue;
        (days[dayOf(at)] ??= ([], [])).$1.add(e);
      }
      for (final n in s.notesOf(b.id)) {
        (days[dayOf(n.createdAt)] ??= ([], [])).$2.add(n);
      }
      for (final MapEntry(key: day, value: (entries, notes)) in days.entries) {
        final item = FeedBook(day, b, entries, notes,
            pages: pages[(b.id, day)] ?? 0, seconds: entries.whereType<SessionDone>().fold(0, (a, e) => a + e.session.seconds));
        if (only == FeedFilter.finished && !item.finished) continue;
        if (only == FeedFilter.written && item.written.isEmpty && notes.isEmpty) continue;
        put(item);
      }
    }
  }
  if (only == FeedFilter.all || only == FeedFilter.medals) {
    final won = <DateTime, List<MedalState>>{};
    for (final m in medalStates(s)) {
      if (m.won case MedalMark(at: final at?, yearOnly: false)) (won[dayOf(at)] ??= []).add(m);
    }
    won.forEach((d, l) => put(FeedMedals(d, l)));
  }
  if (only == FeedFilter.all) {
    final added = <DateTime, List<BookRow>>{};
    for (final b in s.books) {
      (added[dayOf(b.createdAt)] ??= []).add(b);
    }
    added.forEach((d, l) => put(FeedAdded(d, l)));
  }

  int rank(FeedItem i) => switch (i) { FeedBook(finished: true) => 0, FeedMedals() => 1, FeedBook(read: true) => 2, FeedBook() => 3, FeedAdded() => 4, FeedMonth() => -1 };
  final days = by.keys.toList()..sort((a, b) => b.compareTo(a));
  final readIn = <(int, int), int>{};
  if (only == FeedFilter.all) {
    for (final d in activeDays(s)) {
      readIn.update((d.year, d.month), (n) => n + 1, ifAbsent: () => 1);
    }
  }
  final out = <FeedItem>[];
  (int, int)? month;
  for (final d in days) {
    if (only == FeedFilter.all && month != (d.year, d.month)) {
      month = (d.year, d.month);
      final past = d.year < now.year || d.month < now.month;
      final t = past ? totals(s, DateRange.month(d.year, d.month)) : null;
      if (t != null && (t.pages > 0 || t.books > 0 || t.seconds > 0)) {
        out.add(FeedMonth(d, t, readIn[month] ?? 0));
      }
    }
    final items = by[d]!;
    // Ordena sem trocar de lugar o que empata.
    out.addAll([for (var r = 0; r <= 4; r++) ...items.where((i) => rank(i) == r)]);
  }
  return out;
}

/// Os últimos livros em que se leu, do mais recente ao mais antigo.
List<BookRow> recentBooks(Snapshot s, DateTime now, {required int max}) {
  final last = <int, DateTime>{};
  void see(int id, DateTime at) {
    if (!at.isAfter(now) && (last[id]?.isBefore(at) ?? true)) last[id] = at;
  }

  for (final e in s.allEvents) {
    if (e.dated && !e.yearOnly) see(e.bookId, e.at);
  }
  for (final x in s.sessions) {
    see(x.bookId, x.startedAt);
  }
  final ids = last.keys.toList()..sort((a, b) => last[b]!.compareTo(last[a]!));
  return [for (final id in ids.take(max)) ?s.book(id)];
}

/// O ritmo recente, para o Feed.
class Rhythm {
  /// Um valor por dia, do mais antigo a hoje: páginas ou, sem elas, minutos.
  final List<int> days;
  final bool inPages;

  /// Os últimos sete dias e os sete anteriores.
  final int week, before;
  final Streak streak;

  /// Quando se costuma ler, em palavras; nulo = há pouco registro para dizer.
  final String? habit;
  const Rhythm(this.days, {required this.inPages, required this.week, required this.before, required this.streak, this.habit});
  bool get empty => days.every((d) => d == 0);
}

Rhythm rhythm(Snapshot s, DateTime now, {int span = 28}) {
  final first = addDays(now, 1 - span);
  final r = DateRange(first, addDays(now, 1));
  final pages = pagesPerDay(s, r);
  final inPages = pages.isNotEmpty;
  final by = inPages ? pages : {for (final e in secondsPerDay(s, r).entries) e.key: (e.value / 60).round()};
  final days = [for (var i = 0; i < span; i++) by[addDays(first, i)] ?? 0];
  int sum(Iterable<int> l) => l.fold(0, (a, b) => a + b);
  return Rhythm(days,
      inPages: inPages, week: sum(days.skip(span - 7)), before: sum(days.skip(span - 14).take(7)), streak: streak(s, now), habit: readingHabit(s, now));
}

/// "Você costuma ler aos domingos, à noite": nos últimos três meses, se algum dia e
/// algum turno se destacam de verdade.
String? readingHabit(Snapshot s, DateTime now) {
  const names = ['às segundas', 'às terças', 'às quartas', 'às quintas', 'às sextas', 'aos sábados', 'aos domingos'];
  final from = addDays(now, -90);
  final week = List.filled(7, 0);
  for (final d in activeDays(s)) {
    if (!d.isBefore(from) && !d.isAfter(now)) week[d.weekday - 1]++;
  }
  final total = week.fold(0, (a, b) => a + b);
  final best = week.indexOf(week.reduce((a, b) => a > b ? a : b));
  final day = total >= 12 && week[best] / total >= .2 && week.where((n) => n == week[best]).length == 1 ? names[best] : null;

  final turn = <String, int>{};
  for (final x in s.sessions) {
    if (x.startedAt.isBefore(from) || x.startedAt.isAfter(now)) continue;
    final h = x.startedAt.hour;
    turn.update(h < 5 ? 'de madrugada' : h < 12 ? 'de manhã' : h < 18 ? 'à tarde' : 'à noite', (n) => n + 1, ifAbsent: () => 1);
  }
  final sessions = turn.values.fold(0, (a, b) => a + b);
  final top = turn.isEmpty ? null : turn.entries.reduce((a, b) => b.value > a.value ? b : a);
  final when = top != null && sessions >= 8 && top.value / sessions >= .45 ? top.key : null;
  return switch ((day, when)) {
    (null, null) => null,
    (final d?, null) => 'Você lê mais $d.',
    (null, final w?) => 'Você costuma ler $w.',
    (final d?, final w?) => 'Você costuma ler $w, e lê mais $d.',
  };
}
