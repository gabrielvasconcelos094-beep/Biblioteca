import '../data/app_database.dart';
import 'days.dart';
import 'liking.dart';
import 'snapshot.dart';

/// "2ª leitura".
String nthRead(int n) => '$nª leitura';

/// Qual das leituras do livro é [readId]; nulo se só há uma ou se ela já não existe.
int? readNumber(Snapshot s, int bookId, int? readId) {
  final reads = s.readsOf(bookId), i = readId == null ? -1 : reads.indexWhere((r) => r.id == readId);
  return i < 0 || reads.length < 2 ? null : i + 1;
}

/// Um acontecimento na vida do livro, para a linha do tempo da ficha.
sealed class HistoryEntry {
  /// Nulo = sem data conhecida (vai para o fim da linha do tempo).
  final DateTime? at;
  const HistoryEntry(this.at);

  /// O que a pessoa escreveu no diário neste momento.
  String? get comment => null;

  /// O trecho do livro que ela copiou, com ou sem comentário.
  String? get quote => null;

  /// Há palavras da pessoa aqui, dela ou copiadas do livro?
  bool get written => comment != null || quote != null;

  /// A leitura a que isto pertence, se é de alguma.
  int? get readId => switch (this) {
        ReadStarted(:final read) || ReadEnded(:final read) => read.id,
        SessionDone(:final session) => session.readId,
        PageMarked(:final mark) => mark.readId,
        _ => null,
      };

  /// O Gostômetro neste momento.
  Liking? get liking => null;
}

final class ReadStarted extends HistoryEntry {
  final ReadRow read;
  final int number;
  const ReadStarted(super.at, this.read, this.number);
}

final class ReadEnded extends HistoryEntry {
  final ReadRow read;

  /// Dias de calendário do começo ao fim (0 = não se sabe).
  final int days;

  /// Onde parou, se foi registrado em %.
  final int? percent;

  /// Qual das leituras do livro terminou, se houve mais de uma.
  final int? number;
  const ReadEnded(super.at, this.read, this.days, {this.percent, this.number});
}

final class SessionDone extends HistoryEntry {
  final SessionRow session;
  const SessionDone(super.at, this.session);
  @override
  String? get comment => session.comment;
  @override
  String? get quote => session.quote;
  @override
  Liking? get liking => Liking.of(session.mood);
}

final class PageMarked extends HistoryEntry {
  final PageMarkRow mark;

  /// Escrito ao terminar um livro de que só se sabe o ano.
  final bool yearOnly;
  const PageMarked(super.at, this.mark, {this.yearOnly = false});
  @override
  String? get comment => mark.comment;
  @override
  String? get quote => mark.quote;
  @override
  Liking? get liking => Liking.of(mark.mood);
}

final class LentOut extends HistoryEntry {
  final LoanRow loan;
  const LentOut(super.at, this.loan);
}

final class LoanBack extends HistoryEntry {
  final LoanRow loan;
  const LoanBack(super.at, this.loan);
}

/// Tudo o que aconteceu com o livro, do mais recente ao mais antigo.
List<HistoryEntry> bookHistory(Snapshot s, int bookId) {
  final out = <(HistoryEntry, int)>[]; // (acontecimento, desempate no mesmo instante)
  final reads = s.readsOf(bookId);
  for (var i = 0; i < reads.length; i++) {
    final r = reads[i];
    final known = startKnown(r);
    if (known) out.add((ReadStarted(r.startedAt, r, i + 1), 0));
    if (r.status == 'done' || r.status == 'gaveUp') {
      final end = r.finishedAt;
      out.add((ReadEnded(end, r, known && end != null && !r.yearOnly ? daysBetween(r.startedAt, end) + 1 : 0,
          number: reads.length > 1 ? i + 1 : null,
          percent: r == reads.last ? switch (s.book(bookId)) { final b? => s.percentOf(b), _ => null } : null), 3));
    }
  }
  for (final x in s.sessionsOf(bookId)) {
    out.add((SessionDone(x.startedAt, x), 1));
  }
  for (final m in s.marksOf(bookId)) {
    out.add((PageMarked(m.at, m, yearOnly: yearOnlyMark(reads, m)), 2));
  }
  for (final l in s.loansOf(bookId)) {
    out.add((LentOut(l.lentAt, l), 0));
    if (l.returnedAt != null) out.add((LoanBack(l.returnedAt, l), 1));
  }
  final unknown = kUnknownDate;
  out.sort((a, b) {
    final c = (b.$1.at ?? unknown).compareTo(a.$1.at ?? unknown);
    return c != 0 ? c : b.$2.compareTo(a.$2);
  });
  return [for (final e in out) e.$1];
}

/// Há comentários da pessoa nesta leitura?
bool hasComments(Snapshot s, ReadRow? r) =>
    r != null &&
    (s.marksOf(r.bookId).any((m) => m.readId == r.id && (m.comment ?? m.quote) != null) || s.sessionsOf(r.bookId).any((x) => x.readId == r.id && (x.comment ?? x.quote) != null));

/// O diário de leitura: os dias em ordem, do primeiro ao último, com o que foi
/// registrado em cada um. O que não tem data vem antes de tudo; empréstimos ficam
/// de fora.
List<({DateTime? day, List<HistoryEntry> entries})> bookDiary(Snapshot s, int bookId, {bool onlyComments = false, int? readId}) {
  final out = <({DateTime? day, List<HistoryEntry> entries})>[];
  for (final e in bookHistory(s, bookId).reversed) {
    if (e is LentOut || e is LoanBack || (onlyComments && !e.written) || (readId != null && e.readId != readId)) continue;
    final day = e.at == null || !isKnownDate(e.at!) || e is ReadEnded && e.read.yearOnly || e is PageMarked && e.yearOnly ? null : dayOf(e.at!);
    if (out.isEmpty || out.last.day != day) out.add((day: day, entries: []));
    out.last.entries.add(e);
  }
  return out;
}
