import '../data/app_database.dart';
import 'goals.dart';
import 'review.dart';
import 'series.dart';
import 'snapshot.dart';
import 'stats.dart';

enum MedalKind { books, pages, hours, streak, sitting, thick, marathon, reread, series, goal, languages, notes, recall, owned, placed }

/// Uma medalha: o que se conta e até quanto. [tier] 0 bronze, 1 prata, 2 ouro.
class Medal {
  final MedalKind kind;
  final int goal, tier;
  final String title, how;
  const Medal(this.kind, this.goal, this.tier, this.title, this.how);
  String get id => '${kind.name}-$goal';
}

const kMedals = <Medal>[
  Medal(MedalKind.books, 1, 0, 'Primeiro livro', 'Termine um livro'),
  Medal(MedalKind.books, 5, 0, 'Leitura frequente', 'Termine 5 livros'),
  Medal(MedalKind.books, 10, 1, 'Dez livros', 'Termine 10 livros'),
  Medal(MedalKind.books, 25, 1, 'Estante cheia', 'Termine 25 livros'),
  Medal(MedalKind.books, 50, 1, 'Meia centena', 'Termine 50 livros'),
  Medal(MedalKind.books, 100, 2, 'Centena', 'Termine 100 livros'),
  Medal(MedalKind.books, 250, 2, 'Parede de livros', 'Termine 250 livros'),
  Medal(MedalKind.books, 500, 2, 'Meio milhar', 'Termine 500 livros'),
  Medal(MedalKind.pages, 1000, 0, 'Mil páginas', 'Leia 1.000 páginas'),
  Medal(MedalKind.pages, 5000, 0, 'Cinco mil páginas', 'Leia 5.000 páginas'),
  Medal(MedalKind.pages, 10000, 1, 'Dez mil páginas', 'Leia 10.000 páginas'),
  Medal(MedalKind.pages, 25000, 1, 'Resma após resma', 'Leia 25.000 páginas'),
  Medal(MedalKind.pages, 50000, 2, 'Cinquenta mil', 'Leia 50.000 páginas'),
  Medal(MedalKind.pages, 100000, 2, 'Cem mil páginas', 'Leia 100.000 páginas'),
  Medal(MedalKind.hours, 10, 0, 'Dez horas', 'Some 10 horas de leitura registradas'),
  Medal(MedalKind.hours, 50, 0, 'Cinquenta horas', 'Some 50 horas de leitura registradas'),
  Medal(MedalKind.hours, 100, 1, 'Cem horas', 'Some 100 horas de leitura registradas'),
  Medal(MedalKind.hours, 250, 1, 'Dez dias lendo', 'Some 250 horas de leitura registradas'),
  Medal(MedalKind.hours, 500, 2, 'Quinhentas horas', 'Some 500 horas de leitura registradas'),
  Medal(MedalKind.streak, 3, 0, 'Três dias seguidos', 'Leia 3 dias seguidos'),
  Medal(MedalKind.streak, 7, 0, 'Semana inteira', 'Leia 7 dias seguidos'),
  Medal(MedalKind.streak, 30, 1, 'Um mês sem falhar', 'Leia 30 dias seguidos'),
  Medal(MedalKind.streak, 100, 2, 'Cem dias', 'Leia 100 dias seguidos'),
  Medal(MedalKind.streak, 365, 2, 'Um ano inteiro', 'Leia 365 dias seguidos'),
  Medal(MedalKind.sitting, 1, 1, 'De uma vez', 'Comece e termine um livro no mesmo dia'),
  Medal(MedalKind.thick, 500, 0, 'Calhamaço', 'Termine um livro de 500 páginas'),
  Medal(MedalKind.thick, 1000, 2, 'Tijolo', 'Termine um livro de 1.000 páginas'),
  Medal(MedalKind.marathon, 100, 1, 'Maratona', 'Leia 100 páginas num dia'),
  Medal(MedalKind.marathon, 250, 2, 'Dia inteiro no livro', 'Leia 250 páginas num dia'),
  Medal(MedalKind.reread, 1, 0, 'Releitura', 'Termine de novo um livro que já tinha lido'),
  Medal(MedalKind.series, 1, 1, 'Série completa', 'Leia todos os volumes de uma série de três ou mais'),
  Medal(MedalKind.goal, 1, 1, 'Meta cumprida', 'Alcance a meta de livros de um ano'),
  Medal(MedalKind.goal, 3, 2, 'Três metas', 'Alcance a meta de livros de três anos'),
  Medal(MedalKind.languages, 2, 0, 'Duas línguas', 'Termine livros em 2 idiomas'),
  Medal(MedalKind.languages, 3, 1, 'Poliglota', 'Termine livros em 3 idiomas'),
  Medal(MedalKind.languages, 5, 2, 'Volta ao mundo', 'Termine livros em 5 idiomas'),
  Medal(MedalKind.notes, 1, 0, 'Primeira nota', 'Escreva uma nota'),
  Medal(MedalKind.notes, 25, 0, 'Margens cheias', 'Escreva 25 notas'),
  Medal(MedalKind.notes, 100, 1, 'Caderno inteiro', 'Escreva 100 notas'),
  Medal(MedalKind.recall, 10, 2, 'De cor', 'Leve 10 notas até o último intervalo da revisão'),
  Medal(MedalKind.owned, 100, 1, 'Cem na estante', 'Tenha 100 livros na biblioteca'),
  Medal(MedalKind.owned, 500, 2, 'Uma biblioteca', 'Tenha 500 livros na biblioteca'),
  Medal(MedalKind.placed, 100, 1, 'Tudo em seu lugar', 'Dê um lugar na estante a cada livro (a partir de dez)'),
];

/// A contagem chegou a [value] em [at] (nulo: sem data conhecida), com [bookId].
class MedalMark {
  final int value;
  final DateTime? at;
  final int? bookId;

  /// De [at] só vale o ano.
  final bool yearOnly;
  const MedalMark(this.value, {this.at, this.bookId, this.yearOnly = false});
}

class MedalState {
  final Medal medal;
  final int value;

  /// O registro que completou a medalha.
  final MedalMark? won;
  const MedalState(this.medal, this.value, this.won);
  bool get done => won != null;
  double get progress => done ? 1 : (value / medal.goal).clamp(0, 1).toDouble();
}

/// A situação de todas as medalhas, contada do histórico: nada fica guardado à
/// parte, então importar ou corrigir um registro acerta as datas sozinho.
List<MedalState> medalStates(Snapshot s) {
  final tracks = {for (final k in MedalKind.values) k: _track(s, k)};
  return [
    for (final m in kMedals)
      // As de horas são de quem tem horas registradas.
      if (m.kind != MedalKind.hours || tracks[m.kind]!.isNotEmpty)
      MedalState(m, tracks[m.kind]!.isEmpty ? 0 : tracks[m.kind]!.last.value,
          tracks[m.kind]!.where((x) => x.value >= m.goal).firstOrNull),
  ];
}

/// As que [after] tem e [before] não tinha.
List<MedalState> newMedals(Iterable<MedalState> before, Iterable<MedalState> after) {
  final had = {for (final m in before) if (m.done) m.medal.id};
  return [for (final m in after) if (m.done && !had.contains(m.medal.id)) m];
}

/// "Faltam 6 livros", "Seu recorde é de 10 dias seguidos".
String medalRemaining(MedalState m) {
  final left = m.medal.goal - m.value;
  String need(String one, String many) => left == 1 ? 'Falta 1 $one' : 'Faltam ${_n(left)} $many';
  if (m.value == 0) return m.medal.how;
  return switch (m.medal.kind) {
    MedalKind.books => need('livro', 'livros'),
    MedalKind.pages => need('página', 'páginas'),
    MedalKind.hours => need('hora', 'horas'),
    MedalKind.streak => m.value == 1 ? m.medal.how : 'Seu recorde é de ${m.value} dias seguidos',
    MedalKind.thick => 'O maior que você terminou tem ${_n(m.value)} páginas',
    MedalKind.marathon => m.value == 1 ? m.medal.how : 'Seu recorde num dia é de ${_n(m.value)} páginas',
    MedalKind.goal => need('meta', 'metas'),
    MedalKind.languages => need('idioma', 'idiomas'),
    MedalKind.notes || MedalKind.recall => need('nota', 'notas'),
    MedalKind.owned => need('livro', 'livros'),
    MedalKind.placed => '${m.value}% dos livros já têm lugar',
    MedalKind.sitting || MedalKind.reread || MedalKind.series => m.medal.how,
  };
}

String _n(int n) {
  final t = '$n';
  return t.length <= 3 ? t : '${t.substring(0, t.length - 3)}.${t.substring(t.length - 3)}';
}

DateTime? _known(DateTime? d) => d == null || !isKnownDate(d) ? null : d;

/// A contagem de um tipo ao longo do tempo, sempre crescente.
List<MedalMark> _track(Snapshot s, MedalKind kind) {
  final out = <MedalMark>[];
  var top = 0;
  void mark(int value, DateTime? at, [int? book, bool yearOnly = false]) {
    if (value > top) out.add(MedalMark(top = value, at: _known(at), bookId: book, yearOnly: yearOnly));
  }

  // Leituras concluídas em ordem; as sem data vêm antes, como em todo o app.
  List<ReadRow> done() => [for (final r in s.reads) if (r.status == 'done') r]..sort((a, b) {
      final c = (a.finishedAt ?? kUnknownDate).compareTo(b.finishedAt ?? kUnknownDate);
      return c != 0 ? c : a.id.compareTo(b.id);
    });

  switch (kind) {
    case MedalKind.books:
      final seen = <int>{};
      for (final r in done()) {
        if (seen.add(r.bookId)) mark(seen.length, r.finishedAt, r.bookId, r.yearOnly);
      }
    case MedalKind.pages:
      var n = 0;
      for (final e in [...s.allEvents]..sort((a, b) => a.at.compareTo(b.at))) {
        n += e.pages;
        mark(n, e.at, e.bookId, e.yearOnly);
      }
    case MedalKind.hours:
      var secs = 0;
      for (final x in [...s.sessions]..sort((a, b) => a.startedAt.compareTo(b.startedAt))) {
        secs += x.seconds;
        mark(secs ~/ 3600, x.startedAt, x.bookId);
      }
    case MedalKind.streak:
      var run = 0;
      DateTime? last;
      for (final d in activeDays(s).toList()..sort()) {
        run = last != null && daysBetween(last, d) == 1 ? run + 1 : 1;
        last = d;
        mark(run, d);
      }
    case MedalKind.sitting:
      var n = 0;
      for (final r in done()) {
        final end = r.finishedAt, total = s.book(r.bookId)?.pageCount;
        if (end == null || !startKnown(r) || total == null || daysBetween(r.startedAt, end) != 0) continue;
        // Só vale com a leitura registrada: marcar "lendo" e "lido" não é ler.
        if (!s.sessionsOf(r.bookId).any((x) => x.readId == r.id)) continue;
        final pages = s.eventsOf(r).where((e) => e.dated && daysBetween(e.at, end) == 0).fold(0, (a, e) => a + e.pages);
        if (pages >= total * .9) mark(++n, end, r.bookId);
      }
    case MedalKind.thick:
      for (final r in done()) {
        mark(s.book(r.bookId)?.pageCount ?? 0, r.finishedAt, r.bookId, r.yearOnly);
      }
    case MedalKind.marathon:
      final days = <DateTime, Map<int, int>>{};
      for (final e in s.allEvents) {
        if (!e.dated) continue;
        final d = days[dayOf(e.at)] ??= {};
        d[e.bookId] = (d[e.bookId] ?? 0) + e.pages;
      }
      for (final d in days.keys.toList()..sort()) {
        final books = days[d]!;
        final most = books.entries.reduce((a, b) => b.value > a.value ? b : a).key;
        mark(books.values.fold(0, (a, b) => a + b), d, most);
      }
    case MedalKind.reread:
      final seen = <int>{};
      var n = 0;
      for (final r in done()) {
        if (!seen.add(r.bookId)) mark(++n, r.finishedAt, r.bookId, r.yearOnly);
      }
    case MedalKind.series:
      final ends = <(DateTime, int, bool)>[];
      for (final e in s.series.entries) {
        final v = seriesView(s, e.key, e.value);
        if (v.books.length < 3 || !v.complete || v.books.any((b) => b.seriesIndex == null)) continue;
        final last = [for (final b in v.books) if (_firstDone(s, b.id) case final r) (r.finishedAt ?? kUnknownDate, b.id, r.yearOnly)]..sort((a, b) => a.$1.compareTo(b.$1));
        ends.add(last.last);
      }
      ends.sort((a, b) => a.$1.compareTo(b.$1));
      for (final (i, e) in ends.indexed) {
        mark(i + 1, e.$1, e.$2, e.$3);
      }
    case MedalKind.goal:
      final years = goalYears(s.settings)..sort();
      final reads = done();
      var n = 0;
      for (final y in years) {
        final goal = readGoal(s.settings, y)!.books;
        final inYear = [for (final r in reads) if (r.finishedAt?.year == y) r];
        if (inYear.length >= goal) mark(++n, inYear[goal - 1].finishedAt, inYear[goal - 1].bookId, inYear[goal - 1].yearOnly);
      }
    case MedalKind.languages:
      final codes = <String>{};
      for (final r in done()) {
        final c = s.book(r.bookId)?.languageCode;
        if (c != null && codes.add(c)) mark(codes.length, r.finishedAt, r.bookId, r.yearOnly);
      }
    case MedalKind.notes:
      for (final (i, n) in ([...s.notes]..sort((a, b) => a.createdAt.compareTo(b.createdAt))).indexed) {
        mark(i + 1, n.createdAt, n.bookId);
      }
    case MedalKind.recall:
      final known = [for (final n in s.notes) if (n.reviewLevel >= kReviewSteps.length) n]
        ..sort((a, b) => (a.reviewedAt ?? kUnknownDate).compareTo(b.reviewedAt ?? kUnknownDate));
      for (final (i, n) in known.indexed) {
        mark(i + 1, n.reviewedAt, n.bookId);
      }
    case MedalKind.owned:
      final mine = [...s.library]
        ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
      for (final (i, b) in mine.indexed) {
        mark(i + 1, b.createdAt, b.id);
      }
    case MedalKind.placed:
      // Livro só digital não tem lugar para ter.
      final mine = [for (final b in s.library) if (b.acquisition != 'none' || s.locationOf(b.id) != null) b];
      if (mine.length >= 10) mark(mine.where((b) => s.locationOf(b.id) != null).length * 100 ~/ mine.length, null);
  }
  return out;
}

/// A primeira vez que o livro foi lido até o fim.
ReadRow _firstDone(Snapshot s, int bookId) => [
      for (final r in s.readsOf(bookId))
        if (r.status == 'done') r,
    ].reduce((a, b) => (b.finishedAt ?? kUnknownDate).isBefore(a.finishedAt ?? kUnknownDate) ? b : a);
