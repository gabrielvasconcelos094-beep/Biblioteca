import '../data/app_database.dart';
import 'book_history.dart';
import 'snapshot.dart';
import 'stats.dart';

/// O rastro de uma leitura no calendário: do primeiro ao último dia que se
/// conhece, com o que foi lido em cada um.
class BookTrail {
  final BookRow book;
  final ReadRow read;

  /// Primeiro e último dia (inclusive), sem recorte do mês.
  final DateTime from, to;

  /// Dias com leitura registrada e as páginas de cada um (0 = só tempo, ou só a
  /// conclusão).
  final Map<DateTime, int> days;
  const BookTrail({required this.book, required this.read, required this.from, required this.to, required this.days});

  /// Dia em que o livro terminou, se terminou.
  DateTime? get finished => finishDay(read);

  int pagesIn(DateRange r) => days.entries.fold(0, (a, e) => r.contains(e.key) ? a + e.value : a);
  int daysIn(DateRange r) => days.keys.where(r.contains).length;
}

/// Leituras que passam por [r], da que começou antes à que começou depois.
/// Uma leitura parada termina no último dia lido: sem registro, sem rastro.
List<BookTrail> bookTrails(Snapshot s, DateRange r) {
  final out = <BookTrail>[];
  for (final read in s.reads) {
    final book = s.book(read.bookId);
    if (book == null) continue;
    final days = <DateTime, int>{};
    for (final e in s.eventsOf(read)) {
      if (e.dated && e.pages > 0) days.update(dayOf(e.at), (n) => n + e.pages, ifAbsent: () => e.pages);
    }
    for (final x in s.sessionsOf(book.id)) {
      if (x.readId == read.id) days.putIfAbsent(dayOf(x.startedAt), () => 0);
    }
    for (final m in s.marksOf(book.id)) {
      if (m.readId == read.id && readWithoutPages(s, book, m)) days.putIfAbsent(dayOf(m.at), () => 0);
    }
    final done = finishDay(read);
    if (done != null) days.putIfAbsent(done, () => 0);
    if (startKnown(read)) {
      // O começo entra no rastro mesmo sem página registrada naquele dia.
    } else if (days.isEmpty) {
      continue;
    }
    var from = startKnown(read) ? dayOf(read.startedAt) : days.keys.first;
    var to = from;
    for (final d in days.keys) {
      if (d.isBefore(from)) from = d;
      if (d.isAfter(to)) to = d;
    }
    if (done != null) to = done;
    if (r.end != null && !from.isBefore(r.end!) || r.start != null && to.isBefore(r.start!)) continue;
    out.add(BookTrail(book: book, read: read, from: from, to: to, days: days));
  }
  out.sort((a, b) {
    final c = a.from.compareTo(b.from);
    return c != 0 ? c : a.to.compareTo(b.to);
  });
  return out;
}

/// Uma faixa por leitura, sem duas na mesma faixa no mesmo dia. Usa o menor
/// número de faixas possível.
List<int> trailLanes(List<BookTrail> trails) {
  final last = <DateTime>[]; // último dia ocupado de cada faixa
  return [
    for (final t in trails)
      () {
        var lane = last.indexWhere((d) => d.isBefore(t.from));
        if (lane < 0) {
          lane = last.length;
          last.add(t.to);
        } else {
          last[lane] = t.to;
        }
        return lane;
      }(),
  ];
}

/// O que se sabe de um dia: páginas, tempo e livros terminados.
class DayRecord {
  final int pages, seconds;
  final List<BookRow> finished;
  const DayRecord(this.pages, this.seconds, this.finished);
  bool get isEmpty => pages == 0 && seconds == 0 && finished.isEmpty;
}

/// Os dias de leitura de [r], os mesmos de [activeDays]: o que só tem uma porcentagem
/// anotada também está aqui, sem páginas.
Map<DateTime, DayRecord> dayRecords(Snapshot s, DateRange r) {
  final pages = pagesPerDay(s, r), secs = secondsPerDay(s, r), done = finishedByDay(s, r);
  return {
    for (final d in {...pages.keys, ...secs.keys, ...done.keys, ...activeDays(s).where(r.contains)}) d: DayRecord(pages[d] ?? 0, secs[d] ?? 0, done[d] ?? const []),
  };
}

/// Quantas páginas fazem um dia cheio para esta pessoa: o dobro do dia comum
/// dela. É o tom mais forte do calendário.
int fullDay(Map<DateTime, DayRecord> days) {
  final n = [for (final d in days.values) if (d.pages > 0) d.pages];
  if (n.isEmpty) return 40;
  final twice = 2 * n.reduce((a, b) => a + b) ~/ n.length;
  return twice < 20 ? 20 : twice;
}

/// Intensidade do dia, de 0 a 1. Sem páginas, o tempo conta por elas.
double dayHeat(DayRecord? d, int full, {double pagesPerHour = 40}) {
  if (d == null) return 0;
  // Leu-se, e não se sabe quanto: o tom mais claro.
  if (d.isEmpty) return .12;
  final n = d.pages > 0 ? d.pages : d.seconds / 3600 * pagesPerHour;
  return n <= 0 ? 0 : (n / full).clamp(.12, 1).toDouble();
}

/// O que aconteceu em [day], livro por livro: histórico e notas escritas.
List<({BookRow book, List<HistoryEntry> entries, int notes})> dayStory(Snapshot s, DateTime day) {
  final r = DateRange.day(day);
  final out = <({BookRow book, List<HistoryEntry> entries, int notes})>[];
  for (final b in s.books) {
    final entries = [for (final e in bookHistory(s, b.id)) if (e.at != null && r.contains(e.at!) && !(e is ReadEnded && e.read.yearOnly) && !(e is PageMarked && e.yearOnly)) e].reversed.toList();
    final notes = s.notesOf(b.id).where((n) => r.contains(n.createdAt)).length;
    if (entries.isNotEmpty || notes > 0) out.add((book: b, entries: entries, notes: notes));
  }
  return out..sort((a, b) => b.entries.length.compareTo(a.entries.length));
}
