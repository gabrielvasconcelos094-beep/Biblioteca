import 'dart:convert';

import '../data/app_database.dart';
import 'days.dart';
import 'reading_events.dart';

/// Estado derivado de um livro (Consulta 6: derivado da leitura mais recente).
enum BookStatus { wishlist, notStarted, reading, paused, done, gaveUp }

String statusLabel(BookStatus s) => switch (s) {
      BookStatus.wishlist => 'Quero ler',
      BookStatus.notStarted => 'Não iniciado',
      BookStatus.reading => 'Lendo',
      BookStatus.paused => 'Pausado',
      BookStatus.done => 'Lido',
      BookStatus.gaveUp => 'Abandonado',
    };

/// Sabe-se quando esta leitura começou? Sem essa informação, `startedAt` guarda a
/// própria data do fim (é por ele que as leituras se ordenam) ou [kUnknownDate].
bool startKnown(ReadRow r) => isKnownDate(r.startedAt) && r.startedAt != r.finishedAt;

/// O início a guardar numa leitura que termina em [end]. O fim manda: se o início
/// anotado vem depois dele, no mesmo dia só a hora estava errada; em outro dia, o
/// início deixa de ser conhecido.
DateTime startFor(DateTime start, DateTime end) => !start.isAfter(end)
    ? start
    : dayOf(start) == dayOf(end)
        ? dayOf(end)
        : end;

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
  final List<TagRow> tags;
  final List<BookTagRow> bookTags;
  final List<CollectionRow> collections;
  final List<CollectionBookRow> collectionBooks;
  final List<BookcaseRow> bookcases;
  final List<ShelfRow> shelves;
  final List<LocationRow> locations;
  final Map<String, String> settings;

  Snapshot({
    this.books = const [],
    this.reads = const [],
    this.sessions = const [],
    this.marks = const [],
    this.loans = const [],
    this.notes = const [],
    this.tags = const [],
    this.bookTags = const [],
    this.collections = const [],
    this.collectionBooks = const [],
    this.bookcases = const [],
    this.shelves = const [],
    this.locations = const [],
    this.settings = const {},
  }) {
    for (final b in books) {
      _byId[b.id] = b;
    }
    for (final r in reads) {
      (_readsByBook[r.bookId] ??= []).add(r);
    }
    for (final l in _readsByBook.values) {
      // empate no início (duas leituras abertas no mesmo instante): vale a ordem de criação
      l.sort((a, b) {
        final c = a.startedAt.compareTo(b.startedAt);
        return c != 0 ? c : a.id.compareTo(b.id);
      });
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
    for (final t in tags) {
      _tagById[t.id] = t;
    }
    for (final t in bookTags) {
      (_tagsByBook[t.bookId] ??= {}).add(t.tagId);
      (_booksByTag[t.tagId] ??= {}).add(t.bookId);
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
    if (r == null) return b.wishlist ? BookStatus.wishlist : BookStatus.notStarted;
    return switch (r.status) {
      'reading' => BookStatus.reading,
      'paused' => BookStatus.paused,
      'done' => BookStatus.done,
      'gaveUp' => BookStatus.gaveUp,
      _ => BookStatus.notStarted,
    };
  }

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

  List<String> tagNamesOf(int bookId) =>
      [for (final id in _tagsByBook[bookId] ?? const <int>{}) ?_tagById[id]?.name]..sort();

  Set<int> collectionIdsOf(int bookId) => _collectionsByBook[bookId] ?? const {};

  /// Na mesma ordem de [books] (mais recentes primeiro).
  List<BookRow> _inOrder(Set<int>? ids) =>
      ids == null || ids.isEmpty ? const [] : [for (final b in books) if (ids.contains(b.id)) b];

  List<BookRow> booksInCollection(int collectionId) => _inOrder(_booksByCollection[collectionId]);
  List<BookRow> booksWithTag(int tagId) => _inOrder(_booksByTag[tagId]);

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
    return formatLocationCode(bc.code, sh.label, l.position);
  }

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
