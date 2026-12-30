import 'dart:convert';
import 'dart:math' as math;

import 'package:drift/drift.dart' show Value;

import '../data/app_database.dart';
import 'collections.dart';
import 'days.dart';
import 'goals.dart' show plannedIds;
import 'possession.dart';
import 'reading_events.dart';
import 'shelf_pose.dart';
import 'skoob_file.dart' show orderSkoob;
import '../core/text.dart';

/// Estado derivado de um livro (Consulta 6: derivado da leitura mais recente).
enum BookStatus { wishlist, notStarted, reading, paused, done, gaveUp }

String statusLabel(BookStatus s) => switch (s) {
      BookStatus.wishlist => 'Quero ler',
      BookStatus.notStarted => 'Por começar',
      BookStatus.reading => 'Lendo',
      BookStatus.paused => 'Pausado',
      BookStatus.done => 'Lido',
      BookStatus.gaveUp => 'Abandonado',
    };

/// Sabe-se quando esta leitura começou? Sem essa informação, `startedAt` só serve
/// para ordenar.
bool startKnown(ReadRow r) => r.startKnown && isKnownDate(r.startedAt);

/// Ainda em aberto: lendo ou em pausa.
bool isOpen(ReadRow r) => r.status == 'reading' || r.status == 'paused';

/// O início que cabe numa leitura que termina em [end]. O fim manda: se o início
/// anotado vem depois dele, no mesmo dia só a hora estava errada; em outro dia, ele
/// não pode ser verdade e a leitura fica sem início (nulo).
DateTime? startFor(DateTime start, DateTime end) => !start.isAfter(end)
    ? start
    : dayOf(start) == dayOf(end)
        ? dayOf(end)
        : null;

/// A ordem das leituras de um livro, da primeira à mais recente: 1ª leitura, 2ª
/// leitura… A que está aberta é sempre a de agora, ainda que o começo dela tenha
/// sido anotado com um dia antigo.
int compareReads(ReadRow a, ReadRow b) {
  if (isOpen(a) != isOpen(b)) return isOpen(a) ? 1 : -1;
  final c = a.startedAt.compareTo(b.startedAt);
  return c != 0 ? c : a.id.compareTo(b.id);
}

/// O que se escreveu ao terminar um livro de que só se sabe o ano: a data guardada
/// serve para ordenar, e não diz o dia.
bool yearOnlyMark(Iterable<ReadRow> reads, PageMarkRow m) => reads.any((r) => r.id == m.readId && r.yearOnly && r.finishedAt == m.at);

/// O dia em que a leitura terminou; nulo se não terminou ou se dele só se sabe o
/// ano (ou nem isso).
DateTime? finishDay(ReadRow r) => r.status == 'done' && !r.yearOnly && r.finishedAt != null ? dayOf(r.finishedAt!) : null;

/// Cópia imutável de todo o banco relevante para a interface. Bibliotecas
/// pessoais são pequenas (centenas a poucos milhares de livros), então telas
/// e estatísticas viram funções puras sobre este objeto (fáceis de testar).
class Snapshot {
  final List<BookRow> books;
  final List<ReadRow> reads;
  final List<SessionRow> sessions;
  final List<PageMarkRow> marks;
  final List<LoanRow> loans;
  final List<NoteRow> notes;

  /// O que veio do Skoob: só para ler, não entra em conta nenhuma.
  final List<SkoobRow> skoob;

  /// Todas, inclusive as desativadas (para a administração e as cópias).
  final List<TagRow> allTags;
  final List<TagCategoryRow> allCategories;
  final List<BookTagRow> bookTags;
  final List<CollectionRow> collections;
  final List<CollectionBookRow> collectionBooks;
  final List<BookcaseRow> bookcases;
  final List<ShelfRow> shelves;
  final List<LocationRow> locations;
  final Map<String, String> settings;

  Snapshot({
    List<BookRow> books = const [],
    this.reads = const [],
    this.sessions = const [],
    this.marks = const [],
    this.loans = const [],
    this.notes = const [],
    this.skoob = const [],
    List<TagRow> tags = const [],
    List<TagCategoryRow> categories = const [],
    this.bookTags = const [],
    this.collections = const [],
    this.collectionBooks = const [],
    this.bookcases = const [],
    this.shelves = const [],
    this.locations = const [],
    this.settings = const {},
  })  : // Zero páginas não é um tamanho: é não saber.
        books = [for (final b in books) (b.pageCount ?? 1) > 0 ? b : b.copyWith(pageCount: const Value(null))],
        allTags = tags,
        allCategories = categories {
    for (final b in this.books) {
      _byId[b.id] = b;
    }
    for (final r in reads) {
      (_readsByBook[r.bookId] ??= []).add(r);
    }
    for (final l in _readsByBook.values) {
      l.sort(compareReads);
    }
    for (final s in sessions) {
      (_sessionsByBook[s.bookId] ??= []).add(s);
    }
    for (final m in marks) {
      (_marksByBook[m.bookId] ??= []).add(m);
    }
    for (final l in locations) {
      _locByBook[l.bookId] = l;
      (_locByShelf[l.shelfId] ??= []).add(l);
    }
    for (final l in _locByShelf.values) {
      l.sort((a, b) => a.position.compareTo(b.position));
    }
    for (final s in shelves) {
      _shelfById[s.id] = s;
      (_shelvesByCase[s.bookcaseId] ??= []).add(s);
    }
    for (final b in bookcases) {
      _caseById[b.id] = b;
    }
    for (final c in categories) {
      _categoryById[c.id] = c;
    }
    for (final t in tags) {
      if (!tagHidden(t)) _tagById[t.id] = t;
    }
    for (final t in bookTags) {
      _uses[t.tagId] = (_uses[t.tagId] ?? 0) + 1;
      if (!_tagById.containsKey(t.tagId)) continue;
      (_tagsByBook[t.bookId] ??= {}).add(t.tagId);
      for (final id in withBroader(t.tagId)) {
        (_booksByTag[id] ??= {}).add(t.bookId);
      }
    }
    for (final c in collectionBooks) {
      (_booksByCollection[c.collectionId] ??= {}).add(c.bookId);
      (_collectionsByBook[c.bookId] ??= {}).add(c.collectionId);
    }
    for (final n in notes) {
      (_notesByBook[n.bookId] ??= []).add(n);
    }
    for (final l in loans) {
      if (l.returnedAt == null) _openLoanByBook[l.bookId] = l;
      (_loansByBook[l.bookId] ??= []).add(l);
    }
  }

  /// O resultado de [compute] para esta cópia, feito uma vez só. A cópia não muda: o
  /// que se conta sobre ela também não. [key] diz qual conta é; quem recebe não altera.
  T once<T extends Object>(Object key, T Function() compute) => (_once[key] ??= compute()) as T;
  final Map<Object, Object> _once = {};

  // Índices: as listas chamam estes métodos uma vez por livro, então nada aqui
  // pode varrer a biblioteca inteira.
  final Map<int, BookRow> _byId = {};
  final Map<int, List<ReadRow>> _readsByBook = {};
  final Map<int, List<SessionRow>> _sessionsByBook = {};
  final Map<int, List<PageMarkRow>> _marksByBook = {};
  final Map<int, LocationRow> _locByBook = {};
  final Map<int, List<LocationRow>> _locByShelf = {};
  final Map<int, ShelfRow> _shelfById = {};
  final Map<int, List<ShelfRow>> _shelvesByCase = {};
  final Map<int, BookcaseRow> _caseById = {};
  final Map<int, TagRow> _tagById = {};
  final Map<int, TagCategoryRow> _categoryById = {};
  final Map<int, int> _uses = {};
  final Map<int, Set<int>> _tagsByBook = {};
  final Map<int, Set<int>> _booksByTag = {};
  final Map<int, Set<int>> _booksByCollection = {};
  final Map<int, Set<int>> _collectionsByBook = {};
  final Map<int, List<NoteRow>> _notesByBook = {};
  final Map<int, LoanRow> _openLoanByBook = {};
  final Map<int, List<LoanRow>> _loansByBook = {};
  final Map<int, List<PageEvent>> _eventsByRead = {};
  final Map<int, List<String>> _authors = {};

  BookRow? book(int id) => _byId[id];
  List<ReadRow> readsOf(int bookId) => _readsByBook[bookId] ?? const [];
  ReadRow? latestRead(int bookId) {
    final l = _readsByBook[bookId];
    return (l == null || l.isEmpty) ? null : l.last;
  }

  List<SessionRow> sessionsOf(int bookId) => _sessionsByBook[bookId] ?? const [];
  LocationRow? locationOf(int bookId) => _locByBook[bookId];
  List<PageMarkRow> marksOf(int bookId) => _marksByBook[bookId] ?? const [];
  List<NoteRow> notesOf(int bookId) => _notesByBook[bookId] ?? const [];

  /// Empréstimo em aberto (o livro está com outra pessoa).
  LoanRow? openLoan(int bookId) => _openLoanByBook[bookId];
  /// O histórico do Skoob de um livro, do mais antigo ao mais recente.
  List<SkoobRow> skoobOf(int bookId) => _skoobByBook[bookId] ?? const [];
  late final Map<int, List<SkoobRow>> _skoobByBook = () {
    final by = <int, List<SkoobRow>>{};
    for (final r in skoob) {
      (by[r.bookId] ??= []).add(r);
    }
    return {for (final e in by.entries) e.key: orderSkoob(e.value)};
  }();

  List<LoanRow> loansOf(int bookId) => _loansByBook[bookId] ?? const [];

  /// Autores já decodificados (a coluna é uma lista JSON).
  List<String> authorsOf(BookRow b) =>
      _authors[b.id] ??= List.unmodifiable((jsonDecode(b.authors) as List).cast<String>());

  /// Autor → países dos livros dele que já o dizem.
  late final Map<String, Set<String>> authorCountry = () {
    final m = <String, Set<String>>{};
    for (final b in books) {
      if (b.originCountry case final c?) {
        for (final a in authorsOf(b)) {
          (m[a] ??= {}).add(c);
        }
      }
    }
    return m;
  }();

  List<String> translatorsOf(BookRow b) => (jsonDecode(b.translators) as List).cast<String>();

  /// Avanços de páginas de uma leitura (calculados uma vez por cópia).
  List<PageEvent> eventsOf(ReadRow r) => _eventsByRead[r.id] ??= switch (book(r.bookId)) {
        null => const [],
        final b => computeReadEvents(b, r, sessionsOf(r.bookId), marksOf(r.bookId)),
      };

  /// Todos os avanços de todas as leituras.
  late final List<PageEvent> allEvents = [for (final r in reads) ...eventsOf(r)];

  BookStatus statusOf(BookRow b) {
    final r = latestRead(b.id);
    if (r == null) return wants(b) ? BookStatus.wishlist : BookStatus.notStarted;
    return switch (r.status) {
      'reading' => BookStatus.reading,
      'paused' => BookStatus.paused,
      'done' => BookStatus.done,
      'gaveUp' => BookStatus.gaveUp,
      _ => BookStatus.notStarted,
    };
  }

  /// Marcado para ler: em "Quero ler" ou escolhido para a meta de algum ano.
  bool wants(BookRow b) => b.wishlist || planned.contains(b.id);

  /// Os livros escolhidos para as metas, de qualquer ano.
  late final Set<int> planned = plannedIds(settings);

  /// A situação por extenso. "Por começar" só vale para o que se tem.
  String situationOf(BookRow b) {
    final st = statusOf(b);
    return st == BookStatus.notStarted && !atHand(b) ? 'Sem marca' : statusLabel(st);
  }

  /// Lido até o fim alguma vez, também se agora está sendo relido.
  bool wasRead(BookRow b) => readsOf(b.id).any((r) => r.status == 'done');

  /// Só desejado: está em "Quero ler" e não se tem, nem emprestado. O escolhido
  /// para uma meta sem essa marca continua na biblioteca.
  bool onlyWished(BookRow b) => b.wishlist && !atHand(b) && latestRead(b.id) == null;

  /// Por começar, e dá para começar hoje. "Quero ler" não tira o livro da fila.
  bool isWaiting(BookRow b) => const {BookStatus.notStarted, BookStatus.wishlist}.contains(statusOf(b)) && atHand(b);

  /// A fila do que se tem para ler; primeiro o que a pessoa disse que quer ler.
  late final List<BookRow> waiting = [
    for (final wanted in [true, false])
      for (final b in books)
        if (isWaiting(b) && wants(b) == wanted) b,
  ];

  /// A biblioteca: tudo, menos o que é só desejo.
  late final List<BookRow> library = [for (final b in books) if (!onlyWished(b)) b];

  List<BookRow> withStatus(BookStatus s) =>
      books.where((b) => statusOf(b) == s).toList();

  /// Até onde se leu, em %, se foi assim que a pessoa registrou da última vez
  /// (Kindle). Nulo = em páginas.
  int? percentOf(BookRow b) {
    final r = latestRead(b.id);
    if (r == null || r.status == 'done') return null;
    DateTime? at;
    int? percent;
    void see(DateTime when, int? value) {
      if (at != null && when.isBefore(at!)) return;
      at = when;
      percent = value;
    }

    for (final x in sessionsOf(b.id)) {
      if (x.readId == r.id && (x.endPage > 0 || x.percent != null)) see(x.startedAt.add(Duration(seconds: x.seconds)), x.percent);
    }
    for (final m in marksOf(b.id)) {
      if (m.readId == r.id) see(m.at, m.percent);
    }
    return percent;
  }

  int currentPage(BookRow b) => switch ((percentOf(b), b.pageCount)) {
        (final p?, final total?) => pageAt(p, total),
        // O número de páginas pode ter sido corrigido para menos depois.
        (_, final total?) => math.min(latestRead(b.id)?.currentPage ?? 0, total),
        _ => latestRead(b.id)?.currentPage ?? 0,
      };

  /// Sabe-se que parte do livro já foi lida?
  bool knowsProgress(BookRow b) => (b.pageCount ?? 0) > 0 || percentOf(b) != null;

  double progress(BookRow b) {
    if (percentOf(b) case final p?) return (p / 100).clamp(0.0, 1.0);
    final total = b.pageCount;
    if (total == null || total <= 0) return 0;
    return (currentPage(b) / total).clamp(0.0, 1.0);
  }

  /// "Página 85 de 288" ou "Em 42%": do jeito que a pessoa registrou.
  String placeOf(BookRow b) => switch ((percentOf(b), b.pageCount)) {
        (final p?, _) => 'Em $p%',
        (_, final total?) => 'Página ${currentPage(b)} de $total',
        _ => 'Página ${currentPage(b)}',
      };

  /// Nomes de tudo o que foi marcado no livro: tags livres e classificações.
  List<String> tagNamesOf(int bookId) =>
      [for (final id in _tagsByBook[bookId] ?? const <int>{}) ?_tagById[id]?.name]..sort((a, b) => fold(a).compareTo(fold(b)));

  // ── tags e classificações ───────────────────────────────────────────────
  /// As em uso no app (sem as desativadas).
  late final List<TagRow> tags = [for (final t in allTags) if (_tagById.containsKey(t.id)) t];

  /// Tags livres: sem categoria, criadas como a pessoa quis.
  late final List<TagRow> freeTags = [for (final t in tags) if (rootOf(t) == null) t];

  /// Classificações, na ordem das dimensões e, em cada uma, na do vocabulário.
  late final List<TagRow> classes = [for (final t in tags) if (rootOf(t) != null) t]..sort(_classOrder);

  /// As dimensões à mostra, em ordem.
  late final List<TagCategoryRow> dimensions = [for (final c in allCategories) if (c.parentId == null && !c.hidden) c]..sort(_catOrder);

  /// Os grupos à mostra de uma dimensão.
  List<TagCategoryRow> groupsOf(int dimensionId) =>
      [for (final c in allCategories) if (c.parentId == dimensionId && !c.hidden) c]..sort(_catOrder);

  static int _catOrder(TagCategoryRow a, TagCategoryRow b) => a.sortOrder != b.sortOrder ? a.sortOrder.compareTo(b.sortOrder) : a.id.compareTo(b.id);

  int _classOrder(TagRow a, TagRow b) {
    final x = rootOf(a)!, y = rootOf(b)!;
    if (x.id != y.id) return _catOrder(x, y);
    final g = _categoryById[a.categoryId]!, h = _categoryById[b.categoryId]!;
    if (g.id != h.id) return g.id == x.id ? -1 : h.id == x.id ? 1 : _catOrder(g, h);
    return a.sortOrder != b.sortOrder ? a.sortOrder.compareTo(b.sortOrder) : a.id.compareTo(b.id);
  }

  TagRow? tag(int id) => _tagById[id];
  TagCategoryRow? category(int? id) => _categoryById[id];

  /// A dimensão de uma classificação; nulo se é tag livre.
  TagCategoryRow? rootOf(TagRow t) {
    final c = _categoryById[t.categoryId];
    return c?.parentId == null ? c : _categoryById[c!.parentId] ?? c;
  }

  /// Desativada, ela ou a categoria em que está.
  bool tagHidden(TagRow t) => t.hidden || (_categoryById[t.categoryId]?.hidden ?? false) || (rootOf(t)?.hidden ?? false);

  /// A classificação e as mais amplas de que ela faz parte.
  Iterable<int> withBroader(int id) {
    final out = <int>{};
    for (int? at = id; at != null && _tagById.containsKey(at) && out.add(at);) {
      at = _tagById[at]!.broaderId;
    }
    return out;
  }

  /// O que foi marcado no livro, na ordem das dimensões.
  List<TagRow> classesOf(int bookId) => _classesByBook[bookId] ??= List.unmodifiable(
      [for (final id in _tagsByBook[bookId] ?? const <int>{}) ?_tagById[id]].where((t) => rootOf(t) != null).toList()..sort(_classOrder));
  final Map<int, List<TagRow>> _classesByBook = {};

  /// O mesmo, com as mais amplas: é o que vale nas contas.
  Set<int> allClassesOf(int bookId) => _allClassesByBook[bookId] ??= Set.unmodifiable({for (final t in classesOf(bookId)) ...withBroader(t.id)});
  final Map<int, Set<int>> _allClassesByBook = {};

  List<TagRow> freeTagsOf(int bookId) =>
      [for (final id in _tagsByBook[bookId] ?? const <int>{}) ?_tagById[id]].where((t) => rootOf(t) == null).toList()
        ..sort((a, b) => fold(a.name).compareTo(fold(b.name)));

  Set<int> collectionIdsOf(int bookId) => _collectionsByBook[bookId] ?? const {};

  /// Na mesma ordem de [books] (mais recentes primeiro).
  List<BookRow> _inOrder(Set<int>? ids) =>
      ids == null || ids.isEmpty ? const [] : [for (final b in books) if (ids.contains(b.id)) b];

  /// Os livros de uma coleção: num ranking, do primeiro ao último lugar; nas
  /// outras, como em [books].
  List<BookRow> booksInCollection(int collectionId) =>
      (collection(collectionId)?.ranked ?? false) ? rankedBooks(collectionId) : _inOrder(_booksByCollection[collectionId]);

  CollectionRow? collection(int id) => collections.where((c) => c.id == id).firstOrNull;

  /// Na ordem guardada, também se a coleção não está como ranking agora.
  List<BookRow> rankedBooks(int collectionId) => [for (final id in _ranking[collectionId] ?? const <int>[]) ?_byId[id]];

  late final Map<int, List<int>> _ranking = () {
    final rows = [...collectionBooks]
      ..sort((a, b) => a.position != b.position ? a.position.compareTo(b.position) : a.bookId.compareTo(b.bookId));
    final out = <int, List<int>>{};
    for (final r in rows) {
      (out[r.collectionId] ??= []).add(r.bookId);
    }
    return out;
  }();

  /// O lugar do livro (1 = o primeiro) numa coleção mostrada como ranking.
  int? rankIn(int collectionId, int bookId) {
    if (!(collection(collectionId)?.ranked ?? false)) return null;
    final i = _ranking[collectionId]?.indexOf(bookId) ?? -1;
    return i < 0 ? null : i + 1;
  }

  /// A coleção que o coração enche; nula enquanto não há favorito nenhum.
  late final CollectionRow? favorites = collections.where((c) => c.kind == kFavoritesKind).firstOrNull;
  bool isFavorite(int bookId) => favorites != null && collectionIdsOf(bookId).contains(favorites!.id);

  /// Com esta tag ou, numa classificação, com alguma que faça parte dela.
  List<BookRow> booksWithTag(int tagId) => _inOrder(_booksByTag[tagId]);

  /// Em quantos livros foi marcada, também se está desativada.
  int bookTagCount(int tagId) => _uses[tagId] ?? 0;
  Set<int> bookIdsWithTag(int tagId) => _booksByTag[tagId] ?? const {};

  /// Os marcados com ela mesma, sem as que fazem parte dela.
  Iterable<int> bookIdsMarked(int tagId) => bookIdsWithTag(tagId).where((id) => _tagsByBook[id]?.contains(tagId) ?? false);
  Set<int> bookIdsIn(int collectionId) => _booksByCollection[collectionId] ?? const {};

  ShelfRow? shelf(int id) => _shelfById[id];
  BookcaseRow? bookcase(int id) => _caseById[id];
  List<ShelfRow> shelvesOf(int bookcaseId) => _shelvesByCase[bookcaseId] ?? const [];

  /// Posições ocupadas de uma prateleira, em ordem.
  List<LocationRow> locationsOn(int shelfId) => _locByShelf[shelfId] ?? const [];
  List<BookRow> booksOnShelf(int shelfId) => [for (final l in locationsOn(shelfId)) ?_byId[l.bookId]];

  /// Identificador físico (ex.: `LF-B2-07`) ou null se o livro não tem lugar.
  /// Código da prateleira: "SA-A1".
  String shelfCode(ShelfRow sh) => '${bookcase(sh.bookcaseId)?.code ?? '?'}-${sh.label}';

  String? locationCode(int bookId) {
    final l = locationOf(bookId);
    if (l == null) return null;
    final sh = shelf(l.shelfId);
    final bc = sh == null ? null : bookcase(sh.bookcaseId);
    if (sh == null || bc == null) return null;
    return '${bc.code}-${sh.label}-${spotName(bookId)}';
  }

  /// O lugar na prateleira, por extenso no código: "07" ou, com livros deitados nela,
  /// "V07", "H02" e "HV01".
  String? spotName(int bookId) => _spots[bookId];
  late final Map<int, String> _spots = () {
    final m = <int, String>{};
    for (final l in _locByShelf.values) {
      if (hasLying(l.first.shelfId)) {
        for (final (i, name) in spotNames([for (final x in l) Pose.of(x.pose)]).indexed) {
          m[l[i].bookId] = name;
        }
      } else {
        for (final x in l) {
          m[x.bookId] = x.position.toString().padLeft(2, '0');
        }
      }
    }
    return m;
  }();

  /// Há livro deitado nesta prateleira?
  bool hasLying(int shelfId) => locationsOn(shelfId).any((l) => Pose.of(l.pose) != Pose.v);

  /// Séries: nome → livros ordenados pelo índice.
  late final Map<String, List<BookRow>> series = () {
    final m = <String, List<BookRow>>{};
    for (final b in books) {
      final n = b.seriesName?.trim();
      if (n != null && n.isNotEmpty) (m[n] ??= []).add(b);
    }
    for (final l in m.values) {
      l.sort((a, b) => (a.seriesIndex ?? 1e9).compareTo(b.seriesIndex ?? 1e9));
    }
    return m;
  }();
}

String formatLocationCode(String bookcaseCode, String shelfLabel, int position) =>
    '$bookcaseCode-$shelfLabel-${position.toString().padLeft(2, '0')}';

/// Entre [books] em leitura, o que teve o registro mais recente (sessão, página
/// marcada ou começo).
BookRow lastRead(Snapshot s, List<BookRow> books) {
  DateTime at(BookRow b) {
    var d = s.latestRead(b.id)?.startedAt ?? DateTime(1900);
    for (final x in s.sessionsOf(b.id)) {
      if (x.startedAt.isAfter(d)) d = x.startedAt;
    }
    for (final m in s.marksOf(b.id)) {
      if (m.readId != null && m.at.isAfter(d)) d = m.at;
    }
    return d;
  }

  return books.reduce((a, b) => at(b).isAfter(at(a)) ? b : a);
}

/// [books] do lido mais recentemente ao que está parado há mais tempo.
List<BookRow> byLastRead(Snapshot s, List<BookRow> books) {
  final rest = [...books], out = <BookRow>[];
  while (rest.isNotEmpty) {
    final b = lastRead(s, rest);
    out.add(b);
    rest.remove(b);
  }
  return out;
}

/// O livro com a nota [rating], sem mudar mais nada.
BookRow ratedAs(BookRow b, double? rating) => b.rating == rating ? b : b.copyWith(rating: Value(rating));

/// A nota que o livro teve no ano [year]: a da última leitura terminada nele.
double? ratingIn(Snapshot s, int bookId, int year) =>
    s.readsOf(bookId).where((r) => r.rating != null && r.status == 'done' && r.finishedAt?.year == year).lastOrNull?.rating;
