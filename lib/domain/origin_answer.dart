import 'dart:convert';

import '../core/countries.dart';
import '../core/languages.dart';
import '../core/text.dart';
import '../data/app_database.dart';
import 'snapshot.dart';

/// País e ano com a ajuda de uma IA qualquer: o app escreve o pedido, a pessoa o
/// leva à IA que usa, e a resposta volta para ser conferida. O app não fala com
/// nenhuma IA nem precisa de internet.
///
/// O pedido é um texto só, com as instruções e a lista em JSON: serve para anexar
/// como arquivo ou para colar na conversa. A resposta é lida livro por livro, sem
/// exigir que o arquivo venha perfeito.

/// Livros por pedido: respostas longas demais a IA corta no meio.
const kBooksPerRequest = 80;

String originRequest(Snapshot s, List<BookRow> books) {
  String line(BookRow b) => jsonEncode({
        'id': b.id,
        'titulo': b.subtitle == null || b.subtitle!.isEmpty ? b.title : '${b.title}: ${b.subtitle}',
        'autores': s.authorsOf(b),
        if (b.originalLanguage ?? b.languageCode case final l?) (b.originalLanguage == null ? 'idioma_da_edicao' : 'idioma_original'): languageLabel(l),
        if (b.publishedYear != null) 'ano_da_edicao': b.publishedYear,
        'pais': b.originCountry,
        'ano': b.originalYear,
        'confianca': null,
      });
  return '''
Complete a lista de livros no fim deste texto. Em cada livro, preencha só o que está null:

"pais": o país de origem da obra, na sigla de duas letras (ISO 3166-1). Exemplos: BR, PT, GB, RU. Vale o país a que a obra e o autor pertencem na literatura, não o da editora nem o da tradução. Para obras antigas, use o país que hoje corresponde ao lugar.
"ano": o ano em que a obra original foi publicada pela primeira vez (ou escrita, se for muito antiga), só o número. Não é o ano da edição nem o da tradução. Antes de Cristo, use número negativo: -430.
"confianca": "alta", "media" ou "baixa", conforme a sua certeza sobre o que preencheu.

Regras:
1. Não invente. Se não souber, deixe null.
2. Não mude "id", "titulo", "autores" nem os valores que já estão preenchidos.
3. Devolva a lista inteira, com todos os livros, no mesmo formato JSON e sem comentários no meio.
4. Se puder, entregue a resposta como um arquivo .json para baixar. Se não, num único bloco de código.

{"livros": [
${books.map(line).join(',\n')}
]}
''';
}

/// O que a IA respondeu sobre um livro da biblioteca. Só traz o que falta nele.
class OriginAnswer {
  final BookRow book;
  final String? country;
  final int? year;

  /// Por que convém olhar com atenção; vazio = nada a estranhar.
  final List<String> doubts;
  const OriginAnswer(this.book, {this.country, this.year, this.doubts = const []});
  bool get sure => doubts.isEmpty;
}

class OriginAnswers {
  final List<OriginAnswer> found;

  /// Títulos da resposta que não são de nenhum livro da biblioteca.
  final List<String> unknown;

  /// Livros que vieram sem resposta nenhuma.
  final int blank;

  /// Livros já completos: a resposta não mexe neles.
  final int complete;

  /// Quantos livros a resposta tem ao todo. Zero = não é uma resposta.
  final int total;
  const OriginAnswers(this.found, {this.unknown = const [], this.blank = 0, this.complete = 0, this.total = 0});
}

/// Cada objeto `{…}` sem outro dentro, mesmo com texto em volta, com o arquivo
/// cortado no fim ou com vírgulas sobrando.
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

int? _yearOf(Object? v) => switch (v) {
      final num n when n.isFinite => n.round(),
      final String t => switch (RegExp(r'^\s*(-?)\s*(\d{1,4})\s*(a\.? ?c\.?|b\.?c\.?(?:e\.?)?)?\s*(d\.? ?c\.?|a\.?d\.?)?\s*$', caseSensitive: false).firstMatch(t)) {
          final m? => int.parse(m[2]!) * (m[1]!.isNotEmpty || m[3] != null ? -1 : 1),
          _ => null,
        },
      _ => null,
    };

bool _sameTitle(BookRow b, String title) {
  final got = fold(title).trim(), mine = fold(b.title).trim(), whole = fold('${b.title}: ${b.subtitle ?? ''}').trim();
  if (got.isEmpty) return false;
  // Com ou sem o subtítulo.
  return got == mine || got == whole || got.startsWith('$mine:') || mine.startsWith('$got:');
}

/// Lê a resposta e a compara com a biblioteca. Nada é gravado aqui.
OriginAnswers readOriginAnswer(Snapshot s, String text, {DateTime? now}) {
  var items = _objects(text);
  if (items.isEmpty) items = _objects(text.replaceAll(RegExp('[“”„]'), '"'));
  items = [for (final m in items) if ((m['id'] ?? m['titulo'] ?? m['title']) != null && (m.containsKey('pais') || m.containsKey('ano'))) m];
  final today = (now ?? DateTime.now()).year;
  final found = <int, OriginAnswer>{};
  final unknown = <String>[];
  var blank = 0, complete = 0;
  for (final m in items) {
    final id = switch (m['id']) { final num n => n.round(), final String t => int.tryParse(t.trim()), _ => null };
    final title = '${m['titulo'] ?? m['title'] ?? ''}';
    final doubts = <String>[];
    var b = id == null ? null : s.book(id);
    if (b == null || !_sameTitle(b, title)) {
      final byTitle = [for (final x in s.books) if (_sameTitle(x, title)) x];
      if (byTitle.length == 1) {
        b = byTitle.single;
        doubts.add('Encontrado pelo título, não pelo número do pedido');
      } else {
        // Título trocado: não dá para saber de que livro a IA está falando.
        unknown.add(title.isEmpty ? 'Livro sem título' : title);
        continue;
      }
    }
    if (b.originCountry != null && b.originalYear != null) {
      complete++;
      continue;
    }
    final said = m['pais'], when = m['ano'];
    var country = b.originCountry == null && said is String ? countryFromName(said) : null;
    var year = b.originalYear == null ? _yearOf(when) : null;
    if (b.originCountry == null && country == null && said is String && said.trim().isNotEmpty) doubts.add('País não reconhecido: $said');
    if (b.originalYear == null && when != null && (year == null || year == 0 || year > today || year < -5000)) {
      doubts.add('Ano que não dá para usar: $when');
      year = null;
    }
    if (country == null && year == null && doubts.isEmpty) {
      blank++;
      continue;
    }
    if (year != null && b.publishedYear != null && year > b.publishedYear!) doubts.add('Ano depois da sua edição, de ${b.publishedYear}');
    if (country != null) {
      for (final a in s.authorsOf(b)) {
        final known = s.authorCountry[a];
        if (known == null || known.contains(country)) continue;
        doubts.add('Na sua biblioteca, $a está em ${known.map(countryName).join(' e ')}');
        break;
      }
    }
    final trust = fold('${m['confianca'] ?? ''}');
    if (trust.startsWith('m') || trust.startsWith('b') || trust == 'low') doubts.add('A IA não tem certeza');
    // Duas respostas para o mesmo livro que não combinam.
    final before = found[b.id];
    if (before != null) {
      if (before.country != country || before.year != year) {
        found[b.id] = OriginAnswer(b, country: before.country, year: before.year, doubts: [...before.doubts, 'A resposta trouxe este livro duas vezes, com dados diferentes']);
      }
      continue;
    }
    found[b.id] = OriginAnswer(b, country: country, year: year, doubts: doubts);
  }
  return OriginAnswers(found.values.toList(), unknown: unknown, blank: blank, complete: complete, total: items.length);
}
