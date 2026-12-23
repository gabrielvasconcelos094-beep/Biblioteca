/// Sugestões de nomes ao montar as estantes, para criar várias sem digitar.
library;

String _plain(String s) {
  const from = 'ÀÁÂÃÄÅÇÈÉÊËÌÍÎÏÑÒÓÔÕÖÙÚÛÜ', to = 'AAAAAACEEEEIIIINOOOOOUUUU';
  final b = StringBuffer();
  for (final c in s.toUpperCase().split('')) {
    final i = from.indexOf(c);
    b.write(i < 0 ? c : to[i]);
  }
  return b.toString();
}

const _minor = {'DE', 'DO', 'DA', 'DOS', 'DAS', 'E', 'O', 'A', 'EM', 'NO', 'NA'};

/// Sigla para o nome de uma estante: "Sala" → SA, "Quarto do Léo" → QL. Se já
/// estiver em uso ([taken]), acrescenta um número.
String suggestCode(String name, Iterable<String> taken) {
  final words = _plain(name).split(RegExp('[^A-Z0-9]+')).where((w) => w.isNotEmpty && !_minor.contains(w)).toList();
  if (words.isEmpty) return '';
  final base = words.length == 1
      ? words.first.substring(0, words.first.length < 2 ? 1 : 2)
      : words.take(3).map((w) => w[0]).join();
  if (!taken.contains(base)) return base;
  for (var i = 2; i < 100; i++) {
    if (!taken.contains('$base$i')) return '$base$i';
  }
  return base;
}

/// Próximo rótulo da sequência que a pessoa já usa: A1, A2 → A3; 1, 2 → 3;
/// A, B → C. Sem prateleiras ainda, começa em 1.
String nextShelfLabel(List<String> labels) {
  if (labels.isEmpty) return '1';
  final used = labels.toSet();
  final last = labels.last;
  final m = RegExp(r'^(.*?)(\d+)$').firstMatch(last);
  if (m != null) {
    var n = int.parse(m.group(2)!);
    String l;
    do {
      n++;
      l = '${m.group(1)}$n';
    } while (used.contains(l));
    return l;
  }
  if (RegExp(r'^[A-Y]$').hasMatch(last)) {
    final l = String.fromCharCode(last.codeUnitAt(0) + 1);
    if (!used.contains(l)) return l;
  }
  return '$last${used.contains('${last}2') ? 3 : 2}';
}
