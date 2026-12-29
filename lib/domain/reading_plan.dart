import 'dart:math' as math;

import '../data/app_database.dart';
import 'goals.dart';
import 'possession.dart';
import 'reading_events.dart';
import 'reread.dart';
import 'reading_pace.dart';
import 'snapshot.dart';
import 'stats.dart';
import '../core/text.dart';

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
/// - **páginas lidas**: avanços ([PageEvent]) desde o início do plano. O que
///   não tem dia conhecido (livro marcado como lido sem registrar páginas) entra
///   na data de conclusão, mas não em "páginas de hoje"; o que já tinha sido
///   lido antes de o livro entrar no app é ponto de partida, não progresso;
/// - **vagas livres** são preenchidas por livros concluídos fora da lista (o que
///   passar das vagas é bônus) e ocupadas pelos que se está lendo fora dela, com as
///   páginas que eles têm. Só a vaga sem livro nenhum conta com a média;
/// - **o ano manda**: cada livro entra como estava no fim do ano do plano. Reler em
///   2026 não desfaz o que se leu em 2025, e ler em 2026 não conta em 2025;
/// - **dias** são os de leitura: quem não lê aos domingos não acumula atraso no
///   domingo;
/// - **prazos**: os originais ([PlanEntry.dueBy]) repartem o ano na ordem da
///   lista; os vivos ([PlanEntry.until]) repartem o que falta, a partir de hoje;
/// - **lista sem ordem** ([YearGoal.free]): as contas do ano não mudam, mas nenhum
///   livro ainda por começar tem data nem é indicado para hoje.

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

  /// Dia do término; nulo se não terminou ou se dele só se sabe o ano.
  final DateTime? finishedAt;

  /// Prazo original (ordem da lista, páginas proporcionais ao ano).
  DateTime startBy;
  DateTime dueBy;

  /// De quando a quando ler, contando de hoje, para o ano fechar em dia.
  /// Nulos se o livro já acabou ou o ano também.
  DateTime? from, until;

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
}

class MonthPlan {
  final int month;

  /// Livros que ainda faltam e que o plano fecha neste mês.
  final int ahead;

  /// Livros concluídos no mês (todos).
  final int done;
  const MonthPlan(this.month, this.ahead, this.done);
}

/// Um trecho da leitura de hoje: de uma página a outra de um livro.
typedef DayStep = ({PlanEntry entry, int from, int to});

/// Livro concluído fora da lista que ocupou uma vaga.
///
/// [at] nulo = só se sabe o ano.
typedef SlotBook = ({BookRow book, int pages, DateTime? at});

/// Livro em leitura fora da lista, que ocupa uma vaga: as páginas que ele custa ao
/// plano e quantas delas já foram lidas.
typedef SlotReading = ({BookRow book, int pages, int read, bool estimated});

class YearPlan {
  final int year;
  final YearGoal goal;
  final DateTime now;
  final DateTime start;
  final List<PlanEntry> entries;
  final int avgPages;
  final AverageBasis avgBasis;
  /// A velocidade média do que falta ler, livro a livro.
  final double pagesPerHour;

  /// Vagas livres (meta maior que a lista) e quantas já foram preenchidas por
  /// livros concluídos fora da lista.
  final int freeSlots;
  final List<SlotBook> filled;
  final List<SlotReading> taken;
  final int bonusBooks;
  final int slotPages; // páginas das vagas (preenchidas, ocupadas e vazias)
  final int slotRead; // lidas nas vagas
  final int booksDone; // todos os livros concluídos no ano
  final int pagesToday;
  final int pagesLast; // páginas no período do ritmo
  final int paceDays; // dias do período do ritmo
  final List<int> cumulative; // páginas acumuladas por dia desde o início (até hoje)
  final List<int> _doneByMonth;

  YearPlan._({
    required this.year,
    required this.goal,
    required this.now,
    required this.start,
    required this.entries,
    required this.avgPages,
    required this.avgBasis,
    required this.pagesPerHour,
    required this.freeSlots,
    required this.filled,
    required this.taken,
    required this.bonusBooks,
    required this.slotPages,
    required this.slotRead,
    required this.booksDone,
    required this.pagesToday,
    required this.pagesLast,
    required this.paceDays,
    required this.cumulative,
    required List<int> doneByMonth,
  }) : _doneByMonth = doneByMonth;

  DateTime get end => DateTime(year + 1);
  ReadingDays get days => goal.days;

  /// Lista sem ordem: qualquer livro, quando quiser.
  bool get free => goal.free;
  int get emptySlots => freeSlots - filled.length - taken.length;

  /// Dias de leitura do plano inteiro.
  int get planDays => math.max(1, days.count(start, end));
  bool get started => !now.isBefore(start);
  bool get over => !now.isBefore(end);

  int get totalPages => entries.fold<int>(0, (a, e) => a + e.planPages) + slotPages;
  int get readPages => entries.fold<int>(0, (a, e) => a + e.read) + slotRead;
  int get remainingPages => math.max(0, totalPages - readPages);
  int get estimatedCount => entries.where((e) => e.estimated && e.state != EntryState.done).length + taken.where((x) => x.estimated).length;
  int get abandoned => entries.where((e) => e.state == EntryState.gaveUp).length;
  bool get finished => remainingPages == 0 && booksDone >= goal.books;

  /// Dias de leitura que faltam, contando hoje.
  int get daysLeft => !started ? planDays : (over ? 0 : days.count(now, end));

  /// Hoje é dia de descanso no plano.
  bool get restToday => started && !over && !days.on(now);

  /// O próximo dia em que o plano espera leitura: hoje, se ainda falta.
  DateTime get nextDay => !started ? days.nth(start, 0) : days.nth(todayLeft > 0 ? dayOf(now) : addDays(now, 1), 0);

  /// Ritmo planejado (páginas por dia, do começo ao fim).
  double get plannedPerDay => totalPages / planDays;

  /// Páginas por dia necessárias a partir de hoje (o que se leu hoje conta).
  int get neededPerDay {
    if (!started) return plannedPerDay.ceil();
    if (daysLeft <= 0) return 0;
    return ((remainingPages + (restToday ? 0 : pagesToday)) / daysLeft).ceil();
  }

  int get minutesPerDay => (neededPerDay / pagesPerHour * 60).ceil();

  /// Cumprir a meta pediria mais de cinco horas por dia, bem acima do que se lê: o
  /// número deixou de ajudar, e o que interessa é com quantos livros o ano fecha.
  bool get outOfReach => started && !over && !finished && minutesPerDay > 300 && neededPerDay > pace * 1.5;

  /// Dias de calendário até o fim do ano, contando hoje.
  int get calendarLeft => math.max(0, daysBetween(now, end));
  int get missingBooks => math.max(0, goal.books - booksDone);

  /// "Faltam 48 livros para a meta. No seu ritmo, o ano fecha com 7."
  String get closingText {
    final left = missingBooks == 0 ? 'Faltam páginas da lista.' : '${remaining(missingBooks, 'livro', 'livros')} para a meta.';
    final n = booksBy(pace.round());
    return pace < 1 || n >= goal.books ? left : '$left No seu ritmo, o ano fecha com $n.';
  }

  int get todayLeft => restToday ? 0 : math.max(0, neededPerDay - pagesToday);

  /// Páginas que "deveriam" estar lidas no começo de hoje (linha reta).
  double get expectedPages {
    if (!started) return 0;
    final d = math.min(planDays, days.count(start, now));
    return totalPages * d / planDays;
  }

  /// Páginas à frente (+) ou atrás (−) da linha reta.
  int get aheadPages => (readPages - expectedPages).round();

  /// O mesmo, em dias de leitura no ritmo planejado.
  int get aheadDays => plannedPerDay <= 0 ? 0 : (aheadPages / plannedPerDay).round();

  /// Ritmo real (páginas por dia nos últimos [paceDays] dias).
  double get pace => paceDays <= 0 ? 0 : pagesLast / paceDays;

  /// Previsão de término no ritmo real (`null` = sem ritmo ou já terminou).
  DateTime? get projectedFinish => finishAt(pace);

  /// Quando o plano termina lendo [perDay] páginas por dia de leitura.
  DateTime? finishAt(num perDay) => remainingPages == 0 || perDay <= 0 ? null : days.nth(nextDay, (remainingPages / perDay).ceil() - 1);

  /// Os livros da lista que faltam, na ordem em que vale lê-los: os começados
  /// primeiro.
  List<PlanEntry> get queue => [
    for (final st in [EntryState.reading, EntryState.upcoming])
      for (final e in entries)
        if (e.state == st) e,
  ];

  /// O que falta de cada livro, na ordem em que vale ler: os da lista já começados, os
  /// que se está lendo fora dela (sem [PlanEntry]) e os da lista por começar.
  Iterable<({PlanEntry? entry, int left})> get _ahead sync* {
    final q = queue;
    for (final e in q.where((e) => e.state == EntryState.reading)) {
      yield (entry: e, left: e.remaining);
    }
    for (final x in taken) {
      yield (entry: null, left: x.pages - x.read);
    }
    for (final e in q.where((e) => e.state != EntryState.reading)) {
      yield (entry: e, left: e.remaining);
    }
  }

  /// Quantos livros o ano fecha lendo [perDay] páginas por dia de leitura.
  int booksBy(num perDay) {
    var pages = perDay * days.count(nextDay, end);
    var n = booksDone;
    for (final x in _ahead) {
      if (pages < x.left) return n;
      pages -= x.left;
      n++;
    }
    return n + pages ~/ avgPages;
  }

  /// Os livros da lista que não cabem no ano lendo [perDay] páginas por dia.
  List<PlanEntry> leftOver(num perDay) {
    var pages = perDay * days.count(nextDay, end);
    final all = _ahead.toList();
    for (final (i, x) in all.indexed) {
      if (pages < x.left) return [for (final y in all.skip(i)) ?y.entry];
      pages -= x.left;
    }
    return const [];
  }

  /// No ritmo de hoje, o ano acaba antes do plano (precisa de uma semana de
  /// leitura para dizer).
  bool get short => started && !over && paceDays >= 7 && remainingPages > 0 && !(projectedFinish?.isBefore(end) ?? false);

  /// O que ler hoje, livro a livro, até cumprir [todayLeft].
  List<DayStep> get todaySteps {
    var left = todayLeft;
    final out = <DayStep>[];
    for (final e in queue) {
      if (free && e.state != EntryState.reading) break; // o próximo é escolha de quem lê
      final n = math.min(left, e.remaining);
      if (n <= 0) continue;
      out.add((entry: e, from: e.currentPage, to: e.currentPage + n));
      left -= n;
    }
    return out;
  }

  /// Páginas por dia que o plano pede a partir do próximo dia de leitura,
  /// depois de hoje.
  int get neededNext {
    final n = days.count(addDays(now, 1), end);
    return n <= 0 ? 0 : (remainingPages / n).ceil();
  }

  /// Quando cada vaga ainda livre (ou, sem ordem, cada livro) deve estar pronta.
  final List<DateTime> slotUntil = [];

  /// Reparte o que falta entre os livros, de hoje a 31 de dezembro.
  void _reschedule() {
    final rest = remainingPages, from = nextDay, n = days.count(from, end);
    if (rest <= 0 || n <= 0) return;
    var cum = 0.0;
    DateTime last() => days.nth(from, ((n * cum / rest).ceil() - 1).clamp(0, n - 1));
    for (final (:entry, :left) in _ahead) {
      final e = entry;
      if (free || e == null) {
        cum += left;
        slotUntil.add(last());
        continue;
      }
      e.from = days.nth(from, math.min(n - 1, n * cum ~/ rest));
      cum += e.remaining;
      e.until = last();
    }
    for (var i = 0; i < emptySlots; i++) {
      cum += avgPages;
      slotUntil.add(last());
    }
  }

  /// Mês a mês: o que já foi lido e o que ainda vem.
  List<MonthPlan> get months {
    final due = [for (final e in queue) ?e.until, ...slotUntil];
    return [
      for (var m = 1; m <= 12; m++) MonthPlan(m, due.where((d) => d.month == m).length, _doneByMonth[m - 1]),
    ];
  }

  /// Quanto ler por dia para recuperar o atraso em [days] dias (`null` se em dia).
  int? catchUpPerDay([int span = 14]) {
    if (!started || aheadPages >= 0 || daysLeft <= 0) return null;
    final d = math.max(1, days.count(now, addDays(now, math.min(span, daysBetween(now, end)))));
    return (plannedPerDay + (-aheadPages) / d).ceil();
  }

  int get catchUpDays => math.min(14, daysBetween(now, end));

  /// Atrasado em relação à linha do plano (então o "necessário por dia" só
  /// fecha o ano em 31/12 — não recupera o atraso).
  bool get behind => started && !over && aheadDays <= -1;

  /// Frase curta de hoje, sem prometer "ritmo" quando se está atrasado.
  String get todayShort {
    String pages(int n) => plural(n, 'página', 'páginas');
    if (!started) return '${pages(neededPerDay)} por dia a partir de 1º de janeiro';
    if (finished) return 'Plano concluído!';
    if (over) return 'O ano terminou';
    if (restToday) return 'Hoje é dia de descanso';
    if (outOfReach) return '${remaining(missingBooks, 'livro', 'livros')}, e o ano tem mais ${plural(calendarLeft, 'dia', 'dias')}';
    if (todayLeft > 0) return 'Hoje, ${pages(todayLeft)} para ${behind ? 'fechar o ano' : 'ficar no ritmo'}';
    return behind ? 'Mínimo de hoje feito' : 'Meta de hoje cumprida';
  }

  /// O livro da vez: o primeiro "lendo" da lista; senão o próximo a começar (sem
  /// ordem, nenhum).
  PlanEntry? get current {
    for (final e in entries) {
      if (e.state == EntryState.reading) return e;
    }
    if (free) return null;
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
    if (d >= 1) return d == 1 ? '1 dia de vantagem' : '$d dias de vantagem';
    if (d <= -1) return d == -1 ? '1 dia de atraso' : '${-d} dias de atraso';
    return 'No ritmo certo';
  }
}

/// A leitura de um livro que responde por ele no plano de [start] a [end], e como
/// ele estava no fim do ano: vale a que terminou no plano; senão a que estava em
/// curso (ou foi abandonada nele); senão a que terminou no mesmo ano, antes de a
/// meta existir. Nula se nenhuma diz respeito a este ano.
(ReadRow?, EntryState) _readFor(List<ReadRow> reads, DateTime start, DateTime end) {
  ReadRow? done, earlier, open;
  var state = EntryState.reading;
  for (final r in reads) {
    final at = r.finishedAt;
    if (r.status == 'done' && at != null && at.isBefore(end)) {
      if (!at.isBefore(start)) done = r;
      if (at.isBefore(start) && at.year == start.year) earlier = r;
    } else if (!r.startedAt.isBefore(end) || (r.status == 'done' && at == null)) {
      continue;
    } else if (r.status == 'gaveUp' && (at == null || at.isBefore(end))) {
      if ((at ?? r.startedAt).isBefore(start)) continue; // largado antes do plano: há de se tentar de novo
      (open, state) = (r, EntryState.gaveUp);
    } else {
      (open, state) = (r, EntryState.reading);
    }
  }
  if (done != null) return (done, EntryState.done);
  if (open != null) return (open, state);
  if (earlier != null) return (earlier, EntryState.done);
  return (null, EntryState.upcoming);
}

/// Os livros da lista da meta que ainda esperam, na ordem dela: nem lidos no ano, nem
/// em curso, nem abandonados. Os que não estão à mão vêm por último.
List<BookRow> goalWaiting(Snapshot s, YearGoal goal) {
  final (start, end) = _spanOf(goal);
  final left = [
    for (final id in goal.bookIds)
      if (_readFor(s.readsOf(id), start, end).$2 == EntryState.upcoming) ?s.book(id),
  ];
  return [...left.where(atHand), ...left.where((b) => !atHand(b))];
}

/// De quando a quando vale a meta: do dia em que foi feita, se foi no próprio ano.
(DateTime, DateTime) _spanOf(YearGoal goal) {
  final set = goal.setAt == null ? null : dayOf(goal.setAt!);
  final first = DateTime(goal.year);
  return (set != null && set.year == goal.year && set.isAfter(first) ? set : first, DateTime(goal.year + 1));
}

/// Monta o plano do [year]. [now] é "hoje".
YearPlan buildPlan(Snapshot s, YearGoal goal, DateTime now, {num? pagesPerHour}) {
  final year = goal.year;
  final (start, end) = _spanOf(goal);
  final (pages: avg, basis: avgBasis) = averageOf(s);
  final today = dayOf(now);
  final tomorrow = addDays(today, 1);

  final listIds = [
    for (final id in goal.bookIds)
      if (s.book(id) != null) id,
  ];
  final allEvents = <PageEvent>[]; // avanços desde o início do plano, dos livros que contam
  final loose = <(DateTime, int)>[]; // o que separa os avanços das páginas que o plano conta

  /// O livro que acabou sem registro de toda página, ou com avanços além do tamanho que
  /// tem: a diferença entra na curva, para ela terminar nas páginas lidas do plano.
  void settle(DateTime? at, int pages) {
    if (at != null && pages != 0) loose.add((at, pages));
  }


  /// As páginas de uma leitura antes do plano e os avanços dentro dele. O ponto de
  /// partida é o que se leu antes, ou o "já tinha lido" ao registrar.
  (int, List<PageEvent>) split(ReadRow read, EntryState state) {
    bool isBase(PageEvent e) => e.at.isBefore(start) || (!e.dated && (e.since == null || e.since!.isBefore(start)) && state != EntryState.done);
    final ev = [for (final e in s.eventsOf(read)) if (e.at.isBefore(end)) e];
    return (ev.where(isBase).fold<int>(0, (a, e) => a + e.pages), ev.where((e) => !isBase(e)).toList());
  }

  final entries = <PlanEntry>[];

  for (final id in listIds) {
    final b = s.book(id)!;
    final pages = (b.pageCount ?? 0) > 0 ? b.pageCount! : avg;
    final estimated = (b.pageCount ?? 0) <= 0;
    final (read, state) = _readFor(s.readsOf(id), start, end);
    if (read == null) {
      // nunca lido, ou só antes do plano: releitura → tudo por ler
      entries.add(PlanEntry(book: b, pages: pages, estimated: estimated, baseline: 0, read: 0, state: state));
      continue;
    }
    final day = finishDay(read) == null ? null : read.finishedAt;
    // A nota é a daquela leitura, e não a que o livro ganhou depois.
    final then = state == EntryState.done ? ratedAs(b, read.rating) : b;
    if (state == EntryState.done && read.finishedAt!.isBefore(start)) {
      // lido neste ano, antes de a meta existir: conta como lido, e não adianta
      // nem cobra página nenhuma
      entries.add(PlanEntry(book: then, pages: pages, estimated: estimated, baseline: pages, read: 0, state: state, finishedAt: day));
      continue;
    }
    final (before, inPlan) = split(read, state);
    allEvents.addAll(inPlan);
    final readNow = inPlan.fold<int>(0, (a, e) => a + e.pages);
    final baseline = math.max(0, math.min(pages, before));
    final counted = state == EntryState.done ? math.max(0, pages - baseline) : math.max(0, math.min(pages - baseline, readNow));
    settle(state == EntryState.done ? read.finishedAt! : inPlan.lastOrNull?.at, counted - readNow);
    entries.add(
      PlanEntry(
        book: then,
        pages: pages,
        estimated: estimated,
        baseline: baseline,
        read: counted,
        state: state,
        finishedAt: state == EntryState.done ? day : null,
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
      if (r.status == 'done' && r.finishedAt != null && !r.finishedAt!.isBefore(DateTime(year)) && r.finishedAt!.isBefore(end)) {
        offDone.add((b, r));
      }
    }
    if (_readFor(s.readsOf(b.id), start, end) case (final r?, EntryState.reading)) offReading.add((b, r));
  }
  offDone.sort((a, c) => a.$2.finishedAt!.compareTo(c.$2.finishedAt!));
  final filled = <SlotBook>[];
  var slotPages = 0, slotRead = 0;
  for (final (b, r) in offDone.take(slots)) {
    final ev = s.eventsOf(r).where((e) => !e.at.isBefore(start) && e.at.isBefore(end)).toList();
    final p = ev.fold<int>(0, (a, e) => a + e.pages);
    allEvents.addAll(ev);
    slotPages += p;
    slotRead += p;
    filled.add((book: b, pages: p, at: r.yearOnly ? null : r.finishedAt));
  }
  // O que se está lendo ocupa uma vaga com o tamanho que tem: 640 páginas são 640, e
  // não a média. O pausado só conta se foi lido dentro do plano. Antes de o ano começar,
  // nenhum: o que se lê agora pode acabar até lá.
  final going = <(SlotReading, List<PageEvent>)>[];
  for (final (b, r) in now.isBefore(start) ? const <(BookRow, ReadRow)>[] : offReading) {
    final (before, ev) = split(r, EntryState.reading);
    final n = math.max<int>(0, ev.fold<int>(0, (a, e) => a + e.pages));
    if (n == 0 && r.status != 'reading') continue;
    final known = (b.pageCount ?? 0) > 0;
    final cost = math.max<int>(0, (known ? b.pageCount! : avg) - math.max<int>(0, before));
    going.add(((book: b, pages: known ? cost : math.max<int>(cost, n), read: known ? math.min<int>(cost, n) : n, estimated: !known), ev));
  }
  going.sort((a, b) => a.$1.read != b.$1.read ? b.$1.read.compareTo(a.$1.read) : a.$1.book.id.compareTo(b.$1.book.id));
  final taken = <SlotReading>[];
  for (final (x, ev) in going.take(slots - filled.length)) {
    taken.add(x);
    allEvents.addAll(ev);
    settle(ev.lastOrNull?.at, x.read - ev.fold<int>(0, (a, e) => a + e.pages));
    slotPages += x.pages;
    slotRead += x.read;
  }
  slotPages += (slots - filled.length - taken.length) * avg;

  // Prazos: a lista em ordem, cada livro com fatia proporcional às páginas.
  final total = entries.fold<int>(0, (a, e) => a + e.planPages) + slotPages;
  final days = goal.days;
  final span = math.max(1, days.count(start, end));
  var cum = 0;
  int at(int c) => total <= 0 ? span : (span * c / total).round();
  DateTime lastDay(int c) => days.nth(start, math.max(0, at(c) - 1));
  for (final e in entries) {
    e.startBy = days.nth(start, at(cum));
    cum += e.planPages;
    e.dueBy = lastDay(cum);
  }

  // Ritmo real: últimos 30 dias (desde o início do plano, se mais recente).
  // Antes de o plano começar, o ritmo é o de agora, com qualquer livro.
  final monthAgo = addDays(today, -29), ahead = now.isBefore(start);
  final last = !ahead && monthAgo.isBefore(start) ? start : monthAgo;
  final paceDays = days.count(last, tomorrow);
  // Sem dia exato só entra no ritmo se com certeza foi lido dentro do período.
  final paceEvents = [for (final e in ahead ? s.allEvents : allEvents) if (e.surelySince(last)) e];

  // Curva acumulada (por dia, do início até hoje).
  final cumulative = <int>[];
  if (!now.isBefore(start)) {
    final lastDay = now.isBefore(end) ? today : addDays(end, -1);
    final perDay = <int, int>{};
    final n = daysBetween(start, lastDay);
    for (final (at, pages) in [for (final e in allEvents) (e.at, e.pages), ...loose]) {
      final k = daysBetween(start, at).clamp(0, n);
      perDay[k] = (perDay[k] ?? 0) + pages;
    }
    var acc = 0;
    for (var d = 0; d <= n; d++) {
      acc += perDay[d] ?? 0;
      cumulative.add(acc);
    }
  }

  final plan = YearPlan._(
    year: year,
    goal: goal,
    now: now,
    start: start,
    entries: entries,
    avgPages: avg,
    avgBasis: avgBasis,
    pagesPerHour: pagesPerHour != null && pagesPerHour > 0 ? pagesPerHour.toDouble() : _speedOf(s, entries, taken, (slots - filled.length - taken.length) * avg),
    freeSlots: slots,
    filled: filled,
    taken: taken,
    bonusBooks: math.max(0, offDone.length - filled.length),
    slotPages: slotPages,
    slotRead: slotRead,
    booksDone: booksDoneInYear(s, year),
    pagesToday: math.max(0, pagesBetween(allEvents, today, tomorrow, datedOnly: true)),
    pagesLast: paceDays > 0 ? math.max(0, pagesBetween(paceEvents, last, tomorrow)) : 0,
    paceDays: paceDays,
    cumulative: cumulative,
    doneByMonth: [for (var m = 1; m <= 12; m++) totals(s, DateRange.month(year, m)).books],
  );
  plan._reschedule();
  return plan;
}

/// Páginas por hora de tudo o que falta: cada livro no seu tempo, e a vaga sem livro no
/// tempo geral da pessoa.
double _speedOf(Snapshot s, List<PlanEntry> entries, List<SlotReading> taken, int emptyPages) {
  final paces = Paces(s);
  var pages = 0;
  var hours = 0.0;
  void add(int n, double speed) {
    if (n <= 0) return;
    pages += n;
    hours += n / speed;
  }

  for (final e in entries) {
    add(e.planPages - e.read, paces.of(e.book, pages: e.pages).pagesPerHour);
  }
  for (final x in taken) {
    add(x.pages - x.read, paces.of(x.book, pages: x.pages).pagesPerHour);
  }
  add(emptyPages, paces.general.pagesPerHour);
  return pages == 0 ? paces.general.pagesPerHour : pages / hours;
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
  // entre os já lidos, primeiro os que se quer reler; por último os de "nunca mais"
  final wish = {for (final b in out) b.id: switch (rereadOf(s, b)) { Reread.again => 0, null => 1, Reread.never => 2 }};
  out.sort((a, b) {
    var c = rank(s.statusOf(a)).compareTo(rank(s.statusOf(b)));
    if (c == 0 && s.statusOf(a) == BookStatus.done) c = wish[a.id]!.compareTo(wish[b.id]!);
    return c != 0 ? c : a.title.toLowerCase().compareTo(b.title.toLowerCase());
  });
  return out;
}

/// O que a meta pede no dia a dia, com as páginas dos livros já escolhidos ([ids]) e
/// dos que se está lendo; só a vaga sem livro entra com a média. Com o ano já correndo
/// em [now], a conta é do que falta, nos dias que restam.
PacePlan planFor(Snapshot s, int goal, int year, num? pagesPerHour, [ReadingDays days = const ReadingDays(), DateTime? now, List<int> ids = const []]) {
  final at = now ?? _eve(year);
  final plan = buildPlan(s, YearGoal(year: year, books: goal, bookIds: ids, days: days), at, pagesPerHour: pagesPerHour);
  final from = plan.started ? dayOf(at) : plan.start;
  return PacePlan(
    math.max(goal - (plan.started ? plan.booksDone : 0), 1),
    plan.avgPages,
    daysBetween(from, plan.end),
    plan.pagesPerHour,
    days.count(from, plan.end),
    plan.remainingPages,
    plan.neededPerDay,
  );
}

/// A véspera do ano: dele, nada passou ainda.
DateTime _eve(int year) => DateTime(year - 1, 12, 31);

/// Resumo de uma seleção (para o seletor e para a cerimônia).
class SelectionSummary {
  final int books;

  /// As páginas que faltam ler.
  final int pages;
  final int estimated; // livros sem nº de páginas (usam a média)
  final int perDay;
  final int hours;

  /// As páginas do ano inteiro: as que faltam e as já lidas nele.
  final int yearPages;

  /// Quantas vezes as páginas do ano anterior (`null` sem histórico).
  final double? vsLastYear;
  const SelectionSummary(this.books, this.pages, this.estimated, this.perDay, this.hours, this.yearPages, this.vsLastYear);
}

/// As mesmas contas do plano ([buildPlan]) para uma lista ainda não gravada. Com o ano
/// já correndo em [now], conta só o que falta ler, de hoje em diante.
SelectionSummary summarizeSelection(Snapshot s, List<int> ids, int goalBooks, int year, num? pagesPerHour, [ReadingDays when = const ReadingDays(), DateTime? now]) {
  final live = [for (final id in ids) if (s.book(id) != null) id];
  final plan = buildPlan(s, YearGoal(year: year, books: goalBooks, bookIds: live, days: when), now ?? _eve(year), pagesPerHour: pagesPerHour);
  final prev = totals(s, DateRange.year(year - 1)).pages;
  final whole = plan.remainingPages + (plan.started ? totals(s, DateRange.year(year)).pages : 0);
  return SelectionSummary(
    live.length,
    plan.remainingPages,
    plan.entries.where((e) => e.estimated && e.state != EntryState.done).length,
    plan.neededPerDay,
    (plan.remainingPages / plan.pagesPerHour).ceil(),
    whole,
    prev > 0 ? whole / prev : null,
  );
}
