import 'dart:convert';

import 'package:book_lookup/book_lookup.dart';
import 'package:drift/drift.dart';
import 'package:isbn_core/isbn_core.dart';

import 'app_database.dart';

/// Dados que o usuário confirma no card (já editados ou não).
final class BookDraft {
  final String? isbn13;
  final String title;
  final String? subtitle;
  final List<String> authors;
  final String? publisher;
  final int? publishedYear;
  final int? pageCount;
  final String? languageCode;
  final String? description;
  final MetadataStatus status;
  final Set<String> userEditedFields;

  const BookDraft({
    required this.isbn13,
    required this.title,
    this.subtitle,
    this.authors = const [],
    this.publisher,
    this.publishedYear,
    this.pageCount,
    this.languageCode,
    this.description,
    required this.status,
    this.userEditedFields = const {},
  });
}

class BookRepository {
  final AppDatabase db;
  final Duration cacheTtl;
  BookRepository(this.db, {this.cacheTtl = const Duration(days: 30)});

  // ── livros ────────────────────────────────────────────────────────────
  Future<BookRow?> findByIsbn(Isbn13 isbn) => (db.select(db.books)
        ..where((b) => b.isbn13.equals(isbn.value)))
      .getSingleOrNull();

  Future<BookRow?> byId(int id) =>
      (db.select(db.books)..where((b) => b.id.equals(id))).getSingleOrNull();

  Stream<List<BookRow>> watchAll() => (db.select(db.books)
        ..orderBy([(b) => OrderingTerm.desc(b.createdAt)]))
      .watch();

  Future<int> insert(BookDraft d, {DateTime? now}) {
    final t = now ?? DateTime.now();
    return db.into(db.books).insert(BooksCompanion.insert(
          isbn13: Value(d.isbn13),
          title: d.title,
          subtitle: Value(d.subtitle),
          authors: Value(jsonEncode(d.authors)),
          publisher: Value(d.publisher),
          publishedYear: Value(d.publishedYear),
          pageCount: Value(d.pageCount),
          languageCode: Value(d.languageCode),
          description: Value(d.description),
          metadataStatus: d.status.name,
          userEditedFields: Value(jsonEncode(d.userEditedFields.toList()..sort())),
          createdAt: t,
          updatedAt: t,
        ));
  }

  Future<void> setCover(int id, String relativePath) =>
      (db.update(db.books)..where((b) => b.id.equals(id))).write(
        BooksCompanion(
          coverFile: Value(relativePath),
          coverColor: const Value(null),
          updatedAt: Value(DateTime.now()),
        ),
      );

  Future<List<BookRow>> allBooks() => db.select(db.books).get();

  /// Campo de "editado pelo usuário" para a capa: escolhida/tirada à mão, as
  /// buscas automáticas (pendentes, "buscar capas que faltam") não mexem.
  static const coverField = 'coverUrl';

  static bool coverEditedByUser(BookRow b) => decodeList(b.userEditedFields).contains(coverField);

  Future<void> markCoverEdited(int id) async {
    final row = await byId(id);
    if (row == null) return;
    final e = decodeList(row.userEditedFields).toSet()..add(coverField);
    await (db.update(db.books)..where((b) => b.id.equals(id)))
        .write(BooksCompanion(userEditedFields: Value(jsonEncode(e.toList()..sort()))));
  }

  static List<String> decodeList(String json) =>
      (jsonDecode(json) as List).cast<String>();

  /// Preenchimento tardio: só altera campos que o usuário NUNCA editou e que
  /// estão vazios (ou ainda são o marcador de "pendente").
  Future<void> applyLateMetadata(BookRow row, BookMetadata m) async {
    final edited = decodeList(row.userEditedFields).toSet();
    final isPlaceholderTitle = row.metadataStatus == MetadataStatus.pending.name;
    bool free(String f) => !edited.contains(f);

    final authorsNow = decodeList(row.authors);
    await (db.update(db.books)..where((b) => b.id.equals(row.id))).write(
      BooksCompanion(
        title: (free('title') && isPlaceholderTitle && m.hasTitle)
            ? Value(m.title!)
            : const Value.absent(),
        subtitle: free('subtitle') && row.subtitle == null && m.subtitle != null
            ? Value(m.subtitle)
            : const Value.absent(),
        authors: free('authors') && authorsNow.isEmpty && m.authors.isNotEmpty
            ? Value(jsonEncode(m.authors))
            : const Value.absent(),
        publisher: free('publisher') && row.publisher == null && m.publisher != null
            ? Value(m.publisher)
            : const Value.absent(),
        publishedYear:
            free('publishedYear') && row.publishedYear == null && m.publishedYear != null
                ? Value(m.publishedYear)
                : const Value.absent(),
        pageCount: free('pageCount') && row.pageCount == null && m.pageCount != null
            ? Value(m.pageCount)
            : const Value.absent(),
        languageCode:
            free('languageCode') && row.languageCode == null && m.languageCode != null
                ? Value(m.languageCode)
                : const Value.absent(),
        description: free('description') && row.description == null && m.description != null
            ? Value(m.description)
            : const Value.absent(),
        metadataStatus: Value(
            (m.isComplete ? MetadataStatus.complete : MetadataStatus.partial).name),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  // ── cache (payload bruto por provedor) ────────────────────────────────
  Future<void> putCache(Isbn13 isbn, String providerId, String payload) =>
      db.into(db.metadataCache).insertOnConflictUpdate(
            MetadataCacheCompanion.insert(
              isbn13: isbn.value,
              providerId: providerId,
              payload: payload,
              fetchedAt: DateTime.now(),
            ),
          );

  /// Payloads ainda válidos (dentro do TTL), por provedor.
  Future<Map<String, String>> freshCache(Isbn13 isbn, {DateTime? now}) async {
    final limit = (now ?? DateTime.now()).subtract(cacheTtl);
    final rows = await (db.select(db.metadataCache)
          ..where((c) =>
              c.isbn13.equals(isbn.value) & c.fetchedAt.isBiggerThanValue(limit)))
        .get();
    return {for (final r in rows) r.providerId: r.payload};
  }

  // ── pendentes (sem rede) ──────────────────────────────────────────────
  Future<void> addPending(Isbn13 isbn, {DateTime? now}) =>
      db.into(db.pendingLookups).insertOnConflictUpdate(
            PendingLookupsCompanion.insert(
              isbn13: isbn.value,
              nextTryAt: now ?? DateTime.now(),
            ),
          );

  Future<void> removePending(String isbn13) =>
      (db.delete(db.pendingLookups)..where((p) => p.isbn13.equals(isbn13))).go();

  Future<void> bumpPending(String isbn13, String error, {DateTime? now}) async {
    final row = await (db.select(db.pendingLookups)
          ..where((p) => p.isbn13.equals(isbn13)))
        .getSingleOrNull();
    final attempts = (row?.attempts ?? 0) + 1;
    final backoff = Duration(minutes: (attempts * attempts * 5).clamp(5, 24 * 60));
    await (db.update(db.pendingLookups)..where((p) => p.isbn13.equals(isbn13))).write(
      PendingLookupsCompanion(
        attempts: Value(attempts),
        lastError: Value(error),
        nextTryAt: Value((now ?? DateTime.now()).add(backoff)),
      ),
    );
  }

  Future<List<PendingRow>> duePending({DateTime? now, bool force = false}) {
    final t = now ?? DateTime.now();
    final q = db.select(db.pendingLookups);
    if (!force) q.where((p) => p.nextTryAt.isSmallerOrEqualValue(t));
    return q.get();
  }

  Stream<int> watchPendingCount() => (db.selectOnly(db.pendingLookups)
        ..addColumns([db.pendingLookups.isbn13.count()]))
      .watchSingle()
      .map((r) => r.read(db.pendingLookups.isbn13.count()) ?? 0);
}
