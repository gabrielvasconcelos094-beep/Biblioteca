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

  /// "Países": "Brasil 5, França 3".
  final List<(String, String)> facts;
  final List<ReportSection> sections;
  const Report({required this.title, required this.file, this.big = '', this.opening = const [], this.motto, this.facts = const [], required this.sections});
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
          b.originalLanguage != null && b.originalLanguage != l
              ? '${languageLabel(l).toLowerCase()}, traduzido do ${languageLabel(b.originalLanguage).toLowerCase()}'
              : languageLabel(l).toLowerCase(),
        if (b.pageCount case final n?) plural(n, 'página', 'páginas'),
        ...more,
      ].join(', ')),
    );

/// Do que são feitos estes livros: países, continentes, idiomas, autores, épocas.
List<(String, String)> makeup(Snapshot s, List<BookRow> books) {
  final o = originsOfBooks(books);
  String most(List<(String, int)> l, [int max = 8]) =>
      [for (final (k, n) in l.take(max)) '$k $n', if (l.length > max) 'e mais ${l.length - max}'].join(', ');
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
  final languages = tally((b) => [if (b.languageCode != null) languageLabel(b.languageCode)]);
  final originals = tally((b) => [if (b.originalLanguage != null) languageLabel(b.originalLanguage)]);
  final authors = tally(s.authorsOf);
  final repeated = [for (final a in authors) if (a.$2 > 1) a];
  final centuries = <int, int>{};
  for (final b in o.dated) {
    final c = centuryOf(b.originalYear!);
    centuries[c] = (centuries[c] ?? 0) + 1;
  }
  return [
    if (o.countries.isNotEmpty) ('Países', most([for (final c in o.countries) (c.name, c.books.length)])),
    if (o.countries.isNotEmpty) ('Continentes', most([for (final c in o.continents) (c.name, c.books.length)])),
    if (languages.isNotEmpty) ('Idiomas', most(languages)),
    if (originals.isNotEmpty) ('Idiomas originais', most(originals)),
    if (authors.isNotEmpty)
      ('Autores', repeated.isEmpty ? (authors.length == 1 ? authors.single.$1 : '${authors.length} autores diferentes') : '${authors.length}; mais de um livro de ${most(repeated, 4)}'),
    for (final (code, name) in const [(kDimForm, 'Gêneros e formas'), (kDimMovement, 'Movimentos'), (kDimTradition, 'Tradições'), (kDimTheme, 'Temas')])
      if (s.dimensions.where((d) => d.code == code).firstOrNull case final d?)
        if (pic.of(d) case final l when l.isNotEmpty) (name, most([for (final t in l) (t.tag.name, t.books.length)])),
    if (centuries.isNotEmpty) ('Épocas', most([for (final c in centuries.keys.toList()..sort()) (centuryLabel(c), centuries[c]!)], 12)),
  ];
}

const _months = ['janeiro', 'fevereiro', 'março', 'abril', 'maio', 'junho', 'julho', 'agosto', 'setembro', 'outubro', 'novembro', 'dezembro'];

String _nota(BookRow b) => b.rating == null ? '' : 'Nota ${_dec(b.rating!)}';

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
          EntryState.upcoming => plan.over ? 'Não lido' : 'A ler',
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
    facts: [
      if (goal.pages != null) ('Páginas', '${Fmt.number(totals(s, DateRange.year(year)).pages)} de ${Fmt.number(goal.pages!)}'),
      if (goal.langCode != null && goal.langBooks != null)
        ('Em ${languageLabel(goal.langCode).toLowerCase()}', '${booksInLanguage(s, year, goal.langCode!)} de ${goal.langBooks}'),
      if (mean != null) ('Nota média', _dec(mean)),
      ...makeup(s, all),
    ],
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
    facts: makeup(s, books),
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
    facts: [
      if (t.pages > 0) ('Páginas', Fmt.number(t.pages)),
      if (days > 0) ('Dias com leitura', '$days'),
      if (t.seconds >= 60) ('No cronômetro', Fmt.span(t.seconds)),
      if (mean != null) ('Nota média', '${_dec(mean)}, em ${plural(rated, 'livro avaliado', 'livros avaliados')}'),
      ...makeup(s, books),
    ],
    sections: [
      for (var m = 1; m <= 12; m++)
        if ([for (final f in done) if (!f.read.yearOnly && f.at.month == m) f] case final l when l.isNotEmpty)
          ReportSection(_sentence(_months[m - 1]), rows(l)),
      if ([for (final f in done) if (f.read.yearOnly) f] case final l when l.isNotEmpty) ReportSection('Sem o mês', rows(l)),
    ],
  );
}
