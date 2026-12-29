import '../data/app_database.dart';
import 'insights.dart';
import 'library_query.dart';
import 'reading_plan.dart';
import 'snapshot.dart';
import 'stats.dart';

/// Os livros da meta de um ano, todos, em trechos, para vê-los como na biblioteca: em
/// cima o que falta ler (ou ficou sem ler, se o ano acabou) e, por último, o que já foi
/// lido.
///
/// "Lido" é tudo o que se terminou no ano, da lista ou não: é assim que a meta conta.
List<LibrarySection> goalSections(Snapshot s, YearPlan plan) {
  final read = goalRead(s, plan), ids = {for (final b in read) b.id};
  final queue = plan.queue.where((e) => !ids.contains(e.book.id));
  List<BookRow> of(EntryState x) => [for (final e in queue) if (e.state == x) e.book];
  return [
    if (plan.over) ...[
      LibrarySection('Ficaram pela metade', of(EntryState.reading)),
      LibrarySection('Ficaram sem ler', of(EntryState.upcoming)),
    ] else ...[
      LibrarySection('Para ler em ${plan.year}', [for (final e in queue) e.book]),
    ],
    LibrarySection('Abandonados', [for (final e in plan.entries) if (e.state == EntryState.gaveUp && !ids.contains(e.book.id)) e.book]),
    LibrarySection('Lidos em ${plan.year}', read),
  ].where((x) => x.books.isNotEmpty).toList();
}

/// O que já se leu no ano da meta, do último ao primeiro; por fim, os sem dia certo.
List<BookRow> goalRead(Snapshot s, YearPlan plan) {
  // A nota é a que o livro teve naquele ano, e não a de uma releitura depois dele.
  final books = finishedBooks(s, DateRange.year(plan.year));
  final at = <int, (BookRow, DateTime?)>{
    for (final e in plan.entries)
      if (e.state == EntryState.done) e.book.id: (books[e.book.id] ?? e.book, e.finishedAt),
  };
  // De quem só se sabe o ano, o dia guardado não vale como dia.
  for (final f in finishedIn(s, DateRange.year(plan.year))) {
    final day = f.read.yearOnly ? null : f.at;
    final was = at[f.book.id];
    if (was == null || (was.$2 != null && day != null && day.isAfter(was.$2!))) at[f.book.id] = (books[f.book.id]!, day);
  }
  final done = at.values.toList()
    ..sort((a, b) => a.$2 == null || b.$2 == null ? (a.$2 == null ? (b.$2 == null ? 0 : 1) : -1) : b.$2!.compareTo(a.$2!));
  return [for (final d in done) d.$1];
}

/// O ano que a guia das metas abre: o de agora, se tem meta; senão o próximo; senão
/// a última que houve. Sem nenhuma, o de agora, para definir.
int goalYearToOpen(List<int> withGoal, int now) {
  if (withGoal.contains(now) || withGoal.isEmpty) return now;
  final next = withGoal.where((y) => y > now);
  return next.isNotEmpty ? next.reduce((a, b) => a < b ? a : b) : withGoal.reduce((a, b) => a > b ? a : b);
}
