import '../data/app_database.dart';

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

/// Cópia imutável de todo o banco relevante para a interface. Bibliotecas
/// pessoais são pequenas (centenas a poucos milhares de livros), então telas
/// e estatísticas viram funções puras sobre este objeto (fáceis de testar).
class Snapshot {
  final List<BookRow> books;
  final List<ReadRow> reads;
  final List<SessionRow> sessions;
  final List<PageMarkRow> marks;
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
      _readsByBook.putIfAbsent(r.bookId, () => []).add(r);
    }
    for (final l in _readsByBook.values) {
      l.sort((a, b) => a.startedAt.compareTo(b.startedAt));
    }
    for (final s in sessions) {
      _sessionsByBook.putIfAbsent(s.bookId, () => []).add(s);
    }
    for (final l in locations) {
      _locByBook[l.bookId] = l;
    }
    for (final m in marks) {
      _marksByBook.putIfAbsent(m.bookId, () => []).add(m);
    }
  }

  final Map<int, BookRow> _byId = {};
  final Map<int, List<ReadRow>> _readsByBook = {};
  final Map<int, List<SessionRow>> _sessionsByBook = {};
  final Map<int, LocationRow> _locByBook = {};
  final Map<int, List<PageMarkRow>> _marksByBook = {};

  BookRow? book(int id) => _byId[id];
  List<ReadRow> readsOf(int bookId) => _readsByBook[bookId] ?? const [];
  ReadRow? latestRead(int bookId) {
    final l = _readsByBook[bookId];
    return (l == null || l.isEmpty) ? null : l.last;
  }

  List<SessionRow> sessionsOf(int bookId) => _sessionsByBook[bookId] ?? const [];
  LocationRow? locationOf(int bookId) => _locByBook[bookId];
  List<PageMarkRow> marksOf(int bookId) => _marksByBook[bookId] ?? const [];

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

  int currentPage(BookRow b) => latestRead(b.id)?.currentPage ?? 0;

  double progress(BookRow b) {
    final total = b.pageCount;
    if (total == null || total <= 0) return 0;
    return (currentPage(b) / total).clamp(0.0, 1.0);
  }

  List<String> tagNamesOf(int bookId) {
    final ids = bookTags.where((t) => t.bookId == bookId).map((t) => t.tagId).toSet();
    return tags.where((t) => ids.contains(t.id)).map((t) => t.name).toList()..sort();
  }

  List<BookRow> booksInCollection(int collectionId) {
    final ids = collectionBooks
        .where((c) => c.collectionId == collectionId)
        .map((c) => c.bookId)
        .toSet();
    return books.where((b) => ids.contains(b.id)).toList();
  }

  List<BookRow> booksWithTag(int tagId) {
    final ids = bookTags.where((c) => c.tagId == tagId).map((c) => c.bookId).toSet();
    return books.where((b) => ids.contains(b.id)).toList();
  }

  ShelfRow? shelf(int id) {
    for (final s in shelves) {
      if (s.id == id) return s;
    }
    return null;
  }

  BookcaseRow? bookcase(int id) {
    for (final s in bookcases) {
      if (s.id == id) return s;
    }
    return null;
  }

  /// Identificador físico (ex.: `LF-B2-07`) ou null se o livro não tem lugar.
  String? locationCode(int bookId) {
    final l = locationOf(bookId);
    if (l == null) return null;
    final sh = shelf(l.shelfId);
    final bc = sh == null ? null : bookcase(sh.bookcaseId);
    if (sh == null || bc == null) return null;
    return formatLocationCode(bc.code, sh.label, l.position);
  }

  /// Séries: nome → livros ordenados pelo índice.
  Map<String, List<BookRow>> get series {
    final m = <String, List<BookRow>>{};
    for (final b in books) {
      final n = b.seriesName?.trim();
      if (n != null && n.isNotEmpty) m.putIfAbsent(n, () => []).add(b);
    }
    for (final l in m.values) {
      l.sort((a, b) => (a.seriesIndex ?? 1e9).compareTo(b.seriesIndex ?? 1e9));
    }
    return m;
  }
}

String formatLocationCode(String bookcaseCode, String shelfLabel, int position) =>
    '$bookcaseCode-$shelfLabel-${position.toString().padLeft(2, '0')}';
