import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';

import '../domain/snapshot.dart';
import 'app_database.dart';
import 'book_repository.dart';
import 'cover_store.dart';

/// Mantém um [Snapshot] sempre atualizado e concentra TODAS as operações de
/// escrita do domínio (leituras, notas, estantes, etc.), cada uma atômica.
class LibraryStore extends ChangeNotifier {
  final AppDatabase db;
  final CoverStore? covers;
  Snapshot _snap = Snapshot();
  StreamSubscription<Set<TableUpdate>>? _sub;
  Timer? _debounce;
  bool _loaded = false;
  bool _disposed = false;

  LibraryStore(this.db, {this.covers});

  Snapshot get snap => _snap;
  bool get loaded => _loaded;

  Future<void> start() async {
    await reload();
    _sub = db.tableUpdates().listen((_) {
      _debounce?.cancel();
      _debounce = Timer(const Duration(milliseconds: 40), reload);
    });
  }

  Future<void> reload() async {
    final s = Snapshot(
      books: await (db.select(db.books)..orderBy([(b) => OrderingTerm.desc(b.createdAt)])).get(),
      reads: await db.select(db.reads).get(),
      sessions: await db.select(db.readingSessions).get(),
      marks: await db.select(db.pageMarks).get(),
      notes: await (db.select(db.notes)..orderBy([(n) => OrderingTerm.desc(n.createdAt)])).get(),
      tags: await db.select(db.tags).get(),
      bookTags: await db.select(db.bookTags).get(),
      collections: await db.select(db.collections).get(),
      collectionBooks: await db.select(db.collectionBooks).get(),
      bookcases: await (db.select(db.bookcases)
            ..orderBy([(b) => OrderingTerm.asc(b.sortOrder), (b) => OrderingTerm.asc(b.id)]))
          .get(),
      shelves: await (db.select(db.shelves)
            ..orderBy([(b) => OrderingTerm.asc(b.sortOrder), (b) => OrderingTerm.asc(b.label)]))
          .get(),
      locations: await db.select(db.bookLocations).get(),
      settings: {for (final r in await db.select(db.appSettings).get()) r.key: r.value},
    );
    if (_disposed) return;
    _snap = s;
    _loaded = true;
    notifyListeners();
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _debounce?.cancel();
    _sub?.cancel();
    super.dispose();
  }

  // ── configurações ───────────────────────────────────────────────────────
  String? setting(String key) => _snap.settings[key];
  Future<void> putSetting(String key, String value) =>
      db.into(db.appSettings).insertOnConflictUpdate(AppSettingsCompanion.insert(key: key, value: value));
  Future<void> removeSetting(String key) =>
      (db.delete(db.appSettings)..where((s) => s.key.equals(key))).go();

  // ── livros ──────────────────────────────────────────────────────────────
  /// Edição pelo usuário: grava e marca os campos para o preenchimento tardio
  /// (metadados de provedores) nunca os sobrescrever.
  Future<void> updateBook(int id, BooksCompanion changes, {Set<String> edited = const {}}) async {
    await db.transaction(() async {
      final row = await (db.select(db.books)..where((b) => b.id.equals(id))).getSingle();
      final e = (jsonDecode(row.userEditedFields) as List).cast<String>().toSet()..addAll(edited);
      await (db.update(db.books)..where((b) => b.id.equals(id))).write(
        changes.copyWith(
          userEditedFields: Value(jsonEncode(e.toList()..sort())),
          updatedAt: Value(DateTime.now()),
        ),
      );
    });
  }

  /// Troca a capa (ou tira, com `null`) e apaga o arquivo antigo. Escolha do
  /// usuário: as buscas automáticas deixam de mexer na capa deste livro.
  Future<void> setCover(int bookId, CoverImageData? cover) async {
    final cs = covers;
    if (cs == null) throw StateError('CoverStore indisponível');
    final old = (await (db.select(db.books)..where((b) => b.id.equals(bookId))).getSingleOrNull())?.coverFile;
    final rel = cover == null ? null : await cs.save(bookId, cover);
    await updateBook(bookId, BooksCompanion(coverFile: Value(rel)), edited: {BookRepository.coverField});
    if (old != null && old != rel) await cs.deleteFile(old);
  }

  Future<void> setRating(int id, double? rating) => updateBook(id, BooksCompanion(rating: Value(rating)));

  Future<void> deleteBook(int id) async {
    final b = _snap.book(id);
    await (db.delete(db.books)..where((x) => x.id.equals(id))).go();
    if (b?.coverFile != null) {
      try {
        await covers?.resolve(b!.coverFile!).delete();
      } on Exception {/* arquivo já não existe */}
    }
  }

  // ── leituras ────────────────────────────────────────────────────────────
  Future<void> setStatus(int bookId, BookStatus target, {DateTime? now}) async {
    final t = now ?? DateTime.now();
    await db.transaction(() async {
      final reads = await (db.select(db.reads)
            ..where((r) => r.bookId.equals(bookId))
            ..orderBy([(r) => OrderingTerm.asc(r.startedAt), (r) => OrderingTerm.asc(r.id)]))
          .get();
      final last = reads.isEmpty ? null : reads.last;
      final book = await (db.select(db.books)..where((b) => b.id.equals(bookId))).getSingle();
      Future<int> newRead(String status) => db.into(db.reads).insert(
          ReadsCompanion.insert(bookId: bookId, status: status, startedAt: t));
      Future<void> clearWish() => (db.update(db.books)..where((b) => b.id.equals(bookId)))
          .write(const BooksCompanion(wishlist: Value(false)));

      switch (target) {
        case BookStatus.reading:
          if (last == null || last.status == 'done' || last.status == 'gaveUp') {
            await newRead('reading'); // "ler de novo" = nova leitura
          } else {
            await (db.update(db.reads)..where((r) => r.id.equals(last.id)))
                .write(const ReadsCompanion(status: Value('reading')));
          }
          await clearWish();
        case BookStatus.paused:
          if (last != null && last.status == 'reading') {
            await (db.update(db.reads)..where((r) => r.id.equals(last.id)))
                .write(const ReadsCompanion(status: Value('paused')));
          }
        case BookStatus.done:
        case BookStatus.gaveUp:
          final status = target == BookStatus.done ? 'done' : 'gaveUp';
          int id;
          int page = last?.currentPage ?? 0;
          if (last == null || last.status == 'done' || last.status == 'gaveUp') {
            if (last != null && last.status == status) return;
            id = last != null && last.status != status ? last.id : await newRead(status);
          } else {
            id = last.id;
          }
          if (target == BookStatus.done && book.pageCount != null) page = book.pageCount!;
          await (db.update(db.reads)..where((r) => r.id.equals(id))).write(ReadsCompanion(
            status: Value(status),
            finishedAt: Value(t),
            currentPage: Value(page),
          ));
          await clearWish();
        case BookStatus.notStarted:
          if (last != null) {
            await (db.delete(db.reads)..where((r) => r.id.equals(last.id))).go();
          }
          await (db.update(db.books)..where((b) => b.id.equals(bookId)))
              .write(const BooksCompanion(wishlist: Value(false)));
        case BookStatus.wishlist:
          for (final r in reads) {
            await (db.delete(db.reads)..where((x) => x.id.equals(r.id))).go();
          }
          await (db.update(db.books)..where((b) => b.id.equals(bookId)))
              .write(const BooksCompanion(wishlist: Value(true)));
      }
    });
  }

  /// Atualiza a página atual; ao chegar na última página conclui a leitura.
  /// [logMark]: registra o avanço com data (as sessões já têm a sua; por isso
  /// `addSession` passa `false`).
  Future<void> setCurrentPage(int bookId, int page, {DateTime? now, bool logMark = true}) async {
    final book = await (db.select(db.books)..where((b) => b.id.equals(bookId))).getSingleOrNull();
    if (book == null) return;
    final reads = await (db.select(db.reads)..where((r) => r.bookId.equals(bookId))).get();
    if (reads.isEmpty || reads.every((r) => r.status == 'done' || r.status == 'gaveUp')) {
      await setStatus(bookId, BookStatus.reading, now: now);
    }
    final last = await _latestRead(bookId);
    final total = book.pageCount;
    final p = page < 0 ? 0 : (total != null && page > total ? total : page);
    if (logMark && p != last.currentPage) {
      await db.into(db.pageMarks).insert(PageMarksCompanion.insert(
          readId: last.id, bookId: bookId, at: now ?? DateTime.now(), fromPage: last.currentPage, toPage: p));
    }
    await (db.update(db.reads)..where((r) => r.id.equals(last.id)))
        .write(ReadsCompanion(currentPage: Value(p), status: last.status == 'paused' ? const Value('reading') : const Value.absent()));
    if (total != null && p >= total) await setStatus(bookId, BookStatus.done, now: now);
  }

  Future<ReadRow> _latestRead(int bookId) => (db.select(db.reads)
        ..where((r) => r.bookId.equals(bookId))
        ..orderBy([(r) => OrderingTerm.desc(r.startedAt), (r) => OrderingTerm.desc(r.id)])
        ..limit(1))
      .getSingle();

  Future<void> updateReadDates(int readId, DateTime startedAt, DateTime? finishedAt) =>
      (db.update(db.reads)..where((r) => r.id.equals(readId))).write(
          ReadsCompanion(startedAt: Value(startedAt), finishedAt: Value(finishedAt)));

  Future<void> deleteRead(int readId) =>
      (db.delete(db.reads)..where((r) => r.id.equals(readId))).go();

  /// Registra uma sessão de leitura (cronômetro ou manual).
  Future<void> addSession(int bookId,
      {required DateTime startedAt, required int seconds, required int startPage, required int endPage}) async {
    final book = await (db.select(db.books)..where((b) => b.id.equals(bookId))).getSingleOrNull();
    if (book == null) return;
    final reads = await (db.select(db.reads)..where((r) => r.bookId.equals(bookId))).get();
    if (reads.isEmpty || reads.every((r) => r.status == 'done' || r.status == 'gaveUp')) {
      await setStatus(bookId, BookStatus.reading, now: startedAt);
    }
    final last = await _latestRead(bookId);
    await db.into(db.readingSessions).insert(ReadingSessionsCompanion.insert(
          readId: last.id,
          bookId: bookId,
          startedAt: startedAt,
          seconds: seconds,
          startPage: Value(startPage),
          endPage: Value(endPage),
        ));
    if (endPage > 0) await setCurrentPage(bookId, endPage, now: startedAt.add(Duration(seconds: seconds)), logMark: false);
  }

  Future<void> deleteSession(int id) =>
      (db.delete(db.readingSessions)..where((s) => s.id.equals(id))).go();

  // ── notas ───────────────────────────────────────────────────────────────
  Future<int> addNote(int bookId, String body, {String kind = 'quote', int? page, DateTime? now}) =>
      db.into(db.notes).insert(NotesCompanion.insert(
            bookId: bookId,
            body: body,
            kind: Value(kind),
            page: Value(page),
            createdAt: now ?? DateTime.now(),
          ));
  Future<void> updateNote(int id, {required String body, required String kind, int? page}) =>
      (db.update(db.notes)..where((n) => n.id.equals(id)))
          .write(NotesCompanion(body: Value(body), kind: Value(kind), page: Value(page)));
  Future<void> toggleLike(int id, bool liked) =>
      (db.update(db.notes)..where((n) => n.id.equals(id))).write(NotesCompanion(liked: Value(liked)));
  Future<void> deleteNote(int id) => (db.delete(db.notes)..where((n) => n.id.equals(id))).go();

  // ── tags e coleções ─────────────────────────────────────────────────────
  Future<void> setBookTags(int bookId, Iterable<String> names) => db.transaction(() async {
        final wanted = names.map((n) => n.trim()).where((n) => n.isNotEmpty).toSet();
        await (db.delete(db.bookTags)..where((t) => t.bookId.equals(bookId))).go();
        for (final n in wanted) {
          await db.into(db.tags).insert(TagsCompanion.insert(name: n), mode: InsertMode.insertOrIgnore);
          final tag = await (db.select(db.tags)..where((t) => t.name.equals(n))).getSingle();
          await db.into(db.bookTags).insert(BookTagsCompanion.insert(bookId: bookId, tagId: tag.id),
              mode: InsertMode.insertOrIgnore);
        }
        // remove tags órfãs
        await db.customStatement('DELETE FROM tags WHERE id NOT IN (SELECT tag_id FROM book_tags)');
      });

  Future<int> createCollection(String name) => db
      .into(db.collections)
      .insert(CollectionsCompanion.insert(name: name.trim(), createdAt: DateTime.now()));
  Future<void> renameCollection(int id, String name) => (db.update(db.collections)
        ..where((c) => c.id.equals(id)))
      .write(CollectionsCompanion(name: Value(name.trim())));
  Future<void> deleteCollection(int id) =>
      (db.delete(db.collections)..where((c) => c.id.equals(id))).go();
  Future<void> setBookCollections(int bookId, Set<int> ids) => db.transaction(() async {
        await (db.delete(db.collectionBooks)..where((c) => c.bookId.equals(bookId))).go();
        for (final id in ids) {
          await db.into(db.collectionBooks).insert(
              CollectionBooksCompanion.insert(collectionId: id, bookId: bookId),
              mode: InsertMode.insertOrIgnore);
        }
      });

  // ── estantes, prateleiras e posições ────────────────────────────────────
  static String normalizeCode(String s) =>
      s.trim().toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');

  Future<int> createBookcase(String name, String code) async {
    final c = normalizeCode(code);
    if (name.trim().isEmpty || c.isEmpty) throw ArgumentError('Nome e código são obrigatórios.');
    final order = _snap.bookcases.length;
    return db.into(db.bookcases).insert(
        BookcasesCompanion.insert(name: name.trim(), code: c, sortOrder: Value(order)));
  }

  Future<void> updateBookcase(int id, String name, String code) =>
      (db.update(db.bookcases)..where((b) => b.id.equals(id))).write(
          BookcasesCompanion(name: Value(name.trim()), code: Value(normalizeCode(code))));

  Future<void> deleteBookcase(int id) =>
      (db.delete(db.bookcases)..where((b) => b.id.equals(id))).go();

  Future<int> addShelf(int bookcaseId, String label) {
    final l = normalizeCode(label);
    if (l.isEmpty) throw ArgumentError('Rótulo da prateleira obrigatório.');
    final order = _snap.shelves.where((s) => s.bookcaseId == bookcaseId).length;
    return db.into(db.shelves).insert(
        ShelvesCompanion.insert(bookcaseId: bookcaseId, label: l, sortOrder: Value(order)));
  }

  Future<void> renameShelf(int id, String label) => (db.update(db.shelves)
        ..where((s) => s.id.equals(id)))
      .write(ShelvesCompanion(label: Value(normalizeCode(label))));

  Future<void> deleteShelf(int id) => (db.delete(db.shelves)..where((s) => s.id.equals(id))).go();

  Future<List<LocationRow>> _onShelf(int shelfId) => (db.select(db.bookLocations)
        ..where((l) => l.shelfId.equals(shelfId))
        ..orderBy([(l) => OrderingTerm.asc(l.position)]))
      .get();

  /// Reescreve as posições 1..n da prateleira na ordem dada. Duas fases
  /// (negativos primeiro) para nunca violar o índice único (prateleira, posição).
  Future<void> _renumber(int shelfId, List<int> orderedBookIds) async {
    for (var i = 0; i < orderedBookIds.length; i++) {
      await (db.update(db.bookLocations)..where((l) => l.bookId.equals(orderedBookIds[i])))
          .write(BookLocationsCompanion(position: Value(-(i + 1))));
    }
    for (var i = 0; i < orderedBookIds.length; i++) {
      await (db.update(db.bookLocations)..where((l) => l.bookId.equals(orderedBookIds[i])))
          .write(BookLocationsCompanion(position: Value(i + 1)));
    }
  }

  /// Coloca o livro na prateleira. Sem [position] vai para o fim; com posição
  /// ocupada, os seguintes deslocam-se uma casa (inserção). Atômico.
  Future<void> assignLocation(int bookId, int shelfId, {int? position}) => db.transaction(() async {
        await (db.delete(db.bookLocations)..where((l) => l.bookId.equals(bookId))).go();
        final current = (await _onShelf(shelfId)).map((l) => l.bookId).toList();
        final at = position == null ? current.length : (position - 1).clamp(0, current.length);
        await db.into(db.bookLocations)
            .insert(BookLocationsCompanion.insert(bookId: Value(bookId), shelfId: shelfId, position: 1 << 20));
        current.insert(at, bookId);
        await _renumber(shelfId, current);
      });

  Future<void> removeLocation(int bookId) => db.transaction(() async {
        final loc = await (db.select(db.bookLocations)..where((l) => l.bookId.equals(bookId))).getSingleOrNull();
        if (loc == null) return;
        await (db.delete(db.bookLocations)..where((l) => l.bookId.equals(bookId))).go();
        await _renumber(loc.shelfId, (await _onShelf(loc.shelfId)).map((l) => l.bookId).toList());
      });

  /// Reordena dentro da mesma prateleira (nova posição 1-based).
  Future<void> moveWithinShelf(int bookId, int newPosition) => db.transaction(() async {
        final loc = await (db.select(db.bookLocations)..where((l) => l.bookId.equals(bookId))).getSingle();
        final ids = (await _onShelf(loc.shelfId)).map((l) => l.bookId).toList()..remove(bookId);
        ids.insert((newPosition - 1).clamp(0, ids.length), bookId);
        await _renumber(loc.shelfId, ids);
      });

  /// Transfere TODOS os livros de uma prateleira para outra (ao final dela).
  Future<void> transferShelf(int fromShelf, int toShelf) => db.transaction(() async {
        if (fromShelf == toShelf) return;
        final moving = (await _onShelf(fromShelf)).map((l) => l.bookId).toList();
        final target = (await _onShelf(toShelf)).map((l) => l.bookId).toList();
        for (final id in moving) {
          await (db.update(db.bookLocations)..where((l) => l.bookId.equals(id)))
              .write(BookLocationsCompanion(shelfId: Value(toShelf), position: Value(-(1 << 20) - id)));
        }
        await _renumber(toShelf, [...target, ...moving]);
      });
}
