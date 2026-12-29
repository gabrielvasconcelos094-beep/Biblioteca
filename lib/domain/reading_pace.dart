import 'dart:math' as math;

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

/// Mais do que isto por hora (duas páginas por minuto) não é ler um livro: é folhear,
/// ou ter ligado o cronômetro só para acertar a página. Adultos leem em silêncio cerca
/// de 180 a 260 palavras por minuto (Trauzettel-Klosinski e Dietz, 2012; Brysbaert,
/// 2019) e uma página tem perto de 280: de 40 a 55 páginas por hora. Quem lê muito
/// bem chega a 400 palavras por minuto, umas 85.
const kFastestReading = 120;

/// Tempo registrado abaixo do qual não se diz a velocidade de ninguém.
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

/// Quando um livro termina, pelo que a pessoa registrou.
class FinishForecast {
  final DateTime day;
  final double pagesPerDay;

  /// O ritmo é deste livro; falso = veio dos últimos que ela terminou.
  final bool own;
  const FinishForecast(this.day, this.pagesPerDay, {required this.own});
}

/// Os dias que contam no ritmo de um livro.
const _window = 28;

/// Um dia de uma semana atrás pesa metade do de hoje: quem acelera ou desacelera vê
/// a previsão acompanhar.
const _halfLife = 7;

/// Parado há mais do que isto, o livro não tem ritmo.
const _asleep = 14;

/// Quantos dias de leitura valem os livros anteriores: no começo de um livro, um dia
/// muito bom (ou muito ruim) não decide a previsão sozinho.
const _priorDays = 3;

/// As páginas por dia nos últimos livros terminados com início e fim conhecidos: a
/// do meio, entre até cinco. No idioma de [b], se há ao menos dois; `null` com menos
/// de dois livros. Os marcados num dia só ficam de fora: quase sempre é registro
/// feito depois.
double? pastPagesPerDay(Snapshot s, BookRow b, DateTime now) {
  final all = <(DateTime, double, String?)>[];
  for (final r in s.reads) {
    final end = r.finishedAt, x = s.book(r.bookId), n = x?.pageCount;
    if (r.status != 'done' || end == null || r.yearOnly || !startKnown(r) || !isKnownDate(end) || n == null || n <= 0) continue;
    final days = daysBetween(r.startedAt, end) + 1;
    if (days < 2 || end.isAfter(now) || daysBetween(end, now) > 365) continue;
    all.add((end, n / days, x!.languageCode));
  }
  all.sort((a, c) => c.$1.compareTo(a.$1));
  final same = [for (final x in all) if (x.$3 == b.languageCode) x];
  final last = [for (final x in (same.length >= 2 ? same : all).take(5)) x.$2]..sort();
  if (last.length < 2) return null;
  final m = last.length ~/ 2;
  return last.length.isOdd ? last[m] : (last[m - 1] + last[m]) / 2;
}

/// O ritmo do livro em leitura. Os dias parados contam; o de hoje, só depois de se
/// ler. O que se registrou de uma vez, depois de uns dias, foi lido ao longo deles.
({double perDay, bool own})? readingRhythm(Snapshot s, BookRow b, DateTime now) {
  final r = s.latestRead(b.id);
  if (r == null) return null;
  final started = startKnown(r) ? r.startedAt : null;
  final byAge = List<double>.filled(_window, 0); // 0 = hoje
  var last = started, oldest = started == null ? -1 : daysBetween(started, now);
  var some = false;
  for (final e in s.eventsOf(r)) {
    // "Já tinha lido até aqui": não diz quando, mas é dali que se segue.
    final loose = !e.dated && e.since == null;
    final end = daysBetween(e.at, now);
    if (!loose && !e.yearOnly && end >= 0) {
      // Do dia seguinte ao último registro (ou do dia em que se começou) até este.
      var from = last == null ? end : daysBetween(last, now) - (some || last != started ? 1 : 0);
      if (from < end || e.pages < 0) from = end;
      for (var d = end; d <= from; d++) {
        if (d < _window) byAge[d] += e.pages / (from - end + 1);
      }
      if (from > oldest) oldest = from;
      some = true;
    }
    if (last == null || e.at.isAfter(last)) last = e.at;
  }
  if (last == null || daysBetween(last, now) > _asleep) return null;
  final first = byAge[0] > 0 ? 0 : 1;
  var pages = 0.0, days = 0.0;
  for (var d = first; d <= oldest && d < _window; d++) {
    final w = math.pow(.5, d / _halfLife).toDouble();
    pages += byAge[d] * w;
    days += w;
  }
  if (pages < 0) pages = 0;
  final past = pastPagesPerDay(s, b, now);
  if (past == null) return pages > 0 && days > 0 ? (perDay: pages / days, own: true) : null;
  return (perDay: (pages + past * _priorDays) / (days + _priorDays), own: pages > 0);
}

/// O dia em que o livro termina no ritmo dela; `null` sem ritmo ou sem total.
FinishForecast? finishForecast(Snapshot s, BookRow b, DateTime now) {
  final total = b.pageCount;
  if (total == null) return null;
  final left = total - s.currentPage(b);
  final pace = readingRhythm(s, b, now);
  if (left <= 0 || pace == null || pace.perDay <= 0) return null;
  final days = (left / pace.perDay).ceil();
  if (days > 730) return null;
  // Sem leitura hoje, o dia de hoje ainda está inteiro.
  final r = s.latestRead(b.id)!;
  final readToday = s.eventsOf(r).any((e) => e.dated && e.pages > 0 && dayOf(e.at) == dayOf(now));
  return FinishForecast(addDays(now, readToday ? days : days - 1), pace.perDay, own: pace.own);
}

/// "No seu ritmo, umas 12 páginas por dia, termina por volta de 9 de janeiro."
String forecastLine(FinishForecast f, String day) {
  final n = f.pagesPerDay.round();
  final many = n < 1 ? 'menos de uma página' : n == 1 ? 'cerca de 1 página' : 'cerca de $n páginas';
  return '${f.own ? 'No seu ritmo' : 'No ritmo dos seus últimos livros'}, $many por dia, termina ${day == 'hoje' || day == 'amanhã' ? day : 'por volta de $day'}.';
}
