import '../data/app_database.dart';
import 'days.dart';
import 'snapshot.dart';

/// De onde saiu a velocidade de leitura usada numa estimativa.
enum SpeedBasis { book, language, overall, setting }

class ReadingSpeed {
  final double pagesPerHour;
  final SpeedBasis basis;
  const ReadingSpeed(this.pagesPerHour, this.basis);

  /// Segundos para ler [pages] páginas.
  int secondsFor(int pages) => (pages / pagesPerHour * 3600).round();
}

/// A sessão serve para medir a velocidade? A de velocidade absurda (cronômetro
/// esquecido, livro folheado) não.
bool measurable(SessionRow x) {
  final n = x.endPage - x.startPage;
  if (n <= 0 || x.seconds < 60) return false;
  final v = n * 3600 / x.seconds;
  return v >= 4 && v <= 400;
}

/// Páginas por hora medidas nas sessões, ou `null` com registro de menos.
double? measuredSpeed(Iterable<SessionRow> sessions, {int minPages = 25}) {
  var pages = 0, secs = 0;
  for (final x in sessions.where(measurable)) {
    pages += x.endPage - x.startPage;
    secs += x.seconds;
  }
  return pages < minPages ? null : pages * 3600 / secs;
}

/// Velocidade esperada para um livro: a dele; senão a do idioma; senão a geral;
/// senão a das configurações. Ler em alemão não anda como ler em português.
ReadingSpeed speedFor(Snapshot s, BookRow b, {required int fallback}) {
  final own = measuredSpeed(s.sessionsOf(b.id));
  if (own != null) return ReadingSpeed(own, SpeedBasis.book);
  if (b.languageCode != null) {
    final lang = measuredSpeed(s.sessions.where((x) => s.book(x.bookId)?.languageCode == b.languageCode), minPages: 60);
    if (lang != null) return ReadingSpeed(lang, SpeedBasis.language);
  }
  return overallSpeed(s, fallback: fallback);
}

/// A velocidade geral da pessoa: a que o cronômetro mediu; sem ela, a das configurações.
ReadingSpeed overallSpeed(Snapshot s, {required int fallback}) {
  final all = measuredSpeed(s.sessions, minPages: 60);
  return all != null ? ReadingSpeed(all, SpeedBasis.overall) : ReadingSpeed(fallback.toDouble(), SpeedBasis.setting);
}

/// Páginas por dia nas últimas duas semanas (ou desde o começo, se mais novo).
double recentPagesPerDay(Snapshot s, BookRow b, DateTime now) {
  final r = s.latestRead(b.id);
  if (r == null) return 0;
  final from = addDays(now, -13);
  var pages = 0;
  DateTime? first;
  for (final e in s.eventsOf(r)) {
    if (!e.dated || e.at.isBefore(from)) continue;
    pages += e.pages;
    if (first == null || e.at.isBefore(first)) first = e.at;
  }
  if (first == null || pages <= 0) return 0;
  final start = startKnown(r) && r.startedAt.isAfter(from) ? r.startedAt : from;
  final days = daysBetween(start.isBefore(first) ? start : first, now) + 1;
  return pages / days;
}

/// Dia em que o livro termina no ritmo recente; `null` sem ritmo ou sem total.
DateTime? finishForecast(Snapshot s, BookRow b, DateTime now) {
  final total = b.pageCount;
  if (total == null) return null;
  final left = total - s.currentPage(b);
  final perDay = recentPagesPerDay(s, b, now);
  if (left <= 0 || perDay <= 0) return null;
  final days = (left / perDay).ceil();
  return days > 730 ? null : addDays(now, days);
}
