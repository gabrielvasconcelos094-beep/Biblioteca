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

/// A página a que corresponde uma porcentagem. Só 100% é a última: 99% de um
/// livro curto não o dá por terminado.
int pageAt(int percent, int total) => percent >= 100 ? total : math.max(0, math.min((percent * total / 100).round(), total - 1));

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
  // O que foi registrado em % vale a página correspondente, também se o número de
  // páginas só foi informado depois. E ninguém passa da última página, também quando o
  // número do livro foi corrigido para menos.
  final total = (b.pageCount ?? 0) > 0 ? b.pageCount : null;
  int page(int stored, int? percent) => total == null ? stored : (percent == null ? math.min(stored, total) : pageAt(percent, total));
  // Só um comentário, sem sair do lugar, não é um avanço; o da despedida também
  // não: a conclusão já conta as páginas.
  bool words(PageMarkRow m) => m.fromPage == m.toPage && (m.percent == null || m.percent! >= 100 && read.status == 'done');
  // (fim, desempate, início, de, até, é sessão, sem data)
  final raw = <(DateTime, int, DateTime, int, int, bool, bool)>[
    for (final x in sessions)
      if (x.readId == read.id && page(x.endPage, x.percent) > 0)
        (x.startedAt.add(Duration(seconds: x.seconds)), x.id, x.startedAt, page(x.startPage, null), page(x.endPage, x.percent), true, false),
    for (final m in marks)
      if (m.readId == read.id && !words(m)) (m.at, m.id, m.at, page(m.fromPage, null), page(m.toPage, m.percent), false, m.undated),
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
  final finalPos = done ? (b.pageCount ?? math.max(pos, read.currentPage)) : page(read.currentPage, null);
  final rest = finalPos - pos;
  if (rest > 0) {
    // Lido, sem o dia do fim: o começo, se conhecido, não diz quando estas páginas
    // foram lidas.
    final at = done ? read.finishedAt ?? lastAt ?? kUnknownDate : lastAt ?? (read.startKnown ? read.startedAt : kUnknownDate);
    // "Já li" num toque só: o livro foi lido fora do app, em dia que não se conhece.
    // Início e fim iguais, ditos pela pessoa, são outra coisa: um dia só.
    final minutes = at.difference(read.startedAt).inMinutes;
    final outside = lastAt == null && done && (!read.startKnown || (at != read.startedAt && minutes < 30));
    final since = outside || !read.startKnown || !isKnownDate(read.startedAt) ? lastAt : (lastAt ?? read.startedAt);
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
