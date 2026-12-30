import '../core/text.dart';
import '../data/app_database.dart';
import 'snapshot.dart';

/// Vontade de reler: "Pretendo reler" ou "Nunca mais". Não há campo próprio: são
/// duas etiquetas comuns, das que a pessoa já usa. Assim entram sozinhas na
/// busca, nos filtros, na planilha e na cópia de segurança, e quem já as tinha
/// criado à mão (como tag ou como coleção) vê os mesmos livros aqui.
enum Reread {
  again('Pretendo reler', {'pretendo reler', 'quero reler', 'vou reler', 'reler'}),
  never('Nunca mais', {'nunca mais', 'nao reler', 'nao quero reler', 'nunca reler'});

  /// Como aparece na tela e como a etiqueta é criada, se ainda não existir.
  final String label;
  final Set<String> _names;
  const Reread(this.label, this._names);

  /// A etiqueta ou coleção [name] quer dizer isto?
  bool named(String name) => _names.contains(fold(name.trim().replaceFirst(RegExp('^#+'), '')).trim());
}

/// Esta etiqueta é uma intenção de releitura?
bool isRereadName(String name) => Reread.values.any((r) => r.named(name));

/// O que está marcado no livro. Se houver as duas marcas, nenhuma vale: a pessoa
/// ainda não se decidiu.
Reread? rereadOf(Snapshot s, BookRow b) => s.once('reread', () {
      // Só os livros de alguma etiqueta (ou coleção) que quer dizer isto.
      final marks = <int, Set<Reread>>{};
      for (final r in Reread.values) {
        for (final id in [
          for (final t in s.tags) if (r.named(t.name)) ...s.bookIdsMarked(t.id),
          for (final c in s.collections) if (r.named(c.name)) ...s.bookIdsIn(c.id),
        ]) {
          (marks[id] ??= {}).add(r);
        }
      }
      return marks;
    })[b.id]?.singleOrNull;

/// O que as marcas contam juntas.
class RereadPicture {
  /// Do mais bem avaliado ao menos; os sem nota por último.
  final List<BookRow> again, never;

  /// Autores e países com mais livros por reler (dois ou mais, ou um que seja o
  /// de todos).
  final List<(String, int)> authors, countries;

  /// Nota média dos avaliados em cada grupo.
  final double? againRating, neverRating;

  /// Onde a nota e a vontade não combinam: nota alta e "nunca mais", nota baixa e
  /// "pretendo reler".
  final List<BookRow> lovedOnce, secondChance;
  const RereadPicture._(this.again, this.never, this.authors, this.countries, this.againRating, this.neverRating, this.lovedOnce, this.secondChance);
  bool get isEmpty => again.isEmpty && never.isEmpty;
}

RereadPicture rereadPicture(Snapshot s, Iterable<BookRow> books) {
  final again = <BookRow>[], never = <BookRow>[];
  for (final b in books) {
    switch (rereadOf(s, b)) {
      case Reread.again:
        again.add(b);
      case Reread.never:
        never.add(b);
      case null:
    }
  }
  for (final l in [again, never]) {
    l.sort((a, b) => a.rating != b.rating ? (b.rating ?? -1).compareTo(a.rating ?? -1) : a.title.compareTo(b.title));
  }
  List<(String, int)> most(Iterable<String> Function(BookRow) of) {
    final n = <String, int>{};
    for (final b in again) {
      for (final k in of(b)) {
        n[k] = (n[k] ?? 0) + 1;
      }
    }
    return [for (final e in n.entries) if (e.value > 1) (e.key, e.value)]
      ..sort((a, b) => a.$2 != b.$2 ? b.$2.compareTo(a.$2) : a.$1.compareTo(b.$1));
  }

  double? mean(List<BookRow> l) {
    final r = [for (final b in l) ?b.rating];
    return r.isEmpty ? null : r.reduce((a, b) => a + b) / r.length;
  }

  return RereadPicture._(
    again,
    never,
    most(s.authorsOf),
    most((b) => [?b.originCountry]),
    mean(again),
    mean(never),
    [for (final b in never) if ((b.rating ?? 0) >= 4) b],
    [for (final b in again) if (b.rating != null && b.rating! <= 3) b],
  );
}
