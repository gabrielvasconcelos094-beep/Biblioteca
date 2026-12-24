import 'dart:math' as math;

import '../data/app_database.dart';
import 'days.dart';

/// Um avanço de páginas de uma leitura: a ÚNICA fonte de "páginas lidas" do app
/// (estatísticas, sequência, calendário, mapa de leitura e plano do ano).
class PageEvent {
  final int bookId;
  final int readId;

  /// Quando contar (para sessões, o início).
  final DateTime at;

  /// Páginas avançadas; negativo = correção para trás.
  final int pages;

  /// Página em que a leitura ficou.
  final int to;

  /// Desde quando estas páginas podem ter sido lidas; `null` = não se sabe
  /// ("já tinha lido antes de registrar aqui").
  final DateTime? since;

  /// Sabe-se o DIA em que foram lidas? Só estas entram em "páginas de hoje", na
  /// sequência e no calendário. As outras contam nos totais e no progresso.
  final bool dated;

  /// Só se sabe o ano: conta em períodos de um ano ou mais, em nenhum mês.
  final bool yearOnly;

  const PageEvent({
    required this.bookId,
    required this.readId,
    required this.at,
    required this.pages,
    required this.to,
    required this.since,
    required this.dated,
    this.yearOnly = false,
  });

  /// As páginas foram lidas com certeza a partir de [from]?
  bool surelySince(DateTime from) => dated ? !at.isBefore(from) : (since != null && !since!.isBefore(from));
}

/// Avanços de UMA leitura, em ordem. Sessões e marcas movem a "página atual":
/// - página inicial de uma sessão além da registrada: o trecho do meio foi lido
///   antes dela, sem dia conhecido;
/// - marca com [PageMarkRow.undated]: o usuário disse que já tinha lido antes;
/// - livro concluído (ou com página atual) além do último registro: a diferença
///   entra na conclusão. Se o último registro é da véspera ou do próprio dia,
///   foi lida ali; se é mais antigo, o dia é desconhecido.
List<PageEvent> computeReadEvents(
  BookRow b,
  ReadRow read,
  Iterable<SessionRow> sessions,
  Iterable<PageMarkRow> marks,
) {
  // (fim, desempate, início, de, até, é sessão, sem data)
  final raw = <(DateTime, int, DateTime, int, int, bool, bool)>[
    for (final x in sessions)
      if (x.readId == read.id && x.endPage > 0)
        (x.startedAt.add(Duration(seconds: x.seconds)), x.id, x.startedAt, x.startPage, x.endPage, true, false),
    for (final m in marks)
      if (m.readId == read.id) (m.at, m.id, m.at, m.fromPage, m.toPage, false, m.undated),
  ]..sort((a, c) {
      final t = a.$1.compareTo(c.$1);
      return t != 0 ? t : a.$2.compareTo(c.$2);
    });

  final out = <PageEvent>[];
  var pos = 0;
  DateTime? lastAt; // último registro que se conhece
  void add(DateTime at, int pages, int to, {required DateTime? since, required bool dated}) => out.add(PageEvent(
        bookId: b.id,
        readId: read.id,
        at: at,
        pages: pages,
        to: to,
        since: since,
        dated: dated,
        yearOnly: read.yearOnly && at == read.finishedAt,
      ));

  for (final (end, _, start, from, to, isSession, undated) in raw) {
    if (isSession) {
      if (from > pos && to > from) {
        add(start, from - pos, from, since: lastAt, dated: false);
        pos = from;
      }
      if (to > pos) {
        add(start, to - pos, to, since: start, dated: true);
        pos = to;
      } // senão: sessão relendo um trecho — tempo conta, página nova não
    } else if (to != pos) {
      add(end, to - pos, to, since: undated ? null : end, dated: !undated);
      pos = to;
    }
    lastAt = end;
  }

  final done = read.status == 'done';
  final finalPos = done ? (b.pageCount ?? math.max(pos, read.currentPage)) : read.currentPage;
  final rest = finalPos - pos;
  if (rest > 0) {
    final at = done && read.finishedAt != null ? read.finishedAt! : (lastAt ?? read.startedAt);
    // "Já li" num toque só (sem nenhum registro e com início = fim): o livro foi
    // lido fora do app, em dia que não se conhece.
    final outside = lastAt == null && done && at.difference(read.startedAt).inMinutes < 30;
    final since = outside || !isKnownDate(read.startedAt) ? lastAt : (lastAt ?? read.startedAt);
    final gap = since == null ? -1 : daysBetween(since, at);
    add(at, rest, finalPos, since: since, dated: done && read.finishedAt != null && !read.yearOnly && gap >= 0 && gap <= 1);
  }
  return out;
}

/// Soma das páginas dos avanços em [from, to).
int pagesBetween(Iterable<PageEvent> ev, DateTime from, DateTime to, {bool datedOnly = false}) {
  var n = 0;
  for (final e in ev) {
    if (datedOnly && !e.dated) continue;
    if (!e.at.isBefore(from) && e.at.isBefore(to)) n += e.pages;
  }
  return n;
}
