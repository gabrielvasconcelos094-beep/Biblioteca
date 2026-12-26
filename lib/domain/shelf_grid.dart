import '../data/app_database.dart';
import 'snapshot.dart';

/// O endereço de uma prateleira dentro da estante. A letra é a coluna, e o número, a
/// fileira: B3 é a segunda coluna, terceira fileira. Numa estante de uma coluna só, a
/// letra pode faltar.
class ShelfSpot implements Comparable<ShelfSpot> {
  /// "A", "B"…; vazia quando o rótulo é só o número.
  final String column;
  final int row;
  const ShelfSpot(this.column, this.row);

  /// O lugar que [label] diz, ou nulo se é um nome qualquer ("TOPO").
  static ShelfSpot? of(String label) {
    final m = RegExp(r'^([A-Z]?)([1-9]\d?)$').firstMatch(label);
    return m == null ? null : ShelfSpot(m.group(1)!, int.parse(m.group(2)!));
  }

  String get label => '$column$row';

  @override
  int compareTo(ShelfSpot o) => column != o.column ? column.compareTo(o.column) : row.compareTo(o.row);
  @override
  bool operator ==(Object other) => other is ShelfSpot && other.column == column && other.row == row;
  @override
  int get hashCode => Object.hash(column, row);
}

/// Uma estante vista de frente: as colunas lado a lado e as fileiras empilhadas.
class ShelfGrid {
  /// Da esquerda para a direita.
  final List<String> columns;

  /// De cima para baixo.
  final List<int> rows;

  /// A fileira 1 é a de baixo?
  final bool up;
  final Map<ShelfSpot, ShelfRow> at;

  /// As que têm nome próprio, na ordem em que a pessoa as deixou.
  final List<ShelfRow> others;
  const ShelfGrid._(this.columns, this.rows, this.up, this.at, this.others);

  /// [up]: o sentido quando as prateleiras não dizem qual é.
  factory ShelfGrid.of(List<ShelfRow> shelves, {bool up = false}) {
    final at = <ShelfSpot, ShelfRow>{}, others = <ShelfRow>[];
    for (final x in shelves) {
      if (ShelfSpot.of(x.label) case final spot?) {
        at[spot] = x;
      } else {
        others.add(x);
      }
    }
    final columns = {for (final k in at.keys) k.column}.toList()..sort();
    final rows = {for (final k in at.keys) k.row}.toList()..sort();
    final rising = direction(shelves) ?? up;
    return ShelfGrid._(columns, rising ? rows.reversed.toList() : rows, rising, at, others);
  }

  /// Em que sentido as fileiras estão guardadas: verdadeiro com a 1 embaixo, nulo se
  /// nenhuma coluna tem duas.
  static bool? direction(List<ShelfRow> shelves) {
    final last = <String, int>{};
    var up = 0, down = 0;
    for (final x in shelves) {
      final spot = ShelfSpot.of(x.label);
      if (spot == null) continue;
      if (last[spot.column] case final before?) before > spot.row ? up++ : down++;
      last[spot.column] = spot.row;
    }
    return up == 0 && down == 0 ? null : up > down;
  }

  ShelfRow? shelf(String column, int row) => at[ShelfSpot(column, row)];
  bool get isEmpty => at.isEmpty;

  /// Coluna por coluna, cada uma de cima para baixo; por fim as que têm nome próprio.
  List<ShelfRow> get ordered => [
        for (final c in columns)
          for (final r in rows) ?shelf(c, r),
        ...others,
      ];
}

/// A estante [bookcaseId]. Se ela não diz de que lado começa a contar, vale o jeito das
/// outras da casa.
ShelfGrid gridOf(Snapshot s, int bookcaseId) => ShelfGrid.of(s.shelvesOf(bookcaseId), up: countsUp(s));

/// O jeito de contar as fileiras na casa: o da última estante que o diz.
bool countsUp(Snapshot s) {
  for (final b in s.bookcases.reversed) {
    if (ShelfGrid.direction(s.shelvesOf(b.id)) case final up?) return up;
  }
  return false;
}

/// "coluna B, fileira 2" ou, sem letra, "fileira 2"; nulo se a prateleira tem nome próprio.
String? spotText(String label) {
  final x = ShelfSpot.of(label);
  return x == null ? null : '${x.column.isEmpty ? '' : 'coluna ${x.column}, '}fileira ${x.row}';
}
