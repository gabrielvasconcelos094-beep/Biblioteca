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
  final String? originalLanguage;
  final List<String> translators;

  /// print | ebook | audio
  final String? format;
  final String? seriesName;
  final double? seriesIndex;

  /// "Bilíngue", "2ª edição".
  final String? edition;

  /// Sobre a obra, só preenchidos à mão.
  final String? originCountry;
  final int? originalYear;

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
    this.originalLanguage,
    this.translators = const [],
    this.format,
    this.seriesName,
    this.seriesIndex,
    this.edition,
    this.originCountry,
    this.originalYear,
  });

  /// O que uma busca trouxe, com o ISBN do exemplar que a pessoa tem na mão.
  factory BookDraft.fromResult(BookSearchResult r, {String? isbn13, String? languageCode, String? originCountry, int? originalYear}) => BookDraft(
        isbn13: isbn13,
        title: r.title,
        subtitle: r.subtitle,
        authors: r.authors,
        publisher: r.publisher,
        publishedYear: r.year,
        pageCount: r.pageCount,
        languageCode: r.languageCode ?? languageCode,
        description: r.description,
        status: r.extra?.isComplete ?? false ? MetadataStatus.complete : MetadataStatus.partial,
        originalLanguage: r.extra?.originalLanguage ?? r.club?.originalLanguage,
        translators: r.extra?.translators ?? r.club?.translators ?? const [],
        format: r.extra?.format,
        seriesName: r.extra?.seriesName,
        seriesIndex: r.extra?.seriesIndex,
        edition: r.extra?.edition ?? r.club?.edition,
        originCountry: originCountry,
        originalYear: originalYear,
        userEditedFields: {if (originCountry != null) 'originCountry', if (originalYear != null) 'originalYear'},
      );

  /// O que as fontes trouxeram pelo ISBN.
  factory BookDraft.fromMetadata(BookMetadata m) => BookDraft(
        isbn13: m.isbn13.value,
        title: m.title ?? '',
        subtitle: m.subtitle,
        authors: m.authors,
        publisher: m.publisher,
        publishedYear: m.publishedYear,
        pageCount: m.pageCount,
        languageCode: m.languageCode,
        description: m.description,
        status: m.isComplete ? MetadataStatus.complete : MetadataStatus.partial,
        originalLanguage: m.originalLanguage,
        translators: m.translators,
        format: m.format,
        seriesName: m.seriesName,
        seriesIndex: m.seriesIndex,
        edition: m.edition,
      );
}

class BookRepository {
  final AppDatabase db;
  final Duration cacheTtl;
  BookRepository(this.db, {this.cacheTtl = const Duration(days: 30)});

  // ── livros ────────────────────────────────────────────────────────────
  /// O livro com este ISBN; havendo mais de um exemplar, o primeiro que entrou.
  Future<BookRow?> findByIsbn(Isbn13 isbn) async => (await allByIsbn(isbn)).firstOrNull;

  /// Todos os exemplares com este ISBN, na ordem em que entraram.
  Future<List<BookRow>> allByIsbn(Isbn13 isbn) => (db.select(db.books)
        ..where((b) => b.isbn13.equals(isbn.value))
        ..orderBy([(b) => OrderingTerm(expression: b.id)]))
      .get();

  Future<BookRow?> byId(int id) =>
      (db.select(db.books)..where((b) => b.id.equals(id))).getSingleOrNull();

  /// Gêneros, temas e o resto da classificação dizem respeito à obra: outro exemplar
  /// nasce com os do primeiro. As tags livres ficam só nele.
  Future<void> copyClasses(int from, int to) => db.customInsert(
        'INSERT OR IGNORE INTO book_tags (book_id, tag_id) SELECT ?, bt.tag_id FROM book_tags bt '
        'JOIN tags t ON t.id = bt.tag_id WHERE bt.book_id = ? AND t.category_id IS NOT NULL',
        variables: [Variable.withInt(to), Variable.withInt(from)],
        updates: {db.bookTags},
      );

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
          originalLanguage: Value(d.originalLanguage),
          translators: Value(jsonEncode(d.translators)),
          format: Value(d.format),
          seriesName: Value(d.seriesName),
          seriesIndex: Value(d.seriesName == null ? null : d.seriesIndex),
          edition: Value(d.edition),
          originCountry: Value(d.originCountry),
          originalYear: Value(d.originalYear),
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

  Future<void> markCoverEdited(int id) => markEdited(id, {coverField});

  /// Estes campos a pessoa escreveu: as buscas automáticas não mexem neles.
  Future<void> markEdited(int id, Set<String> fields) async {
    final row = await byId(id);
    if (row == null) return;
    final e = decodeList(row.userEditedFields).toSet()..addAll(fields);
    await (db.update(db.books)..where((b) => b.id.equals(id)))
        .write(BooksCompanion(userEditedFields: Value(jsonEncode(e.toList()..sort()))));
  }

  static List<String> decodeList(String json) =>
      (jsonDecode(json) as List).cast<String>();

  /// Campos vazios que [m] saberia preencher (sem contar os que o usuário
  /// editou de propósito, mesmo que tenha deixado em branco).
  static Set<String> fillable(BookRow row, BookMetadata m) {
    final edited = decodeList(row.userEditedFields).toSet();
    return {
      if (row.metadataStatus == MetadataStatus.pending.name && m.hasTitle) 'title',
      if (row.subtitle == null && m.subtitle != null && !repeatsTitle(row.metadataStatus == MetadataStatus.pending.name ? m.title : row.title, m.subtitle)) 'subtitle',
      if (decodeList(row.authors).isEmpty && m.authors.isNotEmpty) 'authors',
      if (row.publisher == null && m.publisher != null) 'publisher',
      if (row.publishedYear == null && m.publishedYear != null) 'publishedYear',
      if (row.pageCount == null && m.pageCount != null) 'pageCount',
      if (row.languageCode == null && m.languageCode != null) 'languageCode',
      if (row.description == null && m.description != null) 'description',
      if (row.originalLanguage == null && m.originalLanguage != null) 'originalLanguage',
      if (decodeList(row.translators).isEmpty && m.translators.isNotEmpty) 'translators',
      if (row.format == null && m.format != null) 'format',
      if (row.seriesName == null && m.seriesName != null) 'seriesName',
      if (row.edition == null && m.edition != null) 'edition',
    }.difference(edited);
  }

  /// Preenchimento tardio: só altera campos que o usuário NUNCA editou e que
  /// estão vazios (ou ainda são o marcador de "pendente").
  Future<Set<String>> applyLateMetadata(BookRow asked, BookMetadata m) => db.transaction(() async {
    // A consulta pode ter demorado: vale a ficha de agora, com o que se digitou
    // enquanto isso.
    final row = await byId(asked.id);
    if (row == null) return const {};
    final f = fillable(row, m);
    Value<T> put<T>(String field, T v) => f.contains(field) ? Value(v) : const Value.absent();
    // Quem a consulta acabou de dizer que traduziu sai da lista de autores que
    // veio da fonte (a que a pessoa escreveu não muda).
    final names = decodeList(row.authors);
    final writers = f.contains('translators') && !decodeList(row.userEditedFields).contains('authors')
        ? [for (final a in names) if (!m.translators.contains(a)) a]
        : names;
    await (db.update(db.books)..where((b) => b.id.equals(row.id))).write(
      BooksCompanion(
        title: f.contains('title') ? Value(m.title!) : const Value.absent(),
        subtitle: put('subtitle', m.subtitle),
        authors: writers.isNotEmpty && writers.length < names.length ? Value(jsonEncode(writers)) : put('authors', jsonEncode(m.authors)),
        publisher: put('publisher', m.publisher),
        publishedYear: put('publishedYear', m.publishedYear),
        pageCount: put('pageCount', m.pageCount),
        languageCode: put('languageCode', m.languageCode),
        description: put('description', m.description),
        originalLanguage: put('originalLanguage', m.originalLanguage),
        translators: put('translators', jsonEncode(m.translators)),
        format: put('format', m.format),
        seriesName: put('seriesName', m.seriesName),
        seriesIndex: f.contains('seriesName') ? Value(m.seriesIndex) : const Value.absent(),
        edition: put('edition', m.edition),
        metadataStatus: Value((m.isComplete ? MetadataStatus.complete : MetadataStatus.partial).name),
        updatedAt: Value(DateTime.now()),
      ),
    );
    return f;
  });

  /// Põe a capa que uma busca automática achou, se o livro ainda está sem capa e a
  /// pessoa não a tirou de propósito. Falso = não entrou.
  Future<bool> fillCover(int id, Future<String> Function() save) async {
    bool wants(BookRow? b) => b != null && b.coverFile == null && !coverEditedByUser(b);
    if (!wants(await byId(id))) return false;
    final file = await save();
    return db.transaction(() async {
      if (!wants(await byId(id))) return false;
      await setCover(id, file);
      return true;
    });
  }

  /// Põe na ficha os campos [keys] de [d], que a pessoa escolheu um a um (podem
  /// trocar o que estava lá). Quem só tinha o ISBN deixa de estar pendente assim
  /// que ganha título.
  Future<void> applyChosen(BookRow row, BookDraft d, Set<String> keys, {bool hasCover = false}) {
    Value<T> put<T>(String key, T v) => keys.contains(key) ? Value(v) : const Value.absent();
    final pending = row.metadataStatus == MetadataStatus.pending.name;
    final named = !pending || keys.contains('title');
    final authored = keys.contains('authors') || decodeList(row.authors).isNotEmpty;
    final status = pending && !named || row.metadataStatus == MetadataStatus.manual.name
        ? null
        : authored && (hasCover || row.coverFile != null)
            ? MetadataStatus.complete
            : MetadataStatus.partial;
    return (db.update(db.books)..where((b) => b.id.equals(row.id))).write(BooksCompanion(
      isbn13: put('isbn13', d.isbn13),
      title: keys.contains('title') ? Value(d.title) : const Value.absent(),
      subtitle: put('subtitle', d.subtitle),
      authors: put('authors', jsonEncode(d.authors)),
      publisher: put('publisher', d.publisher),
      publishedYear: put('publishedYear', d.publishedYear),
      pageCount: put('pageCount', d.pageCount),
      languageCode: put('languageCode', d.languageCode),
      description: put('description', d.description),
      originalLanguage: put('originalLanguage', d.originalLanguage),
      translators: put('translators', jsonEncode(d.translators)),
      format: put('format', d.format),
      seriesName: put('seriesName', d.seriesName),
      seriesIndex: keys.contains('seriesName') ? Value(d.seriesIndex) : const Value.absent(),
      edition: put('edition', d.edition),
      originCountry: put('originCountry', d.originCountry),
      originalYear: put('originalYear', d.originalYear),
      metadataStatus: status == null ? const Value.absent() : Value(status.name),
      updatedAt: Value(DateTime.now()),
    ));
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
}
