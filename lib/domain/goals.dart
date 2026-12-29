import 'dart:convert';
import 'dart:math' as math;

import '../core/text.dart';
import '../data/app_database.dart';
import 'favorites.dart';
import 'snapshot.dart';
import 'stats.dart';

/// Metas anuais, uma por ano, guardadas em `app_settings` (entram no backup).
///
/// Chaves: `goal_yearly_<tipo>_<ano>` — tipos `books`, `pages`, `hours`,
/// `lang` ("en:5" ou "en:5,fr:2"), `motto`, `set_at` (ISO), `list` (ids dos livros escolhidos,
/// em ordem: "45,12,78"), `days` (dias da semana de leitura: "1,2,3", 1 é
/// segunda), `free` ("1": a lista não tem ordem) e `congrats` (comemoração já
/// feita), `base` (o número que a pessoa marcou, quando a lista passou dele) e
/// `draft` (a meta que ainda está sendo montada, em JSON).
/// A chave antiga `goal_yearly_books` (sem ano) vale só para o ano corrente e é
/// migrada para `goal_yearly_books_<ano>` na abertura do app.
const kLegacyGoalKey = 'goal_yearly_books';

String goalKey(String kind, int year) => 'goal_yearly_${kind}_$year';

/// Os livros das listas de todas as metas.
Set<int> plannedIds(Map<String, String> st) => {
  for (final e in st.entries)
    if (e.key.startsWith('goal_yearly_list_')) ...parseIdList(e.value),
};

/// Os anos em cuja lista o livro está.
List<int> plannedYears(Map<String, String> st, int id) => [
  for (final e in st.entries)
    if (e.key.startsWith('goal_yearly_list_') && parseIdList(e.value).contains(id)) ?int.tryParse(e.key.substring(17)),
]..sort();

/// Os dias da semana em que se lê (1 é segunda). Vazio = todos.
class ReadingDays {
  final Set<int> week;
  const ReadingDays([this.week = const {}]);

  bool get everyDay => week.isEmpty || week.length == 7;
  int get perWeek => everyDay ? 7 : week.length;
  bool on(DateTime d) => everyDay || week.contains(d.weekday);

  /// Quantos dias de leitura há de [a] até a véspera de [b].
  int count(DateTime a, DateTime b) {
    final n = daysBetween(a, b);
    if (n <= 0) return 0;
    if (everyDay) return n;
    var out = n ~/ 7 * week.length;
    for (var i = 0; i < n % 7; i++) {
      if (on(addDays(a, i))) out++;
    }
    return out;
  }

  /// O dia de leitura de número [n] a partir de [from] (0 é o primeiro).
  DateTime nth(DateTime from, int n) {
    if (everyDay) return addDays(from, n);
    var d = addDays(from, n ~/ week.length * 7);
    while (!on(d)) {
      d = addDays(d, 1);
    }
    for (var left = n % week.length; left > 0;) {
      d = addDays(d, 1);
      if (on(d)) left--;
    }
    return d;
  }
}

/// "en:5,fr:2": cinco livros em inglês e dois em francês.
String writeLangs(Map<String, int> l) => [for (final e in l.entries) if (e.value > 0) '${e.key}:${e.value}'].join(',');

Map<String, int> readLangs(String? s) => {
  for (final x in (s ?? '').split(','))
    if (x.split(':') case [final code, final n] when code.isNotEmpty)
      if ((int.tryParse(n) ?? 0) > 0) code: int.parse(n),
};

class YearGoal {
  final int year;

  /// Quantos livros a meta pede: nunca menos do que os da lista.
  final int books;

  /// O número marcado, quando a lista passou dele. Tirando livros da lista, a meta
  /// desce até aqui, e não mais.
  final int? base;
  final int? pages;
  final int? hours;

  /// Quantos livros em cada idioma, na ordem em que foram escolhidos.
  final Map<String, int> langs;
  final String? motto;
  final DateTime? setAt;

  /// Livros escolhidos para a meta, na ordem de leitura.
  final List<int> bookIds;

  /// A lista não tem ordem: lê-se qualquer um, quando quiser. As contas do ano são
  /// as mesmas; só não há data para cada livro.
  final bool free;

  /// Dias da semana em que se pretende ler.
  final ReadingDays days;

  const YearGoal({
    required this.year,
    required this.books,
    this.base,
    this.pages,
    this.hours,
    this.langs = const {},
    this.motto,
    this.setAt,
    this.bookIds = const [],
    this.free = false,
    this.days = const ReadingDays(),
  });

  /// A meta com outra lista, de [live] livros que existem: o número acompanha.
  YearGoal withList(List<int> ids, {required int live, bool? free}) {
    final chosen = base ?? books;
    return copyWith(books: math.max(chosen, live), base: live > chosen ? chosen : 0, bookIds: ids, free: free);
  }

  /// [books] sozinho é um número novo, e a base antiga deixa de valer; [base] 0 = sem ela.
  YearGoal copyWith({int? books, int? base, List<int>? bookIds, bool? free, DateTime? setAt, ReadingDays? days}) => YearGoal(
    year: year,
    books: books ?? this.books,
    base: base == null ? (books == null ? this.base : null) : (base > 0 ? base : null),
    pages: pages,
    hours: hours,
    langs: langs,
    motto: motto,
    setAt: setAt ?? this.setAt,
    bookIds: bookIds ?? this.bookIds,
    free: free ?? this.free,
    days: days ?? this.days,
  );

  /// Valores para gravar; `null` = remover a chave.
  Map<String, String?> toSettings() => {
    goalKey('books', year): '$books',
    goalKey('base', year): (base ?? books) < books ? '$base' : null,
    goalKey('pages', year): (pages ?? 0) > 0 ? '$pages' : null,
    goalKey('hours', year): (hours ?? 0) > 0 ? '$hours' : null,
    goalKey('lang', year): langs.isEmpty ? null : writeLangs(langs),
    goalKey('motto', year): (motto ?? '').trim().isEmpty ? null : motto!.trim(),
    goalKey('set_at', year): setAt?.toIso8601String(),
    goalKey('list', year): bookIds.isEmpty ? null : bookIds.join(','),
    goalKey('free', year): free ? '1' : null,
    goalKey('days', year): days.everyDay ? null : (days.week.toList()..sort()).join(','),
  };

  /// Todas as chaves de um ano (para remover a meta).
  static List<String> keysOf(int year) => [
    for (final k in ['books', 'base', 'draft', 'pages', 'hours', 'lang', 'motto', 'set_at', 'list', 'free', 'days', 'congrats']) goalKey(k, year),
  ];
}

/// Meta do [year], ou `null` se não houver (ou se for 0).
/// [now] decide a qual ano a chave antiga, sem ano, pertence.
YearGoal? readGoal(Map<String, String> st, int year, {DateTime? now}) {
  var books = int.tryParse(st[goalKey('books', year)] ?? '');
  if (books == null && year == (now ?? DateTime.now()).year) {
    books = int.tryParse(st[kLegacyGoalKey] ?? '');
  }
  if (books == null || books <= 0) return null;
  int? n(String k) {
    final v = int.tryParse(st[goalKey(k, year)] ?? '');
    return v == null || v <= 0 ? null : v;
  }

  return YearGoal(
    year: year,
    books: books,
    base: switch (n('base')) { final b? when b < books => b, _ => null },
    pages: n('pages'),
    hours: n('hours'),
    langs: readLangs(st[goalKey('lang', year)]),
    motto: st[goalKey('motto', year)],
    setAt: DateTime.tryParse(st[goalKey('set_at', year)] ?? ''),
    bookIds: parseIdList(st[goalKey('list', year)]),
    free: st[goalKey('free', year)] == '1',
    days: ReadingDays({
      for (final d in parseIdList(st[goalKey('days', year)]))
        if (d <= 7) d,
    }),
  );
}

/// Uma meta que ainda não foi selada: tudo o que já se escolheu, para continuar depois.
/// Os livros ficam na chave `list` do ano, a mesma de quem é guardado para uma meta por
/// fazer: o que entrar ou sair da lista por outra tela já vale aqui.
class GoalDraft {
  final int year;

  /// O passo em que se parou.
  final int step;

  /// O número marcado, sem contar a lista.
  final int books;
  final int pages, hours;
  final Map<String, int> langs;
  final bool pagesOn, hoursOn, langOn, free;
  final String motto;
  final ReadingDays days;
  const GoalDraft({
    required this.year,
    required this.step,
    required this.books,
    required this.pages,
    required this.hours,
    required this.langs,
    required this.pagesOn,
    required this.hoursOn,
    required this.langOn,
    required this.free,
    required this.motto,
    required this.days,
  });

  String write() => jsonEncode({
    'step': step,
    'books': books,
    'pages': pages,
    'hours': hours,
    'langs': writeLangs(langs),
    'pagesOn': pagesOn,
    'hoursOn': hoursOn,
    'langOn': langOn,
    'free': free,
    'motto': motto,
    'days': days.week.toList()..sort(),
  });
}

/// O que ficou por selar em [year]. Só vale enquanto o ano não tem meta.
GoalDraft? readDraft(Map<String, String> st, int year, {DateTime? now}) {
  final raw = st[goalKey('draft', year)];
  if (raw == null || readGoal(st, year, now: now) != null) return null;
  try {
    final m = jsonDecode(raw) as Map<String, dynamic>;
    int n(String k, int min) => math.max(min, (m[k] as num?)?.toInt() ?? 0);
    return GoalDraft(
      year: year,
      step: n('step', 1).clamp(1, 4),
      books: n('books', 1),
      pages: n('pages', 500),
      hours: n('hours', 10),
      // Até a 1.35 era um idioma só, em dois campos.
      langs: m['langs'] is String ? readLangs(m['langs'] as String) : {m['lang'] as String? ?? 'en': n('langBooks', 1)},
      pagesOn: m['pagesOn'] == true,
      hoursOn: m['hoursOn'] == true,
      langOn: m['langOn'] == true,
      free: m['free'] == true,
      motto: m['motto'] as String? ?? '',
      days: ReadingDays({
        for (final d in m['days'] as List? ?? const [])
          if (d is int && d >= 1 && d <= 7) d,
      }),
    );
  } on Object {
    return null;
  }
}

/// Anos com meta ou com livros já guardados para uma que ainda não foi selada, do mais
/// recente ao mais antigo.
List<int> goalYearsOrDrafts(Map<String, String> st, {DateTime? now}) {
  final y = (now ?? DateTime.now()).year;
  return {
    ...goalYears(st, now: now),
    for (final e in st.entries)
      if (RegExp(r'^goal_yearly_(?:list|draft)_(\d{4})$').firstMatch(e.key) case final m? when e.value.isNotEmpty)
        if (int.parse(m[1]!) case final x when x >= y) x,
  }.toList()..sort((a, b) => b.compareTo(a));
}

/// "45,12,78" → [45, 12, 78] (ignora lixo e repetidos, mantém a ordem).
List<int> parseIdList(String? v) {
  final out = <int>[];
  for (final p in (v ?? '').split(',')) {
    final n = int.tryParse(p.trim());
    if (n != null && n > 0 && !out.contains(n)) out.add(n);
  }
  return out;
}

/// Anos que têm meta, do mais recente ao mais antigo.
List<int> goalYears(Map<String, String> st, {DateTime? now}) {
  final re = RegExp(r'^goal_yearly_books_(\d{4})$');
  final ys = <int>{
    for (final k in st.keys)
      if (re.firstMatch(k) case final m?) int.parse(m.group(1)!),
  };
  final y = (now ?? DateTime.now()).year;
  if (st.containsKey(kLegacyGoalKey)) ys.add(y);
  return ys.where((e) => readGoal(st, e, now: now) != null).toList()..sort((a, b) => b.compareTo(a));
}

/// Fração do [year] já decorrida em [now] (0 antes, 1 depois).
double yearFraction(int year, DateTime now) {
  if (now.year > year) return 1;
  if (now.year < year) return 0;
  final start = DateTime(year), end = DateTime(year + 1);
  return now.difference(start).inMinutes / end.difference(start).inMinutes;
}

/// Andamento de uma meta de livros.
class GoalPace {
  final int goal;
  final int done;

  /// Livros que "deveriam" estar lidos até agora num ritmo constante.
  final double expected;

  /// Projeção para o fim do ano no ritmo atual.
  final int projected;
  const GoalPace(this.goal, this.done, this.expected, this.projected);

  double get percent => goal == 0 ? 0 : done / goal;
  bool get reached => done >= goal;

  /// Livros à frente (+) ou atrás (−) do ritmo.
  int get ahead => done - expected.round();

  String get label {
    if (reached) return done == goal ? 'Meta batida!' : 'Meta batida, ${done - goal} além!';
    if (ahead >= 1) return '${ahead == 1 ? '1 livro' : '$ahead livros'} à frente do ritmo';
    if (ahead <= -1) return '${-ahead == 1 ? '1 livro' : '${-ahead} livros'} atrás do ritmo';
    return 'No ritmo certo';
  }
}

GoalPace goalPace(Snapshot s, int year, int goal, DateTime now) {
  final done = booksDoneInYear(s, year);
  final f = yearFraction(year, now);
  final projected = f >= 1 || f < .03 ? done : (done / f).round();
  return GoalPace(goal, done, goal * f, projected);
}

/// Livros concluídos no [year] num idioma.
int booksInLanguage(Snapshot s, int year, String code) {
  final r = DateRange.year(year);
  var n = 0;
  for (final b in s.books) {
    if (b.languageCode != code) continue;
    n += s.readsOf(b.id).where(r.finished).length;
  }
  return n;
}

class GoalSuggestion {
  final String title;
  final String detail;
  final int value;
  const GoalSuggestion(this.title, this.detail, this.value);
}

/// Sugestões de meta para [target], tiradas do histórico de quem lê.
/// Ordem: do mais tranquilo ao mais ousado. Nunca vazia.
List<GoalSuggestion> suggestGoals(Snapshot s, Map<String, String> st, int target, DateTime now) {
  final prev = target - 1;
  final prevGoal = readGoal(st, prev, now: now)?.books;
  final prevDone = booksDoneInYear(s, prev);
  final f = yearFraction(prev, now);
  final pace = prevDone > 0 && f >= .05 ? (f >= 1 ? prevDone : (prevDone / f).round()) : null;
  final past = [
    for (var y = prev; y > prev - 4; y--)
      if (y == prev ? pace != null : booksDoneInYear(s, y) > 0) y == prev ? pace! : booksDoneInYear(s, y),
  ];
  final avg = past.length >= 2 ? (past.reduce((a, b) => a + b) / past.length).round() : null;

  final out = <GoalSuggestion>[];
  void add(String t, String d, int? v) {
    if (v == null || v < 1 || out.any((e) => e.value == v)) return;
    out.add(GoalSuggestion(t, d, v));
  }

  if (prevGoal != null) add('Repetir a meta', 'a mesma de $prev', prevGoal);
  if (pace != null) {
    add(f >= 1 ? 'O que você leu' : 'No seu ritmo', f >= 1 ? '${plural(prevDone, 'livro', 'livros')} em $prev' : 'cerca de $pace até o fim de $prev', pace);
  }
  if (avg != null) add('Sua média', 'dos últimos ${past.length} anos', avg);
  final base = [prevGoal ?? 0, pace ?? 0, avg ?? 0].reduce(math.max);
  if (base == 0) {
    add('Um por mês', 'um bom começo', 12);
    add('Dois por mês', 'para quem já lê bastante', 24);
  } else {
    add('Desafio', '20% acima de $base', math.max(base + 1, (base * 1.2).ceil()));
  }
  out.sort((a, b) => a.value.compareTo(b.value));
  return out;
}

/// Valor inicial do seletor: o ritmo, senão a meta anterior, senão 12.
int defaultGoal(List<GoalSuggestion> list) {
  for (final t in ['No seu ritmo', 'O que você leu', 'Repetir a meta', 'Um por mês']) {
    for (final e in list) {
      if (e.title == t) return e.value;
    }
  }
  return list.isEmpty ? 12 : list.first.value;
}

/// O que a meta significa no dia a dia.
class PacePlan {
  final int goal;
  final int avgPages;
  final int days;
  final int pagesPerHour;

  /// Dias em que se lê (sem os de descanso).
  final int readingDays;

  /// As páginas que faltam, somadas livro a livro. Nulas = [goal] livros de
  /// [avgPages] páginas.
  final int? pages;

  /// O que o plano pede por dia de leitura, contando o que já se leu hoje.
  final int? perDay;
  const PacePlan(this.goal, this.avgPages, this.days, this.pagesPerHour, [int? readingDays, this.pages, this.perDay]) : readingDays = readingDays ?? days;

  double get booksPerMonth => days >= 365 ? goal / 12 : goal * 365 / 12 / math.max(1, days);
  double get daysPerBook => days / goal;
  int get totalPages => pages ?? goal * avgPages;
  int get pagesPerDay => perDay ?? (totalPages / math.max(1, readingDays)).ceil();
  int get minutesPerDay => (pagesPerDay / pagesPerHour * 60).ceil();
  int get totalHours => (totalPages / pagesPerHour).ceil();

  /// "1 livro a cada 15 dias", "1 livro a cada 3 semanas"…
  String get everyText {
    final d = daysPerBook;
    if (d < 1.5) return '${(1 / d).toStringAsFixed(1).replaceAll('.', ',').replaceAll(',0', '')} ${d > .52 ? 'livro' : 'livros'} por dia';
    if (d < 14) return '1 livro a cada ${d.round()} dias';
    if (d < 60) return '1 livro a cada ${(d / 7).round()} semanas';
    return '1 livro a cada ${(d / 30.4).round()} meses';
  }

  String get perMonthText {
    final v = booksPerMonth;
    final t = v >= 10 || v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(1).replaceAll('.', ',');
    return '$t ${v > 1 && t != '1' ? 'livros' : 'livro'} por mês';
  }
}

/// De onde vem o número de páginas de um livro que ainda não se conhece.
enum AverageBasis {
  /// A média dos livros já lidos.
  read,

  /// Nenhum lido tem o número: a média dos que estão cadastrados.
  registered,

  /// Nenhum livro cadastrado tem o número.
  guess;

  /// "a média dos livros que você já leu".
  String get text => switch (this) {
    read => 'a média dos livros que você já leu',
    registered => 'a média dos livros que você cadastrou',
    guess => 'um tamanho comum, porque nenhum livro seu tem o número de páginas',
  };
}

/// Quantas páginas contar por um livro sem número de páginas, ou por uma vaga ainda
/// sem livro. Só se chuta (250) quando não há nenhum livro de que tirar a média.
({int pages, AverageBasis basis}) averageOf(Snapshot s) {
  int? mean(Iterable<BookRow> books) {
    final ps = [for (final b in books) if ((b.pageCount ?? 0) > 0) b.pageCount!];
    return ps.isEmpty ? null : (ps.reduce((a, b) => a + b) / ps.length).round();
  }

  if (mean(s.books.where((b) => s.readsOf(b.id).any((r) => r.status == 'done'))) case final n?) return (pages: n, basis: AverageBasis.read);
  if (mean(s.books) case final n?) return (pages: n, basis: AverageBasis.registered);
  return (pages: 250, basis: AverageBasis.guess);
}

int averagePages(Snapshot s) => averageOf(s).pages;

/// Ano cuja meta o app deve convidar a definir agora: em dezembro, o ano
/// seguinte; em janeiro, o ano corrente — só se ainda não houver meta.
int? goalPromptYear(Map<String, String> st, DateTime now) {
  if (now.month == 12 && readGoal(st, now.year + 1, now: now) == null) return now.year + 1;
  if (now.month == 1 && readGoal(st, now.year, now: now) == null) return now.year;
  return null;
}

/// Resumo de um ano para a abertura da cerimônia.
class YearRecap {
  final int year;
  final Metrics totals;
  final int? goal;
  final int bestMonth; // 1–12, 0 = nenhum
  final int bestMonthBooks;
  final int activeDays;
  final BookRowLike? favorite;

  /// [favorite] foi escolhido pela pessoa, e não pela nota.
  final bool picked;
  final String? topLanguage;
  const YearRecap(
    this.year,
    this.totals,
    this.goal,
    this.bestMonth,
    this.bestMonthBooks,
    this.activeDays,
    this.favorite,
    this.topLanguage, {
    this.picked = false,
  });

  bool get empty => totals.books == 0 && totals.seconds == 0 && totals.pages == 0;

  /// Frases do original ("Você leu {} a mais do que a meta anual!").
  String? get goalVerdict {
    if (goal == null) return null;
    final d = totals.books - goal!;
    if (d > 0) return 'Você leu $d a mais do que a meta!';
    if (d == -1) return 'Faltou 1 para a meta de $goal.';
    if (d < 0) return 'Faltaram ${-d} para a meta de $goal.';
    return 'Você leu exatamente a meta!';
  }
}

/// Livro de destaque: o primeiro dos favoritos escolhidos ou, sem escolha, o mais
/// bem avaliado (empate: o mais recente).
typedef BookRowLike = ({int id, String title, double? rating});

YearRecap yearRecap(Snapshot s, Map<String, String> st, int year, DateTime now) {
  final r = DateRange.year(year);
  final t = totals(s, r);
  var best = 0, bestN = 0;
  for (var m = 1; m <= 12; m++) {
    final n = totals(s, DateRange.month(year, m)).books;
    if (n > bestN) {
      bestN = n;
      best = m;
    }
  }
  BookRowLike? fav;
  DateTime? favAt;
  for (final b in s.books) {
    for (final rd in s.readsOf(b.id)) {
      if (!r.finished(rd)) continue;
      final better =
          fav == null ||
          (rd.rating ?? 0) > (fav.rating ?? 0) ||
          ((rd.rating ?? 0) == (fav.rating ?? 0) && rd.finishedAt!.isAfter(favAt!));
      if (better) {
        fav = (id: b.id, title: b.title, rating: rd.rating);
        favAt = rd.finishedAt;
      }
    }
  }
  final first = pickedFavorites(s, year).firstOrNull;
  if (first != null) fav = (id: first.id, title: first.title, rating: first.rating);
  final days = activeDays(s).where((d) => d.year == year).length;
  final langs = languageStats(s, r);
  return YearRecap(
    year,
    t,
    readGoal(st, year, now: now)?.books,
    best,
    bestN,
    days,
    fav,
    langs.isEmpty || langs.first.m.books == 0 ? null : langs.first.code,
    picked: first != null,
  );
}

/// Deve comemorar a meta do ano de [now]? (meta existe, foi atingida e ainda não comemorada)
bool shouldCelebrateYearGoal(Snapshot s, Map<String, String> st, DateTime now) {
  final g = readGoal(st, now.year, now: now);
  if (g == null || st[goalKey('congrats', now.year)] == '1') return false;
  return booksDoneInYear(s, now.year) >= g.books;
}
