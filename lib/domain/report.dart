import '../core/countries.dart';
import '../core/languages.dart';
import '../core/prefs.dart' show Fmt;
import '../core/text.dart';
import '../data/app_database.dart';
import 'classes.dart';
import 'goals.dart';
import 'insights.dart';
import 'origins.dart';
import 'ratings.dart';
import 'reading_plan.dart';
import 'snapshot.dart';
import 'stats.dart';
import 'vocabulary.dart';

/// O que vai num documento, antes de virar folha: quem desenha é
/// `services/report_pdf.dart`.
class Report {
  final String title, file;

  /// O número ou o ano grande do alto; vazio = não há.
  final String big;
  final List<String> opening;
  final String? motto;

  /// De onde vêm os livros; nulo = nenhum tem país.
  final ReportMap? map;

  /// Os anos em que as obras foram escritas, um por livro, e quantos não o têm na ficha.
  final List<int> written;
  final int undated;

  /// Do retrato em números: os países por extenso e o ano de cada obra, em ordem.
  final ReportMap? places;
  final List<ReportWork> works;

  /// O retrato em frases, e depois assunto por assunto.
  final List<String> summary;
  final List<ReportGroup> groups;
  final List<ReportSection> sections;
  const Report(
      {required this.title, required this.file, this.big = '', this.opening = const [], this.motto, this.map, this.written = const [], this.undated = 0, this.places, this.works = const [], this.summary = const [], this.groups = const [], required this.sections});

  /// Só as partes escolhidas; o alto da folha fica sempre. A linha do tempo vai com o mapa.
  Report only({bool map = true, bool numbers = true, bool books = true}) => Report(
        title: title,
        file: file,
        big: big,
        opening: opening,
        motto: motto,
        map: map ? this.map : null,
        written: map ? written : const [],
        undated: map ? undated : 0,
        places: numbers ? places : null,
        works: numbers ? works : const [],
        summary: numbers ? summary : const [],
        groups: numbers ? groups : const [],
        sections: books ? sections : const [],
      );
}

class ReportWork {
  final int year;
  final String title, author;
  const ReportWork(this.year, this.title, this.author);
}

class ReportMap {
  /// Quantos livros de cada país, do que tem mais ao que tem menos.
  final Map<String, int> counts;

  /// Os de que nada se tinha lido antes de [year].
  final Set<String> fresh;
  final int? year;

  /// Livros sem o país na ficha.
  final int missing;
  const ReportMap(this.counts, {this.fresh = const {}, this.year, this.missing = 0});
}

/// Um assunto e quantos livros há de cada coisa: "Romance", 12.
class ReportGroup {
  final String title;
  final String? note;
  final List<(String, int)> rows;

  /// Quantas linhas ficaram de fora.
  final int more;
  const ReportGroup(this.title, this.rows, {this.note, this.more = 0});
}

class ReportSection {
  final String title;
  final List<ReportBook> books;
  const ReportSection(this.title, this.books);
}

class ReportBook {
  final String? country;
  final String title, author, details;

  /// À direita: "Lido", "Lendo", "Nota 4,5".
  final String mark;

  /// Lugar na lista; nulo sem ordem.
  final int? place;
  const ReportBook({this.country, required this.title, required this.author, required this.details, this.mark = '', this.place});
}

String _sentence(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
String _dec(double v) => v.toStringAsFixed(1).replaceAll('.', ',');

/// Onde e quando a obra nasceu, o idioma e o tamanho: só o que se sabe.
ReportBook _row(Snapshot s, BookRow b, {String mark = '', int? place, List<String> more = const []}) => ReportBook(
      country: b.originCountry,
      title: b.title,
      author: s.authorsOf(b).join(', '),
      mark: mark,
      place: place,
      details: _sentence([
        if (b.originCountry case final c?) countryName(c),
        if (b.originalYear case final y?) originalYearText(y),
        if (b.languageCode case final l?)
          languageLabel(l).toLowerCase(),
        if (b.pageCount case final n?) plural(n, 'página', 'páginas'),
        ...more,
      ].join(', ')),
    );

/// Do que são feitos estes livros, assunto por assunto. O idioma é sempre o do
/// exemplar, aquele em que se lê; o da obra só aparece como tradução ("do alemão"), e
/// nunca se deduz do país. [read]: os livros já foram lidos, e não "vão ser".
List<ReportGroup> makeup(Snapshot s, List<BookRow> books, {bool read = true, String? languageNote}) {
  final o = originsOfBooks(books);
  ReportGroup? group(String title, List<(String, int)> l, {String? note, int max = 7}) => l.isEmpty
      ? null
      : ReportGroup(title, l.length <= max + 1 ? l : l.take(max).toList(), note: note, more: l.length <= max + 1 ? 0 : l.length - max);
  List<(String, int)> tally(Iterable<String> Function(BookRow) of) {
    final n = <String, int>{};
    for (final b in books) {
      for (final k in of(b)) {
        n[k] = (n[k] ?? 0) + 1;
      }
    }
    return [for (final e in n.entries) (e.key, e.value)]..sort((a, b) => a.$2 != b.$2 ? b.$2.compareTo(a.$2) : a.$1.compareTo(b.$1));
  }

  final pic = classPicture(s, books);
  final languages = tally((b) => [?b.languageCode]);
  final silent = books.where((b) => b.languageCode == null).length;
  final translated = tally((b) => [if (b.languageCode != null && b.originalLanguage != null && b.originalLanguage != b.languageCode) b.originalLanguage!]);
  return [
    ?group(read ? 'Idiomas em que foram lidos' : 'Idiomas em que vão ser lidos',
        [for (final (c, n) in languages) (languageLabel(c), n), if (languages.isNotEmpty && silent > 0) ('Sem idioma na ficha', silent)], note: languageNote),
    ?group('Traduções', [for (final (c, n) in translated) ('Do ${languageLabel(c).toLowerCase()}', n)], note: 'Livros lidos em outro idioma que não o da obra.'),
    for (final (code, name) in const [(kDimForm, 'Gêneros e formas'), (kDimTheme, 'Temas'), (kDimMovement, 'Movimentos'), (kDimTradition, 'Tradições')])
      if (s.dimensions.where((d) => d.code == code).firstOrNull case final d?) ?group(name, [for (final t in pic.of(d)) (t.tag.name, t.books.length)]),
    ?group('Autores com mais de um livro', [for (final a in _authors(s, books)) if (a.$2 > 1) a]),
    if (o.continents.length > 1) ?group('Continentes', [for (final c in o.continents) (c.name, c.books.length)]),
  ];
}

/// Os autores e quantos livros têm: "André" e "Andre" são a mesma pessoa.
List<(String, int)> _authors(Snapshot s, List<BookRow> books) {
  final n = <String, int>{}, name = <String, String>{};
  for (final b in books) {
    for (final e in {for (final a in s.authorsOf(b)) fold(a): a}.entries) {
      n[e.key] = (n[e.key] ?? 0) + 1;
      final was = name[e.key];
      // A grafia com acento é a mais completa.
      if (was == null || (was == e.key || !was.runes.any((r) => r > 127)) && e.value.runes.any((r) => r > 127)) name[e.key] = e.value;
    }
  }
  return [for (final e in n.entries) (name[e.key]!, e.value)]..sort((a, b) => a.$2 != b.$2 ? b.$2.compareTo(a.$2) : a.$1.compareTo(b.$1));
}

/// "55 livros de 54 autores e 18 países, em 5 continentes."
String _whole(Snapshot s, List<BookRow> books) {
  final o = originsOfBooks(books), authors = _authors(s, books).length;
  final from = [if (authors > 0) plural(authors, 'autor', 'autores'), if (o.countries.isNotEmpty) plural(o.countries.length, 'país', 'países')];
  return '${plural(books.length, 'livro', 'livros')}${from.isEmpty ? '' : ' de ${from.join(' e ')}'}'
      '${o.continents.length > 1 ? ', em ${o.continents.length} continentes' : ''}.';
}

String? _pages(List<BookRow> books) {
  final known = [for (final b in books) ?b.pageCount], n = books.length - known.length;
  if (known.isEmpty) return null;
  final all = Fmt.number(known.fold(0, (a, b) => a + b));
  return books.length == 1 ? 'São $all páginas.' : 'Juntos, têm $all páginas${n == 0 ? '' : ', sem contar ${n == 1 ? 'um que não diz' : '$n que não dizem'} quantas'}.';
}

List<ReportWork> _works(Snapshot s, List<BookRow> books) =>
    [for (final b in originsOfBooks(books).dated) ReportWork(b.originalYear!, b.title, s.authorsOf(b).join(', '))];

List<int> _years(List<BookRow> books) => [for (final b in books) ?b.originalYear];

/// O mapa destes livros; nulo se de nenhum se sabe o país. [year]: com os países de que
/// nada se tinha lido antes dele em outra cor.
ReportMap? _mapOf(Snapshot s, List<BookRow> books, {int? year}) {
  final o = originsOfBooks(books);
  if (o.countries.isEmpty) return null;
  return ReportMap({for (final c in o.countries) c.code: c.books.length},
      fresh: year == null ? const {} : newCountries(s, books, year), year: year, missing: o.withoutCountry);
}

const _months = ['janeiro', 'fevereiro', 'março', 'abril', 'maio', 'junho', 'julho', 'agosto', 'setembro', 'outubro', 'novembro', 'dezembro'];

String _nota(BookRow b) => b.rating == null ? '' : 'Nota ${_dec(b.rating!)}';

String _done(int n) => n == 0 ? 'nenhum lido ainda' : plural(n, 'lido', 'lidos');
String _list(List<String> l) => l.length < 2 ? l.join() : '${l.take(l.length - 1).join(', ')} e ${l.last}';

/// Os livros de uma meta: os escolhidos e os outros que se leram no ano.
List<BookRow> goalBooks(Snapshot s, YearPlan plan) {
  final done = finishedBooks(s, DateRange.year(plan.year));
  return [
    for (final e in plan.entries) done.remove(e.book.id) ?? e.book,
    ...done.values,
  ];
}

/// Uma meta de leitura: a lista escolhida, o que mais se leu no ano e do que tudo é feito.
Report goalReport(Snapshot s, YearGoal goal, DateTime now, {String reader = '', int pagesPerHour = 40}) {
  final plan = buildPlan(s, goal, now, pagesPerHour: pagesPerHour);
  final year = goal.year;
  String when(DateTime? d) => d == null ? 'Lido' : 'Lido em ${_months[d.month - 1]}';
  // Com a nota que cada um teve naquele ano.
  final inYear = finishedBooks(s, DateRange.year(year));
  BookRow then(BookRow b) => inYear[b.id] ?? b;
  final yearOnly = {for (final f in finishedIn(s, DateRange.year(year))) if (f.read.yearOnly) f.book.id};
  final list = [
    for (final (i, e) in plan.entries.indexed)
      _row(
        s,
        e.book,
        place: goal.free ? null : i + 1,
        mark: switch (e.state) {
          EntryState.done => when(yearOnly.contains(e.book.id) ? null : e.finishedAt),
          EntryState.reading => plan.over ? 'Não terminado' : 'Lendo',
          EntryState.gaveUp => 'Abandonado',
          // Antes de o ano começar são todos "a ler": dizê-lo em cada um só faz barulho.
          EntryState.upcoming => plan.over ? 'Não lido' : (now.year < year ? '' : 'A ler'),
        },
        more: [if (e.state == EntryState.done) if (then(e.book).rating case final v?) 'nota ${_dec(v)}'],
      ),
  ];
  final inList = {for (final e in plan.entries) e.book.id};
  final seen = <int>{};
  final others = [
    for (final f in finishedIn(s, DateRange.year(year)))
      if (!inList.contains(f.book.id) && seen.add(f.book.id)) f,
  ];
  final all = [for (final e in plan.entries) then(e.book), for (final f in others) then(f.book)];
  final mean = meanRating([for (final e in plan.entries) if (e.state == EntryState.done) then(e.book), for (final f in others) then(f.book)]);
  final left = goal.books - plan.entries.where((e) => e.state != EntryState.gaveUp).length - others.length;
  final done = plan.booksDone;
  return Report(
    title: 'Meta de leitura',
    big: '$year',
    file: 'biblio-meta-$year.pdf',
    motto: (goal.motto ?? '').trim().isEmpty ? null : goal.motto!.trim(),
    opening: [
      if (reader.trim().isNotEmpty) reader.trim(),
      now.year < year ? 'Meta de ${plural(goal.books, 'livro', 'livros')}' : '$done de ${plural(goal.books, 'livro lido', 'livros lidos')}${done >= goal.books ? ', meta alcançada' : ''}',
    ],
    map: _mapOf(s, all, year: year),
    written: _years(all),
    undated: all.length - _years(all).length,
    places: _mapOf(s, all, year: year),
    works: _works(s, all),
    summary: all.isEmpty
        ? const []
        : [
            _whole(s, all),
            ?_pages(all),
            if (goal.pages != null) 'A meta é ler ${Fmt.number(goal.pages!)} páginas no ano${now.year < year ? '' : ', e ${Fmt.number(totals(s, DateRange.year(year)).pages)} já foram lidas'}.',
            if (mean != null) 'A nota média dos lidos é ${_dec(mean)}.',
          ],
    groups: makeup(
      s,
      all,
      read: plan.over,
      languageNote: goal.langs.isEmpty
          ? null
          : 'A meta pede ${_list([for (final e in goal.langs.entries) '${e.value} em ${languageLabel(e.key).toLowerCase()}${now.year < year ? '' : ' (${_done(booksInLanguage(s, year, e.key))})'}'])}.',
    ),
    sections: [
      if (list.isNotEmpty) ReportSection(goal.free ? 'Livros escolhidos' : 'Livros escolhidos, em ordem', list),
      if (others.isNotEmpty)
        ReportSection(list.isEmpty ? 'Livros lidos' : 'Também lidos em $year', [
          for (final f in others) _row(s, f.book, mark: when(f.read.yearOnly ? null : f.at), more: [if (then(f.book).rating case final v?) 'nota ${_dec(v)}']),
        ]),
      if (left > 0 && !plan.over) ReportSection(left == 1 ? 'Falta escolher 1 livro' : 'Faltam escolher $left livros', const []),
    ],
  );
}

/// Os livros da biblioteca (sem o que é só desejo), por autor.
Report catalogReport(Snapshot s, {String reader = ''}) {
  String key(BookRow b) {
    final a = s.authorsOf(b).firstOrNull;
    return a == null ? '\uFFFF' : fold(Fmt.author(a, true));
  }

  final books = [...s.library];
  final keys = {for (final b in books) b.id: key(b)};
  books.sort((a, b) {
    final c = keys[a.id]!.compareTo(keys[b.id]!);
    return c != 0 ? c : fold(sortTitle(a.title, a.languageCode)).compareTo(fold(sortTitle(b.title, b.languageCode)));
  });
  final by = <String, List<ReportBook>>{};
  for (final b in books) {
    final k = keys[b.id]!;
    final letter = k == '\uFFFF' ? 'Sem autor' : RegExp('^[a-z]').hasMatch(k) ? k[0].toUpperCase() : 'Outros';
    (by[letter] ??= []).add(_row(s, b, mark: s.situationOf(b), more: [if (b.rating != null) 'nota ${_dec(b.rating!)}']));
  }
  return Report(
    title: 'Catálogo',
    big: '${books.length}',
    file: 'biblio-catalogo.pdf',
    opening: [if (reader.trim().isNotEmpty) reader.trim(), books.length == 1 ? 'livro na biblioteca' : 'livros na biblioteca'],
    map: _mapOf(s, books),
    places: _mapOf(s, books),
    works: _works(s, books),
    written: _years(books),
    undated: books.length - _years(books).length,
    summary: books.isEmpty ? const [] : [_whole(s, books), ?_pages(books)],
    groups: makeup(s, books, read: false),
    sections: [for (final e in by.entries) ReportSection(e.key, e.value)],
  );
}

/// As leituras de um ano, mês a mês, com os totais.
Report yearReport(Snapshot s, int year, {String reader = ''}) {
  final r = DateRange.year(year);
  final done = finishedIn(s, r);
  final books = {for (final f in done) f.book.id: f.book}.values.toList();
  final t = totals(s, r);
  final days = YearHeat.of(s, year).activeDays;
  final rated = books.where((b) => b.rating != null).length;
  final mean = meanRating(books);
  List<ReportBook> rows(Iterable<Finished> l) => [for (final f in l) _row(s, f.book, mark: _nota(f.book))];
  return Report(
    title: 'Relatório de leitura',
    big: '$year',
    file: 'biblio-leituras-$year.pdf',
    opening: [if (reader.trim().isNotEmpty) reader.trim(), plural(t.books, 'livro lido', 'livros lidos')],
    map: _mapOf(s, books, year: year),
    places: _mapOf(s, books, year: year),
    works: _works(s, books),
    written: _years(books),
    undated: books.length - _years(books).length,
    summary: [
      if (books.isNotEmpty) _whole(s, books),
      if (t.pages > 0) 'Foram ${plural(t.pages, 'página lida', 'páginas lidas')}${days > 0 ? ', em ${plural(days, 'dia', 'dias')} com leitura' : ''}.',
      if (t.seconds >= 60) 'O cronômetro marcou ${Fmt.span(t.seconds)}.',
      if (mean != null) 'A nota média é ${_dec(mean)}, em ${plural(rated, 'livro avaliado', 'livros avaliados')}.',
    ],
    groups: makeup(s, books),
    sections: [
      for (var m = 1; m <= 12; m++)
        if ([for (final f in done) if (!f.read.yearOnly && f.at.month == m) f] case final l when l.isNotEmpty)
          ReportSection(_sentence(_months[m - 1]), rows(l)),
      if ([for (final f in done) if (f.read.yearOnly) f] case final l when l.isNotEmpty) ReportSection('Sem o mês', rows(l)),
    ],
  );
}
