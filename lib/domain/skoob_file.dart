import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../core/text.dart';
import '../data/app_database.dart';
import 'ai_text.dart' show sameTitle;
import 'snapshot.dart';

/// O histórico de leitura que a pessoa tinha no Skoob, num arquivo que uma IA monta a
/// partir das capturas de tela (o protocolo está em `skoob_prompt.dart`).
///
/// Aqui só se lê e se confere: nada é gravado, corrigido nem completado. O que não dá
/// para aproveitar como dado (uma data que não existe, um número ilegível) fica
/// escrito na observação do registro, tal como veio.

const kSkoobFormat = 'biblio-skoob';

/// Versões do formato que o app lê. Um arquivo antigo continua valendo: quando o
/// formato mudar, a leitura da versão 1 fica.
const kSkoobVersion = 1;

/// Um registro do histórico, como estava na tela do Skoob.
class SkoobRecord {
  /// "2021-03-14", "2021-03" ou "2021": só o que se via. Nulo = sem data legível.
  final String? day;

  /// "21:40".
  final String? time;

  /// A data como estava escrita, quando ela não dá um dia ("há 2 anos").
  final String? whenText;
  final int? page;

  /// O total de páginas que o Skoob mostrava ("página 57 de 320").
  final int? pages;
  final double? percent;

  /// O que o Skoob dizia do momento ("Começou a ler", "Abandonou").
  final String? status;
  final String? reaction;
  final String? comment;

  /// Falta alguma coisa: comentário cortado, trecho ilegível.
  final bool partial;

  /// O que falta, ou o que não se pôde aproveitar.
  final String? note;
  const SkoobRecord({
    this.day,
    this.time,
    this.whenText,
    this.page,
    this.pages,
    this.percent,
    this.status,
    this.reaction,
    this.comment,
    this.partial = false,
    this.note,
  });

  factory SkoobRecord.of(SkoobRow r) => SkoobRecord(
        day: r.day,
        time: r.time,
        whenText: r.whenText,
        page: r.page,
        pages: r.pages,
        percent: r.percent,
        status: r.status,
        reaction: r.reaction,
        comment: r.comment,
        partial: r.partial,
        note: r.note,
      );

  bool get empty => day == null && whenText == null && page == null && percent == null && status == null && reaction == null && comment == null;

  /// O que faz dois registros serem o mesmo, letra por letra (os espaços não contam).
  String get key => jsonEncode([day, day == null ? _tight(whenText) : null, time, page, percent, _tight(status), _tight(reaction), _tight(comment)]);
  static String? _tight(String? t) => t?.replaceAll(RegExp(r'\s+'), ' ').trim();
}

class SkoobBook {
  final String title, author;
  final List<SkoobRecord> records;

  /// Quantos registros o arquivo diz que este livro tem; nulo = não diz.
  final int? declared;

  /// Registros sem nada dentro, que não dá para guardar.
  final int blank;
  const SkoobBook({required this.title, required this.author, required this.records, this.declared, this.blank = 0});

  /// O arquivo promete mais (ou menos) registros do que traz.
  bool get mismatch => declared != null && declared != records.length + blank;
  int get partial => records.where((r) => r.partial).length;
}

class SkoobFile {
  final List<SkoobBook> books;

  /// Reconhece o mesmo arquivo da próxima vez.
  final String hash;

  /// Campos que o app não conhece, e que por isso não entram.
  final Set<String> unknown;

  /// O arquivo diz que traz outra quantidade de livros.
  final int? declaredBooks;
  const SkoobFile(this.books, {required this.hash, this.unknown = const {}, this.declaredBooks});

  int get records => books.fold(0, (a, b) => a + b.records.length);
}

const _notSkoob = 'Este texto não é um histórico do Skoob no formato do Biblio. Peça à IA para gerar o arquivo final, com as instruções desta tela.';
const _cut = 'O arquivo está cortado: ele termina no meio. Nada foi lido. Peça à IA para gerá-lo de novo ou para dividi-lo em mais de um arquivo.';

/// Lê o arquivo. Aceita texto em volta (a resposta colada da conversa) e mais de um
/// bloco; se um bloco está cortado ou estragado, recusa tudo, com o motivo.
SkoobFile readSkoobFile(String text, {DateTime? now}) {
  final blocks = _blocks(text);
  final today = (now ?? DateTime.now()).add(const Duration(days: 1)); // o fuso de quem gerou
  final books = <SkoobBook>[];
  final unknown = <String>{};
  int? declared;
  var known = false;
  for (final raw in blocks) {
    final Object? json;
    try {
      json = jsonDecode(raw);
    } on FormatException {
      if (!raw.contains(kSkoobFormat)) continue; // conversa em volta
      throw const FormatException(
          'O arquivo tem um erro de escrita no JSON e não dá para lê-lo com segurança. Nada foi lido. Peça à IA: “o arquivo não é um JSON válido, corrija e gere de novo, sem mudar os textos”.');
    }
    if (json is! Map<String, Object?> || json['formato'] != kSkoobFormat) continue;
    known = true;
    final v = json['versao'];
    if (v is! int || v < 1) throw const FormatException('O arquivo não diz a versão do formato. Peça à IA para seguir as instruções desta tela.');
    if (v > kSkoobVersion) throw const FormatException('Este arquivo é de uma versão mais nova do formato. Atualize o Biblio antes.');
    unknown.addAll(json.keys.toSet().difference(const {'formato', 'versao', 'livros', 'total_de_livros'}));
    final list = json['livros'];
    if (list is! List) throw const FormatException('O arquivo não tem a lista de livros.');
    for (final (i, b) in list.indexed) {
      if (b is! Map<String, Object?>) throw FormatException('O livro ${i + 1} do arquivo não está no formato certo.');
      books.add(_book(b, i, unknown, today));
    }
    if (json['total_de_livros'] case final int n) declared = (declared ?? 0) + n;
  }
  if (!known) throw const FormatException(_notSkoob);
  if (books.isEmpty) throw const FormatException('O arquivo não traz nenhum livro.');
  final all = _joined(books);
  // Do conteúdo, e não do texto: anexado ou colado da conversa, é o mesmo arquivo.
  final said = jsonEncode([
    for (final b in all) [fold(b.title), fold(b.author), for (final r in b.records) r.key],
  ]);
  return SkoobFile(all, hash: sha1.convert(utf8.encode(said)).toString(), unknown: unknown, declaredBooks: declared == books.length ? null : declared);
}

/// Cada `{…}` completo do primeiro nível, com as quebras de linha soltas dentro de um
/// texto trocadas pela forma que o JSON pede: a IA erra isso, e o texto é o mesmo.
List<String> _blocks(String text) {
  final out = <String>[];
  var depth = 0, quoted = false;
  var b = StringBuffer();
  for (var i = 0; i < text.length; i++) {
    final c = text[i];
    if (depth == 0) {
      if (c != '{') continue;
      b = StringBuffer(c);
      depth = 1;
      continue;
    }
    if (quoted) {
      if (c == r'\' && i + 1 < text.length) {
        b.write(c + text[++i]);
        continue;
      }
      if (c == '"') quoted = false;
      b.write(switch (c) { '\n' => r'\n', '\r' => '', '\t' => r'\t', _ => c });
      continue;
    }
    if (c == '"') quoted = true;
    if (c == '{') depth++;
    if (c == '}') depth--;
    b.write(c);
    if (depth == 0) out.add('$b');
  }
  if (depth > 0) throw FormatException('$b'.contains(kSkoobFormat) ? _cut : _notSkoob);
  return out;
}

SkoobBook _book(Map<String, Object?> m, int i, Set<String> unknown, DateTime today) {
  final title = m['titulo'], list = m['registros'];
  if (title is! String || title.trim().isEmpty) throw FormatException('O livro ${i + 1} do arquivo está sem título.');
  if (list is! List) throw FormatException('“${title.trim()}” está sem a lista de registros.');
  unknown.addAll(m.keys.toSet().difference(const {'titulo', 'autor', 'total_de_registros', 'registros'}));
  final records = <SkoobRecord>[];
  var blank = 0;
  for (final (k, r) in list.indexed) {
    if (r is! Map<String, Object?>) throw FormatException('O registro ${k + 1} de “${title.trim()}” não está no formato certo.');
    final x = _record(r, unknown, today);
    x.empty ? blank++ : records.add(x);
  }
  final author = switch (m['autor']) { final String t => t, final List<Object?> l => l.whereType<String>().join(', '), _ => '' };
  return SkoobBook(
      title: title.trim(), author: author.trim(), records: records, declared: switch (m['total_de_registros']) { final int n => n, _ => null }, blank: blank);
}

const _fields = {
  'data', 'hora', 'data_original', 'pagina', 'de_paginas', 'percentual', 'situacao', 'reacao', 'comentario', 'incompleto', 'observacao', //
};

SkoobRecord _record(Map<String, Object?> m, Set<String> unknown, DateTime today) {
  unknown.addAll(m.keys.toSet().difference(_fields));
  // O que não serve como dado não some: vai para a observação, como veio.
  final odd = <String>[];
  String? text(String k) => switch (m[k]) { null => null, final String t => t.trim().isEmpty ? null : t, final v => '$v' };

  String? day, time = text('hora')?.trim(), whenText = text('data_original')?.trim();
  final said = text('data')?.trim();
  if (said != null) {
    final d = _day(said);
    if (d == null) {
      whenText ??= said;
      odd.add('A data “$said” não pôde ser lida como um dia');
    } else if (DateTime.parse('${d.$1}${const {4: '-01-01', 7: '-01', 10: ''}[d.$1.length]}').isAfter(today)) {
      whenText ??= said;
      odd.add('A data “$said” ainda não chegou');
    } else {
      day = d.$1;
      time ??= d.$2;
    }
  }
  if (time != null && !RegExp(r'^([01]?\d|2[0-3]):[0-5]\d$').hasMatch(time)) {
    odd.add('A hora “$time” não pôde ser lida');
    time = null;
  }
  num? number(String k, String name, num max) {
    final v = m[k];
    if (v == null || (v is String && v.trim().isEmpty)) return null;
    final n = switch (v) { final num n => n, final String t => num.tryParse(t.trim().replaceAll('%', '').replaceAll(',', '.').trim()), _ => null };
    if (n != null && n.isFinite && n >= 0 && n <= max) return n;
    odd.add('$name “$v” não pôde ser usad${name.startsWith('A') ? 'a' : 'o'}');
    return null;
  }

  int? whole(String k, String name) {
    final n = number(k, name, 100000);
    if (n == null || n == n.roundToDouble()) return n?.round();
    odd.add('$name “${m[k]}” não pôde ser usad${name.startsWith('A') ? 'a' : 'o'}');
    return null;
  }

  final page = whole('pagina', 'A página'), pages = whole('de_paginas', 'O total de páginas');
  final percent = number('percentual', 'O percentual', 100)?.toDouble();
  final note = [?text('observacao')?.trim(), for (final o in odd) '$o.'].join('\n');
  final comment = text('comentario');
  return SkoobRecord(
    day: day,
    time: time?.padLeft(5, '0'),
    whenText: whenText,
    page: page,
    pages: pages,
    percent: percent,
    status: text('situacao')?.trim(),
    reaction: text('reacao')?.trim(),
    comment: comment,
    partial: m['incompleto'] == true || odd.isNotEmpty || (comment?.contains('[ilegível]') ?? false),
    note: note.isEmpty ? null : note,
  );
}

/// O dia (com a hora, se veio junto). Só aceita dias que existem.
(String, String?)? _day(String t) {
  final iso = RegExp(r'^(\d{4})(?:-(\d{2})(?:-(\d{2})(?:[T ](\d{2}:\d{2})(?::\d{2})?)?)?)?$').firstMatch(t);
  final br = iso != null ? null : RegExp(r'^(\d{1,2})/(\d{1,2})/(\d{4})(?:,? (?:às )?(\d{2}:\d{2}))?$').firstMatch(t);
  final (y, m, d, at) = iso != null
      ? (iso[1]!, iso[2], iso[3], iso[4])
      : br != null
      ? (br[3]!, br[2]!.padLeft(2, '0'), br[1]!.padLeft(2, '0'), br[4])
      : ('', null, null, null);
  if (y.isEmpty || int.parse(y) < 1900) return null;
  if (m == null) return (y, null);
  if (int.parse(m) < 1 || int.parse(m) > 12) return null;
  if (d == null) return ('$y-$m', null);
  final real = DateTime.utc(int.parse(y), int.parse(m), int.parse(d));
  return real.month == int.parse(m) && real.day == int.parse(d) ? ('$y-$m-$d', at) : null;
}

/// O mesmo livro repetido no arquivo vira um só, com os registros em sequência.
List<SkoobBook> _joined(List<SkoobBook> all) {
  final by = <String, List<SkoobBook>>{};
  for (final b in all) {
    (by['${fold(b.title)}\n${fold(b.author)}'] ??= []).add(b);
  }
  return [
    for (final l in by.values)
      if (l.length == 1)
        l.single
      else
        SkoobBook(
          title: l.first.title,
          author: l.first.author,
          records: [for (final b in l) ...b.records],
          declared: l.every((b) => b.declared != null) ? l.fold<int>(0, (a, b) => a + b.declared!) : null,
          blank: l.fold(0, (a, b) => a + b.blank),
        ),
  ];
}

// ── de que livro se trata ──────────────────────────────────────────────────

/// O livro da biblioteca, se não há dúvida; senão, os que podem ser, do mais ao menos
/// provável, para a pessoa escolher.
typedef SkoobMatch = ({BookRow? sure, List<BookRow> near});

SkoobMatch matchSkoobBook(Snapshot s, SkoobBook b) {
  final same = [for (final x in s.books) if (sameTitle(x, b.title)) x];
  final both = [for (final x in same) if (_sameAuthor(s, x, b.author) ?? false) x];
  if (both.length == 1) return (sure: both.single, near: both);
  final words = _words(b.title);
  double close(BookRow x) {
    if (both.contains(x)) return 3;
    if (same.contains(x)) return 2;
    final w = _words(x.title);
    if (w.isEmpty || words.isEmpty) return 0;
    final common = w.intersection(words).length / (w.length < words.length ? w.length : words.length);
    final author = _sameAuthor(s, x, b.author);
    if (author == true && common > .3) return 1 + common / 2;
    return author == null || common == 1 ? (common >= .6 ? common : 0) : 0;
  }

  final near = [for (final x in s.books) if (close(x) case final c when c > 0) (x, c)]..sort((a, b) => b.$2.compareTo(a.$2));
  return (sure: null, near: [for (final n in near.take(4)) n.$1]);
}

Set<String> _words(String t) => {
      for (final w in fold(t).split(RegExp(r'[^a-z0-9]+')))
        if (w.length > 2 && !const {'the', 'los', 'las', 'les', 'der', 'die', 'das', 'dos', 'uma', 'and', 'und', 'com', 'para', 'por', 'que'}.contains(w)) w,
    };

/// Nulo = de um dos lados não se sabe o autor.
bool? _sameAuthor(Snapshot s, BookRow b, String author) {
  List<String> parts(String n) => [
        for (final w in fold(n).split(RegExp(r'[^a-z0-9]+')))
          if (w.isNotEmpty && !const {'de', 'da', 'do', 'dos', 'das', 'e', 'jr', 'junior', 'filho', 'neto'}.contains(w)) w,
      ];
  final said = [for (final a in author.split(RegExp(r'\s*[,;&/]\s*|\s+e\s+'))) if (parts(a) case final l when l.isNotEmpty) l];
  final whole = parts(author);
  final mine = [for (final a in s.authorsOf(b)) if (parts(a) case final l when l.isNotEmpty) l];
  if (whole.isEmpty || mine.isEmpty) return null;
  return mine.any((m) => m.toSet().difference(whole.toSet()).isEmpty || said.any((a) => a.last == m.last && (a.first[0] == m.first[0] || a.length > 1 && a.every(m.contains))));
}

// ── o que já está guardado ─────────────────────────────────────────────────

enum SkoobState {
  /// Ainda não está no Biblio.
  fresh,

  /// Pode ser o mesmo que outro, mais ou menos completo.
  maybe,

  /// Igual a outro: não entra de novo.
  same,
}

class SkoobCheck {
  final SkoobRecord record;
  final SkoobState state;

  /// Com o que se parece, e se esse outro já está guardado (ou vem no arquivo).
  final SkoobRecord? twin;
  final bool stored;

  /// Entra, se a pessoa não disser outra coisa.
  final bool take;
  const SkoobCheck(this.record, this.state, {this.twin, this.stored = false, required this.take});
}

/// Compara os registros que chegam com os que o livro já tem e entre si. Capturas de
/// tela que se sobrepõem trazem o mesmo registro duas vezes, às vezes com o
/// comentário cortado: esse fica de fora em favor do inteiro, à vista de quem confere.
List<SkoobCheck> checkSkoob(Iterable<SkoobRecord> stored, List<SkoobRecord> incoming) {
  final had = stored.toList(), out = <SkoobCheck>[];
  final keys = {for (final r in had) r.key};
  final seen = <String>{};
  for (final r in incoming) {
    final again = !seen.add(r.key);
    if (again || keys.contains(r.key)) {
      out.add(SkoobCheck(r, SkoobState.same, stored: !again || keys.contains(r.key), take: false));
      continue;
    }
    final old = had.where((h) => _alike(h, r)).firstOrNull;
    if (old != null) {
      // O guardado é mais pobre: este entra, e o outro continua lá.
      out.add(SkoobCheck(r, SkoobState.maybe, twin: old, stored: true, take: _richer(r, old)));
      continue;
    }
    final i = out.indexWhere((x) => x.state != SkoobState.same && x.take && _alike(x.record, r));
    if (i < 0) {
      out.add(SkoobCheck(r, SkoobState.fresh, take: true));
    } else if (_richer(r, out[i].record)) {
      final less = out[i];
      out[i] = SkoobCheck(less.record, SkoobState.maybe, twin: r, take: false);
      out.add(SkoobCheck(r, less.state, twin: less.twin, stored: less.stored, take: true));
    } else {
      out.add(SkoobCheck(r, SkoobState.maybe, twin: out[i].record, take: false));
    }
  }
  return out;
}

String _plain(String? t) => fold(t ?? '').replaceAll(RegExp(r'\s+|\.{2,}|…|\[ilegivel\]'), '');

/// Podem ser o mesmo: nada se contradiz, e o dia ou o comentário coincidem.
bool _alike(SkoobRecord a, SkoobRecord b) {
  bool fits(Object? x, Object? y) => x == null || y == null || x == y;
  final days = a.day == null || b.day == null || a.day!.startsWith(b.day!) || b.day!.startsWith(a.day!);
  if (!days || !fits(a.time, b.time) || !fits(a.page, b.page) || !fits(a.percent, b.percent)) return false;
  final x = _plain(a.comment), y = _plain(b.comment);
  final said = x.isNotEmpty && y.isNotEmpty;
  if (said && x != y && !(x.length >= 8 && y.startsWith(x)) && !(y.length >= 8 && x.startsWith(y))) return false;
  final sameDay = a.day != null && a.day == b.day;
  return said ? sameDay || a.page != null && a.page == b.page || x.length >= 12 && y.length >= 12 : sameDay && fits(a.status, b.status);
}

bool _richer(SkoobRecord a, SkoobRecord b) {
  int n(SkoobRecord r) => [r.day, r.time, r.page, r.percent, r.status, r.reaction].nonNulls.length;
  final x = _plain(a.comment).length, y = _plain(b.comment).length;
  return x != y ? x > y : (a.partial != b.partial ? b.partial : n(a) > n(b));
}

// ── na tela ────────────────────────────────────────────────────────────────

/// Do mais antigo ao mais recente. O registro sem data, ou só com o mês ou o ano do que
/// vinha antes dele, fica onde estava no arquivo: logo depois desse vizinho.
List<SkoobRow> orderSkoob(Iterable<SkoobRow> rows) {
  final l = rows.toList()
    ..sort((a, b) {
      final c = a.importedAt.compareTo(b.importedAt);
      return c != 0 ? c : (a.position != b.position ? a.position.compareTo(b.position) : a.id.compareTo(b.id));
    });
  // Um arquivo que veio do mais novo ao mais velho é lido ao contrário.
  final batches = <DateTime, List<SkoobRow>>{};
  for (final r in l) {
    (batches[r.importedAt] ??= []).add(r);
  }
  final keyed = <(String, int, SkoobRow)>[];
  for (final b in batches.values) {
    final days = [for (final r in b) ?r.day];
    var down = 0;
    for (var i = 1; i < days.length; i++) {
      down += _later(days[i - 1], days[i]) ? 1 : (_later(days[i], days[i - 1]) ? -1 : 0);
    }
    final list = down > 0 ? b.reversed.toList() : b;
    var last = '';
    for (final r in list) {
      if (r.day != null && !(r.time == null && last.startsWith(r.day!))) last = '${r.day} ${r.time ?? ''}';
      keyed.add((last, keyed.length, r));
    }
  }
  keyed.sort((a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2.compareTo(b.$2));
  return [for (final k in keyed) k.$3];
}

/// [a] é depois de [b]? Na precisão que os dois têm: fevereiro não é antes nem depois
/// do dia 3 de fevereiro.
bool _later(String a, String b) {
  final n = a.length < b.length ? a.length : b.length;
  return a.substring(0, n).compareTo(b.substring(0, n)) > 0;
}

/// Uma vez que se trouxe um arquivo.
typedef SkoobImport = ({DateTime at, String hash, List<SkoobRow> rows});

/// As importações, da mais recente à mais antiga.
List<SkoobImport> skoobImports(Iterable<SkoobRow> rows) {
  final by = <(DateTime, String), List<SkoobRow>>{};
  for (final r in rows) {
    (by[(r.importedAt, r.fileHash)] ??= []).add(r);
  }
  return [for (final e in by.entries) (at: e.key.$1, hash: e.key.$2, rows: e.value)]..sort((a, b) => b.at.compareTo(a.at));
}
