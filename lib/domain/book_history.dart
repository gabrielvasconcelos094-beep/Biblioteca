import '../data/app_database.dart';
import 'days.dart';
import 'snapshot.dart';

/// Um acontecimento na vida do livro, para a linha do tempo da ficha.
sealed class HistoryEntry {
  /// Nulo = sem data conhecida (vai para o fim da linha do tempo).
  final DateTime? at;
  const HistoryEntry(this.at);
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
  const ReadEnded(super.at, this.read, this.days);
}

final class SessionDone extends HistoryEntry {
  final SessionRow session;
  const SessionDone(super.at, this.session);
}

final class PageMarked extends HistoryEntry {
  final PageMarkRow mark;
  const PageMarked(super.at, this.mark);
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
    final known = isKnownDate(r.startedAt);
    if (known && !(r.status == 'done' && r.finishedAt == r.startedAt)) out.add((ReadStarted(r.startedAt, r, i + 1), 0));
    if (r.status == 'done' || r.status == 'gaveUp') {
      final end = r.finishedAt;
      out.add((ReadEnded(end, r, known && end != null ? daysBetween(r.startedAt, end) + 1 : 0), 3));
    }
  }
  for (final x in s.sessionsOf(bookId)) {
    out.add((SessionDone(x.startedAt, x), 1));
  }
  for (final m in s.marksOf(bookId)) {
    out.add((PageMarked(m.at, m), 2));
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
