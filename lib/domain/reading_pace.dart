import '../data/app_database.dart';
import 'days.dart';
import 'snapshot.dart';

/// De onde saiu a velocidade de leitura usada numa estimativa.
enum SpeedBasis {
  book,

  /// Dita pela pessoa para os livros em geral.
  stated,
  language,
  overall,
  setting,
}

class ReadingSpeed {
  final double pagesPerHour;
  final SpeedBasis basis;
  const ReadingSpeed(this.pagesPerHour, this.basis);

  /// Segundos para ler [pages] páginas.
  int secondsFor(int pages) => (pages / pagesPerHour * 3600).round();
  double get secondsPerPage => 3600 / pagesPerHour;
}

/// Mais do que isto por hora (duas páginas por minuto) não é ler um livro: é folhear,
/// ou ter ligado o cronômetro só para acertar a página. Adultos leem em silêncio cerca
/// de 180 a 260 palavras por minuto (Trauzettel-Klosinski e Dietz, 2012; Brysbaert,
/// 2019) e uma página tem perto de 280: de 40 a 55 páginas por hora. Quem lê muito
/// bem chega a 400 palavras por minuto, umas 85.
const kFastestReading = 120;

/// Tempo cronometrado abaixo do qual não se diz a velocidade de ninguém.
const kLeastTimed = 1800;

/// A sessão serve para medir a velocidade? A de velocidade absurda (cronômetro
/// esquecido, livro folheado) não.
bool measurable(SessionRow x) {
  final n = x.endPage - x.startPage;
  if (n <= 0 || x.seconds < 60) return false;
  final v = n * 3600 / x.seconds;
  return v >= 4 && v <= kFastestReading;
}

/// Páginas por hora medidas nas sessões, ou `null` com registro de menos.
double? measuredSpeed(Iterable<SessionRow> sessions, {int minPages = 25}) {
  var pages = 0, secs = 0;
  for (final x in sessions.where(measurable)) {
    pages += x.endPage - x.startPage;
    secs += x.seconds;
  }
  return pages < minPages || secs < kLeastTimed ? null : pages * 3600 / secs;
}

/// Sem nada medido nem dito: 1 min 30 s por página.
const kTypicalSpeed = 40;

/// Segundos por página que a pessoa disse valer para os livros em geral.
const kPageSecondsKey = 'page_seconds';

/// O mesmo, do jeito que se dizia até a 1.33.
const kPagesPerHourKey = 'pages_per_hour';

/// As velocidades de leitura de uma biblioteca, da mais certa para a mais vaga: a do
/// próprio livro (dita, depois cronometrada); a que a pessoa disse ser a sua; a do
/// idioma, porque ler em alemão não anda como ler em português; a geral; e, sem
/// nada disso, [fallback].
class Paces {
  final Snapshot s;
  final int fallback;
  Paces(this.s, {this.fallback = kTypicalSpeed});

  final _byLanguage = <String, double?>{};

  /// A que a pessoa disse ser a sua.
  static double? stated(Map<String, String> settings) {
    final page = double.tryParse(settings[kPageSecondsKey] ?? '');
    if (page != null && page > 0) return 3600 / page;
    final hour = double.tryParse(settings[kPagesPerHourKey] ?? '');
    return hour != null && hour > 0 ? hour : null;
  }

  /// A dita para este livro. [pages]: o tamanho a usar quando ele não tem número de páginas.
  static double? told(BookRow b, {int? pages}) {
    if (b.pageSeconds case final x? when x > 0) return 3600 / x;
    final n = b.pageCount ?? pages;
    if (b.wholeSeconds case final x? when x > 0 && n != null && n > 0) return n * 3600 / x;
    return null;
  }

  /// Dos livros com tempo dito, a média do tempo por página; sem nenhum, o cronômetro.
  double? _group(bool Function(BookRow b) of) {
    final times = [for (final b in s.books) if (of(b)) if (told(b) case final v?) 3600 / v];
    if (times.isNotEmpty) return 3600 / (times.reduce((a, b) => a + b) / times.length);
    return measuredSpeed(s.sessions.where((x) => switch (s.book(x.bookId)) { final b? => of(b), _ => false }), minPages: 60);
  }

  late final ReadingSpeed general = () {
    if (stated(s.settings) case final v?) return ReadingSpeed(v, SpeedBasis.stated);
    if (_group((_) => true) case final v?) return ReadingSpeed(v, SpeedBasis.overall);
    return ReadingSpeed(fallback.toDouble(), SpeedBasis.setting);
  }();

  ReadingSpeed of(BookRow b, {int? pages}) {
    final own = told(b, pages: pages) ?? measuredSpeed(s.sessionsOf(b.id));
    if (own != null) return ReadingSpeed(own, SpeedBasis.book);
    if (general.basis == SpeedBasis.stated) return general;
    if (b.languageCode case final code?) {
      if (_byLanguage.putIfAbsent(code, () => _group((x) => x.languageCode == code)) case final v?) return ReadingSpeed(v, SpeedBasis.language);
    }
    return general;
  }

  /// Segundos para ler o livro todo; nulo se não há de onde tirar.
  int? whole(BookRow b) => b.wholeSeconds ?? (b.pageCount == null ? null : of(b).secondsFor(b.pageCount!));

  /// Segundos que faltam para terminar.
  int? left(BookRow b) {
    if (b.wholeSeconds case final x?) return (x * (1 - s.progress(b))).round();
    final n = b.pageCount;
    return n == null ? null : of(b).secondsFor(n - s.currentPage(b));
  }
}

/// O livro todo, sabendo que em [percent]% ainda faltam [left] segundos (o que o Kindle mostra).
int wholeFromLeft(int left, int percent) => (left * 100 / (100 - percent.clamp(0, 99))).round();

ReadingSpeed speedFor(Snapshot s, BookRow b, {int fallback = kTypicalSpeed}) => Paces(s, fallback: fallback).of(b);

ReadingSpeed overallSpeed(Snapshot s, {int fallback = kTypicalSpeed}) => Paces(s, fallback: fallback).general;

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
