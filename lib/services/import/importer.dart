import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';

import '../../core/text.dart';
import '../../data/app_database.dart';
import '../../data/book_repository.dart';
import '../../data/cover_store.dart';
import '../../data/library_store.dart';
import '../../domain/collections.dart' show isFavoritesName;
import '../../domain/days.dart';
import '../../domain/goals.dart';
import '../../domain/snapshot.dart';
import '../catch_up.dart';
import 'incoming.dart';

class ImportReport {
  /// Livros criados e livros daqui que ganharam alguma coisa do arquivo.
  final List<int> added = [], completed = [];
  int reads = 0, notes = 0, covers = 0;

  /// Livros com ISBN cujos dados ou capa ainda serão procurados na internet.
  int toLookUp = 0;

  /// Capas que o arquivo só aponta (endereço na internet).
  final Map<int, String> coverUrls = {};
  late final Undo undo;
}

/// O que a importação fará: [fresh] entram (sem as repetições do próprio
/// arquivo); [known] já estão na biblioteca, com o id daqui; [editions] estão aqui
/// com outro ISBN (mesmo título e autor) e entram num dos dois grupos, conforme a
/// escolha de juntar ou não.
typedef ImportPlan = ({List<IncomingBook> fresh, Map<IncomingBook, int> known, Map<IncomingBook, int> editions});

/// Grava uma [IncomingLibrary] SOMANDO à biblioteca: o livro que já existe
/// (mesmo ISBN, ou mesmo título e autor quando um dos dois não tem ISBN) não é
/// repetido, só recebe o que lhe falta. Ou entra tudo, ou nada.
class LibraryImporter {
  final LibraryStore store;
  final CoverStore covers;
  LibraryImporter(this.store, this.covers);

  AppDatabase get db => store.db;

  static String _sig(String title, List<String> authors) =>
      '${fold(title).replaceAll(RegExp('[^a-z0-9]'), '')}|${authors.isEmpty ? '' : fold(authors.first).replaceAll(RegExp('[^a-z0-9]'), '')}';

  /// Um app de biblioteca guarda cada exemplar à parte: dois iguais no arquivo são dois
  /// livros. Numa lista feita à mão, ou por uma IA, o repetido é um descuido.
  static bool copiesApart(IncomingSource source) => source == IncomingSource.bookmory || source == IncomingSource.biblioteca;

  static ImportPlan plan(Snapshot s, Iterable<IncomingBook> books, {bool join = false, bool copies = false}) {
    final i = _Index.of(s, copies: copies);
    final fresh = <IncomingBook>[];
    final known = <IncomingBook, int>{}, editions = <IncomingBook, int>{};
    for (final b in books) {
      var id = i.find(b);
      if (id == null) {
        final other = i.edition(b);
        if (other != null) editions[b] = other;
        if (join) id = other;
      }
      if (id == null) {
        fresh.add(b);
        i.add(b, -fresh.length);
      } else if (id > 0) {
        known[b] = id;
      }
    }
    return (fresh: fresh, known: known, editions: editions);
  }

  Future<ImportReport> run(
    IncomingLibrary lib, {

    /// Livros já existentes recebem leituras, nota, anotações e dados que faltam.
    bool complete = true,

    /// Um livro que está aqui com outro ISBN recebe as leituras em vez de se repetir.
    bool joinEditions = false,

    /// Os "quero ler" do arquivo são livros que a pessoa já tem.
    bool wishedAreOwned = false,
    void Function(int done)? onProgress,
  }) async {
    final rep = ImportReport();
    final loved = lib.favoritesName;
    final copies = copiesApart(lib.source);
    final index = _Index.of(store.snap, copies: copies);
    final known = plan(store.snap, lib.books, join: joinEditions, copies: copies).known.values.toSet();
    final hadTags = {for (final t in store.snap.allTags) t.id};
    final hadCollections = {for (final c in store.snap.collections) c.id};
    final goals = {for (final y in lib.yearGoals.keys) goalKey('books', y): store.setting(goalKey('books', y))};

    final undoKnown = await store.undoableAll(complete ? known : const <int>{}, () => db.transaction(() async {
          final tagIds = {for (final t in store.snap.allTags) fold(t.name): t.id};
          final collectionIds = {for (final c in store.snap.collections) fold(c.name): c.id};
          for (final (i, b) in lib.books.indexed) {
            if (i % 5 == 0) onProgress?.call(i);
            var id = index.find(b);
            final edition = id == null && joinEditions ? index.edition(b) : null;
            id ??= edition;
            if (id == null) {
              id = await _insert(b, b.possession(owned: wishedAreOwned));
              index.add(b, id);
              rep.added.add(id);
              await _extras(id, b, rep, tagIds, collectionIds, loved);
            } else if (complete) {
              final gained = await _complete(id, b, otherEdition: edition != null || _otherIsbn(b)) | await _extras(id, b, rep, tagIds, collectionIds, loved);
              if (gained && !rep.added.contains(id) && !rep.completed.contains(id)) rep.completed.add(id);
            }
          }
          await _rank(lib, index, collectionIds, hadCollections);
          await _place(lib, index, rep);
          await CatchUp.enqueue(db, rep.coverUrls);
          for (final e in lib.yearGoals.entries) {
            // Os livros já guardados para um ano sem meta contam nela.
            final kept = parseIdList(store.setting(goalKey('list', e.key))).where((x) => store.snap.book(x) != null).length;
            await db.into(db.appSettings).insert(AppSettingsCompanion.insert(key: goalKey('books', e.key), value: '${kept > e.value ? kept : e.value}'),
                mode: InsertMode.insertOrIgnore); // a meta definida aqui vale mais
          }
        }));
    onProgress?.call(lib.books.length);

    rep.undo = () => db.transaction(() async {
          await CatchUp.forget(db, rep.coverUrls.keys);
          for (final id in rep.added) {
            await store.deleteBook(id);
          }
          await undoKnown();
          await (db.delete(db.tags)..where((t) => t.id.isNotIn(hadTags) & t.id.isNotInQuery(db.selectOnly(db.bookTags)..addColumns([db.bookTags.tagId])))).go();
          await (db.delete(db.collections)
                ..where((c) => c.id.isNotIn(hadCollections) & c.id.isNotInQuery(db.selectOnly(db.collectionBooks)..addColumns([db.collectionBooks.collectionId]))))
              .go();
          for (final e in goals.entries) {
            if (e.value == null) await store.removeSetting(e.key);
          }
        });
    await store.reload();
    return rep;
  }

  /// O livro daqui que a pessoa apontou tem outro ISBN: é outra edição.
  bool _otherIsbn(IncomingBook b) {
    if (b.sameEdition case final same?) return !same;
    final had = b.here == null ? null : store.snap.book(b.here!)?.isbn13;
    return had != null && had != b.isbn13;
  }

  Future<int> _insert(IncomingBook b, ({String print, String? digital}) have) {
    final now = DateTime.now();
    final reading = b.reads.isNotEmpty;
    return db.into(db.books).insert(BooksCompanion.insert(
          isbn13: Value(b.isbn13),
          title: b.title,
          subtitle: Value(b.subtitle),
          authors: Value(jsonEncode(b.authors)),
          translators: Value(jsonEncode(b.translators)),
          publisher: Value(b.publisher),
          edition: Value(b.edition),
          publishedYear: Value(b.year),
          pageCount: Value(b.pages),
          languageCode: Value(b.language),
          originalLanguage: Value(b.originalLanguage),
          originCountry: Value(b.originCountry),
          originalYear: Value(b.originalYear),
          description: Value(b.description),
          format: Value(b.format),
          seriesName: Value(b.series),
          seriesIndex: Value(b.series == null ? null : b.volume),
          rating: Value(b.rating),
          wishlist: Value(b.wished && !reading),
          acquisition: Value(have.print),
          digital: Value(have.digital),
          metadataStatus: (b.authors.isEmpty ? MetadataStatus.partial : MetadataStatus.complete).name,
          createdAt: b.addedAt ?? now,
          updatedAt: now,
        ));
  }

  /// Preenche só o que está em branco (e que a pessoa não deixou em branco de
  /// propósito). De outra edição não vêm editora, ano, páginas nem ISBN.
  Future<bool> _complete(int id, IncomingBook b, {bool otherEdition = false}) async {
    final row = await (db.select(db.books)..where((x) => x.id.equals(id))).getSingle();
    final edited = BookRepository.decodeList(row.userEditedFields).toSet();
    var gained = false;
    Value<T> fill<T>(String field, Object? current, T? incoming) {
      if (incoming == null || current != null || edited.contains(field)) return const Value.absent();
      gained = true;
      return Value(incoming);
    }

    List<String>? some(List<String> l) => l.isEmpty ? null : l;
    Object? had(String json) => some(BookRepository.decodeList(json));
    String? list(List<String> l) => l.isEmpty ? null : jsonEncode(l);
    final placeholder = row.metadataStatus == MetadataStatus.pending.name;
    // Um código não pode estar em dois livros.
    final code = b.isbn13 != null && row.isbn13 == null && !otherEdition && !edited.contains('isbn13') &&
        await (db.select(db.books)..where((x) => x.isbn13.equals(b.isbn13!))).getSingleOrNull() == null;
    final c = BooksCompanion(
      title: placeholder ? Value(b.title) : const Value.absent(),
      metadataStatus: placeholder ? Value(MetadataStatus.partial.name) : const Value.absent(),
      isbn13: code ? Value(b.isbn13) : const Value.absent(),
      subtitle: fill('subtitle', row.subtitle, b.subtitle),
      authors: fill('authors', had(row.authors), list(b.authors)),
      translators: fill('translators', had(row.translators), otherEdition ? null : list(b.translators)),
      publisher: fill('publisher', row.publisher, otherEdition ? null : b.publisher),
      edition: fill('edition', row.edition, otherEdition ? null : b.edition),
      publishedYear: fill('publishedYear', row.publishedYear, otherEdition ? null : b.year),
      pageCount: fill('pageCount', row.pageCount, otherEdition ? null : b.pages),
      languageCode: fill('languageCode', row.languageCode, b.language),
      originalLanguage: fill('originalLanguage', row.originalLanguage, b.originalLanguage),
      originCountry: fill('originCountry', row.originCountry, b.originCountry),
      originalYear: fill('originalYear', row.originalYear, b.originalYear),
      description: fill('description', row.description, b.description),
      format: fill('format', row.format, otherEdition ? null : b.format),
      seriesName: fill('seriesName', row.seriesName, b.series),
      seriesIndex: fill('seriesName', row.seriesName, b.volume),
      rating: fill('rating', row.rating, b.rating),
      wishlist: row.wishlist && b.reads.isNotEmpty ? const Value(false) : const Value.absent(),
      updatedAt: Value(DateTime.now()),
    );
    if (gained || placeholder || c.isbn13.present || c.wishlist.present) {
      await (db.update(db.books)..where((x) => x.id.equals(id))).write(c);
      return true;
    }
    return false;
  }

  Future<bool> _extras(int id, IncomingBook b, ImportReport rep, Map<String, int> tagIds, Map<String, int> collectionIds, String? loved) async {
    final row = await (db.select(db.books)..where((x) => x.id.equals(id))).getSingle();
    var gained = await _reads(row, b, rep);
    // A nota do arquivo passa também às leituras dele.
    await db.rateReads([id]);

    final bodies = {for (final n in await (db.select(db.notes)..where((n) => n.bookId.equals(id))).get()) fold(n.body.trim())};
    for (final n in b.notes) {
      if (!bodies.add(fold(n.body.trim()))) continue;
      await db.into(db.notes).insert(NotesCompanion.insert(
          bookId: id, body: n.body, kind: Value(n.kind), page: Value(n.page), liked: Value(n.liked), createdAt: n.at ?? b.addedAt ?? DateTime.now()));
      rep.notes++;
      gained = true;
    }
    // `insertOrIgnore` devolve um id mesmo quando ignora: confere antes.
    final hasTags = {for (final t in await (db.select(db.bookTags)..where((t) => t.bookId.equals(id))).get()) t.tagId};
    for (final t in b.tags) {
      final tag = tagIds[fold(t)] ??= await db.into(db.tags).insert(TagsCompanion.insert(name: t));
      if (!hasTags.add(tag)) continue;
      await db.into(db.bookTags).insert(BookTagsCompanion.insert(bookId: id, tagId: tag));
      gained = true;
    }
    final inCollections = {for (final c in await (db.select(db.collectionBooks)..where((c) => c.bookId.equals(id))).get()) c.collectionId};
    for (final n in b.collections) {
      final c = collectionIds[fold(n)] ??= await (n == loved || isFavoritesName(n) ? store.favoritesId(name: n) : store.createCollection(n));
      if (!inCollections.add(c)) continue;
      await store.addBooksToCollection(c, [id]);
      gained = true;
    }
    if (b.favorite) {
      final c = await store.favoritesId();
      if (inCollections.add(c)) {
        await store.addBooksToCollection(c, [id]);
        gained = true;
      }
    }

    var hasCover = row.coverFile != null || BookRepository.coverEditedByUser(row);
    if (!hasCover && b.cover != null) {
      final c = CoverStore.inspect(b.cover!, strictRatio: false);
      if (c != null) {
        await (db.update(db.books)..where((x) => x.id.equals(id)))
            .write(BooksCompanion(coverFile: Value(await covers.save(id, c)), coverColor: const Value(null)));
        rep.covers++;
        hasCover = gained = true;
      }
    }
    if (!hasCover && b.coverUrl != null) rep.coverUrls[id] = b.coverUrl!;

    // O que falta e pode ser achado pelo ISBN entra na fila de consultas, que
    // continua de onde parou se o app for fechado.
    if (row.isbn13 != null && (!hasCover || row.pageCount == null || row.languageCode == null || row.authors == '[]')) {
      await db.into(db.pendingLookups).insert(
          PendingLookupsCompanion.insert(isbn13: row.isbn13!, nextTryAt: DateTime.now()),
          mode: InsertMode.insertOrIgnore);
      rep.toLookUp++;
    }
    return gained;
  }

  Future<bool> _reads(BookRow row, IncomingBook b, ImportReport rep) async {
    if (b.reads.isEmpty) return false;
    final had = await (db.select(db.reads)..where((r) => r.bookId.equals(row.id))).get();
    if (had.isNotEmpty) {
      // "Já li, não lembro quando" cede lugar às datas do arquivo.
      // Só se dela não há mais nada: sessões e registros do diário não se trocam.
      final ids = [for (final r in had) r.id];
      final lived = (await (db.select(db.readingSessions)..where((x) => x.readId.isIn(ids))).get()).isNotEmpty ||
          (await (db.select(db.pageMarks)..where((x) => x.readId.isIn(ids))).get()).isNotEmpty;
      final vague = !lived &&
          had.every((r) => r.status == 'done' && r.finishedAt == null && !isKnownDate(r.startedAt)) &&
          b.reads.any((r) => r.start != null || r.end != null);
      if (!vague) return false;
      await (db.delete(db.reads)..where((r) => r.bookId.equals(row.id))).go();
    }
    final total = row.pageCount ?? b.pages ?? 0;
    for (final r in b.reads) {
      final running = r.status == 'reading' || r.status == 'paused';
      final first = [?r.pages.firstOrNull?.$1, ?r.timed.firstOrNull?.at]..sort();
      final end = running ? null : r.end;
      final said = r.start ?? (r.end == null ? first.firstOrNull : null);
      final start = said == null || end == null ? said : startFor(said, end); // arquivo com as datas trocadas
      final readId = await db.into(db.reads).insert(ReadsCompanion.insert(
            bookId: row.id,
            status: r.status,
            startedAt: start ?? end ?? (running ? b.addedAt ?? DateTime.now() : kUnknownDate),
            startKnown: Value(start != null),
            finishedAt: Value(end),
            yearOnly: Value(!running && r.end != null && r.yearOnly),
            currentPage: Value(r.status == 'done' ? total : r.page),
            rating: Value(r.rating),
          ));
      rep.reads++;

      // Em ordem, para cada avanço saber de que página partiu.
      final steps = <(DateTime, int?, int)>[
        for (final (at, page) in r.pages) (at, page, 0),
        for (final t in r.timed) (t.at, t.page, t.seconds),
      ]..sort((x, y) => x.$1.compareTo(y.$1));
      var at = 0;
      for (final (moment, page, seconds) in steps) {
        if (seconds > 0) {
          final ahead = page != null && page > at;
          await db.into(db.readingSessions).insert(ReadingSessionsCompanion.insert(
              readId: readId,
              bookId: row.id,
              startedAt: moment,
              seconds: seconds,
              startPage: Value(ahead ? at : 0),
              endPage: Value(ahead ? page : 0)));
        } else if (page != null && page != at) {
          await db.into(db.pageMarks).insert(PageMarksCompanion.insert(readId: Value(readId), bookId: row.id, at: moment, fromPage: at, toPage: page));
        }
        at = page ?? at;
      }
    }
    return true;
  }

  /// O ranking do arquivo vale nas coleções que chegaram com ele. Uma que já existia
  /// aqui fica na ordem que a pessoa lhe deu, com os livros novos no fim.
  Future<void> _rank(IncomingLibrary lib, _Index index, Map<String, int> collectionIds, Set<int> had) async {
    final places = <int, List<(int, int)>>{};
    for (final b in lib.books) {
      final id = b.ranks.isEmpty ? null : index.find(b);
      if (id == null) continue;
      for (final e in b.ranks.entries) {
        if (collectionIds[fold(e.key)] case final c? when !had.contains(c)) (places[c] ??= []).add((e.value, id));
      }
    }
    for (final e in places.entries) {
      await store.setCollectionRanked(e.key, true);
      await store.orderCollection(e.key, [for (final (_, id) in e.value..sort((a, b) => a.$1.compareTo(b.$1))) id]);
    }
  }

  /// Prateleiras citadas pelo código, quando existem aqui. A ordem do arquivo é
  /// a ordem na prateleira.
  Future<void> _place(IncomingLibrary lib, _Index index, ImportReport rep) async {
    if (lib.books.every((b) => b.shelf == null)) return;
    final s = store.snap;
    final shelves = {for (final sh in s.shelves) fold(s.shelfCode(sh)): sh.id};
    for (final b in lib.books) {
      final shelf = b.shelf == null ? null : shelves[fold(b.shelf!)];
      final id = index.find(b);
      if (shelf != null && id != null && rep.added.contains(id)) await store.assignLocation(id, shelf);
    }
  }
}

/// Como achar aqui um livro do arquivo.
class _Index {
  final byIsbn = <String, List<int>>{};

  /// Dois exemplares iguais no arquivo são dois livros, e cada um fica com o seu.
  final bool copies;
  final _which = <int, String>{};
  final _given = <IncomingBook, int>{};
  final _used = <int>{};

  /// título e autor → (id, tem ISBN)
  final bySig = <String, List<(int, bool)>>{};

  /// título e autor → livro que já estava aqui antes da importação
  final own = <String, int>{};

  _Index({this.copies = false});
  factory _Index.of(Snapshot s, {bool copies = false}) {
    final i = _Index(copies: copies);
    for (final b in copies ? ([...s.books]..sort((a, b) => a.id.compareTo(b.id))) : s.books) {
      i._which[b.id] = _edition(s.translatorsOf(b), b.publisher);
      final sig = LibraryImporter._sig(b.title, s.authorsOf(b));
      i._put(b.id, b.isbn13, sig);
      i.own.putIfAbsent(sig, () => b.id);
    }
    return i;
  }

  void _put(int id, String? isbn, String sig) {
    if (isbn != null) (byIsbn[isbn] ??= []).add(id);
    bySig.putIfAbsent(sig, () => []).add((id, isbn != null));
  }

  void add(IncomingBook b, int id) {
    _put(id, b.isbn13, LibraryImporter._sig(b.title, b.authors));
    _take(b, id);
  }

  /// O que distingue um exemplar do outro.
  static String _edition(List<String> translators, String? publisher) => fold('${translators.join(',')}|${publisher ?? ''}');

  int _take(IncomingBook b, int id) {
    _used.add(id);
    return _given[b] = id;
  }

  /// O mesmo livro em outra edição, entre os que já estavam aqui. Sem autor no
  /// arquivo, o título sozinho não basta para dizer que é o mesmo.
  int? edition(IncomingBook b) => b.isbn13 == null || b.authors.isEmpty ? null : own[LibraryImporter._sig(b.title, b.authors)];

  /// Mesmo título e autor só vale quando um dos dois não tem ISBN: edições
  /// diferentes têm códigos diferentes.
  int? find(IncomingBook b) {
    if (b.here != null) return b.here;
    if (_given[b] case final id?) return id;
    bool free(int id) => !copies || !_used.contains(id);
    final same = [for (final id in byIsbn[b.isbn13] ?? const <int>[]) if (free(id)) id];
    if (same.isNotEmpty) {
      final edition = _edition(b.translators, b.publisher);
      return _take(b, same.firstWhere((id) => _which[id] == edition, orElse: () => same.first));
    }
    for (final (id, hasIsbn) in bySig[LibraryImporter._sig(b.title, b.authors)] ?? const <(int, bool)>[]) {
      if ((b.isbn13 == null || !hasIsbn) && free(id)) return _take(b, id);
    }
    return null;
  }
}
