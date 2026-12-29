import 'dart:math' as math;

import '../data/app_database.dart';
import 'goals.dart';
import 'possession.dart';
import 'reading_plan.dart';
import 'series.dart';
import 'snapshot.dart';
import '../core/text.dart';

/// Um livro que faz sentido pôr na meta, e por quê.
typedef PlanIdea = ({BookRow book, String why});

/// Sugestões para a lista do [year], da mais forte à mais fraca. Só olha a
/// biblioteca: o que está começado, o que ficou do ano anterior, o próximo de
/// uma série, o idioma da meta extra, autores bem avaliados, o que espera há
/// mais tempo e, no fim, livros curtos.
List<PlanIdea> planIdeas(Snapshot s, {required int year, required List<int> chosen, required DateTime now, Set<String> langs = const {}, int limit = 12}) {
  final behind = {for (final b in leftBehind(s, year, now: now)) b.id};
  final next = {
    for (final v in seriesViews(s))
      if (v.started) ?v.next?.id: v.name,
  };
  // De cada autor, o livro mais bem avaliado (4 estrelas ou mais).
  final loved = <String, BookRow>{};
  for (final b in s.books) {
    if ((b.rating ?? 0) < 4) continue;
    for (final a in s.authorsOf(b)) {
      if ((loved[a]?.rating ?? 0) < b.rating!) loved[a] = b;
    }
  }

  (double, String)? judge(BookRow b) {
    final st = s.statusOf(b);
    if (st == BookStatus.reading || st == BookStatus.paused) {
      final left = (b.pageCount ?? 0) - s.currentPage(b);
      return (100, left > 0 ? 'Já começado, ${left == 1 ? 'falta' : 'faltam'} ${plural(left, 'página', 'páginas')}' : 'Já começado');
    }
    if (behind.contains(b.id)) return (90, 'Ficou da lista de ${year - 1}');
    if (next[b.id] case final name?) return (80, 'O próximo de $name');
    if (langs.contains(b.languageCode)) return (60, 'Em idioma da meta extra');
    for (final a in s.authorsOf(b)) {
      if (loved[a] case final x? when x.id != b.id) return (40 + x.rating!, 'De $a, como ${x.title}');
    }
    final since = b.acquiredAt ?? b.createdAt;
    final months = (now.year - since.year) * 12 + now.month - since.month;
    if (s.isWaiting(b) && months >= 6) {
      return (10 + math.min(28, months / 2), months >= 24 ? 'Espera na estante há ${months ~/ 12} anos' : 'Espera na estante há $months meses');
    }
    final pages = b.pageCount ?? 0;
    if (pages > 0 && pages <= 180) return (14, 'Curto, ${plural(pages, 'página', 'páginas')}');
    if (pages >= 600) return (8, 'Um calhamaço de ${thousands(pages)} páginas');
    final wanted = st == BookStatus.wishlist;
    if (!atHand(b)) return (5, wanted ? 'Você quer ler' : 'Está na biblioteca');
    final where = hasPrint(b) ? 'está na estante' : hasDigital(b) ? 'está no acervo digital' : 'está com você';
    return (wanted ? 7 : 6, wanted ? 'Você quer ler, e já $where' : 'Já $where');
  }

  final found = [
    for (final b in planCandidates(s))
      if (!chosen.contains(b.id))
        if (judge(b) case (final score, final why)) (score: score, idea: (book: b, why: why)),
  ]..sort((a, b) {
      final c = b.score.compareTo(a.score);
      return c != 0 ? c : a.idea.book.title.compareTo(b.idea.book.title);
    });
  // Um autor por vez: os outros dele vão para o fim da fila.
  final seen = <String>{};
  final first = <PlanIdea>[], later = <PlanIdea>[];
  for (final f in found) {
    final who = s.authorsOf(f.idea.book).firstOrNull;
    (f.score >= 80 || who == null || seen.add(who) ? first : later).add(f.idea);
  }
  return [...first, ...later].take(limit).toList();
}

/// Livros da lista do ano anterior ao [year] que não foram terminados.
List<BookRow> leftBehind(Snapshot s, int year, {required DateTime now}) {
  final g = readGoal(s.settings, year - 1, now: now);
  if (g == null) return const [];
  bool since(BookRow b) => s.readsOf(b.id).any((r) => {'done', 'gaveUp'}.contains(r.status) && r.finishedAt != null && r.finishedAt!.year >= year);
  return [
    for (final e in buildPlan(s, g, now).entries)
      if ((e.state == EntryState.reading || e.state == EntryState.upcoming) && !since(e.book)) e.book,
  ];
}

enum PlanOrder {
  alternate('Intercalar longos e curtos'),
  shortFirst('Dos curtos aos longos'),
  longFirst('Dos longos aos curtos');

  final String label;
  const PlanOrder(this.label);
}

/// A lista em outra ordem. Os já começados continuam na frente, e os volumes de
/// uma série nunca trocam de ordem entre si.
List<int> orderPlan(Snapshot s, List<int> ids, PlanOrder order) {
  bool going(int id) => switch (s.statusOf(s.book(id)!)) {
    BookStatus.reading || BookStatus.paused => true,
    _ => false,
  };
  final live = [
    for (final id in ids)
      if (s.book(id) != null) id,
  ];
  final avg = averagePages(s);
  int left(int id) => (s.book(id)!.pageCount ?? 0) > 0 ? s.book(id)!.pageCount! : avg;
  final head = [
    for (final id in live)
      if (going(id)) id,
  ];
  final rest = [
    for (final id in live)
      if (!going(id)) id,
  ]..sort((a, b) {
      final c = left(a).compareTo(left(b));
      return c != 0 ? c : live.indexOf(a).compareTo(live.indexOf(b));
    });
  final arranged = switch (order) {
    PlanOrder.shortFirst => rest,
    PlanOrder.longFirst => rest.reversed.toList(),
    // Um longo, um curto, o segundo mais longo, o segundo mais curto…
    PlanOrder.alternate => [
      for (var i = 0; i < rest.length; i++) i.isEven ? rest[rest.length - 1 - i ~/ 2] : rest[i ~/ 2],
    ],
  };
  // Os lugares que uma série ocupa ficam; os volumes entram neles em ordem.
  final out = [...head, ...arranged];
  final places = <String, List<int>>{};
  for (var i = head.length; i < out.length; i++) {
    if (s.book(out[i])!.seriesName case final name?) (places[name] ??= []).add(i);
  }
  for (final at in places.values) {
    final books = [for (final i in at) s.book(out[i])!]
      ..sort((a, b) => (a.seriesIndex ?? double.infinity).compareTo(b.seriesIndex ?? double.infinity));
    for (var i = 0; i < at.length; i++) {
      out[at[i]] = books[i].id;
    }
  }
  return out;
}
