import 'dart:convert';

import '../core/countries.dart' show countryName;
import '../core/text.dart';
import '../data/app_database.dart';
import 'snapshot.dart';

/// Como ler o que uma IA devolve: livro por livro, sem exigir um arquivo perfeito.

/// Cada objeto `{…}` sem outro dentro, mesmo com texto em volta, com o arquivo
/// cortado no fim ou com vírgulas sobrando. As chaves vêm sem acento.
List<Map<String, Object?>> looseObjects(String text) {
  final l = _objects(text);
  return l.isNotEmpty ? l : _objects(text.replaceAll(RegExp('[“”„]'), '"'));
}

List<Map<String, Object?>> _objects(String text) {
  final out = <Map<String, Object?>>[];
  int? start;
  var quoted = false;
  for (var i = 0; i < text.length; i++) {
    final c = text[i];
    if (quoted && start != null) {
      if (c == r'\') {
        i++;
      } else if (c == '"') {
        quoted = false;
      }
    } else if (c == '"') {
      quoted = start != null;
    } else if (c == '{') {
      start = i;
    } else if (c == '}' && start != null) {
      final raw = text.substring(start, i + 1).replaceAll(RegExp(r',(?=\s*[}\]])'), '');
      start = null;
      try {
        if (jsonDecode(raw) case final Map<String, Object?> m) out.add({for (final e in m.entries) fold(e.key): e.value});
      } on FormatException {
        // Um livro ilegível não derruba os outros.
      }
    }
  }
  return out;
}

bool sameTitle(BookRow b, String title) {
  final got = fold(title).trim(), mine = fold(b.title).trim(), whole = fold('${b.title}: ${b.subtitle ?? ''}').trim();
  if (got.isEmpty) return false;
  // Com ou sem o subtítulo.
  return got == mine || got == whole || got.startsWith('$mine:') || mine.startsWith('$got:');
}

String answerTitle(Map<String, Object?> m) => '${m['titulo'] ?? m['title'] ?? ''}';

/// De que livro a IA está falando. Número e título têm de combinar; só pelo título,
/// vale com aviso; senão, nulo.
({BookRow book, bool byTitle})? bookOfAnswer(Snapshot s, Map<String, Object?> m) {
  final id = switch (m['id']) { final num n => n.round(), final String t => int.tryParse(t.trim()), _ => null };
  final title = answerTitle(m);
  final b = id == null ? null : s.book(id);
  if (b != null && sameTitle(b, title)) return (book: b, byTitle: false);
  final same = [for (final x in s.books) if (sameTitle(x, title)) x];
  return same.length == 1 ? (book: same.single, byTitle: true) : null;
}

/// A certeza que a IA declarou é menor que alta?
bool unsure(Object? trust) {
  final t = fold('${trust ?? ''}').trim();
  return t.startsWith('m') || t.startsWith('b') || t == 'low';
}

/// Um ano, como número ou por extenso: 1899, "-430", "380 a.C.".
int? looseYear(Object? v) => switch (v) {
      final num n when n.isFinite => n.round(),
      final String t => switch (RegExp(r'^\s*(-?)\s*(\d{1,4})\s*(a\.? ?c\.?|b\.?c\.?(?:e\.?)?)?\s*(d\.? ?c\.?|a\.?d\.?)?\s*$', caseSensitive: false).firstMatch(t)) {
          final m? => int.parse(m[2]!) * (m[1]!.isNotEmpty || m[3] != null ? -1 : 1),
          _ => null,
        },
      _ => null,
    };

/// Os outros livros deste autor estão em outro país?
String? countryDoubt(Snapshot s, BookRow b, String country, {bool review = false}) {
  for (final a in s.authorsOf(b)) {
    final known = s.authorCountry[a];
    if (known == null || known.contains(country)) continue;
    // Na revisão, o país de hoje deste livro já aparece ao lado.
    if (review && known.every((c) => c == b.originCountry)) continue;
    return 'Na sua biblioteca, $a está em ${known.map(countryName).join(' e ')}';
  }
  return null;
}

const kFoundByTitle = 'Encontrado pelo título, não pelo número do pedido';
