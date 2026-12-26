import 'dart:convert';

import '../core/countries.dart';
import '../core/languages.dart';
import '../data/app_database.dart';
import 'ai_text.dart';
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

/// Com [fresh], a IA responde do zero: o pedido não diz o que já está preenchido.
String originRequest(Snapshot s, List<BookRow> books, {bool fresh = false}) {
  String line(BookRow b) => jsonEncode({
        'id': b.id,
        'titulo': b.subtitle == null || b.subtitle!.isEmpty ? b.title : '${b.title}: ${b.subtitle}',
        'autores': s.authorsOf(b),
        if (b.originalLanguage ?? b.languageCode case final l?) (b.originalLanguage == null ? 'idioma_da_edicao' : 'idioma_original'): languageLabel(l),
        if (b.publishedYear != null) 'ano_da_edicao': b.publishedYear,
        'pais': fresh ? null : b.originCountry,
        'ano': fresh ? null : b.originalYear,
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

/// O que a IA respondeu sobre um livro da biblioteca. Só traz o que falta nele ou, na
/// revisão, o que é diferente do que ele tem.
class OriginAnswer {
  final BookRow book;
  final String? country;
  final int? year;

  /// Por que convém olhar com atenção; vazio = nada a estranhar.
  final List<String> doubts;
  const OriginAnswer(this.book, {this.country, this.year, this.doubts = const []});
  bool get sure => doubts.isEmpty;

  /// Trocaria algo que já está preenchido.
  bool get replaces => (country != null && book.originCountry != null) || (year != null && book.originalYear != null);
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

int? _yearOf(Object? v) => switch (v) {
      final num n when n.isFinite => n.round(),
      final String t => switch (RegExp(r'^\s*(-?)\s*(\d{1,4})\s*(a\.? ?c\.?|b\.?c\.?(?:e\.?)?)?\s*(d\.? ?c\.?|a\.?d\.?)?\s*$', caseSensitive: false).firstMatch(t)) {
          final m? => int.parse(m[2]!) * (m[1]!.isNotEmpty || m[3] != null ? -1 : 1),
          _ => null,
        },
      _ => null,
    };

/// Lê a resposta e a compara com a biblioteca. Nada é gravado aqui. Com [review], o que
/// já está preenchido também se compara.
OriginAnswers readOriginAnswer(Snapshot s, String text, {DateTime? now, bool review = false}) {
  final items = [for (final m in looseObjects(text)) if ((m['id'] ?? m['titulo'] ?? m['title']) != null && (m.containsKey('pais') || m.containsKey('ano'))) m];
  final today = (now ?? DateTime.now()).year;
  final found = <int, OriginAnswer>{};
  final unknown = <String>[];
  var blank = 0, complete = 0;
  for (final m in items) {
    final doubts = <String>[];
    final hit = bookOfAnswer(s, m);
    if (hit == null) {
      // Título trocado: não dá para saber de que livro a IA está falando.
      final title = answerTitle(m);
      unknown.add(title.isEmpty ? 'Livro sem título' : title);
      continue;
    }
    final b = hit.book;
    if (hit.byTitle) doubts.add(kFoundByTitle);
    if (!review && b.originCountry != null && b.originalYear != null) {
      complete++;
      continue;
    }
    final said = m['pais'], when = m['ano'];
    final askCountry = review || b.originCountry == null, askYear = review || b.originalYear == null;
    var country = askCountry && said is String ? countryFromName(said) : null;
    var year = askYear ? _yearOf(when) : null;
    if (askCountry && country == null && said is String && said.trim().isNotEmpty) doubts.add('País não reconhecido: $said');
    if (askYear && when != null && (year == null || year == 0 || year > today || year < -5000)) {
      doubts.add('Ano que não dá para usar: $when');
      year = null;
    }
    if (review) {
      final told = country != null || year != null;
      if (country == b.originCountry) country = null;
      if (year == b.originalYear) year = null;
      if (told && country == null && year == null) {
        complete++;
        continue;
      }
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
        // Na revisão, o país de hoje deste livro já aparece ao lado.
        if (review && known.every((c) => c == b.originCountry)) continue;
        doubts.add('Na sua biblioteca, $a está em ${known.map(countryName).join(' e ')}');
        break;
      }
    }
    if (unsure(m['confianca'])) doubts.add('A IA não tem certeza');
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
