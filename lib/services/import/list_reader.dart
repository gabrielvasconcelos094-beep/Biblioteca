import 'package:isbn_core/isbn_core.dart';

import '../../core/countries.dart';
import '../../core/languages.dart';
import '../../core/text.dart';
import '../../domain/days.dart';
import '../csv_service.dart';
import 'incoming.dart';

/// Lê uma lista em CSV: a do Goodreads, a do StoryGraph, a exportada daqui ou
/// uma planilha qualquer com uma coluna de título. Lança [FormatException] com
/// uma frase para a pessoa.
IncomingLibrary readList(String text) => readRows(CsvService.parse(text));

bool hasTitleColumn(List<String> row) => row.any((c) => _names['title']!.contains(_plain(c)));

/// A mesma lista já separada em células. Linhas soltas antes do cabeçalho (um
/// título da planilha) são puladas.
IncomingLibrary readRows(List<List<String>> all) {
  final top = all.take(10).toList().indexWhere(hasTitleColumn);
  final rows = top < 0 ? all : all.sublist(top);
  if (rows.length < 2) throw const FormatException('O arquivo está vazio ou só tem o cabeçalho.');
  final head = [for (final c in rows.first) _plain(c)];
  final source = head.contains('exclusiveshelf')
      ? IncomingSource.goodreads
      : head.contains('readstatus') && head.contains('starrating')
          ? IncomingSource.storygraph
          : head.contains('paginaatual') && head.contains('localizacao')
              ? IncomingSource.biblioteca
              : IncomingSource.sheet;
  final columns = {
    for (final e in _names.entries) e.key: [for (final n in e.value) if (head.contains(n)) head.indexOf(n)],
  };
  if (columns['title']!.isEmpty) {
    throw const FormatException('Não achei a coluna do título. A primeira linha precisa dizer o nome de cada coluna.');
  }

  final books = <IncomingBook>[];
  var untitled = 0, badIsbn = 0, vagueDates = 0;
  for (final row in rows.skip(1)) {
    /// Primeira coluna preenchida para este dado.
    String? at(String what) {
      for (final i in columns[what]!) {
        if (i >= row.length) continue;
        var v = row[i].trim();
        if (v.startsWith('="') && v.endsWith('"')) v = v.substring(2, v.length - 1); // Goodreads protege o ISBN do Excel
        if (RegExp(r"^'[=+@]").hasMatch(v)) v = v.substring(1); // nós também
        if (v.isNotEmpty) return v;
      }
      return null;
    }

    var title = at('title');
    if (title == null) {
      untitled++;
      continue;
    }

    Isbn13? isbn;
    var hadCode = false;
    for (final i in columns['isbn']!) {
      final raw = i < row.length ? row[i].replaceAll(RegExp(r'[^0-9Xx]'), '') : '';
      if (raw.isEmpty) continue;
      hadCode = true;
      final r = parseManual(raw);
      if (r is IsbnAccepted) {
        isbn = r.isbn;
        break;
      }
    }
    if (hadCode && isbn == null) badIsbn++;

    var series = at('series');
    var volume = double.tryParse((at('volume') ?? '').replaceAll(',', '.'));
    if (source == IncomingSource.goodreads) {
      // "The Hunger Games (The Hunger Games, #1)"
      final m = RegExp(r'^(.+?)\s*\(([^()]+?),?\s*#([\d.]+)[^()]*\)$').firstMatch(title);
      if (m != null) {
        title = m[1]!;
        series ??= m[2]!.trim();
        volume ??= double.tryParse(m[3]!);
      }
    }

    DateTime? date(String what) {
      final raw = at(what);
      if (raw == null) return null;
      final (d, exact) = parseDate(raw);
      if (d != null && !exact) vagueDates++;
      return d;
    }

    final status = _statusOf(at('status'));
    final owned = _yes(at('owned'));
    final start = date('start');
    // "2019" sozinho: conta no ano, sem inventar o dia.
    final onlyYear = RegExp(r'^(19|20)\d\d$').firstMatch(at('end') ?? '');
    final end = onlyYear == null ? date('end') : DateTime(int.parse(onlyYear[0]!), 12, 31, 12);
    final page = int.tryParse(at('page') ?? '') ?? 0;
    final reads = <IncomingRead>[];
    // A nossa própria planilha: uma leitura por trecho (ver `CsvService.cycles`).
    if (at('cycles') case final all?) {
      for (final part in all.split(';')) {
        final m = RegExp(r'^(\S+) a (\S+?)(?: \((.+)\))?$').firstMatch(part.trim());
        if (m == null) continue;
        final year = RegExp(r'^\d{4}$').hasMatch(m[2]!) ? int.parse(m[2]!) : null;
        final st = switch (m[3]) { 'lendo' => 'reading', 'em pausa' => 'paused', 'abandonado' => 'gaveUp', _ => 'done' };
        reads.add(IncomingRead(st,
            start: parseDate(m[1]!).$1, end: year == null ? parseDate(m[2]!).$1 : DateTime(year, 12, 31, 12), yearOnly: year != null));
      }
      if (reads.lastOrNull case final l?) reads.last = IncomingRead(l.status, start: l.start, end: l.end, page: page, yearOnly: l.yearOnly);
    }
    if (reads.isEmpty && at('dates') != null) {
      final spans = at('dates')!;
      for (final m in RegExp(r'(\d{4}/\d{1,2}/\d{1,2})?\s*-\s*(\d{4}/\d{1,2}/\d{1,2})?').allMatches(spans)) {
        final a = m[1] == null ? null : parseDate(m[1]!).$1, b = m[2] == null ? null : parseDate(m[2]!).$1;
        if (a != null || b != null) reads.add(IncomingRead(b == null ? (status ?? 'reading') : 'done', start: a, end: b, page: page));
      }
      if (reads.isNotEmpty && status != null && !const {'wished', 'waiting'}.contains(status)) {
        final l = reads.last;
        reads.last = IncomingRead(status, start: l.start, end: l.end, page: l.page, yearOnly: l.yearOnly);
      }
    }
    if (reads.isEmpty) {
      final s = status ?? (end != null ? 'done' : null);
      if (s != null && !const {'wished', 'waiting'}.contains(s)) {
        // "Read Count": as outras vezes não têm data.
        if (s == 'done') {
          final times = int.tryParse(at('times') ?? '') ?? 1;
          for (var i = 1; i < times && i < 20; i++) {
            reads.add(const IncomingRead('done'));
          }
        }
        reads.add(IncomingRead(s, start: start, end: s == 'done' || s == 'gaveUp' ? end : null, page: page, yearOnly: s == 'done' && onlyYear != null));
      }
    }

    var rating = double.tryParse((at('rating') ?? '').replaceAll(',', '.'));
    if (rating != null && rating > 5) rating = rating <= 10 ? rating / 2 : null;
    final declared = languageFromName(at('language') ?? '');
    final guessed = declared == null && isbn != null ? languageHintFromIsbn(isbn) : null;
    final shelfNames = {'read', 'to-read', 'currently-reading', 'did-not-finish', fold(at('status') ?? '')};
    final have = _holdings(at('holdings'));
    books.add(IncomingBook(
      title: title,
      subtitle: at('subtitle'),
      authors: {..._list(at('authors'), source), ..._list(at('moreAuthors'), source)}.toList(),
      translators: _list(at('translators'), source),
      isbn13: isbn?.value,
      language: declared ?? guessed,
      languageGuessed: guessed != null,
      originalLanguage: languageFromName(at('original') ?? ''),
      pages: switch (int.tryParse((at('pages') ?? '').split(RegExp(r'[.,]\d{1,2}$')).first.replaceAll(RegExp(r'\D'), ''))) { final n? when n > 0 => n, _ => null },
      publisher: at('publisher'),
      edition: at('edition'),
      year: int.tryParse(RegExp(r'\d{4}').firstMatch(at('year') ?? '')?.group(0) ?? ''),
      originCountry: countryFromName(at('country')),
      originalYear: _workYear(at('written')),
      format: _format(at('format')),
      series: series,
      volume: volume,
      rating: rating != null && rating > 0 ? rating : null,
      addedAt: date('added'),
      wished: status == 'wished',
      acquisition: have?.print ?? (owned && status == 'wished' && !_onKindle(at('format')) ? 'owned' : null),
      digital: have?.digital ?? (_onKindle(at('format')) && (owned || status != 'wished') ? 'kindle' : null),
      reads: reads,
      notes: [
        if (at('review') case final r?) IncomingNote('summary', _withoutTags(r), at: end),
        if (at('private') case final r?) IncomingNote('thought', _withoutTags(r)),
      ],
      tags: [
        for (final t in (at('tags') ?? '').split(RegExp(source == IncomingSource.biblioteca ? ';' : '[,;]')))
          if (t.trim() case final n when n.isNotEmpty && !shelfNames.contains(fold(n))) n,
      ],
      collections: [for (final c in (at('collections') ?? '').split(';')) if (c.trim().isNotEmpty) c.trim()],
      favorite: _yes(at('favorite')),
      ranks: {
        for (final x in (at('ranking') ?? '').split(';'))
          if (RegExp(r'^(.+): ?(\d{1,6})$').firstMatch(x.trim()) case final m?) m[1]!.trim(): int.parse(m[2]!),
      },
      shelf: at('place')?.replaceFirst(RegExp(r'-\d+$'), ''),
    ));
  }
  if (books.isEmpty) throw const FormatException('Nenhuma linha do arquivo tem título.');
  return IncomingLibrary(source, books, remarks: [
    if (untitled > 0) untitled == 1 ? 'Uma linha sem título ficou de fora.' : '$untitled linhas sem título ficaram de fora.',
    if (badIsbn > 0)
      badIsbn == 1 ? 'Um livro tinha um código que não é ISBN: entra sem ele.' : '$badIsbn livros tinham um código que não é ISBN: entram sem ele.',
    if (vagueDates > 0)
      vagueDates == 1
          ? 'Uma data trazia só o ano ou o mês: ficou no primeiro dia dele.'
          : '$vagueDates datas traziam só o ano ou o mês: ficaram no primeiro dia dele.',
  ]);
}

/// "1899", "800 a.C.", "-800".
int? _workYear(String? v) {
  final n = int.tryParse(RegExp(r'\d{1,4}').firstMatch(v ?? '')?.group(0) ?? '');
  if (n == null || n == 0) return null;
  return RegExp(r'^-|a\.? ?c\.?', caseSensitive: false).hasMatch(v!.trim()) ? -n : (n > DateTime.now().year ? null : n);
}

/// Colunas conhecidas, em português e inglês, na ordem em que valem.
const _names = <String, List<String>>{
  'title': ['titulo', 'title', 'livro', 'booktitle', 'nome', 'obra'],
  'subtitle': ['subtitulo', 'subtitle'],
  'authors': ['autores', 'autor', 'autora', 'authors', 'author', 'primaryauthor', 'autoria'],
  'moreAuthors': ['additionalauthors', 'outrosautores'],
  'country': ['paisdeorigem', 'pais', 'country', 'origem'],
  'written': ['escritoem', 'anooriginal', 'originalpublicationyear'],
  'translators': ['tradutores', 'tradutor', 'tradutora', 'traducao', 'translators', 'translator'],
  'isbn': ['isbn13', 'isbn', 'isbnuid', 'ean', 'isbn10', 'codigodebarras'],
  'language': ['idioma', 'lingua', 'language'],
  'original': ['idiomaoriginal', 'linguaoriginal', 'originallanguage'],
  'edition': ['edicao', 'edition'],
  'pages': ['paginas', 'numerodepaginas', 'numeropaginas', 'pages', 'numberofpages', 'pagecount'],
  'publisher': ['editora', 'publisher'],
  'year': ['ano', 'anodepublicacao', 'yearpublished', 'year', 'publicationyear', 'originalpublicationyear', 'publicacao'],
  'format': ['formato', 'binding', 'format', 'tipo'],
  'status': ['status', 'situacao', 'exclusiveshelf', 'readstatus', 'estado', 'leitura'],
  'rating': ['nota', 'avaliacao', 'myrating', 'starrating', 'rating', 'estrelas'],
  'start': ['inicio', 'comeco', 'datadeinicio', 'datainicio', 'datestarted', 'startdate', 'started'],
  'end': ['fim', 'termino', 'datadetermino', 'datatermino', 'datafim', 'dateread', 'lastdateread', 'finishdate', 'datefinished', 'finished', 'lidoem', 'datadeleitura'],
  'dates': ['datesread'],
  'cycles': ['datasdasleituras'],
  'times': ['readcount', 'vezeslido', 'leituras'],
  'added': ['dateadded', 'adicionadoem', 'datadecadastro', 'incluidoem'],
  'page': ['paginaatual', 'currentpage'],
  'holdings': ['acervo'],
  'owned': ['owned', 'ownedcopies', 'tenho', 'possuo'],
  'review': ['myreview', 'review', 'resenha', 'comentario', 'comentarios', 'opiniao'],
  'private': ['privatenotes', 'anotacoes', 'observacoes', 'notas', 'notes'],
  'tags': ['tags', 'etiquetas', 'bookshelves', 'categorias', 'generos', 'genero', 'genre', 'genres'],
  'favorite': ['favorito', 'favorita', 'favoritos', 'favorite', 'favourite', 'favorited'],
  'ranking': ['ranking'],
  'collections': ['colecoes', 'colecao', 'collections', 'collection'],
  'series': ['serie', 'series'],
  'volume': ['volume', 'numero', 'seriesnumber'],
  'place': ['localizacao', 'localizacaonaestante', 'location'],
};

String _plain(String s) => fold(s).replaceAll(RegExp(r'[^a-z0-9]'), '');

bool _yes(String? v) => v != null && (const {'yes', 'sim', 'true', 's', 'y', 'x'}.contains(fold(v)) || (int.tryParse(v) ?? 0) > 0);

/// Situação como em `Reads.status`; `wished` = quer ler, `waiting` = tem e não leu.
String? _statusOf(String? raw) => switch (_plain(raw ?? '')) {
      'read' || 'done' || 'lido' || 'lida' || 'concluido' || 'terminado' || 'finished' || 'completed' => 'done',
      'currentlyreading' || 'reading' || 'lendo' || 'emleitura' || 'emandamento' || 'relendo' => 'reading',
      'paused' || 'pausado' || 'pausa' || 'onhold' || 'parado' => 'paused',
      'didnotfinish' || 'dnf' || 'gaveup' || 'abandonado' || 'abandonei' || 'abandoned' => 'gaveUp',
      'toread' || 'wanttoread' || 'wishlist' || 'queroler' || 'desejado' || 'desejados' || 'desejo' || 'vouler' => 'wished',
      'notstarted' || 'naoiniciado' || 'naolido' || 'unread' || 'paraler' || 'tbr' || 'naocomecado' || 'naestante' || 'porcomecar' || 'semmarca' => 'waiting',
      _ => null,
    };

bool _onKindle(String? raw) => fold(raw ?? '').contains('kindle');

/// A coluna "Acervo" da planilha do Biblio: "Na estante; Kindle", "Não tenho".
({String print, String? digital})? _holdings(String? raw) {
  if (raw == null) return null;
  final l = {for (final x in raw.split(';')) _plain(x)};
  final print = l.contains('naestante')
      ? 'owned'
      : l.contains('emprestado')
      ? 'borrowed'
      : l.contains('alugado')
      ? 'rented'
      : 'none';
  final digital = l.contains('kindle') ? 'kindle' : (l.contains('outrodigital') ? 'other' : null);
  return print == 'none' && digital == null && !l.contains('naotenho') ? null : (print: print, digital: digital);
}

String? _format(String? raw) {
  final s = fold(raw ?? '');
  if (s.isEmpty) return null;
  if (RegExp('kindle|ebook|e-book|digital|epub').hasMatch(s)) return 'ebook';
  if (RegExp('audi').hasMatch(s)) return 'audio';
  return 'print';
}

/// Nomes de pessoas: separados por ponto e vírgula; vírgula só onde a fonte a
/// usa como separador (numa planilha, "Assis, Machado de" é uma pessoa).
List<String> _list(String? raw, IncomingSource source) {
  if (raw == null) return const [];
  final byComma = source == IncomingSource.goodreads || source == IncomingSource.storygraph;
  return [
    for (final x in raw.split(RegExp(byComma ? '[,;]' : ';')))
      if (x.replaceAll(RegExp(r'\s+'), ' ').trim() case final n when n.isNotEmpty) n,
  ];
}

String _withoutTags(String html) => html
    .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
    .replaceAll(RegExp(r'<[^>]+>'), '')
    .replaceAll('&quot;', '"')
    .replaceAll('&#39;', "'")
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&amp;', '&')
    .trim();

const _months = {'jan': 1, 'fev': 2, 'feb': 2, 'mar': 3, 'abr': 4, 'apr': 4, 'mai': 5, 'may': 5, 'jun': 6, 'jul': 7, 'ago': 8, 'aug': 8, 'set': 9, 'sep': 9, 'out': 10, 'oct': 10, 'nov': 11, 'dez': 12, 'dec': 12};

/// Data de planilha: AAAA-MM-DD, AAAA/MM/DD, DD/MM/AAAA (ou MM/DD quando só
/// assim existe), "12 de março de 2024", e só ano ou mês (`false` = incompleta).
(DateTime?, bool) parseDate(String raw) {
  final s = fold(raw.trim());
  // Número de série do Excel: dias desde 30/12/1899.
  if (RegExp(r'^\d{5}(\.\d+)?$').hasMatch(s)) return (addDays(DateTime(1899, 12, 30), double.parse(s).floor()), true);
  DateTime? ok(int y, int m, int d) {
    if (y < 1901 || y > 2200 || m < 1 || m > 12 || d < 1 || d > 31) return null;
    final x = DateTime(y, m, d);
    return x.month == m ? x : null;
  }

  int n(Match m, int i) => int.parse(m[i]!);
  if (RegExp(r'^(\d{4})[-/.](\d{1,2})[-/.](\d{1,2})').firstMatch(s) case final m?) return (ok(n(m, 1), n(m, 2), n(m, 3)), true);
  if (RegExp(r'^(\d{1,2})[-/.](\d{1,2})[-/.](\d{4})').firstMatch(s) case final m?) {
    return (ok(n(m, 3), n(m, 2), n(m, 1)) ?? ok(n(m, 3), n(m, 1), n(m, 2)), true);
  }
  if (RegExp(r'^(\d{1,2}) (?:de )?([a-z]{3})[a-z]*\.? (?:de )?(\d{4})$').firstMatch(s) case final m? when _months[m[2]] != null) {
    return (ok(n(m, 3), _months[m[2]]!, n(m, 1)), true);
  }
  if (RegExp(r'^([a-z]{3})[a-z]*\.? (\d{1,2}),? (\d{4})$').firstMatch(s) case final m? when _months[m[1]] != null) {
    return (ok(n(m, 3), _months[m[1]]!, n(m, 2)), true);
  }
  if (RegExp(r'^(\d{4})[-/.](\d{1,2})$').firstMatch(s) case final m?) return (ok(n(m, 1), n(m, 2), 1), false);
  if (RegExp(r'^(\d{1,2})[-/.](\d{4})$').firstMatch(s) case final m?) return (ok(n(m, 2), n(m, 1), 1), false);
  if (RegExp(r'^([a-z]{3})[a-z]*\.? (?:de )?(\d{4})$').firstMatch(s) case final m? when _months[m[1]] != null) {
    return (ok(n(m, 2), _months[m[1]]!, 1), false);
  }
  if (RegExp(r'^\d{4}$').hasMatch(s)) return (ok(int.parse(s), 1, 1), false);
  return (null, true);
}
