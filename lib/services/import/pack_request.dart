import 'package:isbn_core/isbn_core.dart';

import '../../core/countries.dart';
import '../../core/languages.dart';
import '../../core/text.dart';
import '../../domain/ai_text.dart';
import 'book_pack.dart';

/// Um pacote de livros feito por uma IA qualquer: a pessoa diz o que procura ("coleção
/// da Pinard"), o app escreve o pedido, ela o leva à IA que usa, e a resposta volta como
/// um pacote para escolher. O app não fala com nenhuma IA.

/// O título do livro de exemplo no pedido: quem o traz de volta não é uma resposta.
const _sample = 'título do livro';

String packRequest(String what) {
  final asked = what.replaceAll(RegExp(r'\s+'), ' ').trim();
  return '''
Pesquise na internet e monte a lista completa dos livros deste pedido:

$asked

A lista vai para o Biblio, um aplicativo de biblioteca pessoal que lê exatamente o formato descrito no fim.

QUAIS LIVROS
1. Liste todos os livros que o pedido abrange, e só eles. Procure no site da editora, em livrarias e em catálogos de bibliotecas, e confira se não faltou nenhum.
2. Se o pedido fala de uma editora, coleção ou clube, os dados são os da edição dela, e não os de outra edição da mesma obra.
3. Se o pedido não diz a edição, use a edição brasileira impressa mais recente.
4. Cada livro entra uma vez só. Volumes vendidos separados são livros diferentes.
5. Se o pedido puder ter mais de um sentido, escolha o mais provável e diga qual foi antes da lista.

OS DADOS DE CADA LIVRO
"titulo": como está na capa desta edição, com o subtítulo depois de dois-pontos.
"autores": lista de nomes completos, na ordem natural ("Thomas Mann", e não "Mann, Thomas"). Só quem escreveu.
"traducao": lista com quem traduziu.
"editora": o nome da editora desta edição.
"grupo": o nome da coleção ou do autor, só se o pedido junta mais de uma coleção ou mais de um autor. Se não, null.
"isbn": o ISBN de 13 dígitos desta edição impressa, só os números.
"edicao": o que identifica a edição, como "2ª edição", "Edição de bolso" ou "Coleção Prosa do Mundo, volume 3".
"ano": o ano desta edição, só o número.
"paginas": o número de páginas desta edição, só o número.
"idioma": o idioma desta edição, na sigla de duas letras (pt, en, es).
"idioma_original": o idioma em que a obra foi escrita, na sigla de duas letras.
"pais": o país de origem da obra, na sigla de duas letras (BR, DE, GB). Vale o país a que a obra e o autor pertencem na literatura, não o da editora.
"ano_obra": o ano em que a obra foi publicada pela primeira vez, só o número. Antes de Cristo, use número negativo: -430.
"sinopse": duas ou três frases escritas por você, em português, sem contar o final.
"capa": o endereço direto da imagem da capa desta edição (https, de preferência terminado em .jpg, .png ou .webp), só se você o encontrou numa página. Não anexe imagens: o aplicativo baixa a capa por este endereço e, sem ele, procura sozinho.
"confianca": "alta" se você viu os dados desta edição numa página; "media" ou "baixa" se não.

REGRAS
1. Não invente nada. O que você não encontrou fica null. Um dado errado é pior do que um dado em branco.
2. Cuidado especial com o ISBN: só escreva um que você viu numa página, ao lado deste título e desta editora. Nunca complete, deduza ou calcule um número.
3. Não deixe um livro de fora porque faltam dados dele: mantenha o livro, com null no que falta.
4. Escreva "total" com a quantidade de livros da lista, e confira se ela bate.

COMO ENTREGAR
Entregue um arquivo .json para baixar, em UTF-8. Se não puder gerar arquivos, escreva um único bloco de código. Se a lista não couber numa resposta, pare no fim de um livro e avise: eu peço a continuação, que deve vir no mesmo formato. O formato é este, com um objeto para cada livro:

{"pacote": "nome curto para a lista", "total": 1, "livros": [
{"titulo": "$_sample", "autores": ["nome"], "traducao": ["nome"], "editora": "nome", "grupo": null, "isbn": null, "edicao": null, "ano": null, "paginas": null, "idioma": "pt", "idioma_original": null, "pais": null, "ano_obra": null, "sinopse": null, "capa": null, "confianca": "alta"}
]}
''';
}

/// O arquivo do pedido leva o nome do que se procura.
String packRequestFile(String what) {
  final words = fold(what).split(RegExp('[^a-z0-9]+')).where((w) => w.isNotEmpty).take(8).join('-');
  return 'biblio-pedido${words.isEmpty ? '' : '-$words'}.txt';
}

/// Parece a lista de livros de uma IA, e não outro arquivo do Biblio?
bool isPackAnswer(String text) => text.contains('"livros"') && RegExp('"(isbn|editora)"').hasMatch(text) && !text.contains('"registros"');

/// Lê a resposta livro por livro, mesmo com conversa em volta ou com o fim cortado.
/// Lança [FormatException] com uma frase para a pessoa.
BookPack readPackAnswer(String text, {DateTime? now}) {
  final today = (now ?? DateTime.now()).year;
  String? one(Object? v) {
    final t = switch (v) { final String s => s.trim(), final num n => '$n', _ => '' };
    return t.isEmpty || const {'null', 'n/a', '-', '?', 'desconhecido', 'nao informado', 'nao encontrado'}.contains(fold(t)) ? null : t;
  }

  List<String> many(Object? v) => {
        for (final x in v is List ? v : (one(v) ?? '').split(RegExp(r'\s*[;&]\s*'))) ?one(x),
      }.toList();
  int? count(Object? v) => switch (v) { final num n when n.isFinite => n.round(), final String t => int.tryParse(RegExp(r'\d+').firstMatch(t)?[0] ?? ''), _ => null };
  int? between(int? n, int from, int to) => n != null && n >= from && n <= to ? n : null;

  final books = <PackBook>[];
  final seen = <String>{};
  final codes = <String, int>{};
  var came = 0, template = false;
  for (final m in looseObjects(text)) {
    final title = one(m['titulo'] ?? m['title']);
    if (title == null) continue;
    if (fold(title) == fold(_sample)) {
      template = true;
      continue;
    }
    came++;
    final authors = many(m['autores'] ?? m['autor'] ?? m['authors']);
    final said = one(m['isbn'] ?? m['isbn13']);
    final isbn = switch (parseManual(said ?? '')) { IsbnAccepted(:final isbn) => isbn.value, _ => null };
    final edition = one(m['edicao']);
    if (!seen.add([title, authors.firstOrNull ?? '', isbn ?? edition ?? ''].map(fold).join('|'))) continue;
    if (isbn != null) codes[isbn] = (codes[isbn] ?? 0) + 1;
    final cover = Uri.tryParse(one(m['capa'] ?? m['endereco']) ?? '');
    final written = looseYear(m['ano_obra']);
    books.add(PackBook(
      group: one(m['grupo']) ?? '',
      title: title,
      authors: authors,
      translators: many(m['traducao'] ?? m['tradutores']),
      publisher: one(m['editora']),
      language: languageFromName(one(m['idioma']) ?? ''),
      isbn13: isbn,
      edition: edition,
      year: between(count(m['ano']), 1450, today + 2),
      pages: between(count(m['paginas']), 1, 20000),
      originalLanguage: languageFromName(one(m['idioma_original']) ?? ''),
      country: countryFromName(one(m['pais'])),
      written: written == null || written == 0 ? null : between(written, -5000, today + 2),
      synopsis: one(m['sinopse']),
      coverUrl: cover != null && cover.isScheme('https') && cover.host.contains('.') ? '$cover' : null,
      // Um ISBN que não passa na conta foi copiado errado, ou inventado.
      unsure: unsure(m['confianca']) || said != null && isbn == null,
    ));
  }
  if (books.isEmpty) {
    throw FormatException(template
        ? 'Este é o arquivo do pedido. Leve-o à IA e traga o que ela devolver.'
        : 'Não encontrei a lista de livros nesta resposta. Peça à IA: “devolva a lista em JSON, no formato do pedido”.');
  }
  final grouped = books.any((b) => b.group.isNotEmpty);
  final total = int.tryParse(RegExp(r'"total"\s*:\s*"?(\d+)').firstMatch(text)?[1] ?? '') ?? 0;
  return BookPack(
    one(RegExp(r'"pacote"\s*:\s*"([^"\\\n]{1,80})"').allMatches(text).lastOrNull?[1]) ?? 'Livros da IA',
    [
      for (final b in books)
        // O mesmo código em dois livros: não dá para saber de qual é.
        b.copyWith(
            group: grouped && b.group.isEmpty ? 'Outros' : b.group,
            isbn13: (codes[b.isbn13] ?? 0) > 1 ? null : b.isbn13,
            unsure: b.unsure || (codes[b.isbn13] ?? 0) > 1),
    ],
    fromAi: true,
    missing: total > came ? total - came : 0,
  );
}
