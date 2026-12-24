import '../data/app_database.dart';
import 'goals.dart' show parseIdList;
import 'snapshot.dart';
import 'insights.dart';
import 'stats.dart';

/// Quantos livros cabem entre os favoritos de um ano.
const kFavorites = 5;

/// Onde fica a escolha do ano: ids em ordem, o primeiro é o livro do ano.
String favoritesKey(int year) => 'favorites_$year';

/// Os livros terminados no ano, sem repetir releitura: maior nota primeiro, e
/// entre notas iguais o mais recente.
List<BookRow> favoriteCandidates(Snapshot s, int year) {
  final at = <int, DateTime>{}, books = <int, BookRow>{};
  for (final f in finishedIn(s, DateRange.year(year))) {
    books[f.book.id] = f.book;
    final before = at[f.book.id];
    if (before == null || f.at.isAfter(before)) at[f.book.id] = f.at;
  }
  return books.values.toList()
    ..sort((a, b) {
      final r = (b.rating ?? 0).compareTo(a.rating ?? 0);
      return r != 0 ? r : at[b.id]!.compareTo(at[a.id]!);
    });
}

/// Os favoritos que a pessoa escolheu, em ordem. Livro apagado, ou que deixou de
/// ser daquele ano, sai sozinho.
List<BookRow> pickedFavorites(Snapshot s, int year) {
  final ids = parseIdList(s.settings[favoritesKey(year)]);
  if (ids.isEmpty) return const [];
  final done = {for (final b in favoriteCandidates(s, year)) b.id: b};
  return [for (final id in ids) ?done[id]].take(kFavorites).toList();
}

/// Sem escolha, valem as notas: 4,5 ou mais; se não houver nenhuma, as de 4.
List<BookRow> favoritesByRating(List<BookRow> sorted) {
  final top = [for (final b in sorted) if ((b.rating ?? 0) >= 4.5) b];
  return (top.isEmpty ? [for (final b in sorted) if ((b.rating ?? 0) >= 4) b] : top).take(kFavorites).toList();
}

/// Anos com livro terminado, do mais recente ao mais antigo.
List<int> yearsWithBooks(Snapshot s) =>
    {for (final r in s.reads) if (r.status == 'done' && s.book(r.bookId) != null) ?r.finishedAt?.year}.toList()..sort((a, b) => b.compareTo(a));
