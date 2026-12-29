import 'package:intl/intl.dart';

import '../data/library_store.dart';
import '../domain/favorites.dart';
import '../domain/goals.dart';
import '../domain/home_cards.dart';
import '../domain/reading_pace.dart' show Paces, kPageSecondsKey, kPagesPerHourKey, kTypicalSpeed, overallSpeed;
import '../domain/stats.dart' show booksDoneInYear;

/// Preferências do usuário, guardadas na tabela `app_settings` (entram no
/// backup). Cada getter tem padrão; cada setter grava e notifica pela store.
extension Prefs on LibraryStore {
  String get themeId => setting('theme') ?? 'biblio';
  Future<void> setThemeId(String v) => putSetting('theme', v);

  /// Seguir o modo claro/escuro do sistema: de dia [themeId] (se for claro),
  /// à noite [darkThemeId].
  bool get themeFollowSystem => (setting('theme_auto') ?? '0') == '1';
  Future<void> setThemeFollowSystem(bool v) => putSetting('theme_auto', v ? '1' : '0');

  String get darkThemeId => setting('theme_dark') ?? 'biblio_dark';
  Future<void> setDarkThemeId(String v) => putSetting('theme_dark', v);

  /// Títulos em Literata (serifada, feita para livros) ou na fonte do sistema.
  bool get serifTitles => (setting('serif_titles') ?? '1') == '1';
  Future<void> setSerifTitles(bool v) => putSetting('serif_titles', v ? '1' : '0');

  /// dd/MM/yyyy · MM/dd/yyyy · yyyy-MM-dd
  String get dateFormatPattern => setting('date_format') ?? 'dd/MM/yyyy';
  Future<void> setDateFormat(String v) => putSetting('date_format', v);

  String dateFormatPatternFormat(DateTime d) => DateFormat(dateFormatPattern).format(d);

  bool get time24h => (setting('time_24h') ?? '1') == '1';
  Future<void> setTime24h(bool v) => putSetting('time_24h', v ? '1' : '0');

  /// Idioma padrão do cadastro ('' = deixar a dica do ISBN decidir).
  String get defaultLanguage => setting('default_language') ?? '';
  Future<void> setDefaultLanguage(String v) => putSetting('default_language', v);

  /// Chave da API do Google Books: sem ela o Google não responde.
  String get googleBooksKey => (setting('google_books_key') ?? '').trim();
  Future<void> setGoogleBooksKey(String v) async {
    v.trim().isEmpty ? await removeSetting('google_books_key') : await putSetting('google_books_key', v.trim());
    await reload(); // a próxima consulta, que vem logo a seguir, já usa a chave nova
  }

  bool get scannerHaptic => (setting('scanner_haptic') ?? '1') == '1';
  Future<void> setScannerHaptic(bool v) => putSetting('scanner_haptic', v ? '1' : '0');

  /// Bipe ao confirmar um código (o modo silencioso do aparelho vale mais).
  bool get scannerSound => (setting('scanner_sound') ?? '1') == '1';
  Future<void> setScannerSound(bool v) => putSetting('scanner_sound', v ? '1' : '0');

  /// Meta diária em minutos (0 = sem meta).
  int get dailyGoalMinutes => int.tryParse(setting('goal_daily_min') ?? '') ?? 30;
  Future<void> setDailyGoalMinutes(int v) => putSetting('goal_daily_min', '$v');

  /// Meta anual de um ano (ver `domain/goals.dart`); `null` = sem meta.
  YearGoal? yearGoal(int year, {DateTime? now}) => readGoal(snap.settings, year, now: now);

  /// Grava a meta do ano (campos ausentes são removidos), numa transação.
  Future<void> saveYearGoal(YearGoal g) => db.transaction(() async {
        for (final e in g.toSettings().entries) {
          e.value == null ? await removeSetting(e.key) : await putSetting(e.key, e.value!);
        }
        await removeSetting(goalKey('draft', g.year));
        if (g.year == DateTime.now().year) await removeSetting(kLegacyGoalKey);
        // Meta que subiu além do que já se leu volta a ser comemorada quando for cumprida.
        if (booksDoneInYear(snap, g.year) < g.books) await removeSetting(goalKey('congrats', g.year));
      });

  /// Muda só o número de livros (mantém os outros campos da meta).
  Future<void> setYearGoalBooks(int year, int books) async {
    if (books <= 0) return removeYearGoal(year);
    await reload(); // lê o valor gravado, não o snapshot da tela
    final g = yearGoal(year);
    await saveYearGoal(g?.copyWith(books: books) ?? YearGoal(year: year, books: books, setAt: DateTime.now()));
  }

  /// Quantos destes livros ainda existem: um apagado não faz a meta subir.
  int _live(List<int> ids) => ids.where((x) => snap.book(x) != null).length;

  /// A meta que ficou por selar.
  GoalDraft? goalDraft(int year, {DateTime? now}) => readDraft(snap.settings, year, now: now);

  /// Guarda a meta por fazer, com os livros que já tem.
  Future<void> saveGoalDraft(GoalDraft d, List<int> ids) => db.transaction(() async {
        await putSetting(goalKey('draft', d.year), d.write());
        ids.isEmpty ? await removeSetting(goalKey('list', d.year)) : await putSetting(goalKey('list', d.year), ids.join(','));
      });

  /// Desiste da meta por fazer. Os livros continuam na biblioteca.
  Future<Undo> dropGoalDraft(int year) async {
    await reload();
    final before = {for (final k in ['draft', 'list']) goalKey(k, year): snap.settings[goalKey(k, year)]};
    await db.transaction(() async {
      for (final k in before.keys) {
        await removeSetting(k);
      }
    });
    return () => db.transaction(() async {
          for (final MapEntry(:key, :value) in before.entries) {
            if (value != null) await putSetting(key, value);
          }
        });
  }

  /// Troca a lista de livros da meta: o número marcado é só uma base, e sobe com ela.
  Future<void> setYearGoalList(int year, List<int> ids, {bool? free}) async {
    await reload(); // lê o valor gravado, não o snapshot da tela
    final g = yearGoal(year);
    if (g == null) return;
    await saveYearGoal(g.withList(ids, live: _live(ids), free: free));
  }

  /// Fecha o ano com [books] livros: os ids em [later] saem da lista deste ano. Só
  /// com [carry], que é a pessoa quem decide, vão para a do seguinte, mesmo que ele
  /// ainda não tenha meta.
  Future<Undo> closeYearWith(int year, int books, List<int> later, {required bool carry}) async {
    await reload(); // lê o valor gravado, não o snapshot da tela
    final g = yearGoal(year);
    if (g == null) return () async {};
    final keys = [kLegacyGoalKey, for (final y in [year, year + 1]) for (final k in ['books', 'base', 'list']) goalKey(k, y)];
    final before = {for (final k in keys) k: snap.settings[k]};
    final next = yearGoal(year + 1);
    final list = <int>{...parseIdList(before[goalKey('list', year + 1)]), ...later}.toList();
    await db.transaction(() async {
      await saveYearGoal(g.copyWith(books: books, bookIds: [for (final id in g.bookIds) if (!later.contains(id)) id]));
      if (later.isEmpty || !carry) return;
      next == null
          ? await putSetting(goalKey('list', year + 1), list.join(','))
          : await saveYearGoal(next.withList(list, live: _live(list)));
    });
    return () => db.transaction(() async {
          for (final MapEntry(:key, :value) in before.entries) {
            value == null ? await removeSetting(key) : await putSetting(key, value);
          }
        });
  }

  /// Põe o livro na lista do ano. Sem meta criada, ele fica guardado e já entra
  /// escolhido quando ela for feita.
  Future<void> addToYearGoalList(int year, int bookId) async {
    await reload(); // lê o valor gravado, não o snapshot da tela
    final g = yearGoal(year);
    if (g == null) {
      final kept = parseIdList(setting(goalKey('list', year)));
      if (!kept.contains(bookId)) await putSetting(goalKey('list', year), [...kept, bookId].join(','));
      return;
    }
    if (g.bookIds.contains(bookId)) return;
    await setYearGoalList(year, [...g.bookIds, bookId]);
  }

  Future<void> removeFromYearGoalList(int year, int bookId) async {
    await reload(); // lê o valor gravado, não o snapshot da tela
    final g = yearGoal(year);
    if (g == null) {
      // Guardado para uma meta que ainda não foi feita.
      final kept = parseIdList(setting(goalKey('list', year)))..remove(bookId);
      return kept.isEmpty ? removeSetting(goalKey('list', year)) : putSetting(goalKey('list', year), kept.join(','));
    }
    await setYearGoalList(year, [for (final id in g.bookIds) if (id != bookId) id]);
  }

  Future<void> removeYearGoal(int year) => db.transaction(() async {
        for (final k in YearGoal.keysOf(year)) {
          await removeSetting(k);
        }
        if (year == DateTime.now().year) await removeSetting(kLegacyGoalKey);
      });

  Future<void> markYearGoalCelebrated(int year) => putSetting(goalKey('congrats', year), '1');

  /// A meta antiga (sem ano) passa a ser a do ano corrente.
  Future<void> migrateLegacyGoal(DateTime now) async {
    final legacy = setting(kLegacyGoalKey);
    if (legacy == null) return;
    await db.transaction(() async {
      if (setting(goalKey('books', now.year)) == null && (int.tryParse(legacy) ?? 0) > 0) {
        await putSetting(goalKey('books', now.year), legacy);
      }
      await removeSetting(kLegacyGoalKey);
    });
  }

  /// Última prateleira em que um livro foi posto (atalho no próximo cadastro).
  /// A pessoa imprimiu etiquetas: vale oferecer a leitura delas.
  bool get hasShelfLabels => setting('shelf_labels') == '1';
  Future<void> setHasShelfLabels() => putSetting('shelf_labels', '1');

  int? get lastShelfId => int.tryParse(setting('last_shelf') ?? '');
  Future<void> setLastShelfId(int v) => putSetting('last_shelf', '$v');

  /// Nome de quem lê (Início, perfil, ficha da meta e retrospectiva).
  String get readerName => setting('reader_name') ?? '';
  Future<void> setReaderName(String v) =>
      v.trim().isEmpty ? removeSetting('reader_name') : putSetting('reader_name', v.trim());

  /// O nome já foi perguntado na abertura (mesmo que a pessoa não tenha dito).
  bool get nameAsked => setting('name_asked') == '1';
  Future<void> answerName(String v) => db.transaction(() async {
        await setReaderName(v);
        await putSetting('name_asked', '1');
      });

  /// Os favoritos do ano, do primeiro ao quinto. Vazio = valem as notas.
  Future<void> setFavorites(int year, List<int> ids) =>
      ids.isEmpty ? removeSetting(favoritesKey(year)) : putSetting(favoritesKey(year), ids.take(kFavorites).join(','));

  /// natural: "Nome Sobrenome" · lastFirst: "Sobrenome, Nome"
  bool get authorLastFirst => (setting('author_last_first') ?? '0') == '1';
  Future<void> setAuthorLastFirst(bool v) => putSetting('author_last_first', v ? '1' : '0');

  bool get showRemainingTime => (setting('home_remaining') ?? '1') == '1';
  Future<void> setShowRemainingTime(bool v) => putSetting('home_remaining', v ? '1' : '0');

  /// Cards ocultos no Início (ids separados por vírgula).
  Set<String> get hiddenHomeCards =>
      (setting('home_hidden') ?? '').split(',').where((e) => e.isNotEmpty).toSet();
  Future<void> setHiddenHomeCards(Set<String> v) => putSetting('home_hidden', v.join(','));

  /// As ferramentas escondidas: ligam e desligam com sete toques na versão, em Sobre.
  bool get devMode => setting('dev_mode') == '1';
  Future<void> setDevMode(bool on) => on ? putSetting('dev_mode', '1') : removeSetting('dev_mode');

  /// Os cards do Início na ordem que a pessoa escolheu.
  List<String> get homeCardOrder => homeOrder(setting('home_order'));

  /// Nulo volta à ordem de fábrica.
  Future<void> setHomeCardOrder(List<String>? v) => v == null ? removeSetting('home_order') : putSetting('home_order', v.join(','));

  /// Velocidade de leitura (páginas por hora) usada na estimativa de tempo restante.
  int get pagesPerHour => (Paces.stated(snap.settings) ?? kTypicalSpeed).round();

  /// A velocidade com que as metas viram tempo: a que o cronômetro mediu ou, sem
  /// registro bastante, a das configurações.
  int get goalSpeed => overallSpeed(snap, fallback: pagesPerHour).pagesPerHour.round();

  /// Quanto a pessoa diz levar numa página, em geral. Nulo volta à conta do app.
  Future<void> setPageSeconds(double? v) async {
    await removeSetting(kPagesPerHourKey);
    await (v == null ? removeSetting(kPageSecondsKey) : putSetting(kPageSecondsKey, v.toStringAsFixed(1)));
  }

  bool get lockEnabled => (setting('lock_enabled') ?? '0') == '1';
  bool get lockBiometric => (setting('lock_biometric') ?? '0') == '1';

  /// Segundos fora do app até a senha ser pedida de novo.
  int get lockGrace => int.tryParse(setting('lock_grace') ?? '') ?? 15;

  bool get reminderEnabled => (setting('reminder_on') ?? '0') == '1';
  int get reminderMinutes => int.tryParse(setting('reminder_min') ?? '') ?? 20 * 60;

  bool get congrats => (setting('congrats') ?? '1') == '1';
  Future<void> setCongrats(bool v) => putSetting('congrats', v ? '1' : '0');

  bool get keepScreenOnTimer => (setting('timer_keep_on') ?? '1') == '1';
  Future<void> setKeepScreenOnTimer(bool v) => putSetting('timer_keep_on', v ? '1' : '0');
}

/// Formatação conforme as preferências.
class Fmt {
  final String datePattern;
  final bool h24;
  Fmt(this.datePattern, this.h24);
  factory Fmt.of(LibraryStore s) => Fmt(s.dateFormatPattern, s.time24h);

  String date(DateTime d) => DateFormat(datePattern).format(d);
  String time(DateTime d) => DateFormat(h24 ? 'HH:mm' : 'h:mm a').format(d);
  String dateTime(DateTime d) => '${date(d)} ${time(d)}';

  /// 12.345
  static String number(int n) => NumberFormat.decimalPattern('pt_BR').format(n);

  static String duration(int seconds) {
    final h = seconds ~/ 3600, m = (seconds % 3600) ~/ 60, s = seconds % 60;
    if (h > 0) return '${h}h ${m.toString().padLeft(2, '0')}min';
    if (m > 0) return '${m}min';
    return '${s}s';
  }

  /// Tempo em palavras, sem minutos quando já passa de dez horas: "45 min",
  /// "3 h 20", "111 h".
  static String span(int seconds) {
    final m = (seconds / 60).round();
    if (m < 60) return '$m min';
    if (m >= 600) return '${(m / 60).round()} h';
    return m % 60 == 0 ? '${m ~/ 60} h' : '${m ~/ 60} h ${(m % 60).toString().padLeft(2, '0')}';
  }

  /// "cerca de 40 min", "cerca de 3 h 25 min", "cerca de 32 h".
  static String about(int seconds) => 'cerca de ${near(seconds)}';

  /// O tempo de uma estimativa, de cinco em cinco minutos.
  static String near(int seconds) {
    final m = (seconds / 60).round();
    if (m < 10) return '${m < 1 ? 1 : m} min';
    if (m >= 1200) return '${(m / 60).round()} h';
    final r = (m / 5).round() * 5, h = r ~/ 60, rest = r % 60;
    return [if (h > 0) '$h h', if (rest > 0) '$rest min'].join(' ');
  }

  /// "1 min 30 s", "45 s".
  static String perPage(double seconds) {
    final t = seconds.round(), m = t ~/ 60, s = t % 60;
    return [if (m > 0) '$m min', if (s > 0 || m == 0) '$s s'].join(' ');
  }

  static String clock(int seconds) {
    final h = seconds ~/ 3600, m = (seconds % 3600) ~/ 60, s = seconds % 60;
    String t(int v) => v.toString().padLeft(2, '0');
    return h > 0 ? '$h:${t(m)}:${t(s)}' : '${t(m)}:${t(s)}';
  }

  /// "Sobrenome, Nome" quando [lastFirst].
  static String author(String name, bool lastFirst) {
    if (!lastFirst) return name;
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.length < 2) return name;
    return '${parts.last}, ${parts.sublist(0, parts.length - 1).join(' ')}';
  }
}

extension NotificationPrefs on LibraryStore {
  bool get returnNoticeEnabled => (setting('return_notice') ?? '1') == '1';
  Future<void> setReturnNotice(bool v) => putSetting('return_notice', v ? '1' : '0');

  /// O lembrete cala nos dias em que já houve leitura.
  bool get reminderSkipsRead => (setting('reminder_skip_read') ?? '1') == '1';
  Future<void> setReminderSkipsRead(bool v) => putSetting('reminder_skip_read', v ? '1' : '0');
  Future<void> setReminder(bool on, int minutes) async {
    await putSetting('reminder_on', on ? '1' : '0');
    await putSetting('reminder_min', '$minutes');
  }
}

/// Revisão das notas.
extension ReviewPrefs on LibraryStore {
  /// Notas nunca vistas que entram na revisão a cada dia.
  int get reviewNewPerDay => int.tryParse(setting('review_new') ?? '') ?? 5;
  Future<void> setReviewNewPerDay(int v) => putSetting('review_new', '$v');

  bool get reviewLikedOnly => (setting('review_liked') ?? '0') == '1';
  Future<void> setReviewLikedOnly(bool v) => putSetting('review_liked', v ? '1' : '0');

  bool get reviewReminderEnabled => (setting('review_reminder_on') ?? '0') == '1';
  int get reviewReminderMinutes => int.tryParse(setting('review_reminder_min') ?? '') ?? 8 * 60 + 30;
  Future<void> setReviewReminder(bool on, int minutes) async {
    await putSetting('review_reminder_on', on ? '1' : '0');
    await putSetting('review_reminder_min', '$minutes');
  }

  /// Agrupar as notas por livro em vez de por data.
  bool get notesByBook => (setting('notes_by_book') ?? '0') == '1';
  Future<void> setNotesByBook(bool v) => putSetting('notes_by_book', v ? '1' : '0');
}

/// Como a pessoa deixou a lista da biblioteca.
extension LibraryViewPrefs on LibraryStore {
  /// covers | list | spines
  String get libraryView => setting('library_view') ?? 'covers';
  Future<void> setLibraryView(String v) => putSetting('library_view', v);

  /// "nome:desc" ou "nome:asc".
  String get librarySort => setting('library_sort') ?? 'added:desc';
  Future<void> setLibrarySort(String v) => putSetting('library_sort', v);
}
