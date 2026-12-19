import 'dart:math' as math;

import '../data/app_database.dart';
import 'goals.dart';
import 'snapshot.dart';
import 'stats.dart';

/// Plano de leitura de um ano: os livros escolhidos para a meta, em ordem, e
/// tudo o que dá para saber a partir deles (páginas por dia, adiantado ou
/// atrasado, previsão de término, prazos por livro, meta de hoje).
///
/// Definições (todas sobre páginas, que são contínuas — livros "pulam"):
/// - **início do plano**: 1º de janeiro, ou o dia em que a meta foi criada se
///   foi no meio do ano;
/// - **páginas do plano**: o que falta ler de cada livro no início do plano
///   (livro já começado em dezembro entra só com o que restava) + as vagas
///   livres (meta maior que a lista), cada uma com a média de páginas;
/// - **páginas lidas**: avanços datados (sessões do cronômetro e marcações de
///   página) desde o início do plano. O que não tem data (livro marcado como
///   lido sem registrar páginas) entra na data de conclusão;
/// - **vagas livres** são preenchidas por livros concluídos fora da lista; o que
///   passar das vagas é bônus.

/// Um avanço de páginas com data.
class PageEvent {
  final DateTime at;
  final int pages;
  const PageEvent(this.at, this.pages);
}

/// Avanços de uma leitura, em ordem: sessões e marcas movem a "página atual";
/// a diferença entre a posição final e a registrada é colocada na conclusão
/// (ou no último registro / início da leitura).
List<PageEvent> readEvents(Snapshot s, BookRow b, ReadRow read) {
  final raw = <(DateTime, int, bool)>[
    for (final ses in s.sessionsOf(b.id))
      if (ses.readId == read.id && ses.endPage > 0) (ses.startedAt.add(Duration(seconds: ses.seconds)), ses.endPage, true),
    for (final m in s.marksOf(b.id))
      if (m.readId == read.id) (m.at, m.toPage, false),
  ]..sort((a, c) => a.$1.compareTo(c.$1));
  final out = <PageEvent>[];
  var pos = 0;
  for (final (at, target, isSession) in raw) {
    final d = target - pos;
    if (isSession && d <= 0) continue; // sessão relendo trecho
    out.add(PageEvent(at, d));
    pos = target;
  }
  final finalPos = read.status == 'done' ? (b.pageCount ?? math.max(pos, read.currentPage)) : read.currentPage;
  final rest = finalPos - pos;
  if (rest > 0) {
    final at = read.status == 'done' && read.finishedAt != null
        ? read.finishedAt!
        : (out.isNotEmpty ? out.last.at : read.startedAt);
    out.add(PageEvent(at, rest));
  }
  return out;
}

/// Páginas de todos os livros lidas por dia no intervalo (para "hoje" e ritmo).
int pagesBetween(List<PageEvent> ev, DateTime from, DateTime to) {
  var n = 0;
  for (final e in ev) {
    if (!e.at.isBefore(from) && e.at.isBefore(to)) n += e.pages;
  }
  return n;
}

enum EntryState { done, reading, upcoming, gaveUp }

class PlanEntry {
  final BookRow book;

  /// Páginas do livro (ou a média, se não informado → [estimated]).
  final int pages;
  final bool estimated;

  /// Páginas já lidas antes do início do plano (livro começado antes).
  final int baseline;

  /// Páginas lidas desde o início do plano.
  final int read;
  final EntryState state;
  final DateTime? finishedAt;

  /// Prazo sugerido (ordem da lista, páginas proporcionais ao ano).
  DateTime startBy;
  DateTime dueBy;

  PlanEntry({
    required this.book,
    required this.pages,
    required this.estimated,
    required this.baseline,
    required this.read,
    required this.state,
    this.finishedAt,
    DateTime? startBy,
    DateTime? dueBy,
  }) : startBy = startBy ?? DateTime(2000),
       dueBy = dueBy ?? DateTime(2000);

  /// Páginas que este livro "custa" no plano.
  int get planPages => state == EntryState.gaveUp ? read : math.max(0, pages - baseline);
  int get remaining => state == EntryState.done || state == EntryState.gaveUp ? 0 : math.max(0, planPages - read);
  int get currentPage => math.min(pages, baseline + read);
  double get progress => pages <= 0 ? 0 : (currentPage / pages).clamp(0.0, 1.0);

  /// Dias de folga (+) ou de atraso (−) em relação ao prazo, hoje (ou na conclusão).
  int slackDays(DateTime now) {
    final ref = state == EntryState.done && finishedAt != null ? dayOf(finishedAt!) : dayOf(now);
    return dayOf(dueBy).difference(ref).inDays;
  }
}

class MonthPlan {
  final int month;
  final int planned; // livros com prazo no mês
  final int done; // livros concluídos no mês (todos)
  const MonthPlan(this.month, this.planned, this.done);
}

class YearPlan {
  final int year;
  final YearGoal goal;
  final DateTime now;
  final DateTime start;
  final List<PlanEntry> entries;
  final int avgPages;
  final int pagesPerHour;

  /// Vagas livres (meta maior que a lista) e quantas já foram preenchidas por
  /// livros concluídos fora da lista.
  final int freeSlots;
  final int filledSlots;
  final int bonusBooks;
  final int slotPages; // páginas das vagas (preenchidas + estimadas)
  final int slotRead; // lidas nas vagas
  final int booksDone; // todos os livros concluídos no ano
  final int pagesToday;
  final int pagesLast; // páginas no período do ritmo
  final int paceDays; // dias do período do ritmo
  final List<int> cumulative; // páginas acumuladas por dia desde o início (até hoje)
  final List<MonthPlan> months;

  YearPlan._({
    required this.year,
    required this.goal,
    required this.now,
    required this.start,
    required this.entries,
    required this.avgPages,
    required this.pagesPerHour,
    required this.freeSlots,
    required this.filledSlots,
    required this.bonusBooks,
    required this.slotPages,
    required this.slotRead,
    required this.booksDone,
    required this.pagesToday,
    required this.pagesLast,
    required this.paceDays,
    required this.cumulative,
    required this.months,
  });

  DateTime get end => DateTime(year + 1);
  int get planDays => math.max(1, end.difference(start).inDays);
  bool get started => !now.isBefore(start);
  bool get over => !now.isBefore(end);

  int get totalPages => entries.fold<int>(0, (a, e) => a + e.planPages) + slotPages;
  int get readPages => entries.fold<int>(0, (a, e) => a + e.read) + slotRead;
  int get remainingPages => math.max(0, totalPages - readPages);
  int get estimatedCount => entries.where((e) => e.estimated && e.state != EntryState.done).length;
  int get listDone => entries.where((e) => e.state == EntryState.done).length;
  int get abandoned => entries.where((e) => e.state == EntryState.gaveUp).length;
  bool get finished => remainingPages == 0 && booksDone >= goal.books;

  /// Dias que faltam, contando hoje.
  int get daysLeft => !started ? planDays : (over ? 0 : end.difference(dayOf(now)).inDays);

  /// Ritmo planejado (páginas por dia, do começo ao fim).
  double get plannedPerDay => totalPages / planDays;

  /// Páginas por dia necessárias a partir de hoje (o que se leu hoje conta).
  int get neededPerDay {
    if (!started) return plannedPerDay.ceil();
    if (daysLeft <= 0) return 0;
    return ((remainingPages + pagesToday) / daysLeft).ceil();
  }

  int get minutesPerDay => (neededPerDay / pagesPerHour * 60).ceil();
  int get todayLeft => math.max(0, neededPerDay - pagesToday);

  /// Páginas que "deveriam" estar lidas no começo de hoje (linha reta).
  double get expectedPages {
    if (!started) return 0;
    final d = math.min(planDays, dayOf(now).difference(start).inDays);
    return totalPages * d / planDays;
  }

  /// Páginas à frente (+) ou atrás (−) da linha reta.
  int get aheadPages => (readPages - expectedPages).round();

  /// O mesmo, em dias de leitura no ritmo planejado.
  int get aheadDays => plannedPerDay <= 0 ? 0 : (aheadPages / plannedPerDay).round();

  /// Ritmo real (páginas por dia nos últimos [paceDays] dias).
  double get pace => paceDays <= 0 ? 0 : pagesLast / paceDays;

  /// Previsão de término no ritmo real (`null` = sem ritmo ou já terminou).
  DateTime? get projectedFinish {
    if (remainingPages == 0 || pace <= 0 || !started) return null;
    return dayOf(now).add(Duration(days: (remainingPages / pace).ceil()));
  }

  /// Quanto ler por dia para recuperar o atraso em [days] dias (`null` se em dia).
  int? catchUpPerDay([int days = 14]) {
    if (!started || aheadPages >= 0 || daysLeft <= 0) return null;
    final d = math.min(days, daysLeft);
    return (plannedPerDay + (-aheadPages) / d).ceil();
  }

  int get catchUpDays => math.min(14, daysLeft);

  /// Atrasado em relação à linha do plano (então o "necessário por dia" só
  /// fecha o ano em 31/12 — não recupera o atraso).
  bool get behind => started && !over && aheadDays <= -1;

  /// Frase curta de hoje, sem prometer "ritmo" quando se está atrasado.
  String get todayShort {
    if (!started) return '$neededPerDay págs/dia a partir de 1º de janeiro';
    if (finished) return 'Plano concluído!';
    if (todayLeft > 0) {
      return behind ? 'Hoje: $todayLeft págs para fechar o ano em 31/12' : 'Hoje: $todayLeft págs para ficar no ritmo';
    }
    return behind ? 'Mínimo de hoje feito' : 'Meta de hoje cumprida';
  }

  /// O livro da vez: o primeiro "lendo" da lista; senão o próximo a começar.
  PlanEntry? get current {
    for (final e in entries) {
      if (e.state == EntryState.reading) return e;
    }
    for (final e in entries) {
      if (e.state == EntryState.upcoming) return e;
    }
    return null;
  }

  /// Até que página ir hoje no livro da vez (limitada ao fim do livro).
  int? get targetPage {
    final c = current;
    if (c == null || todayLeft == 0) return null;
    return math.min(c.pages, c.currentPage + todayLeft);
  }

  /// Rótulo curto do andamento.
  String get statusLabel {
    if (!started) return 'Começa em 1º de janeiro';
    if (finished) return 'Plano concluído!';
    final d = aheadDays;
    if (d >= 1) return d == 1 ? '1 dia adiantado' : '$d dias adiantado';
    if (d <= -1) return d == -1 ? '1 dia atrasado' : '${-d} dias atrasado';
    return 'No ritmo certo';
  }
}

/// Monta o plano do [year]. [now] é "hoje".
YearPlan buildPlan(Snapshot s, YearGoal goal, DateTime now, {int pagesPerHour = 40}) {
  final year = goal.year;
  final yearStart = DateTime(year);
  final setDay = goal.setAt == null ? null : dayOf(goal.setAt!);
  final start = setDay != null && setDay.year == year && setDay.isAfter(yearStart) ? setDay : yearStart;
  final end = DateTime(year + 1);
  final avg = averagePages(s);
  final today = dayOf(now);
  final tomorrow = today.add(const Duration(days: 1));

  final listIds = [
    for (final id in goal.bookIds)
      if (s.book(id) != null) id,
  ];
  final allEvents = <PageEvent>[]; // avanços desde o início do plano, dos livros que contam
  final entries = <PlanEntry>[];

  for (final id in listIds) {
    final b = s.book(id)!;
    final pages = (b.pageCount ?? 0) > 0 ? b.pageCount! : avg;
    final estimated = (b.pageCount ?? 0) <= 0;
    final read = s.latestRead(id);
    if (read == null || (read.status == 'done' && (read.finishedAt == null || read.finishedAt!.isBefore(start)))) {
      // nunca lido, ou lido antes do plano: releitura → tudo por ler
      entries.add(PlanEntry(book: b, pages: pages, estimated: estimated, baseline: 0, read: 0, state: EntryState.upcoming));
      continue;
    }
    final ev = readEvents(s, b, read);
    final before = ev.where((e) => e.at.isBefore(start)).fold<int>(0, (a, e) => a + e.pages);
    final inPlan = ev.where((e) => !e.at.isBefore(start) && e.at.isBefore(end)).toList();
    allEvents.addAll(inPlan);
    final readNow = inPlan.fold<int>(0, (a, e) => a + e.pages);
    final state = switch (read.status) {
      'done' => EntryState.done,
      'gaveUp' => EntryState.gaveUp,
      _ => EntryState.reading,
    };
    final baseline = math.max(0, math.min(pages, before));
    entries.add(
      PlanEntry(
        book: b,
        pages: pages,
        estimated: estimated,
        baseline: baseline,
        read: state == EntryState.done ? math.max(0, pages - baseline) : math.max(0, math.min(pages - baseline, readNow)),
        state: state,
        finishedAt: state == EntryState.done ? read.finishedAt : null,
      ),
    );
  }

  // Vagas livres: meta − livros da lista ainda valendo (abandonados abrem vaga).
  final valid = entries.where((e) => e.state != EntryState.gaveUp).length;
  final slots = math.max(0, goal.books - valid);

  // Fora da lista: concluídos no ano preenchem vagas; os em andamento contam
  // nas vagas ainda vazias.
  final offDone = <(BookRow, ReadRow)>[];
  final offReading = <(BookRow, ReadRow)>[];
  for (final b in s.books) {
    if (listIds.contains(b.id)) continue;
    for (final r in s.readsOf(b.id)) {
      if (r.status == 'done' && r.finishedAt != null && !r.finishedAt!.isBefore(yearStart) && r.finishedAt!.isBefore(end)) {
        offDone.add((b, r));
      } else if ((r.status == 'reading' || r.status == 'paused') && r == s.latestRead(b.id)) {
        offReading.add((b, r));
      }
    }
  }
  offDone.sort((a, c) => a.$2.finishedAt!.compareTo(c.$2.finishedAt!));
  final filled = math.min(slots, offDone.length);
  var slotPages = 0, slotRead = 0;
  for (final (b, r) in offDone.take(filled)) {
    final ev = readEvents(s, b, r).where((e) => !e.at.isBefore(start) && e.at.isBefore(end)).toList();
    final p = ev.fold<int>(0, (a, e) => a + e.pages);
    allEvents.addAll(ev);
    slotPages += p;
    slotRead += p;
  }
  final empty = slots - filled;
  if (empty > 0) {
    slotPages += empty * avg;
    var partial = 0;
    for (final (b, r) in offReading) {
      final ev = readEvents(s, b, r).where((e) => !e.at.isBefore(start) && e.at.isBefore(end)).toList();
      partial += ev.fold<int>(0, (a, e) => a + e.pages);
      allEvents.addAll(ev);
    }
    slotRead += math.min(empty * avg, partial);
  }

  // Prazos: a lista em ordem, cada livro com fatia proporcional às páginas.
  final total = entries.fold<int>(0, (a, e) => a + e.planPages) + slotPages;
  final days = math.max(1, end.difference(start).inDays);
  var cum = 0;
  DateTime at(int c) => total <= 0 ? end : start.add(Duration(days: (days * c / total).round()));
  for (final e in entries) {
    e.startBy = at(cum);
    cum += e.planPages;
    e.dueBy = at(cum).subtract(const Duration(days: 1));
  }

  // Meses: livros com prazo no mês × concluídos no mês.
  final perSlot = empty > 0 ? avg : 0;
  final dueMonths = <int>[
    for (final e in entries)
      if (e.state != EntryState.gaveUp) e.dueBy.year == year ? e.dueBy.month : 12,
  ];
  for (var i = 0; i < empty; i++) {
    cum += perSlot;
    final d = at(cum).subtract(const Duration(days: 1));
    dueMonths.add(d.year == year ? d.month : 12);
  }
  final months = [
    for (var m = 1; m <= 12; m++) MonthPlan(m, dueMonths.where((x) => x == m).length, totals(s, DateRange.month(year, m)).books),
  ];

  // Ritmo real: últimos 30 dias (desde o início do plano, se mais recente).
  final last = !now.isBefore(start)
      ? (today.subtract(const Duration(days: 29)).isBefore(start) ? start : today.subtract(const Duration(days: 29)))
      : start;
  final paceDays = !now.isBefore(start) ? tomorrow.difference(last).inDays : 0;

  // Curva acumulada (por dia, do início até hoje).
  final cumulative = <int>[];
  if (!now.isBefore(start)) {
    final lastDay = now.isBefore(end) ? today : end.subtract(const Duration(days: 1));
    final perDay = <int, int>{};
    for (final e in allEvents) {
      final k = dayOf(e.at).difference(start).inDays;
      perDay[k] = (perDay[k] ?? 0) + e.pages;
    }
    var acc = 0;
    for (var d = 0; d <= lastDay.difference(start).inDays; d++) {
      acc += perDay[d] ?? 0;
      cumulative.add(acc);
    }
  }

  return YearPlan._(
    year: year,
    goal: goal,
    now: now,
    start: start,
    entries: entries,
    avgPages: avg,
    pagesPerHour: pagesPerHour <= 0 ? 40 : pagesPerHour,
    freeSlots: slots,
    filledSlots: filled,
    bonusBooks: math.max(0, offDone.length - filled),
    slotPages: slotPages,
    slotRead: slotRead,
    booksDone: booksDoneInYear(s, year),
    pagesToday: pagesBetween(allEvents, today, tomorrow),
    pagesLast: paceDays > 0 ? pagesBetween(allEvents, last, tomorrow) : 0,
    paceDays: paceDays,
    cumulative: cumulative,
    months: months,
  );
}

/// Livros que fazem sentido escolher para o plano de [year]: não lidos, quero
/// ler, lendo/pausados. Concluídos antes entram só como releitura (opcional).
List<BookRow> planCandidates(Snapshot s, {bool includeRead = false}) {
  int rank(BookStatus st) => switch (st) {
    BookStatus.reading => 0,
    BookStatus.paused => 1,
    BookStatus.wishlist => 2,
    BookStatus.notStarted => 3,
    BookStatus.done => 4,
    BookStatus.gaveUp => 5,
  };
  final out = [
    for (final b in s.books)
      if (includeRead || !{BookStatus.done, BookStatus.gaveUp}.contains(s.statusOf(b))) b,
  ];
  out.sort((a, b) {
    final c = rank(s.statusOf(a)).compareTo(rank(s.statusOf(b)));
    return c != 0 ? c : a.title.toLowerCase().compareTo(b.title.toLowerCase());
  });
  return out;
}

/// Resumo de uma seleção (para o seletor e para a cerimônia).
class SelectionSummary {
  final int books;
  final int pages;
  final int estimated; // livros sem nº de páginas (usam a média)
  final int perDay;
  final int hours;

  /// Quantas vezes as páginas do ano anterior (`null` sem histórico).
  final double? vsLastYear;
  const SelectionSummary(this.books, this.pages, this.estimated, this.perDay, this.hours, this.vsLastYear);
}

SelectionSummary summarizeSelection(Snapshot s, List<int> ids, int goalBooks, int year, int pagesPerHour) {
  final avg = averagePages(s);
  var pages = 0, est = 0;
  for (final id in ids) {
    final b = s.book(id);
    if (b == null) continue;
    final read = s.latestRead(id);
    final p = (b.pageCount ?? 0) > 0 ? b.pageCount! : avg;
    if ((b.pageCount ?? 0) <= 0) est++;
    final already = read != null && (read.status == 'reading' || read.status == 'paused') ? read.currentPage : 0;
    pages += math.max(0, p - already);
  }
  pages += math.max(0, goalBooks - ids.length) * avg;
  final days = DateTime(year + 1).difference(DateTime(year)).inDays;
  final prev = totals(s, DateRange.year(year - 1)).pages;
  return SelectionSummary(
    ids.length,
    pages,
    est,
    (pages / days).ceil(),
    (pages / (pagesPerHour <= 0 ? 40 : pagesPerHour)).ceil(),
    prev > 0 ? pages / prev : null,
  );
}
