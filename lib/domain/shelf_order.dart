import 'dart:math' as math;

import '../core/text.dart';
import '../data/app_database.dart';
import 'snapshot.dart';

/// Jeitos de arrumar uma prateleira.
enum ShelfOrder {
  author('Autor', 'Pelo sobrenome, e os livros de cada um em ordem'),
  title('Título', 'Sem contar o artigo do começo'),
  series('Série', 'Séries juntas e na ordem, o resto por autor'),
  language('Idioma', 'Cada idioma junto, por autor'),
  year('Ano', 'Do mais antigo ao mais novo'),
  thickness('Espessura', 'Do mais fino ao mais grosso, pelas páginas'),
  color('Cor da capa', 'Do claro ao escuro, em arco-íris');

  final String label, detail;
  const ShelfOrder(this.label, this.detail);
}

/// "Machado de Assis" ordena por "assis machado de".
String authorKey(String? name) {
  if (name == null) return '\u{10ffff}';
  final parts = fold(name).trim().split(RegExp(r'\s+'));
  if (parts.length < 2) return parts.first;
  // Júnior, Filho e Neto não são o sobrenome.
  var i = parts.length - 1;
  if (i > 1 && const {'junior', 'jr', 'jr.', 'filho', 'neto', 'sobrinho'}.contains(parts[i])) i--;
  return [...parts.sublist(i), ...parts.sublist(0, i)].join(' ');
}

/// [books] na ordem pedida. Empates mantêm a ordem atual.
List<BookRow> arrangeShelf(Snapshot s, List<BookRow> books, ShelfOrder by) {
  String author(BookRow b) => authorKey(s.authorsOf(b).firstOrNull);
  String title(BookRow b) => sortTitle(b.title, b.languageCode);
  // Os volumes de uma série ficam juntos e na ordem, no lugar do nome dela entre
  // os títulos do autor.
  String place(BookRow b) {
    final n = b.seriesName?.trim() ?? '';
    return n.isEmpty ? title(b) : sortTitle(n, b.languageCode);
  }

  int byAuthor(BookRow a, BookRow b) {
    var c = author(a).compareTo(author(b));
    if (c == 0) c = place(a).compareTo(place(b));
    if (c == 0) c = (a.seriesIndex ?? 1e9).compareTo(b.seriesIndex ?? 1e9);
    return c != 0 ? c : title(a).compareTo(title(b));
  }

  // A série fica onde ficaria o seu autor.
  final seriesHome = <String, String>{};
  if (by == ShelfOrder.series) {
    for (final b in books) {
      final n = b.seriesName?.trim();
      if (n == null || n.isEmpty) continue;
      final k = author(b);
      if (seriesHome[n] == null || k.compareTo(seriesHome[n]!) < 0) seriesHome[n] = k;
    }
  }

  int compare(BookRow a, BookRow b) => switch (by) {
        ShelfOrder.author => byAuthor(a, b),
        ShelfOrder.title => title(a).compareTo(title(b)),
        ShelfOrder.series => () {
            final sa = a.seriesName?.trim() ?? '', sb = b.seriesName?.trim() ?? '';
            if (sa.isNotEmpty && sa == sb) return (a.seriesIndex ?? 1e9).compareTo(b.seriesIndex ?? 1e9);
            final c = (seriesHome[sa] ?? author(a)).compareTo(seriesHome[sb] ?? author(b));
            if (c != 0) return c;
            if (sa != sb) return sa.compareTo(sb);
            return title(a).compareTo(title(b));
          }(),
        ShelfOrder.language => () {
            final c = (a.languageCode ?? '~').compareTo(b.languageCode ?? '~');
            return c != 0 ? c : byAuthor(a, b);
          }(),
        ShelfOrder.year => (a.publishedYear ?? 9999).compareTo(b.publishedYear ?? 9999),
        ShelfOrder.thickness => (a.pageCount ?? 1 << 30).compareTo(b.pageCount ?? 1 << 30),
        ShelfOrder.color => _hueKey(a).compareTo(_hueKey(b)),
      };

  final at = {for (final (i, b) in books.indexed) b.id: i};
  return [...books]..sort((a, b) {
      final c = compare(a, b);
      return c != 0 ? c : at[a.id]!.compareTo(at[b.id]!);
    });
}

/// Brancos primeiro, depois o arco-íris a partir do vermelho, pretos no fim.
double _hueKey(BookRow b) {
  final c = b.coverColor;
  if (c == null) return 2000;
  final r = (c >> 16 & 255) / 255, g = (c >> 8 & 255) / 255, bl = (c & 255) / 255;
  final hi = math.max(r, math.max(g, bl)), lo = math.min(r, math.min(g, bl)), d = hi - lo;
  if (d < .1) return hi > .5 ? 1 - hi : 1000 - hi;
  final h = hi == r ? (g - bl) / d % 6 : (hi == g ? (bl - r) / d + 2 : (r - g) / d + 4);
  return 10 + h * 60;
}
