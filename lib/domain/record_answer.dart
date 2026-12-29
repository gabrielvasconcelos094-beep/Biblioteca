import 'dart:convert';

import '../core/countries.dart';
import '../core/languages.dart';
import '../core/text.dart';
import '../data/app_database.dart';
import '../data/book_repository.dart';
import 'ai_text.dart';
import 'found_data.dart';
import 'snapshot.dart';

/// Organizar as fichas com a ajuda de uma IA qualquer: a pessoa escolhe o que pedir
/// (série, tradução, páginas…), o app escreve um pedido só, e a resposta volta para ser
/// conferida dado por dado. O app não fala com nenhuma IA.

/// O que se pode pedir. Alguns assuntos são mais de um campo da ficha.
enum RecordTopic {
  series('Série e volume', {'seriesName'}),
  translators('Tradução', {'translators'}),
  pages('Páginas', {'pageCount'}),
  publisher('Editora e ano', {'publisher', 'publishedYear'}),
  origin('País e ano da obra', {'originCountry', 'originalYear'}),
  original('Idioma original', {'originalLanguage'}),

  /// Não falta em livro nenhum: arruma os que trazem a série ou o volume no nome.
  title('Títulos com a série no nome', {'title'}),

  /// Só falta em quem está sem autor ou com o nome escrito de um jeito estranho.
  authors('Autores', {'authors'});

  final String label;

  /// Os campos, com o nome que têm em [FoundField.key].
  final Set<String> keys;
  const RecordTopic(this.label, this.keys);
}

/// Livros por pedido: respostas longas demais a IA corta no meio.
const kRecordsPerRequest = 60;

/// Livros já conferidos em cada assunto: os que não têm série, os que não são tradução, e os
/// que a pessoa deu por prontos mesmo com algo em branco. Não faltam mais.
const kNoneKey = 'ai.none';

Map<RecordTopic, Set<int>> saidNone(Snapshot s) {
  try {
    final m = jsonDecode(s.settings[kNoneKey] ?? '{}') as Map<String, dynamic>;
    return {for (final t in RecordTopic.values) if (m[t.name] case final List<dynamic> l) t: l.whereType<int>().toSet()};
  } on Object {
    return {};
  }
}

String writeNone(Map<RecordTopic, Set<int>> none) => jsonEncode({for (final e in none.entries) e.key.name: e.value.toList()..sort()});

/// "Em busca do tempo perdido: O caminho", "Duna (Crônicas, vol. 2)", "O NOME TODO GRITADO".
bool untidyTitle(BookRow b) {
  final t = b.title.trim();
  final series = fold(b.seriesName ?? '').trim();
  return RegExp(r'[(\[].+[)\]]').hasMatch(t) ||
      RegExp(r'\b(vol\.?|volume|tomo|livro|parte|n[º°])\s*\.?\s*(\d+|[ivx]+)\b', caseSensitive: false).hasMatch(t) ||
      RegExp(r'\s[-–—]\s|:\s').hasMatch(t) ||
      series.length > 3 && fold(t) != series && fold(t).contains(series) ||
      t.length > 5 && t.contains(' ') && t == t.toUpperCase() && RegExp('[A-Z]{4}').hasMatch(t);
}

/// Sem autor, ou com o nome gritado, sem maiúsculas ou com vários numa linha só.
bool untidyAuthors(BookRow b) {
  final l = BookRepository.decodeList(b.authors);
  return l.isEmpty ||
      l.any((a) => a.contains(RegExp(r'[,;/&()\[\]\d]')) || a.length > 4 && a == a.toUpperCase() && a.contains(RegExp('[A-Z]{4}')) || a == a.toLowerCase());
}

/// Falta na ficha alguma coisa de [t]? O que a pessoa deixou em branco de propósito, ou
/// que se soube que não existe, não falta.
bool lacks(BookRow b, RecordTopic t, {Map<RecordTopic, Set<int>> none = const {}}) {
  if (onlyIsbn(b)) return false;
  if (none[t]?.contains(b.id) ?? false) return false;
  final edited = BookRepository.decodeList(b.userEditedFields).toSet();
  bool gap(String key, Object? v) => v == null && !edited.contains(key);
  return switch (t) {
    RecordTopic.series => b.seriesName == null ? gap('seriesName', null) : b.seriesIndex == null && !edited.contains('seriesIndex'),
    RecordTopic.translators => BookRepository.decodeList(b.translators).isEmpty &&
        !edited.contains('translators') &&
        (b.originalLanguage == null ? !(b.languageCode == 'pt' && const {'BR', 'PT'}.contains(b.originCountry)) : b.originalLanguage != b.languageCode),
    RecordTopic.pages => gap('pageCount', b.pageCount),
    RecordTopic.publisher => gap('publisher', b.publisher) || gap('publishedYear', b.publishedYear),
    RecordTopic.origin => b.originCountry == null || b.originalYear == null,
    RecordTopic.original => gap('originalLanguage', b.originalLanguage),
    RecordTopic.title => untidyTitle(b),
    RecordTopic.authors => !edited.contains('authors') && untidyAuthors(b),
  };
}

/// Quantos livros têm alguma coisa de [t] a completar; com [only], entre esses.
int countLacking(Snapshot s, RecordTopic t, {Set<int>? only}) {
  final none = saidNone(s);
  return s.books.where((b) => (only?.contains(b.id) ?? true) && lacks(b, t, none: none)).length;
}

/// O que falta em [b] de cada assunto, contando ou não o que já se deu por conferido.
Set<RecordTopic> gapsOf(BookRow b, Iterable<RecordTopic> topics, {Map<RecordTopic, Set<int>> none = const {}}) => {for (final t in topics) if (lacks(b, t, none: none)) t};

/// Os livros que só não são pedidos porque foram dados por conferidos.
List<BookRow> settledBooks(Snapshot s, Set<RecordTopic> topics, {Set<int>? only}) {
  final none = saidNone(s);
  return [
    for (final b in booksToOrganize(s, topics, all: true, only: only))
      if (topics.any((t) => (none[t]?.contains(b.id) ?? false) && lacks(b, t))) b,
  ];
}

/// Os livros a que falta alguma coisa de [topics] ou, com [all], todos os que têm título.
/// Os do mesmo autor ficam juntos: ajuda a IA a ver as séries.
List<BookRow> booksToOrganize(Snapshot s, Set<RecordTopic> topics, {bool all = false, Set<int>? only}) {
  final none = saidNone(s);
  final l = [
    for (final b in s.books)
      if ((only?.contains(b.id) ?? true) && !onlyIsbn(b) && (all || topics.any((t) => lacks(b, t, none: none)))) (fold(s.authorsOf(b).join(', ')), fold(b.title), b),
  ]..sort((a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2.compareTo(b.$2));
  return [for (final (_, _, b) in l) b];
}

/// O pedido. Com [fresh], a IA responde do zero e não vê o que já está preenchido.
String recordRequest(Snapshot s, List<BookRow> books, Set<RecordTopic> topics, {bool fresh = false}) {
  bool on(RecordTopic t) => topics.contains(t);
  T? now<T>(T? v) => fresh ? null : v;
  final names = s.series.keys.toList()..sort((a, b) => fold(a).compareTo(fold(b)));
  String line(BookRow b) => jsonEncode({
        'id': b.id,
        'titulo': b.subtitle == null || b.subtitle!.isEmpty ? b.title : '${b.title}: ${b.subtitle}',
        'autores': s.authorsOf(b),
        if (b.isbn13 != null) 'isbn': b.isbn13,
        if (b.languageCode != null) 'idioma': b.languageCode,
        if (!on(RecordTopic.publisher)) ...{
          if (b.publisher != null) 'editora': b.publisher,
          if (b.publishedYear != null) 'ano_da_edicao': b.publishedYear,
        },
        if (on(RecordTopic.title)) 'titulo_certo': null,
        if (on(RecordTopic.authors)) 'autores_certos': null,
        if (on(RecordTopic.series)) ...{
          'serie': now(b.seriesName),
          'volume': now(b.seriesIndex == null ? null : (b.seriesIndex! % 1 == 0 ? b.seriesIndex!.toInt() : b.seriesIndex)),
        },
        if (on(RecordTopic.translators)) 'traducao': now(switch (s.translatorsOf(b)) { [] => null, final l => l }),
        if (on(RecordTopic.pages)) 'paginas': now(b.pageCount),
        if (on(RecordTopic.publisher)) ...{'editora': now(b.publisher), 'ano_da_edicao': now(b.publishedYear)},
        if (on(RecordTopic.origin)) ...{'pais': now(b.originCountry), 'ano': now(b.originalYear)},
        if (on(RecordTopic.original)) 'idioma_original': now(b.originalLanguage),
        'confianca': null,
      });
  final edition = on(RecordTopic.translators) || on(RecordTopic.pages) || on(RecordTopic.publisher);
  final fields = [
    if (on(RecordTopic.series)) ...[
      '"serie": o nome da série de que o livro faz parte, em português se ela tem nome em português. Vale para obras em vários volumes, sagas, trilogias e ciclos do autor. Coleção de editora não é série. Se o livro não faz parte de nenhuma, escreva "nenhuma". Use sempre o mesmo nome para todos os volumes.',
      if (names.isNotEmpty) '   Séries que já existem na biblioteca; quando for uma delas, escreva o nome igual: ${names.take(120).join('; ')}.',
      '"volume": o número do livro na série, só o número. Uma novela entre dois volumes pode ser 1.5.',
    ],
    if (on(RecordTopic.title))
      '"titulo_certo": só o título deste livro, como se escreve em português, sem o nome da série, sem o número do volume e sem dados da edição. Exemplo: de "Em Busca do Tempo Perdido - Vol. 1: No Caminho de Swann" fica "No Caminho de Swann". Se o título já está certo, repita-o igual.',
    if (on(RecordTopic.authors))
      '"autores_certos": lista com quem escreveu a obra, um nome por item, como o nome costuma aparecer nos livros publicados no Brasil: "Fiódor Dostoiévski", e não "DOSTOIEVSKI, Fiodor". Sem tradutores, organizadores ou ilustradores. Se já está certo, repita igual.',
    if (on(RecordTopic.translators)) '"traducao": lista com quem traduziu esta edição. Se a edição está no idioma em que a obra foi escrita, escreva "nenhuma".',
    if (on(RecordTopic.pages)) '"paginas": o número de páginas desta edição, só o número.',
    if (on(RecordTopic.publisher)) ...[
      '"editora": a editora desta edição.',
      '"ano_da_edicao": o ano desta edição, só o número.',
    ],
    if (on(RecordTopic.origin)) ...[
      '"pais": o país de origem da obra, na sigla de duas letras (BR, PT, GB, RU). Vale o país a que a obra e o autor pertencem na literatura, não o da editora.',
      '"ano": o ano em que a obra foi publicada pela primeira vez, só o número. Não é o ano da edição. Antes de Cristo, use número negativo: -430.',
    ],
    if (on(RecordTopic.original)) '"idioma_original": o idioma em que a obra foi escrita, na sigla de duas letras (pt, en, ru).',
    '"confianca": "alta", "media" ou "baixa", conforme a sua certeza sobre o que preencheu.',
  ];
  return '''
Complete a lista de livros no fim deste texto. Em cada livro, preencha só o que está null:

${fields.join('\n')}

Regras:
1. Não invente. Se não souber, deixe null. Um dado errado é pior do que um dado em branco.
2. Não mude "id", "titulo", "autores" nem os valores que já estão preenchidos.
${edition ? '3. ${[
          if (on(RecordTopic.translators)) 'Tradução',
          if (on(RecordTopic.pages)) 'páginas',
          if (on(RecordTopic.publisher)) 'editora',
        ].join(', ')} mudam de uma edição para outra. Pesquise na internet a edição do "isbn"; sem ISBN, a da editora e do ano informados. Se não encontrou essa edição, deixe null.\n4.' : '3.'} Devolva a lista inteira, com todos os livros, no mesmo formato JSON e sem comentários no meio.
${edition ? '5.' : '4.'} Se puder, entregue a resposta como um arquivo .json para baixar. Se não, num único bloco de código.

{"fichas": [
${books.map(line).join(',\n')}
]}
''';
}

/// Um dado da resposta, ao lado do que está na ficha.
class RecordChange {
  final FoundField field;

  /// Completa o que está em branco, e não troca nada.
  final bool fills;

  /// Por que convém olhar com atenção; vazio = nada a estranhar.
  final List<String> doubts;
  const RecordChange(this.field, {required this.fills, this.doubts = const []});
  String get key => field.key;
  bool get ready => fills && doubts.isEmpty;
}

class RecordAnswer {
  final BookRow book;

  /// O que a IA respondeu, pelo nome dos campos da ficha.
  final Map<String, Object?> values;
  final List<RecordChange> changes;

  /// Vale para o livro inteiro: achado só pelo título, IA sem certeza.
  final List<String> doubts;
  const RecordAnswer(this.book, this.values, this.changes, {this.doubts = const []});
  bool get ready => doubts.isEmpty && changes.every((c) => c.ready);
}

class RecordAnswers {
  final List<RecordAnswer> found;
  final List<String> unknown;

  /// Livros sem série, ou que não são tradução, segundo a resposta.
  final Map<RecordTopic, Set<int>> none;
  final int blank, complete, total;

  /// O que foi perguntado de cada livro reconhecido, com ou sem resposta.
  final Map<RecordTopic, Set<int>> asked;
  const RecordAnswers(this.found, {this.asked = const {}, this.unknown = const [], this.none = const {}, this.blank = 0, this.complete = 0, this.total = 0});
}

/// A ficha com [values] por cima do que [b] tem hoje.
BookDraft draftOf(BookRow b, Map<String, Object?> values) {
  T? v<T>(String key, T? now) => values.containsKey(key) ? values[key] as T? : now;
  return BookDraft(
    isbn13: b.isbn13,
    title: v('title', b.title)!,
    subtitle: b.subtitle,
    authors: v('authors', BookRepository.decodeList(b.authors))!,
    publisher: v('publisher', b.publisher),
    publishedYear: v('publishedYear', b.publishedYear),
    pageCount: v('pageCount', b.pageCount),
    languageCode: b.languageCode,
    description: b.description,
    status: MetadataStatus.partial,
    originalLanguage: v('originalLanguage', b.originalLanguage),
    translators: v('translators', BookRepository.decodeList(b.translators))!,
    format: b.format,
    seriesName: v('seriesName', b.seriesName),
    seriesIndex: v('seriesIndex', b.seriesIndex),
    edition: b.edition,
    originCountry: v('originCountry', b.originCountry),
    originalYear: v('originalYear', b.originalYear),
  );
}

/// Um número de volume: 3, "3", "2,5", "vol. 3", "III".
double? looseVolume(Object? v) => switch (v) {
      final num n when n.isFinite && n >= 0 && n < 1000 => n.toDouble(),
      final String t => switch (RegExp(r'(\d{1,3})(?:[.,](\d))?').firstMatch(t)) {
          final m? => double.parse('${m[1]}.${m[2] ?? 0}'),
          _ => const {'i': 1.0, 'ii': 2.0, 'iii': 3.0, 'iv': 4.0, 'v': 5.0, 'vi': 6.0, 'vii': 7.0, 'viii': 8.0, 'ix': 9.0, 'x': 10.0}[fold(t).trim()],
        },
      _ => null,
    };

const _nothing = {'nenhuma', 'nenhum', 'nao', 'none', 'nao se aplica', 'n/a', 'sem serie', 'sem traducao', 'livro unico', 'volume unico'};

/// Título e série abrem a conferência de cada livro.
const _first = ['seriesName', 'title'];

/// Uma frase da resposta; nulo = não disse nada.
String? _said(Object? v) {
  final t = switch (v) { final String x => x.trim(), final num n => '$n', _ => '' };
  return t.isEmpty || const {'null', '-', '?', 'desconhecido', 'desconhecida', 'nao informado', 'nao encontrado', 'nao encontrada'}.contains(fold(t)) ? null : t;
}

/// Lê a resposta e a compara com a biblioteca. Nada é gravado aqui. Sem [review], só
/// interessa o que preenche um espaço em branco, além dos títulos arrumados.
RecordAnswers readRecordAnswer(Snapshot s, String text, {DateTime? now, bool review = false}) {
  const topics = {
    'serie': RecordTopic.series, 'titulo_certo': RecordTopic.title, 'autores_certos': RecordTopic.authors, 'traducao': RecordTopic.translators, //
    'paginas': RecordTopic.pages, 'pais': RecordTopic.origin, 'ano': RecordTopic.origin, 'idioma_original': RecordTopic.original,
    // Fora da pergunta, a editora também vai no pedido, só para situar a edição.
    'ano_da_edicao': RecordTopic.publisher,
  };
  const others = ['volume', 'editora'];
  final items = [for (final m in looseObjects(text)) if ((m['id'] ?? m['titulo'] ?? m['title']) != null && (topics.keys.any(m.containsKey) || others.any(m.containsKey))) m];
  final today = (now ?? DateTime.now()).year;
  final found = <int, RecordAnswer>{};
  final unknown = <String>[];
  final none = <RecordTopic, Set<int>>{}, asked = <RecordTopic, Set<int>>{};
  // O mesmo nome para todos os volumes: o que já existe aqui ou, se é nova, o primeiro que veio.
  final names = {for (final n in s.series.keys) fold(n): n};
  var blank = 0, complete = 0;
  for (final m in items) {
    final hit = bookOfAnswer(s, m);
    if (hit == null) {
      final title = answerTitle(m);
      unknown.add(title.isEmpty ? 'Livro sem título' : title);
      continue;
    }
    final b = hit.book;
    if (found.containsKey(b.id)) continue;
    for (final e in topics.entries) {
      if (m.containsKey(e.key)) (asked[e.value] ??= {}).add(b.id);
    }
    final values = <String, Object?>{};
    final odd = <String, List<String>>{};
    void doubt(String key, String why) => (odd[key] ??= []).add(why);

    final series = _said(m['serie']);
    var said = false, unread = false;
    if (series != null && _nothing.contains(fold(series))) {
      said = true;
      if (b.seriesName == null) (none[RecordTopic.series] ??= {}).add(b.id);
    } else {
      final name = series == null ? null : names.putIfAbsent(fold(series), () => series), volume = looseVolume(m['volume']);
      final same = name != null && fold(name) == fold(b.seriesName ?? '').trim();
      if (name != null) {
        values['seriesName'] = same ? b.seriesName : name;
        values['seriesIndex'] = volume ?? (same ? b.seriesIndex : null);
      }
    }
    if (_said(m['titulo_certo']) case final t?) {
      final whole = '${b.title}: ${b.subtitle ?? ''}';
      if (t == b.title || fold(t) == fold(whole) || fold(t) == fold(b.title) && b.title != b.title.toUpperCase()) {
        said = true;
        (none[RecordTopic.title] ??= {}).add(b.id);
      } else {
        values['title'] = t;
      }
      if (!fold('${b.title} ${b.subtitle ?? ''}').contains(fold(t))) doubt('title', 'Não é uma parte do título de hoje');
    }
    final right = m['autores_certos'];
    if ([for (final x in right is List ? right : (_said(right) ?? '').split(RegExp(r'\s*[;&]\s*'))) ?_said(x)] case final l when l.isNotEmpty) {
      if (l.join('|') == s.authorsOf(b).join('|')) {
        said = true;
      } else {
        values['authors'] = l;
        final mine = {for (final a in s.authorsOf(b)) ...fold(a).split(RegExp(r'[^a-z]+')).where((w) => w.length > 2)};
        if (mine.isNotEmpty && !l.any((a) => fold(a).split(RegExp(r'[^a-z]+')).any(mine.contains))) doubt('authors', 'Não se parece com o autor de hoje');
      }
    }
    final who = m['traducao'];
    final people = [for (final x in who is List ? who : (_said(who) ?? '').split(RegExp(r'\s*[;&]\s*|\s*,\s*'))) ?_said(x)];
    if (people.length == 1 && _nothing.contains(fold(people.single))) {
      said = true;
      if (b.translators == '[]') (none[RecordTopic.translators] ??= {}).add(b.id);
    } else if (people.isNotEmpty) {
      final authors = {for (final a in s.authorsOf(b)) fold(a)};
      final t = [for (final x in people) if (!authors.contains(fold(x))) x];
      if (t.isEmpty) {
        unread = true;
      } else {
        values['translators'] = t;
        if (b.languageCode != null && b.languageCode == b.originalLanguage) doubt('translators', 'A ficha diz que este livro está no idioma original');
      }
    }
    int? count(Object? v) => switch (v) { final num n when n.isFinite => n.round(), final String t => int.tryParse(RegExp(r'\d+').firstMatch(t)?[0] ?? ''), _ => null };
    if (count(m['paginas']) case final n?) {
      n >= 1 && n <= 20000 ? values['pageCount'] = n : unread = true;
    }
    if (_said(m['editora']) case final p? when !_nothing.contains(fold(p))) values['publisher'] = p;
    if (count(m['ano_da_edicao']) case final y?) {
      y >= 1450 && y <= today + 2 ? values['publishedYear'] = y : unread = true;
    }
    if (_said(m['pais']) case final p?) {
      final c = countryFromName(p);
      if (c == null) {
        unread = true;
      } else {
        values['originCountry'] = c;
        if (countryDoubt(s, b, c) case final d?) doubt('originCountry', d);
      }
    }
    if (looseYear(m['ano']) case final y?) {
      if (y == 0 || y > today || y < -5000) {
        unread = true;
      } else {
        values['originalYear'] = y;
        final edition = values['publishedYear'] as int? ?? b.publishedYear;
        if (edition != null && y > edition) doubt('originalYear', 'Ano depois da sua edição, de $edition');
      }
    }
    if (languageFromName(_said(m['idioma_original']) ?? '') case final l?) values['originalLanguage'] = l;

    final edited = BookRepository.decodeList(b.userEditedFields).toSet();
    final changes = <RecordChange>[
      for (final f in foundFields(b, draftOf(b, values)))
        if (values.containsKey(f.key))
          if (RecordChange(f, fills: f.fills || f.key == 'seriesName' && b.seriesIndex == null && values['seriesName'] == b.seriesName, doubts: odd[f.key] ?? const []) case final c
              when review || f.key == 'title' || f.key == 'authors' && untidyAuthors(b) || c.fills && !edited.contains(f.key))
            c,
      // Só as maiúsculas mudam, e a comparação acima não as vê.
      if (values['title'] case final String t when fold(t) == fold(b.title)) RecordChange(FoundField('title', 'Título', b.title, t), fills: false),
    ]..sort((a, c) => _first.indexOf(c.key).compareTo(_first.indexOf(a.key)));
    if (changes.isEmpty) {
      values.isEmpty && !said ? blank++ : complete++;
      continue;
    }
    found[b.id] = RecordAnswer(b, values, changes, doubts: [
      if (hit.byTitle) kFoundByTitle,
      if (unsure(m['confianca'])) 'A IA não tem certeza',
      if (unread) 'Uma parte da resposta não deu para usar',
    ]);
  }
  return RecordAnswers(_checkVolumes(s, found.values.toList()), unknown: unknown, none: none, asked: asked, blank: blank, complete: complete, total: items.length);
}

/// Dois livros diferentes no mesmo volume da mesma série: um dos dois está errado. E põe
/// os volumes de uma série em ordem, um atrás do outro.
List<RecordAnswer> _checkVolumes(Snapshot s, List<RecordAnswer> l) {
  final at = <(String, double), Set<String>>{};
  final answered = {for (final a in l) if (a.values.containsKey('seriesName')) a.book.id};
  String name(BookRow b, Map<String, Object?> v) => fold(v['title'] as String? ?? b.title);
  for (final b in s.books) {
    if (answered.contains(b.id) || b.seriesName == null || b.seriesIndex == null) continue;
    (at[(fold(b.seriesName!), b.seriesIndex!)] ??= {}).add(name(b, const {}));
  }
  (String, double)? place(RecordAnswer a) => switch ((a.values['seriesName'], a.values['seriesIndex'])) {
        (final String n, final double v) => (fold(n), v),
        _ => null,
      };
  for (final a in l) {
    if (place(a) case final p?) (at[p] ??= {}).add(name(a.book, a.values));
  }
  final out = [
    for (final a in l)
      if (place(a) case final p? when at[p]!.length > 1)
        RecordAnswer(a.book, a.values, doubts: a.doubts, [
          for (final c in a.changes)
            c.key == 'seriesName' ? RecordChange(c.field, fills: c.fills, doubts: [...c.doubts, 'Outro livro também está neste volume']) : c,
        ])
      else
        a,
  ];
  (String, double, String) order(RecordAnswer a) => switch (a.values['seriesName'] ?? a.book.seriesName) {
        final String n => (fold(n), (a.values['seriesIndex'] ?? a.book.seriesIndex) as double? ?? 999, fold(a.book.title)),
        _ => ('\u{10FFFF}', 0, fold(s.authorsOf(a.book).join(', '))),
      };
  return out
    ..sort((a, b) {
      final x = order(a), y = order(b);
      return x.$1 != y.$1 ? x.$1.compareTo(y.$1) : (x.$2 != y.$2 ? x.$2.compareTo(y.$2) : x.$3.compareTo(y.$3));
    });
}

/// O que a pessoa escreveu ao corrigir um dado. Nulo = não dá para usar.
Map<String, Object?>? typedValue(String key, String text, {String volume = ''}) {
  final t = text.trim();
  if (t.isEmpty) return null;
  final n = int.tryParse(t);
  return switch (key) {
    'seriesName' => volume.trim().isNotEmpty && looseVolume(volume) == null ? null : {'seriesName': t, 'seriesIndex': looseVolume(volume)},
    'authors' => {'authors': [for (final x in t.split(RegExp(r'[,;]'))) if (x.trim().isNotEmpty) x.trim()]},
    'translators' => {'translators': [for (final x in t.split(RegExp(r'[,;]'))) if (x.trim().isNotEmpty) x.trim()]},
    'pageCount' => n != null && n > 0 && n <= 20000 ? {key: n} : null,
    'publishedYear' => n != null && n >= 1450 && n <= DateTime.now().year + 2 ? {key: n} : null,
    'originalYear' => switch (looseYear(t)) { final y? when y != 0 && y <= DateTime.now().year => {key: y}, _ => null },
    'originCountry' => switch (countryFromName(t)) { final c? => {key: c}, _ => null },
    'originalLanguage' => switch (languageFromName(t)) { final c? => {key: c}, _ => null },
    _ => {key: t},
  };
}
