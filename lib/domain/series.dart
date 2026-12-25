import '../data/app_database.dart';
import 'snapshot.dart';
import '../core/text.dart' show fold;

/// Um lugar na fileira de uma série: um volume que está na biblioteca ou um vão
/// (um ou mais volumes seguidos que faltam).
class SeriesSlot {
  final BookRow? book;
  final int from, to;
  const SeriesSlot.volume(BookRow this.book)
      : from = 0,
        to = 0;
  const SeriesSlot.gap(this.from, this.to) : book = null;
  int get missing => book == null ? to - from + 1 : 0;
}

/// Uma série vista por quem a lê: o que há, o que falta e o que vem agora.
class SeriesView {
  final String name;
  final List<BookRow> books;
  final List<SeriesSlot> slots;
  final int read;

  /// O volume em leitura (ou pausado).
  final BookRow? reading;

  /// Depois do último lido: o próximo volume, ou o número dele se falta aqui.
  final BookRow? next;
  final int? nextMissing;
  const SeriesView(this.name, this.books, this.slots, {required this.read, this.reading, this.next, this.nextMissing});

  int get missing => slots.fold(0, (a, x) => a + x.missing);

  /// Tudo o que há foi lido e não falta nenhum volume pelo meio.
  bool get complete => read == books.length && missing == 0;
  bool get started => read > 0 || reading != null;
}

/// Do volume ao texto: 3 → "3", 2.5 → "2,5".
String volumeText(double n) => n % 1 == 0 ? '${n.toInt()}' : '$n'.replaceAll('.', ',');

SeriesView seriesView(Snapshot s, String name, List<BookRow> books) {
  // Um volume sem número pode ser justamente o que parece faltar.
  final sure = books.every((b) => b.seriesIndex != null);
  final slots = <SeriesSlot>[];
  var last = 0;
  for (final b in books) {
    final n = b.seriesIndex;
    if (sure && n! >= 1 && n <= 300) {
      final whole = n.floor(), until = n % 1 == 0 ? whole - 1 : whole;
      if (until > last) slots.add(SeriesSlot.gap(last + 1, until));
      last = whole > last ? whole : last;
    }
    slots.add(SeriesSlot.volume(b));
  }
  BookRow? reading;
  var read = 0, after = -1;
  for (final (i, x) in slots.indexed) {
    final b = x.book;
    if (b == null) continue;
    // Um volume em releitura continua lido.
    if (s.wasRead(b)) {
      read++;
      after = i;
    }
    if (const {BookStatus.reading, BookStatus.paused}.contains(s.statusOf(b))) reading ??= b;
  }
  final rest = [
    for (final x in slots.skip(after + 1))
      if (x.book == null || const {BookStatus.notStarted, BookStatus.wishlist}.contains(s.statusOf(x.book!))) x,
  ];
  return SeriesView(name, books, slots,
      read: read,
      reading: reading,
      next: rest.isEmpty ? null : rest.first.book,
      nextMissing: rest.isEmpty || rest.first.book != null ? null : rest.first.from);
}

/// Todas as séries: as que estão em andamento, as que esperam e as já lidas.
List<SeriesView> seriesViews(Snapshot s) {
  int rank(SeriesView v) => v.reading != null
      ? 0
      : v.complete
          ? 3
          : v.started
              ? 1
              : 2;
  return [for (final e in s.series.entries) seriesView(s, e.key, e.value)]..sort((a, b) {
      final c = rank(a).compareTo(rank(b));
      return c != 0 ? c : fold(a.name).compareTo(fold(b.name));
    });
}

/// O volume escrito no título: "Vol. 3", "Livro II", "#4", "Band 2".
double? volumeInTitle(String title) {
  final m = RegExp(
    r'(?:^|[\s(,:;–—-])(?:(?:vol(?:ume)?|livro|tomo|parte|book|band|tome|livre|teil|part|n[º°o])\.?\s*|#\s*)(\d{1,3}|[ivx]{1,5})(?=$|[\s),.:;–—-])',
    caseSensitive: false,
  ).firstMatch(title);
  if (m == null) return null;
  final v = m[1]!;
  return double.tryParse(v) ?? _roman(v.toUpperCase());
}

double? _roman(String r) {
  const v = {'I': 1, 'V': 5, 'X': 10};
  var sum = 0;
  for (var i = 0; i < r.length; i++) {
    final n = v[r[i]]!, after = i + 1 < r.length ? v[r[i + 1]]! : 0;
    sum += n < after ? -n : n;
  }
  return sum > 0 ? sum.toDouble() : null;
}
