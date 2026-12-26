import 'dart:convert';

import '../core/countries.dart';
import '../core/languages.dart';
import '../core/text.dart';
import '../data/app_database.dart';
import 'ai_text.dart';
import 'classes.dart';
import 'origins.dart';
import 'snapshot.dart';
import 'vocabulary.dart';

/// Classificações com a ajuda de uma IA qualquer: o app escreve o pedido com o
/// vocabulário da pessoa, ela o leva à IA que usa, e a resposta volta para ser
/// conferida. A IA só escolhe entre as que existem; o que lhe fizer falta vem à
/// parte, como sugestão.

/// Menos do que em país e ano: a resposta de cada livro é bem maior.
const kClassBooksPerRequest = 40;

/// O vocabulário, dimensão por dimensão, com o que cada uma quer dizer.
String vocabularyText(Snapshot s) {
  final out = StringBuffer();
  for (final d in s.dimensions) {
    final l = [for (final t in s.classes) if (s.rootOf(t)!.id == d.id) t];
    if (l.isEmpty) continue;
    final about = seedDimension(d.code)?.about;
    out.writeln('\n${d.name.toUpperCase()}${about == null ? '' : ' ($about)'}');
    for (final t in l) {
      final up = t.broaderId == null ? null : s.tag(t.broaderId!);
      final more = [?t.hint, if (up != null) 'já inclui ${up.name}'].join('; ');
      out.writeln('- ${t.name}${more.isEmpty ? '' : ': $more'}');
    }
  }
  return out.toString();
}

/// O exemplo do pedido: não é sugestão de ninguém.
const _blankName = 'Nome da classificação';

/// Com [again], o pedido leva as classificações que o livro já tem. Para rever do zero,
/// sem ele: a IA tenderia a repetir o que está errado.
String classRequest(Snapshot s, List<BookRow> books, {bool again = false}) {
  String line(BookRow b) {
    final about = b.description?.replaceAll(RegExp(r'\s+'), ' ').trim() ?? '';
    return jsonEncode({
      'id': b.id,
      'titulo': b.subtitle == null || b.subtitle!.isEmpty ? b.title : '${b.title}: ${b.subtitle}',
      'autores': s.authorsOf(b),
      if (b.originalLanguage ?? b.languageCode case final l?) (b.originalLanguage == null ? 'idioma_da_edicao' : 'idioma_original'): languageLabel(l),
      if (b.originalYear != null) 'ano_da_obra': b.originalYear else if (b.publishedYear != null) 'ano_da_edicao': b.publishedYear,
      if (b.originCountry != null) 'pais': countryName(b.originCountry!),
      if (about.isNotEmpty) 'sinopse': about.length > 280 ? '${about.substring(0, 280)}…' : about,
      if (again) 'atuais': [for (final t in s.classesOf(b.id)) t.name],
      'classificacoes': <String>[],
      'duvidas': <String>[],
      'confianca': null,
    });
  }

  return '''
Classifique os livros da lista no fim deste texto, usando só o vocabulário abaixo.

Em cada livro, preencha:
"classificacoes": as que descrevem mesmo a obra, em todas as dimensões que se apliquem.
"duvidas": as que talvez se apliquem, mas de que você não tem certeza.
"confianca": "alta", "media" ou "baixa", conforme o quanto você conhece a obra.

Como classificar:
1. Pense na obra em si: o que acontece nela, do que trata, como é escrita. Não deduza pelo país, pelo nome de quem escreveu nem pelo título. Livros do mesmo autor podem ter classificações bem diferentes.
2. Marque o que é central. Não há limite, mas um tema que só passa pelo livro fica de fora. Em geral são de 5 a 12.
3. Comece por Ficção ou Não-ficção. Depois a forma, o gênero, o tema e o que mais couber. Dimensão que não se aplica fica sem nada.
4. Movimento é a escola estética da obra, não a época em que ela saiu. Se ela não pertence a nenhum, não marque nenhum.
5. Escreva cada nome exatamente como está no vocabulário. Não crie, não traduza e não junte nomes.
6. Quando uma já inclui outra mais ampla, marque só a mais específica.
7. Não invente. Se não conhece a obra, deixe as listas vazias e escreva "confianca": "baixa".${again ? '\n8. Em "atuais" está o que a pessoa já marcou. Avalie de novo e escreva em "classificacoes" a lista completa que você daria, repetindo as atuais que estiverem certas.' : ''}

Devolva a lista inteira no mesmo formato JSON, sem mudar "id", "titulo" nem "autores" e sem comentários no meio. Se puder, entregue como um arquivo .json para baixar. Se não, num único bloco de código.

Se faltar no vocabulário uma classificação que faria diferença, não a use nos livros: sugira em "sugestoes", no fim do mesmo JSON, assim:
"sugestoes": [{"nome": "$_blankName", "dimensao": "em que dimensão ficaria", "motivo": "por que faz falta", "livros": [os "id" dos livros]}]

VOCABULÁRIO
${vocabularyText(s)}
LIVROS
{"livros": [
${books.map(line).join(',\n')}
],
"sugestoes": []}
''';
}

/// O que a IA disse de um livro, já comparado com o que ele tem.
class ClassAnswer {
  final BookRow book;

  /// A pôr; as em que a IA hesitou ou que não combinam com a ficha; e as que o
  /// livro tem e a IA não repetiu (só ao reavaliar).
  final List<TagRow> add, maybe, drop;

  /// Por que uma foi para as duvidosas, quando não foi a IA que disse.
  final Map<int, String> why;

  /// O que estranhar no livro inteiro; vazio = nada.
  final List<String> doubts;
  const ClassAnswer(this.book, {this.add = const [], this.maybe = const [], this.drop = const [], this.why = const {}, this.doubts = const []});
}

/// Uma classificação que a IA sentiu falta. Só entra se a pessoa criar.
class TagIdea {
  final String name;
  final String? dimension, reason;
  final Set<int> books;
  const TagIdea(this.name, {this.dimension, this.reason, this.books = const {}});
}

class ClassAnswers {
  final List<ClassAnswer> found;
  final List<String> unknown;
  final List<TagIdea> ideas;

  /// Vieram sem nada, porque a IA não conhece; e os que já estavam assim.
  final int blank, same;

  /// Livros na resposta. Zero = não é uma resposta.
  final int total;
  const ClassAnswers(this.found, {this.unknown = const [], this.ideas = const [], this.blank = 0, this.same = 0, this.total = 0});
}

List<String> _names(Object? v) => switch (v) {
      final List<Object?> l => [for (final x in l) if (x is String && x.trim().isNotEmpty) x.trim()],
      final String t => [for (final x in t.split(RegExp('[,;]'))) if (x.trim().isNotEmpty) x.trim()],
      _ => const [],
    };

/// As mais amplas de uma tradição, pelo vocabulário de partida.
Set<String> _upward(Iterable<String> codes) => {
      for (final c in codes)
        for (String? at = c; at != null; at = kSeedTags[at]?.within) at,
    };

/// Por que [t] não combina com a ficha de [b]; nulo se não há o que estranhar.
String? classMismatch(Snapshot s, BookRow b, TagRow t) {
  final seed = kSeedTags[t.code];
  if (seed == null) return null;
  if (seed.since case final y? when b.originalYear != null && b.originalYear! < y) {
    return 'a obra é de ${originalYearText(b.originalYear!)}, antes desse movimento';
  }
  if (t.code!.startsWith('l_') && !kPeoples.contains(t.code) && b.originCountry != null) {
    // Vale a do país, uma mais ampla ou uma parte dela (Brasil e afro-brasileira).
    final fits = kTraditionOf[b.originCountry];
    if (fits != null && !_upward(fits).contains(t.code) && !_upward([t.code!]).any(fits.contains)) return 'na ficha, a obra é de: ${countryName(b.originCountry!)}';
  }
  return null;
}

/// Lê a resposta e a compara com a biblioteca. Nada é gravado aqui. Com [again],
/// ou se o pedido levou as atuais do livro, diz também o que a IA deixaria de fora.
ClassAnswers readClassAnswer(Snapshot s, String text, {bool again = false}) {
  final all = looseObjects(text);
  final items = [for (final m in all) if (m.containsKey('classificacoes') && (m['id'] ?? m['titulo'] ?? m['title']) != null) m];
  final byName = {for (final t in s.classes) fold(t.name): t};
  final found = <int, ClassAnswer>{};
  final unknown = <String>[], blankIds = <int>{}, sameIds = <int>{};
  final ideas = <String, TagIdea>{};
  void idea(String name, {String? dimension, String? reason, Iterable<int> books = const []}) {
    final clean = name.replaceFirst(RegExp('^#+'), '').trim();
    final k = fold(clean);
    // Nome comprido demais é frase; desativada, a pessoa já disse que não quer.
    if (k.isEmpty || k == fold(_blankName) || clean.length > 40 || byName.containsKey(k) || tagNamed(s, clean)?.hidden == true) return;
    final was = ideas[k];
    ideas[k] = TagIdea(was?.name ?? toSentence(clean),
        dimension: was?.dimension ?? dimension, reason: was?.reason ?? reason, books: {...?was?.books, for (final b in books) if (s.book(b) != null) b});
  }

  for (final m in items) {
    final hit = bookOfAnswer(s, m);
    if (hit == null) {
      final title = answerTitle(m);
      unknown.add(title.isEmpty ? 'Livro sem título' : title);
      continue;
    }
    final b = hit.book;
    if (found.containsKey(b.id)) continue;
    Set<int> read(Object? v) {
      final out = <int>{};
      for (final n in _names(v)) {
        final t = byName[fold(n.replaceFirst(RegExp('^#+'), '')).trim()];
        if (t == null) {
          idea(n, books: [b.id]);
        } else {
          out.add(t.id);
        }
      }
      return out;
    }

    final yes = read(m['classificacoes']), perhaps = read(m['duvidas']).difference(yes);
    if (yes.isEmpty && perhaps.isEmpty) {
      blankIds.add(b.id);
      continue;
    }
    final has = s.allClassesOf(b.id), why = <int, String>{};
    for (final id in yes.toList()) {
      if (classMismatch(s, b, s.tag(id)!) case final w? when !has.contains(id)) {
        why[id] = w;
        yes.remove(id);
        perhaps.add(id);
      }
    }
    final said = {for (final id in {...yes, ...perhaps}) ...s.withBroader(id)};
    List<TagRow> rows(Iterable<int> ids) => [for (final t in s.classes) if (ids.contains(t.id)) t];
    final add = rows(mostSpecific(s, yes).where((id) => !has.contains(id)));
    final covered = {...has, for (final t in add) ...s.withBroader(t.id)};
    final maybe = rows(mostSpecific(s, perhaps).where((id) => !covered.contains(id)));
    final asked = again || (m['atuais'] is List && (m['atuais']! as List).isNotEmpty);
    final drop = asked && yes.isNotEmpty ? [for (final t in s.classesOf(b.id)) if (!said.contains(t.id)) t] : const <TagRow>[];
    if (add.isEmpty && maybe.isEmpty && drop.isEmpty) {
      sameIds.add(b.id);
      continue;
    }
    bool code(String c) => add.any((t) => t.code == c) || s.classesOf(b.id).any((t) => t.code == c);
    found[b.id] = ClassAnswer(b, add: add, maybe: maybe, drop: drop, why: why, doubts: [
      if (hit.byTitle) kFoundByTitle,
      if (code(kFiction) && code(kNonFiction)) 'Ficção e não-ficção ao mesmo tempo',
      if (add.length > 18) 'São ${add.length} classificações: veja se todas descrevem mesmo a obra',
      if (unsure(m['confianca'])) 'A IA não conhece bem esta obra',
    ]);
  }
  for (final m in all) {
    if (m['nome'] case final String n when !m.containsKey('classificacoes')) {
      idea(n,
          dimension: m['dimensao'] is String ? m['dimensao']! as String : null,
          reason: m['motivo'] is String ? m['motivo']! as String : null,
          books: [for (final x in m['livros'] is List ? m['livros']! as List : const []) if (x is num) x.round()]);
    }
  }
  final order = {for (final (i, b) in inShelfOrder(s, [for (final a in found.values) a.book]).indexed) b.id: i};
  return ClassAnswers(
    found.values.toList()..sort((a, b) => order[a.book.id]!.compareTo(order[b.book.id]!)),
    unknown: unknown,
    ideas: ideas.values.toList()..sort((a, b) => a.books.length != b.books.length ? b.books.length.compareTo(a.books.length) : a.name.compareTo(b.name)),
    blank: blankIds.difference(found.keys.toSet()).length,
    same: sameIds.length,
    total: items.length,
  );
}
