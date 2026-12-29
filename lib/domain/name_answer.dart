import 'dart:convert';

import '../core/text.dart';
import 'ai_text.dart';
import 'snapshot.dart';

/// O mesmo nome escrito de vários jeitos: "Dostoievski, F." e "Fiódor Dostoiévski",
/// "Cia. das Letras" e "Companhia das Letras". A IA aponta, a pessoa confere, o app junta.
enum NameKind {
  /// Quem assina os livros, como autor ou na tradução.
  person('Autores', 'autor'),
  publisher('Editoras', 'editora');

  final String label, code;
  const NameKind(this.label, this.code);
}

/// Pares que a pessoa já recusou: voltam desmarcados.
const kNamesKeptKey = 'ai.names.kept';

Map<String, List<String>> _titlesOf(Snapshot s, NameKind k) {
  final out = <String, List<String>>{};
  for (final b in s.books) {
    for (final n in k == NameKind.person ? {...s.authorsOf(b), ...s.translatorsOf(b)} : {?b.publisher}) {
      if (n.trim().isNotEmpty) (out[n] ??= []).add(b.title);
    }
  }
  return out;
}

/// Quantos livros tem cada nome.
Map<String, int> nameCounts(Snapshot s, NameKind k) => {for (final e in _titlesOf(s, k).entries) e.key: e.value.length};

String namesRequest(Snapshot s, Set<NameKind> kinds) {
  final rows = [
    for (final k in NameKind.values)
      if (kinds.contains(k))
        for (final e in (_titlesOf(s, k).entries.toList()..sort((a, b) => fold(a.key).compareTo(fold(b.key)))))
          jsonEncode({'tipo': k.code, 'nome': e.key, 'livros': e.value.length, 'exemplo': e.value.first}),
  ];
  return '''
No fim deste texto está a lista de ${joinWords([if (kinds.contains(NameKind.person)) 'autores e tradutores', if (kinds.contains(NameKind.publisher)) 'editoras'])} da minha biblioteca, com o número de livros e o título de um deles. Procure os nomes que são da mesma pessoa ou da mesma editora, mas estão escritos de formas diferentes, e os que estão escritos errado. Eu quero um nome só para cada um.

Responda só com os que precisam mudar, neste formato:

{"nomes": [
{"tipo": "autor", "certo": "Fiódor Dostoiévski", "variantes": ["DOSTOIEVSKI, Fiodor", "Fyodor Dostoevsky"], "confianca": "alta"}
]}

"tipo": "autor" ou "editora", como na lista.
"certo": como o nome costuma aparecer nos livros publicados no Brasil, com acentos e na ordem normal, sem sobrenome na frente.
"variantes": os nomes da lista que devem passar a ser o certo, copiados exatamente como estão. Não repita aqui o nome que já está certo.
"confianca": "alta", "media" ou "baixa".

Regras:
1. Não invente. Na dúvida de que são a mesma pessoa ou a mesma editora, deixe de fora. O título de exemplo ajuda a distinguir.
2. Não junte pessoas diferentes com nomes parecidos, nem pseudônimos com o nome verdadeiro.
3. Não junte selos com a editora a que pertencem: Penguin-Companhia e Companhia das Letras são nomes diferentes, assim como Biblioteca Azul e Globo.
4. Se nada precisa mudar, responda {"nomes": []}.
5. Se puder, entregue a resposta como um arquivo .json para baixar. Se não, num único bloco de código.

{"lista": [
${rows.join(',\n')}
]}
''';
}

/// Uma troca proposta: [from] passa a ser [to] em [books] livros.
class NameFix {
  final NameKind kind;
  final String from, to;
  final int books;

  /// Por que convém olhar com atenção; vazio = entra marcado.
  final List<String> doubts;
  const NameFix(this.kind, this.from, this.to, this.books, {this.doubts = const []});
  String get id => '${kind.code}|$from|$to';
}

Set<String> keptNames(Snapshot s) {
  try {
    return {...(jsonDecode(s.settings[kNamesKeptKey] ?? '[]') as List).whereType<String>()};
  } on Object {
    return {};
  }
}

/// Lê a resposta. Nulo = não há resposta neste texto. Só entram nomes que existem na biblioteca.
List<NameFix>? readNames(Snapshot s, String text) {
  final rows = [for (final m in looseObjects(text)) if (m['certo'] is String && m['variantes'] is List) m];
  if (rows.isEmpty) return RegExp(r'"nomes"\s*:\s*\[\s*\]').hasMatch(text) && !text.contains('"lista"') ? const [] : null;
  final counts = {for (final k in NameKind.values) k: nameCounts(s, k)};
  final kept = keptNames(s);
  final out = <(NameKind, String), NameFix>{};
  for (final m in rows) {
    final kind = fold('${m['tipo']}').startsWith('edit') ? NameKind.publisher : NameKind.person;
    final to = (m['certo'] as String).trim().replaceAll(RegExp(r'\s+'), ' ');
    if (to.isEmpty) continue;
    Set<String> words(String x) => {for (final w in fold(x).split(RegExp('[^a-z0-9]+'))) if (w.length > 2) w};
    for (final v in (m['variantes'] as List).whereType<String>()) {
      final n = counts[kind]![v];
      if (n == null || v == to || out.containsKey((kind, v))) continue;
      out[(kind, v)] = NameFix(kind, v, to, n, doubts: [
        if (kept.contains('${kind.code}|$v|$to')) 'Você já recusou esta troca',
        if (unsure(m['confianca'])) 'A IA não tem certeza',
        if (words(v).intersection(words(to)).isEmpty) 'Os nomes não se parecem',
      ]);
    }
  }
  return out.values.toList()
    ..sort((a, b) => a.kind != b.kind ? a.kind.index - b.kind.index : fold('${a.to} ${a.from}').compareTo(fold('${b.to} ${b.from}')));
}
