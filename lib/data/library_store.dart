import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';

import '../core/text.dart' show fold;
import '../domain/collections.dart';
import '../domain/days.dart';
import '../domain/name_answer.dart' show NameFix, NameKind;
import '../domain/reading_events.dart' show pageAt;
import '../domain/reread.dart';
import '../domain/review.dart';
import '../domain/skoob_file.dart' show SkoobRecord;
import '../domain/shelf_grid.dart';
import '../domain/snapshot.dart';
import '../domain/suspect_authors.dart' show AuthorChecks;
import 'app_database.dart';
import 'book_repository.dart';
import 'cover_store.dart';
import 'vocabulary_seed.dart';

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
    _sub = db.changed.listen((u) {
      _changed.addAll([for (final x in u) x.table]);
      _debounce?.cancel();
      _debounce = Timer(const Duration(milliseconds: 40), reload);
    });
    await reload();
  }

  Future<void>? _reloading;
  bool _again = false;

  /// O que mudou no banco desde a última leitura. Só vale enquanto [_sub] escuta.
  final _changed = <String>{};

  /// Relê do banco o que mudou. Chamadas simultâneas são agrupadas: quem chama no meio
  /// de uma leitura espera a PRÓXIMA (que já enxerga o que acabou de ser gravado).
  Future<void> reload() {
    final running = _reloading;
    if (running != null) {
      _again = true;
      return running;
    }
    return _reloading = () async {
      try {
        do {
          _again = false;
          final s = await _load();
          if (_disposed) return;
          _snap = s;
          _loaded = true;
          notifyListeners();
        } while (_again);
      } finally {
        _reloading = null;
      }
    }();
  }

  /// Numa transação só: nunca mistura o antes de uma tabela com o depois de outra. As
  /// que não mudaram não são lidas de novo: numa biblioteca grande, quase tudo.
  Future<Snapshot> _load() => db.transaction(() async {
        final old = _loaded && _sub != null ? _snap : null;
        final news = {..._changed};
        _changed.clear();
        _debounce?.cancel();
        Future<List<R>> read<R>(TableInfo<Table, R> t, List<R> Function(Snapshot) had, Future<List<R>> Function() get) async =>
            old == null || news.contains(t.actualTableName) ? await get() : had(old);
        try {
          return Snapshot(
            books: await read(db.books, (s) => s.books,
                () => (db.select(db.books)..orderBy([(b) => OrderingTerm.desc(b.createdAt), (b) => OrderingTerm.desc(b.id)])).get()),
            reads: await read(db.reads, (s) => s.reads, () => db.select(db.reads).get()),
            sessions: await read(db.readingSessions, (s) => s.sessions, () => db.select(db.readingSessions).get()),
            marks: await read(db.pageMarks, (s) => s.marks, () => db.select(db.pageMarks).get()),
            loans: await read(db.loans, (s) => s.loans, () => (db.select(db.loans)..orderBy([(l) => OrderingTerm.desc(l.lentAt)])).get()),
            notes: await read(db.notes, (s) => s.notes, () => (db.select(db.notes)..orderBy([(n) => OrderingTerm.desc(n.createdAt)])).get()),
            skoob: await read(db.skoobEntries, (s) => s.skoob, () => db.select(db.skoobEntries).get()),
            tags: await read(db.tags, (s) => s.allTags, () => db.select(db.tags).get()),
            categories: await read(db.tagCategories, (s) => s.allCategories, () => db.select(db.tagCategories).get()),
            bookTags: await read(db.bookTags, (s) => s.bookTags, () => db.select(db.bookTags).get()),
            // A dos favoritos primeiro.
            collections: await read(db.collections, (s) => s.collections,
                () => (db.select(db.collections)..orderBy([(c) => OrderingTerm.asc(c.kind.isNull()), (c) => OrderingTerm.asc(c.id)])).get()),
            collectionBooks: await read(db.collectionBooks, (s) => s.collectionBooks, () => db.select(db.collectionBooks).get()),
            bookcases: await read(db.bookcases, (s) => s.bookcases,
                () => (db.select(db.bookcases)..orderBy([(b) => OrderingTerm.asc(b.sortOrder), (b) => OrderingTerm.asc(b.id)])).get()),
            shelves: await read(db.shelves, (s) => s.shelves,
                () => (db.select(db.shelves)..orderBy([(b) => OrderingTerm.asc(b.sortOrder), (b) => OrderingTerm.asc(b.label)])).get()),
            locations: await read(db.bookLocations, (s) => s.locations, () => db.select(db.bookLocations).get()),
            settings: old == null || news.contains(db.appSettings.actualTableName)
                ? {for (final r in await db.select(db.appSettings).get()) r.key: r.value}
                : old.settings,
          );
        } on Object {
          _changed.addAll(news); // não leu: continua por ler
          rethrow;
        }
      });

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
  ///
  /// [from]: a ficha como estava quando a tela de edição se abriu. Só se grava o que
  /// mudou em relação a ela: o que entrou no livro nesse meio-tempo continua lá.
  Future<void> updateBook(int id, BooksCompanion changes, {Set<String> edited = const {}, BookRow? from}) async {
    await db.transaction(() async {
      final row = await (db.select(db.books)..where((b) => b.id.equals(id))).getSingle();
      final e = (jsonDecode(row.userEditedFields) as List).cast<String>().toSet()..addAll(edited);
      final cols = changes
          .copyWith(userEditedFields: Value(jsonEncode(e.toList()..sort())), updatedAt: Value(DateTime.now()))
          .toColumns(true);
      if (from != null) {
        final was = from.toColumns(false);
        cols.removeWhere((k, v) => k != 'updated_at' && k != 'user_edited_fields' && v is Variable && was[k] is Variable && v.value == (was[k]! as Variable).value);
      }
      await (db.update(db.books)..where((b) => b.id.equals(id))).write(RawValuesInsertable(cols));
    });
  }

  /// País e ano da obra em vários livros de uma vez. Só preenche o que está vazio:
  /// o que a pessoa informou não é trocado, a não ser nos livros de [byHand], que
  /// ela mesma acabou de corrigir. O desfazer devolve só os campos que
  /// mudaram aqui: o que se digitou depois continua.
  Future<Undo> fillOrigins(Map<int, (String?, int?)> found, {Set<int> byHand = const {}}) => db.transaction(() async {
        final back = <int, BooksCompanion>{};
        for (final MapEntry(key: id, value: (country, year)) in found.entries) {
          final b = await (db.select(db.books)..where((x) => x.id.equals(id))).getSingleOrNull();
          if (b == null) continue;
          final own = byHand.contains(id);
          final toCountry = own ? country : b.originCountry ?? country, toYear = own ? year : b.originalYear ?? year;
          await updateBook(id, BooksCompanion(originCountry: Value(toCountry), originalYear: Value(toYear)));
          back[id] = BooksCompanion(
              originCountry: toCountry == b.originCountry ? const Value.absent() : Value(b.originCountry),
              originalYear: toYear == b.originalYear ? const Value.absent() : Value(b.originalYear));
        }
        return () => db.transaction(() async {
              for (final e in back.entries) {
                await updateBook(e.key, e.value);
              }
            });
      });

  /// Troca a capa (ou tira, com `null`). O arquivo antigo sai na próxima limpeza
  /// ([sweepCovers]): até lá, um desfazer ainda pode precisar dele. Escolha do
  /// usuário: as buscas automáticas deixam de mexer na capa deste livro.
  Future<void> setCover(int bookId, CoverImageData? cover) async {
    final cs = covers;
    if (cs == null) throw StateError('CoverStore indisponível');
    final rel = cover == null ? null : await cs.save(bookId, cover);
    await updateBook(bookId, BooksCompanion(coverFile: Value(rel), coverColor: const Value(null)), edited: {BookRepository.coverField});
  }

  /// A nota do livro. Fica na leitura mais recente, a que está aberta ou a que se
  /// largou inclusive; as de antes continuam com a sua. Tirar a nota (nulo) tira a que
  /// se vê, e volta a valer a da leitura anterior que tem uma.
  Future<void> setRating(int id, double? rating) => db.transaction(() async {
        final reads = await _readsOf(id);
        final on = rating != null ? reads.lastOrNull : reads.where((r) => r.rating != null).lastOrNull;
        if (on != null) return setReadRating(on.id, rating);
        await updateBook(id, BooksCompanion(rating: Value(rating)));
      });

  /// A nota de uma leitura, e só dela.
  Future<void> setReadRating(int readId, double? rating) => db.transaction(() async {
        final r = await (db.select(db.reads)..where((x) => x.id.equals(readId))).getSingleOrNull();
        if (r == null) return;
        await (db.update(db.reads)..where((x) => x.id.equals(readId))).write(ReadsCompanion(rating: Value(rating)));
        await _syncRating(r.bookId, orNone: true);
      });

  /// A nota do livro é a da leitura mais recente que tem uma. Sem nenhuma, o livro
  /// guarda a que já tinha, a não ser que a pessoa a tenha acabado de tirar ([orNone]).
  Future<void> _syncRating(int bookId, {bool orNone = false}) async {
    final last = (await _readsOf(bookId)).where((r) => r.rating != null).lastOrNull?.rating;
    if (last != null || orNone) await updateBook(bookId, BooksCompanion(rating: Value(last)));
  }

  /// Em que exemplar se lê ou se leu: print | digital | both; nulo = não se disse.
  Future<void> setReadMedium(int readId, String? medium) =>
      (db.update(db.reads)..where((x) => x.id.equals(readId))).write(ReadsCompanion(medium: Value(medium)));

  /// A cor da lombada dita pela pessoa; nulo = volta a ser a da capa.
  Future<void> setSpineColor(int bookId, int? argb) => updateBook(bookId, BooksCompanion(spineColor: Value(argb)));

  /// Diz de vários livros se são da pessoa, no papel ([print]) e na tela ([digital]:
  /// 'kindle', 'other' ou nulo). A situação de leitura não muda; o que não foi dito
  /// fica como está. Quem não tem o impresso não o tem na estante: o lugar é liberado.
  Future<Undo> setPossession(Iterable<int> ids, {bool? print, Value<String?> digital = const Value.absent()}) =>
      undoableAll(ids, () => db.transaction(() async {
            if (print == false) {
              for (final id in ids) {
                await removeLocation(id);
              }
              await (db.update(db.books)..where((b) => b.id.isIn(ids))).write(const BooksCompanion(acquisition: Value('none'), dueAt: Value(null)));
            } else if (print == true) {
              // Comprado continua comprado.
              await (db.update(db.books)..where((b) => b.id.isIn(ids) & b.acquisition.isNotIn(['owned', 'purchased'])))
                  .write(const BooksCompanion(acquisition: Value('owned'), dueAt: Value(null)));
            }
            if (digital.present) await (db.update(db.books)..where((b) => b.id.isIn(ids))).write(BooksCompanion(digital: digital));
          }));

  /// Cor dominante da capa, calculada em segundo plano (não é edição do usuário).
  Future<void> setCoverColors(Map<int, int> argbByBook) => db.batch((b) {
        for (final e in argbByBook.entries) {
          b.update(db.books, BooksCompanion(coverColor: Value(e.value)), where: (t) => t.id.equals(e.key));
        }
      });

  // ── desfazer ────────────────────────────────────────────────────────────
  /// Cópia de um livro com tudo o que depende dele (leituras, sessões, notas,
  /// tags, coleções, lugar na estante, empréstimos).
  Future<BookMemento?> capture(int bookId) => db.transaction(() async {
        final book = await (db.select(db.books)..where((b) => b.id.equals(bookId))).getSingleOrNull();
        if (book == null) return null;
        final tagIds = [for (final t in await (db.select(db.bookTags)..where((t) => t.bookId.equals(bookId))).get()) t.tagId];
        return BookMemento(
          book: book,
          reads: await (db.select(db.reads)..where((r) => r.bookId.equals(bookId))).get(),
          sessions: await (db.select(db.readingSessions)..where((r) => r.bookId.equals(bookId))).get(),
          marks: await (db.select(db.pageMarks)..where((r) => r.bookId.equals(bookId))).get(),
          notes: await (db.select(db.notes)..where((r) => r.bookId.equals(bookId))).get(),
          loans: await (db.select(db.loans)..where((r) => r.bookId.equals(bookId))).get(),
          skoob: await (db.select(db.skoobEntries)..where((r) => r.bookId.equals(bookId))).get(),
          tags: [for (final t in await (db.select(db.tags)..where((t) => t.id.isIn(tagIds))).get()) t.name],
          collections: await (db.select(db.collectionBooks)..where((c) => c.bookId.equals(bookId))).get(),
          location: await (db.select(db.bookLocations)..where((l) => l.bookId.equals(bookId))).getSingleOrNull(),
          pending: book.isbn13 == null
              ? null
              : await (db.select(db.pendingLookups)..where((l) => l.isbn13.equals(book.isbn13!))).getSingleOrNull(),
        );
      });

  /// Devolve o livro exatamente ao estado da cópia (mesmos ids).
  Future<void> restoreMemento(BookMemento m) => db.transaction(() async {
        final id = m.book.id;
        await removeLocation(id);
        await (db.delete(db.books)..where((b) => b.id.equals(id))).go();
        await db.into(db.books).insert(m.book);
        for (final r in m.reads) {
          await db.into(db.reads).insert(r);
        }
        for (final r in m.sessions) {
          await db.into(db.readingSessions).insert(r);
        }
        for (final r in m.marks) {
          await db.into(db.pageMarks).insert(r);
        }
        for (final r in m.notes) {
          await db.into(db.notes).insert(r);
        }
        for (final r in m.loans) {
          await db.into(db.loans).insert(r);
        }
        for (final r in m.skoob) {
          await db.into(db.skoobEntries).insert(r);
        }
        await setBookTags(id, m.tags);
        for (final c in m.collections) {
          final exists = await (db.select(db.collections)..where((x) => x.id.equals(c.collectionId))).getSingleOrNull();
          if (exists != null) await db.into(db.collectionBooks).insert(c, mode: InsertMode.insertOrIgnore);
        }
        final loc = m.location;
        if (loc != null && await (db.select(db.shelves)..where((x) => x.id.equals(loc.shelfId))).getSingleOrNull() != null) {
          await _putOnShelf(id, loc.shelfId, position: loc.position, pose: loc.pose);
        }
        if (m.pending != null) await db.into(db.pendingLookups).insertOnConflictUpdate(m.pending!);
      });

  /// Executa [action] sobre o livro e devolve como desfazer. Desfazer tira só o que
  /// a ação fez: uma nota escrita depois dela, ou um dado que a internet trouxe
  /// nesse meio-tempo, continua lá.
  Future<Undo> undoable(int bookId, Future<void> Function() action) => undoableAll([bookId], action);

  /// A mesma situação para vários livros, de uma vez só: a lista muda junta.
  Future<Undo> setStatusAll(List<int> ids, BookStatus target) => undoableAll(ids, () => db.transaction(() async {
        for (final id in ids) {
          await setStatus(id, target);
        }
      }));

  /// Como [undoable], para vários livros: ou tudo volta, ou nada.
  Future<Undo> undoableAll(Iterable<int> bookIds, Future<void> Function() action) async {
    final before = [for (final id in bookIds) ?await capture(id)];
    await action();
    final after = {for (final m in before) m.book.id: await capture(m.book.id)};
    return () => db.transaction(() async {
          final back = <BookMemento>[];
          for (final m in before) {
            final was = after[m.book.id], now = await capture(m.book.id);
            // Excluído depois da ação: quem o traz de volta é o desfazer da exclusão.
            if (was != null && now == null) continue;
            back.add(was == null || now == null ? m : m.without(was, now));
          }
          // Tira todos do lugar antes: cada um volta à posição que tinha.
          for (final m in back) {
            await removeLocation(m.book.id);
          }
          back.sort((a, b) => (a.location?.position ?? 0).compareTo(b.location?.position ?? 0));
          for (final m in back) {
            await restoreMemento(m);
          }
        });
  }

  /// O arquivo da capa fica no disco até a próxima limpeza ([sweepCovers]),
  /// para que desfazer devolva o livro com a capa.
  Future<Undo> deleteBook(int id) => undoable(id, () => db.transaction(() async {
        await removeLocation(id); // fecha o espaço na prateleira
        final isbn = (await (db.select(db.books)..where((x) => x.id.equals(id))).getSingleOrNull())?.isbn13;
        await (db.delete(db.books)..where((x) => x.id.equals(id))).go();
        // A consulta em espera continua valendo se há outro exemplar com o mesmo ISBN.
        if (isbn != null && (await (db.select(db.books)..where((x) => x.isbn13.equals(isbn))..limit(1)).get()).isEmpty) {
          await (db.delete(db.pendingLookups)..where((x) => x.isbn13.equals(isbn))).go();
        }
      }));

  /// Apaga vários livros; desfazer devolve todos.
  Future<Undo> deleteBooks(List<int> ids) async {
    final undos = <Undo>[];
    await db.transaction(() async {
      for (final id in ids) {
        undos.add(await deleteBook(id));
      }
    });
    return () => db.transaction(() async {
          for (final u in undos.reversed) {
            await u();
          }
        });
  }

  // ── histórico do Skoob ──────────────────────────────────────────────────
  /// Guarda os registros de cada livro: ou todos, ou nenhum. Só acrescenta; nada do
  /// que o livro já tinha é lido, mudado ou apagado. Devolve quantos entraram.
  Future<int> importSkoob(Map<int, List<SkoobRecord>> byBook, {required String hash, DateTime? at}) => db.transaction(() async {
        // O banco guarda segundos: a hora da importação é a mesma na ida e na volta.
        final now = (at ?? DateTime.now()).copyWith(millisecond: 0, microsecond: 0);
        Future<int> count() async => (await db.customSelect('SELECT COUNT(*) AS n FROM skoob_entries').getSingle()).read<int>('n');
        final before = await count();
        var n = 0;
        for (final e in byBook.entries) {
          for (final (i, r) in e.value.indexed) {
            await db.into(db.skoobEntries).insert(SkoobEntriesCompanion.insert(
                  bookId: e.key,
                  fileHash: hash,
                  importedAt: now,
                  position: Value(i),
                  day: Value(r.day),
                  time: Value(r.time),
                  whenText: Value(r.whenText),
                  page: Value(r.page),
                  pages: Value(r.pages),
                  percent: Value(r.percent),
                  status: Value(r.status),
                  reaction: Value(r.reaction),
                  comment: Value(r.comment),
                  partial: Value(r.partial),
                  note: Value(r.note),
                ));
            n++;
          }
        }
        if (await count() - before != n) throw StateError('A importação saiu incompleta.');
        return n;
      });

  /// Apaga registros que vieram do Skoob; desfazer devolve os de livros que ainda existem.
  Future<Undo> deleteSkoob(Iterable<SkoobRow> rows) async {
    final all = rows.toList();
    await (db.delete(db.skoobEntries)..where((r) => r.id.isIn([for (final r in all) r.id]))).go();
    return () => db.transaction(() async {
          for (final r in all) {
            if (await (db.select(db.books)..where((b) => b.id.equals(r.bookId))).getSingleOrNull() == null) continue;
            await db.into(db.skoobEntries).insert(r, mode: InsertMode.insertOrIgnore);
          }
        });
  }

  /// Remove do disco as capas que nenhum livro usa. Só na abertura do app e com
  /// livros carregados: um banco vazio por engano não pode levar as capas junto.
  Future<int> sweepCovers({DateTime? now}) async {
    final cs = covers;
    if (cs == null || _snap.books.isEmpty) return 0;
    return cs.deleteOrphans({for (final b in _snap.books) ?b.coverFile}, now: now);
  }

  /// Livros cujo arquivo de capa sumiu (o que volta pela nuvem do Android vem
  /// sem as imagens): a capa volta a ser procurada pelo ISBN.
  Future<int> forgetMissingCovers() async {
    final cs = covers;
    if (cs == null) return 0;
    final gone = <BookRow>[];
    for (final b in _snap.books) {
      if (b.coverFile != null && !await cs.resolve(b.coverFile!).exists()) gone.add(b);
    }
    if (gone.isEmpty) return 0;
    await db.transaction(() async {
      for (final b in gone) {
        final edited = BookRepository.decodeList(b.userEditedFields)..remove(BookRepository.coverField);
        await (db.update(db.books)..where((x) => x.id.equals(b.id)))
            .write(BooksCompanion(coverFile: const Value(null), userEditedFields: Value(jsonEncode(edited))));
        if (b.isbn13 == null) continue;
        await db.into(db.pendingLookups).insert(PendingLookupsCompanion.insert(isbn13: b.isbn13!, nextTryAt: DateTime.now()),
            mode: InsertMode.insertOrIgnore);
      }
    });
    return gone.length;
  }

  // ── leituras ────────────────────────────────────────────────────────────
  Future<void> setStatus(int bookId, BookStatus target, {DateTime? now}) async {
    final t = now ?? DateTime.now();
    await db.transaction(() async {
      final reads = await _readsOf(bookId);
      final last = reads.isEmpty ? null : reads.last;
      final book = await (db.select(db.books)..where((b) => b.id.equals(bookId))).getSingle();
      // Vem sempre depois da anterior: a que terminou "hoje", sem hora, está
      // guardada ao meio-dia, que pode ainda não ter chegado.
      final from = last == null || t.isAfter(last.startedAt) ? t : last.startedAt.add(const Duration(seconds: 1));
      // Marcada de uma vez como lida, do começo nada se disse.
      Future<int> newRead(String status) => db.into(db.reads).insert(
          ReadsCompanion.insert(bookId: bookId, status: status, startedAt: from, startKnown: Value(status == 'reading')));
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
          // Quem leu até o fim não abandonou: a leitura terminada fica como está.
          if (target == BookStatus.gaveUp && last?.status == 'done') return;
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
            startedAt: last?.id == id ? Value(startFor(last!.startedAt, t) ?? t) : const Value.absent(),
            startKnown: last?.id == id && startFor(last!.startedAt, t) == null ? const Value(false) : const Value.absent(),
            finishedAt: Value(t),
            currentPage: Value(page),
          ));
          // Nota dada antes de haver leitura: é desta, a primeira.
          if (reads.length < 2 && target == BookStatus.done) await db.rateReads([bookId]);
          await clearWish();
        case BookStatus.notStarted:
          if (last != null) await _dropRead(last.id);
          await (db.update(db.books)..where((b) => b.id.equals(bookId)))
              .write(const BooksCompanion(wishlist: Value(false)));
        case BookStatus.wishlist:
          // Um livro já começado ou lido tem história: querer reler é outra coisa.
          if (reads.isNotEmpty) return;
          await (db.update(db.books)..where((b) => b.id.equals(bookId)))
              .write(const BooksCompanion(wishlist: Value(true)));
      }
    });
  }

  /// Apaga uma leitura. O que a pessoa escreveu no diário fica no livro, sem
  /// contar em nenhuma estatística; o resto vai junto.
  Future<void> _dropRead(int readId) => db.transaction(() async {
        for (final x in await (db.select(db.readingSessions)..where((x) => x.readId.equals(readId) & (x.comment.isNotNull() | x.mood.isNotNull() | x.quote.isNotNull()))).get()) {
          await db.into(db.pageMarks).insert(PageMarksCompanion.insert(
              bookId: x.bookId,
              at: x.startedAt.add(Duration(seconds: x.seconds)),
              fromPage: x.endPage,
              toPage: x.endPage,
              percent: Value(x.percent),
              comment: Value(x.comment),
              mood: Value(x.mood),
              quote: Value(x.quote)));
        }
        await (db.delete(db.pageMarks)..where((m) => m.readId.equals(readId) & m.comment.isNull() & m.mood.isNull() & m.quote.isNull())).go();
        final book = (await (db.select(db.reads)..where((r) => r.id.equals(readId))).getSingleOrNull())?.bookId;
        await (db.delete(db.reads)..where((r) => r.id.equals(readId))).go();
        if (book != null) await _syncRating(book);
      });

  static String? _words(String? comment) => switch (comment?.trim()) { null || '' => null, final c => c };

  /// Muda o que está escrito no diário; vazio tira o comentário e deixa o
  /// progresso. De uma leitura já apagada, sem comentário nem Gostômetro, não sobra
  /// nada a mostrar: some o registro. [quote]: o trecho do livro que ele acompanha.
  Future<Undo> setMarkComment(PageMarkRow m, String? comment, {String? quote}) => undoable(m.bookId, () async {
        final c = _words(comment), q = _words(quote);
        if (c == null && q == null && m.readId == null && m.mood == null) {
          await (db.delete(db.pageMarks)..where((x) => x.id.equals(m.id))).go();
        } else {
          await (db.update(db.pageMarks)..where((x) => x.id.equals(m.id))).write(PageMarksCompanion(comment: Value(c), quote: Value(q)));
        }
      });

  Future<Undo> setSessionComment(SessionRow x, String? comment, {String? quote}) => undoable(
      x.bookId,
      () => (db.update(db.readingSessions)..where((s) => s.id.equals(x.id)))
          .write(ReadingSessionsCompanion(comment: Value(_words(comment)), quote: Value(_words(quote)))));

  /// Muda ou tira (nulo) o Gostômetro de um registro já feito.
  Future<Undo> setMarkMood(PageMarkRow m, int? mood) => undoable(m.bookId, () async {
        if (mood == null && m.readId == null && m.comment == null && m.quote == null) {
          await (db.delete(db.pageMarks)..where((x) => x.id.equals(m.id))).go();
        } else {
          await (db.update(db.pageMarks)..where((x) => x.id.equals(m.id))).write(PageMarksCompanion(mood: Value(mood)));
        }
      });

  Future<Undo> setSessionMood(SessionRow x, int? mood) => undoable(
      x.bookId, () => (db.update(db.readingSessions)..where((s) => s.id.equals(x.id))).write(ReadingSessionsCompanion(mood: Value(mood))));

  /// Conclui a leitura em andamento e guarda, no mesmo momento, o que a pessoa
  /// escreveu ao chegar ao fim e o quanto estava gostando.
  Future<void> finishWith(int bookId, {DateTime? now, int? percent, String? comment, int? mood, String? quote}) => db.transaction(() async {
        final t = now ?? DateTime.now();
        await setStatus(bookId, BookStatus.done, now: t);
        final c = _words(comment), q = _words(quote);
        if (c == null && q == null && mood == null) return;
        final r = await _latestRead(bookId);
        await db.into(db.pageMarks).insert(PageMarksCompanion.insert(
            readId: Value(r.id), bookId: bookId, at: t, fromPage: r.currentPage, toPage: r.currentPage, percent: Value(percent), comment: Value(c), mood: Value(mood), quote: Value(q)));
      });

  /// Atualiza a página atual; ao chegar na última página conclui a leitura.
  /// [logMark]: registra o avanço com data (as sessões já têm a sua; por isso
  /// `addSession` passa `false`). [undated]: páginas que o usuário já tinha lido
  /// antes de o livro entrar no app — contam no progresso, não no dia.
  /// [percent]: a pessoa registrou em %, e assim fica no diário; sem o número de
  /// páginas do livro, a página não muda. [comment]: o que ela escreveu; [mood]: o
  /// quanto está gostando. Cada
  /// chamada acrescenta um registro: nenhum anterior é alterado.
  Future<void> setCurrentPage(int bookId, int page, {DateTime? now, bool logMark = true, bool undated = false, int? percent, String? comment, int? mood, String? quote}) =>
      db.transaction(() async {
        final book = await (db.select(db.books)..where((b) => b.id.equals(bookId))).getSingleOrNull();
        if (book == null) return;
        final reads = await (db.select(db.reads)..where((r) => r.bookId.equals(bookId))).get();
        if (reads.isEmpty || reads.every((r) => r.status == 'done' || r.status == 'gaveUp')) {
          await setStatus(bookId, BookStatus.reading, now: now);
        }
        final last = await _latestRead(bookId);
        final total = book.pageCount;
        final at = percent == null ? page : (total == null ? last.currentPage : pageAt(percent, total));
        final p = at < 0 ? 0 : (total != null && at > total ? total : at);
        final words = _words(comment), cited = _words(quote);
        if (logMark && (p != last.currentPage || percent != null || words != null || cited != null || mood != null)) {
          await db.into(db.pageMarks).insert(PageMarksCompanion.insert(
              readId: Value(last.id),
              bookId: bookId,
              at: now ?? DateTime.now(),
              fromPage: last.currentPage,
              toPage: p,
              undated: Value(undated),
              percent: Value(percent),
              comment: Value(words),
              mood: Value(mood),
              quote: Value(cited)));
        }
        await (db.update(db.reads)..where((r) => r.id.equals(last.id))).write(ReadsCompanion(
            currentPage: Value(p), status: last.status == 'paused' ? const Value('reading') : const Value.absent()));
        if (total != null && p >= total || percent != null && percent >= 100) await setStatus(bookId, BookStatus.done, now: now);
      });

  /// Conclui a leitura em andamento quando do fim só se sabe o ano ([yearOnly]) ou
  /// nem isso ([at] nulo). Com [start], também o começo é o que a pessoa disse. Sem
  /// leitura em andamento, registra uma leitura passada.
  Future<void> finishRead(int bookId, {DateTime? at, bool yearOnly = false, DateTime? start}) => db.transaction(() async {
        final reads = await _readsOf(bookId);
        if (!reads.any(isOpen)) {
          return addPastRead(bookId, finishedAt: at, yearOnly: yearOnly, startedAt: start);
        }
        final open = await _latestRead(bookId);
        await setStatus(bookId, BookStatus.done, now: at);
        if (at == null || yearOnly || start != null) {
          await updateReadDates(open.id, start ?? (startKnown(open) ? open.startedAt : null), at, yearOnly: yearOnly);
        }
      });

  /// Leitura feita fora do app (livro cadastrado já lido). [finishedAt] nulo =
  /// "não lembro quando": conta nos totais, mas em nenhum mês ou ano. Com
  /// [yearOnly], conta no ano de [finishedAt], mas em nenhum mês ou dia. [startedAt]
  /// vale por si: pode-se lembrar quando começou, e não quando terminou.
  Future<void> addPastRead(int bookId, {DateTime? finishedAt, bool yearOnly = false, DateTime? startedAt}) => db.transaction(() async {
        final book = await (db.select(db.books)..where((b) => b.id.equals(bookId))).getSingleOrNull();
        if (book == null) return;
        // Sem data nenhuma, ela vem depois da última que já se leu.
        final before = startedAt == null && finishedAt == null ? (await _readsOf(bookId)).where((r) => !isOpen(r)).lastOrNull : null;
        final (:from, :known) = _start(startedAt, finishedAt, anchor: before?.startedAt);
        await db.into(db.reads).insert(ReadsCompanion.insert(
              bookId: bookId,
              status: 'done',
              startedAt: from,
              startKnown: Value(known),
              finishedAt: Value(finishedAt),
              currentPage: Value(book.pageCount ?? 0),
              yearOnly: Value(yearOnly && finishedAt != null),
            ));
        await (db.update(db.books)..where((b) => b.id.equals(bookId)))
            .write(const BooksCompanion(wishlist: Value(false)));
        final all = await _readsOf(bookId);
        if (all.length == 1) await db.rateReads([bookId]);
      });

  /// As leituras do livro, da primeira à mais recente (ver [compareReads]).
  Future<List<ReadRow>> _readsOf(int bookId) async =>
      await (db.select(db.reads)..where((r) => r.bookId.equals(bookId))).get()..sort(compareReads);
  Future<ReadRow> _latestRead(int bookId) async => (await _readsOf(bookId)).last;

  /// Como guardar um começo que se sabe ou não. Sem ele, a leitura se ordena pelo
  /// término; sem nenhum dos dois, por [anchor], ou vem antes de todas.
  static ({DateTime from, bool known}) _start(DateTime? start, DateTime? end, {DateTime? anchor}) {
    final from = start == null || end == null ? start : startFor(start, end);
    return (from: from ?? end ?? anchor ?? kUnknownDate, known: from != null);
  }

  /// Volta a uma leitura abandonada, de onde parou.
  Future<void> resumeRead(int readId) => (db.update(db.reads)..where((r) => r.id.equals(readId)))
      .write(const ReadsCompanion(status: Value('reading'), finishedAt: Value(null), yearOnly: Value(false)));

  /// Começa outra leitura de um livro já lido (ou largado): um ciclo novo, com as
  /// próprias datas, o próprio progresso e o próprio diário. Os anteriores não
  /// mudam. [startedAt] nulo = não se sabe quando começou. Se já há uma leitura
  /// aberta, é nela que se continua.
  Future<void> startReread(int bookId, {DateTime? startedAt}) => db.transaction(() async {
        final reads = await _readsOf(bookId);
        if (reads.any(isOpen)) return;
        final (:from, :known) = _start(startedAt, null, anchor: DateTime.now());
        await db.into(db.reads).insert(ReadsCompanion.insert(bookId: bookId, status: 'reading', startedAt: from, startKnown: Value(known)));
        await (db.update(db.books)..where((b) => b.id.equals(bookId))).write(const BooksCompanion(wishlist: Value(false)));
      });

  /// Muda o começo e o fim de uma leitura, e só dela. Cada um vale por si: nulo =
  /// não se sabe. Com [yearOnly], de [finishedAt] só vale o ano.
  Future<void> updateReadDates(int readId, DateTime? startedAt, DateTime? finishedAt, {bool yearOnly = false}) => db.transaction(() async {
        final old = await (db.select(db.reads)..where((r) => r.id.equals(readId))).getSingleOrNull();
        final (:from, :known) = _start(startedAt, finishedAt, anchor: old?.startedAt);
        await (db.update(db.reads)..where((r) => r.id.equals(readId))).write(ReadsCompanion(
            startedAt: Value(from), startKnown: Value(known), finishedAt: Value(finishedAt), yearOnly: Value(yearOnly && finishedAt != null)));
        // O comentário escrito ao terminar acompanha o término.
        if (old?.finishedAt case final was? when finishedAt != null) {
          await (db.update(db.pageMarks)..where((m) => m.readId.equals(readId) & m.at.equals(was) & m.fromPage.equalsExp(m.toPage)))
              .write(PageMarksCompanion(at: Value(finishedAt)));
        }
        // Com outra data, a mais recente pode ser outra.
        if (old != null) await _syncRating(old.bookId);
      });

  Future<Undo> deleteRead(ReadRow read) =>
      undoable(read.bookId, () => _dropRead(read.id));

  /// A leitura já encerrada de que faz parte uma sessão em [at]: a primeira que
  /// terminou depois dela. Do dia anotado sem hora (12:00), ou que já passou, vale
  /// o dia inteiro.
  static ReadRow? _closedReadAt(List<ReadRow> reads, DateTime at) {
    DateTime until(DateTime end) =>
        end == dayOf(end).add(const Duration(hours: 12)) || dayOf(end) != dayOf(DateTime.now()) ? addDays(dayOf(end), 1) : end;
    final closed = [for (final r in reads) if (r.finishedAt != null && at.isBefore(until(r.finishedAt!))) r]
      ..sort((a, b) => a.finishedAt!.compareTo(b.finishedAt!));
    if (closed.firstOrNull case final r?) return r;
    // De um dia que já passou, numa leitura de que não se sabe o fim: é dela, e não
    // o começo de outra.
    if (dayOf(at) == dayOf(DateTime.now())) return null;
    return reads.where((r) => r.status == 'done' && r.finishedAt == null && (!startKnown(r) || !dayOf(r.startedAt).isAfter(at))).lastOrNull;
  }

  /// Registra uma sessão de leitura (cronômetro ou manual). A de um dia em que o
  /// livro, hoje já lido, estava em leitura fica naquela leitura.
  Future<void> addSession(int bookId,
          {required DateTime startedAt, required int seconds, required int startPage, required int endPage, int? percent, String? comment, int? mood, String? quote}) =>
      db.transaction(() async {
        final book = await (db.select(db.books)..where((b) => b.id.equals(bookId))).getSingleOrNull();
        if (book == null) return;
        final reads = await _readsOf(bookId);
        final open = reads.where(isOpen).lastOrNull;
        final past = open != null && !dayOf(open.startedAt).isAfter(startedAt) ? null : _closedReadAt(reads, startedAt);
        if (open == null && past == null) await setStatus(bookId, BookStatus.reading, now: startedAt);
        final last = past ?? open ?? await _latestRead(bookId);
        await db.into(db.readingSessions).insert(ReadingSessionsCompanion.insert(
              readId: last.id,
              bookId: bookId,
              startedAt: startedAt,
              seconds: seconds,
              startPage: Value(startPage),
              endPage: Value(endPage),
              percent: Value(percent),
              comment: Value(_words(comment)),
              mood: Value(mood),
              quote: Value(_words(quote)),
            ));
        if (past != null) return; // a leitura já acabou: página e situação ficam como estão
        // Sessão antiga registrada depois não faz a página atual andar para trás.
        final newer = (await (db.select(db.readingSessions)..where((x) => x.readId.equals(last.id))).get())
                .any((x) => x.startedAt.isAfter(startedAt) && x.endPage > endPage) ||
            (await (db.select(db.pageMarks)..where((x) => x.readId.equals(last.id))).get())
                .any((x) => x.at.isAfter(startedAt.add(Duration(seconds: seconds))) && x.toPage > endPage);
        if ((endPage > 0 || percent != null) && !newer) {
          await setCurrentPage(bookId, endPage, now: startedAt.add(Duration(seconds: seconds)), logMark: false, percent: percent);
        }
      });

  Future<Undo> deleteSession(SessionRow x) => undoable(
      x.bookId,
      () => db.transaction(() async {
            await (db.delete(db.readingSessions)..where((s) => s.id.equals(x.id))).go();
            await _rewindPage(x.readId, x.endPage, x.startPage);
          }));

  Future<Undo> deleteMark(PageMarkRow x) => undoable(
      x.bookId,
      () => db.transaction(() async {
            await (db.delete(db.pageMarks)..where((s) => s.id.equals(x.id))).go();
            if (x.readId case final r?) await _rewindPage(r, x.toPage, x.fromPage);
          }));

  /// Apagado o registro que tinha levado a leitura até [to], ela volta a [from].
  Future<void> _rewindPage(int readId, int to, int from) async {
    final read = await (db.select(db.reads)..where((r) => r.id.equals(readId))).getSingleOrNull();
    if (read == null || read.status == 'done' || read.currentPage != to) return;
    await (db.update(db.reads)..where((r) => r.id.equals(readId))).write(ReadsCompanion(currentPage: Value(from)));
  }

  // ── empréstimos ─────────────────────────────────────────────────────────
  /// Empresta o livro a [person]. Um empréstimo em aberto por vez.
  Future<int> lend(int bookId, String person, {DateTime? at, DateTime? dueAt}) => db.transaction(() async {
        final who = person.trim();
        if (who.isEmpty) throw ArgumentError('Informe para quem.');
        final t = at ?? DateTime.now();
        await (db.update(db.loans)..where((l) => l.bookId.equals(bookId) & l.returnedAt.isNull()))
            .write(LoansCompanion(returnedAt: Value(t)));
        return db.into(db.loans).insert(
            LoansCompanion.insert(bookId: bookId, person: who, lentAt: t, dueAt: Value(dueAt)));
      });

  Future<void> returnLoan(int loanId, {DateTime? at}) => (db.update(db.loans)..where((l) => l.id.equals(loanId)))
      .write(LoansCompanion(returnedAt: Value(at ?? DateTime.now())));

  Future<void> reopenLoan(int loanId) => (db.update(db.loans)..where((l) => l.id.equals(loanId)))
      .write(const LoansCompanion(returnedAt: Value(null)));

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
  Future<Undo> deleteNote(int id) async {
    final row = await (db.select(db.notes)..where((n) => n.id.equals(id))).getSingleOrNull();
    await (db.delete(db.notes)..where((n) => n.id.equals(id))).go();
    return () async {
      if (row != null) await db.into(db.notes).insert(row, mode: InsertMode.insertOrIgnore);
    };
  }

  /// Grava o resultado de uma revisão (degrau e próxima data).
  Future<void> saveReview(int noteId, {required int level, required DateTime reviewedAt, required DateTime? nextAt}) =>
      (db.update(db.notes)..where((n) => n.id.equals(noteId))).write(NotesCompanion(
          reviewLevel: Value(level), reviewedAt: Value(reviewedAt), nextReviewAt: Value(nextAt)));

  /// Volta a nota inteira a um estado anterior (desfazer uma resposta da revisão).
  Future<void> restoreNote(NoteRow before) => db.update(db.notes).replace(before);

  /// Tira a nota da revisão ou a põe de volta, do começo.
  Future<void> setInReview(int noteId, bool on) => (db.update(db.notes)..where((n) => n.id.equals(noteId))).write(NotesCompanion(
      reviewLevel: Value(on ? 0 : kNeverReview), reviewedAt: const Value(null), nextReviewAt: const Value(null)));

  // ── tags e coleções ─────────────────────────────────────────────────────
  /// A tag com este nome. Se só há uma classificação que difere no acento ou na
  /// maiúscula, é ela: "morte" não cria outra ao lado de Morte.
  Future<int> _tagId(String name) async {
    // O nome é único: quase sempre é este, sem ler o vocabulário inteiro.
    final same = await (db.select(db.tags)..where((t) => t.name.equals(name))).getSingleOrNull();
    if (same != null) return same.id;
    final all = await db.select(db.tags).get();
    final f = fold(name);
    final t = all.where((t) => t.categoryId != null && fold(t.name) == f).firstOrNull;
    return t?.id ?? await db.into(db.tags).insert(TagsCompanion.insert(name: name));
  }

  /// Deixa o livro com estas tags e classificações, e só elas. As desativadas não
  /// aparecem para quem escolhe, então continuam ligadas ao livro.
  Future<void> setBookTags(int bookId, Iterable<String> names) => db.transaction(() async {
        final wanted = names.map((n) => n.trim()).where((n) => n.isNotEmpty).toSet();
        final gone = await db.customSelect(
          'SELECT t.id FROM tags t LEFT JOIN tag_categories c ON c.id = t.category_id LEFT JOIN tag_categories r ON r.id = c.parent_id '
          'WHERE t.hidden = 1 OR c.hidden = 1 OR r.hidden = 1',
        ).get();
        await (db.delete(db.bookTags)..where((t) => t.bookId.equals(bookId) & t.tagId.isNotIn([for (final r in gone) r.read<int>('id')]))).go();
        for (final n in wanted) {
          await db.into(db.bookTags).insert(BookTagsCompanion.insert(bookId: bookId, tagId: await _tagId(n)),
              mode: InsertMode.insertOrIgnore);
        }
        // Tag livre sem livro nenhum some; classificação é vocabulário e fica.
        await db.customUpdate('DELETE FROM tags WHERE category_id IS NULL AND NOT EXISTS (SELECT 1 FROM book_tags x WHERE x.tag_id = tags.id)',
            updates: {db.tags}, updateKind: UpdateKind.delete);
      });

  /// Marca (ou desmarca) a vontade de reler com a etiqueta que a pessoa já usa
  /// para isso; se ela usa uma coleção, o livro sai da que não vale mais.
  Future<void> setReread(int bookId, Reread? want) async {
    await db.transaction(() async {
      // Do banco, e não da cópia em memória: uma tag posta há um instante não pode sumir.
      final inside = [for (final c in await (db.select(db.collectionBooks)..where((x) => x.bookId.equals(bookId))).get()) c.collectionId];
      final kept = [for (final c in await (db.select(db.collections)..where((x) => x.id.isIn(inside))).get()) if (isRereadName(c.name)) c];
      final all = await db.select(db.tags).get();
      final has = {for (final t in await (db.select(db.bookTags)..where((x) => x.bookId.equals(bookId))).get()) t.tagId};
      final there = want != null && kept.any((c) => want.named(c.name));
      final name = want == null || there ? null : (all.where((t) => want.named(t.name)).firstOrNull?.name ?? want.label);
      for (final c in kept) {
        if (want != null && want.named(c.name)) continue;
        await (db.delete(db.collectionBooks)..where((x) => x.collectionId.equals(c.id) & x.bookId.equals(bookId))).go();
      }
      await setBookTags(bookId, [for (final t in all) if (has.contains(t.id) && !isRereadName(t.name)) t.name, ?name]);
    });
    await reload();
  }

  /// Criada à mão com o nome Favoritos, já é a do coração (se ainda não há outra).
  Future<int> createCollection(String name) => db.transaction(() async => db.into(db.collections).insert(CollectionsCompanion.insert(
      name: name.trim(),
      createdAt: DateTime.now(),
      kind: Value(isFavoritesName(name) && await _favorites() == null ? kFavoritesKind : null))));

  Future<CollectionRow?> _favorites() => (db.select(db.collections)
        ..where((c) => c.kind.equals(kFavoritesKind))
        ..limit(1))
      .getSingleOrNull();

  /// A coleção dos favoritos. Se ainda não há, adota a que já tem esse nome ou cria.
  Future<int> favoritesId({String name = kFavoritesName}) => db.transaction(() async {
        if (await _favorites() case final c?) return c.id;
        final same = (await db.select(db.collections).get()).where((c) => isFavoritesName(c.name)).firstOrNull;
        if (same == null) {
          final id = await createCollection(name);
          await (db.update(db.collections)..where((c) => c.id.equals(id))).write(const CollectionsCompanion(kind: Value(kFavoritesKind)));
          return id;
        }
        await (db.update(db.collections)..where((c) => c.id.equals(same.id))).write(const CollectionsCompanion(kind: Value(kFavoritesKind)));
        return same.id;
      });

  /// Marca (ou desmarca) livros como favoritos. Quem já está fica no seu lugar.
  Future<void> setFavorite(Iterable<int> bookIds, bool on) async {
    if (on) return addBooksToCollection(await favoritesId(), bookIds);
    if (await _favorites() case final c?) await removeFromCollection(c.id, bookIds);
  }

  Future<void> removeFromCollection(int id, Iterable<int> bookIds) =>
      (db.delete(db.collectionBooks)..where((c) => c.collectionId.equals(id) & c.bookId.isIn(bookIds))).go();

  /// Como ranking ou não. A ordem guardada não muda.
  Future<void> setCollectionRanked(int id, bool on) =>
      (db.update(db.collections)..where((c) => c.id.equals(id))).write(CollectionsCompanion(ranked: Value(on)));

  /// Do primeiro ao último lugar. Quem não está em [bookIds] fica depois, na ordem
  /// em que já estava.
  Future<Undo> orderCollection(int id, List<int> bookIds) => db.transaction(() async {
        final now = await (db.select(db.collectionBooks)
              ..where((c) => c.collectionId.equals(id))
              ..orderBy([(c) => OrderingTerm.asc(c.position), (c) => OrderingTerm.asc(c.bookId)]))
            .get();
        Future<void> write(Iterable<int> order) => db.batch((b) {
              for (final (i, book) in order.indexed) {
                b.update(db.collectionBooks, CollectionBooksCompanion(position: Value(i)),
                    where: ($CollectionBooksTable c) => c.collectionId.equals(id) & c.bookId.equals(book));
              }
            });
        final before = [for (final r in now) r.bookId];
        await write({...bookIds.where(before.contains), ...before});
        return () => write(before);
      });

  /// O lugar seguinte ao último.
  Future<int> _lastPosition(int id) async {
    final top = db.collectionBooks.position.max();
    final row = await (db.selectOnly(db.collectionBooks)
          ..addColumns([top])
          ..where(db.collectionBooks.collectionId.equals(id)))
        .getSingle();
    return (row.read(top) ?? -1) + 1;
  }

  Future<void> renameCollection(int id, String name) => (db.update(db.collections)
        ..where((c) => c.id.equals(id)))
      .write(CollectionsCompanion(name: Value(name.trim())));
  Future<Undo> deleteCollection(int id) async {
    final row = await (db.select(db.collections)..where((c) => c.id.equals(id))).getSingleOrNull();
    final books = await (db.select(db.collectionBooks)..where((c) => c.collectionId.equals(id))).get();
    await (db.delete(db.collections)..where((c) => c.id.equals(id))).go();
    return () => db.transaction(() async {
          if (row == null) return;
          await db.into(db.collections).insert(row);
          for (final b in books) {
            if (await (db.select(db.books)..where((x) => x.id.equals(b.bookId))).getSingleOrNull() != null) {
              await db.into(db.collectionBooks).insert(b);
            }
          }
        });
  }

  /// Põe vários livros numa coleção, no fim da ordem. Os que já estão nela ficam onde estão.
  Future<void> addBooksToCollection(int id, Iterable<int> bookIds) => db.transaction(() async {
        final at = await _lastPosition(id);
        for (final (i, b) in bookIds.indexed) {
          await db.into(db.collectionBooks)
              .insert(CollectionBooksCompanion.insert(collectionId: id, bookId: b, position: Value(at + i)), mode: InsertMode.insertOrIgnore);
        }
      });

  /// Acrescenta tags sem mexer nas que cada livro já tem.
  Future<void> addTags(Iterable<int> bookIds, Iterable<String> names) => db.transaction(() async {
        for (final n in names.map((n) => n.trim()).where((n) => n.isNotEmpty).toSet()) {
          final tag = await _tagId(n);
          for (final b in bookIds) {
            await db.into(db.bookTags)
                .insert(BookTagsCompanion.insert(bookId: b, tagId: tag), mode: InsertMode.insertOrIgnore);
          }
        }
      });

  /// Muda o nome de uma tag; se já existe outra com esse nome, as duas se juntam.
  Future<Undo> renameTag(int id, String name) async {
    final to = name.trim();
    final all = await db.select(db.tags).get();
    final other = all.where((t) => t.name == to).firstOrNull ??
        all.where((t) => t.id != id && t.categoryId != null && fold(t.name) == fold(to)).firstOrNull;
    if (to.isEmpty || other?.id == id) return () async {};
    if (other == null) {
      final was = all.firstWhere((t) => t.id == id).name;
      Future<void> put(String n) => (db.update(db.tags)..where((t) => t.id.equals(id))).write(TagsCompanion(name: Value(n)));
      await put(to);
      return () => put(was);
    }
    final books = await (db.select(db.bookTags)..where((t) => t.tagId.equals(id))).get();
    final had = {for (final t in await (db.select(db.bookTags)..where((t) => t.tagId.equals(other.id))).get()) t.bookId};
    final undo = await deleteTag(id);
    await addTags([for (final b in books) b.bookId], [to]);
    return () => db.transaction(() async {
          for (final b in books.where((b) => !had.contains(b.bookId))) {
            await (db.delete(db.bookTags)..where((t) => t.tagId.equals(other.id) & t.bookId.equals(b.bookId))).go();
          }
          await undo();
        });
  }

  Future<Undo> deleteTag(int id) async {
    final row = await (db.select(db.tags)..where((t) => t.id.equals(id))).getSingleOrNull();
    final books = await (db.select(db.bookTags)..where((t) => t.tagId.equals(id))).get();
    // As que faziam parte dela passam a fazer parte da que vinha acima.
    final under = await (db.select(db.tags)..where((t) => t.broaderId.equals(id))).get();
    Future<void> hang(int? on) => (db.update(db.tags)..where((t) => t.id.isIn([for (final u in under) u.id]))).write(TagsCompanion(broaderId: Value(on)));
    await db.transaction(() async {
      await hang(row?.broaderId);
      await (db.delete(db.bookTags)..where((t) => t.tagId.equals(id))).go();
      await (db.delete(db.tags)..where((t) => t.id.equals(id))).go();
    });
    return () => db.transaction(() async {
          if (row == null) return;
          final there = await (db.select(db.tags)..where((t) => t.name.equals(row.name))).getSingleOrNull();
          if (there == null) await db.into(db.tags).insert(row);
          await hang(there?.id ?? id);
          for (final b in books) {
            if (await (db.select(db.books)..where((x) => x.id.equals(b.bookId))).getSingleOrNull() == null) continue;
            await db.into(db.bookTags).insert(BookTagsCompanion.insert(bookId: b.bookId, tagId: there?.id ?? id), mode: InsertMode.insertOrIgnore);
          }
        });
  }

  // ── classificações ──────────────────────────────────────────────────────
  /// Põe e tira tags de vários livros. Desfazer volta só o que mudou aqui.
  Future<Undo> changeTags(Map<int, ({Set<int> add, Set<int> remove})> books) async {
    Future<void> link(int b, int t) => db.into(db.bookTags).insert(BookTagsCompanion.insert(bookId: b, tagId: t), mode: InsertMode.insertOrIgnore);
    Future<int> unlink(int b, int t) => (db.delete(db.bookTags)..where((x) => x.bookId.equals(b) & x.tagId.equals(t))).go();
    final put = <(int, int)>[], took = <(int, int)>[];
    await db.transaction(() async {
      final now = {for (final l in await (db.select(db.bookTags)..where((x) => x.bookId.isIn(books.keys))).get()) (l.bookId, l.tagId)};
      for (final MapEntry(key: b, value: v) in books.entries) {
        for (final t in v.add) {
          if (now.contains((b, t))) continue;
          await link(b, t);
          put.add((b, t));
        }
        for (final t in v.remove.difference(v.add)) {
          if (await unlink(b, t) > 0) took.add((b, t));
        }
      }
    });
    return () => db.transaction(() async {
          for (final (b, t) in put) {
            await unlink(b, t);
          }
          final live = {for (final x in await (db.select(db.books)..where((x) => x.id.isIn([for (final (b, _) in took) b]))).get()) x.id};
          final tags = {for (final x in await db.select(db.tags).get()) x.id};
          for (final (b, t) in took) {
            if (live.contains(b) && tags.contains(t)) await link(b, t);
          }
        });
  }

  /// Cria ou muda uma classificação. O nome já foi conferido por quem chama: não
  /// pode ser o de outra. Sem [categoryId], volta a ser tag livre.
  Future<int> saveTag({int? id, required String name, required int? categoryId, int? broaderId, String? hint, bool hidden = false}) async {
    final about = hint?.trim() ?? '';
    final row = TagsCompanion(
      name: Value(name.trim()),
      categoryId: Value(categoryId),
      broaderId: Value(categoryId == null ? null : broaderId),
      hint: Value(about.isEmpty ? null : about),
      hidden: Value(categoryId != null && hidden),
    );
    if (id != null) {
      await (db.update(db.tags)..where((t) => t.id.equals(id))).write(row);
      return id;
    }
    final last = await db.customSelect('SELECT coalesce(max(sort_order), 0) AS n FROM tags').getSingle();
    return db.into(db.tags).insert(row.copyWith(sortOrder: Value(last.read<int>('n') + 1)));
  }

  Future<int> saveCategory({int? id, required String name, int? parentId, bool hidden = false}) async {
    if (id != null) {
      await (db.update(db.tagCategories)..where((c) => c.id.equals(id))).write(TagCategoriesCompanion(name: Value(name.trim()), hidden: Value(hidden)));
      return id;
    }
    final last = await db.customSelect('SELECT coalesce(max(sort_order), 0) AS n FROM tag_categories').getSingle();
    return db.into(db.tagCategories).insert(TagCategoriesCompanion.insert(name: name.trim(), parentId: Value(parentId), sortOrder: Value(last.read<int>('n') + 1)));
  }

  /// Só categoria vazia se exclui: sem grupos e sem classificações.
  Future<void> deleteCategory(int id) => (db.delete(db.tagCategories)
        ..where((c) =>
            c.id.equals(id) &
            c.id.isNotInQuery(db.selectOnly(db.tags)..addColumns([db.tags.categoryId])..where(db.tags.categoryId.isNotNull())) &
            const CustomExpression<bool>('id NOT IN (SELECT parent_id FROM tag_categories WHERE parent_id IS NOT NULL)')))
      .go();

  /// Traz de volta o que veio com o app e foi excluído. O que existe não muda.
  Future<void> restoreVocabulary() => seedVocabulary(db);

  /// Grava uma série inteira: cada livro com o seu volume. Os que estavam em
  /// [was] e não estão em [volumes] saem dela.
  Future<Undo> saveSeries(String name, Map<int, double?> volumes, {String? was}) async {
    final before = [
      for (final b in await db.select(db.books).get())
        if (volumes.containsKey(b.id) || (was != null && b.seriesName?.trim() == was)) b,
    ];
    await db.transaction(() async {
      for (final b in before) {
        final on = volumes.containsKey(b.id);
        final edited = BookRepository.decodeList(b.userEditedFields).toSet()..add('seriesName');
        await (db.update(db.books)..where((x) => x.id.equals(b.id))).write(BooksCompanion(
          seriesName: Value(on ? name.trim() : null),
          seriesIndex: Value(on ? volumes[b.id] : null),
          userEditedFields: Value(jsonEncode(edited.toList()..sort())),
          updatedAt: Value(DateTime.now()),
        ));
      }
    });
    return () => db.transaction(() async {
          for (final b in before) {
            await (db.update(db.books)..where((x) => x.id.equals(b.id))).write(BooksCompanion(
              seriesName: Value(b.seriesName),
              seriesIndex: Value(b.seriesIndex),
              userEditedFields: Value(b.userEditedFields),
            ));
          }
        });
  }

  /// Tira nomes da lista de autores e os põe na de tradução. A pessoa confirmou
  /// cada um, então as consultas não mexem mais nesses campos.
  Future<Undo> moveToTranslators(Map<int, List<String>> names) async {
    final before = [for (final b in await db.select(db.books).get()) if (names.containsKey(b.id)) b];
    await db.transaction(() async {
      for (final b in before) {
        final moved = names[b.id]!;
        final writers = [for (final a in BookRepository.decodeList(b.authors)) if (!moved.contains(a)) a];
        if (writers.isEmpty) continue; // livro sem ninguém que o tenha escrito, não
        final edited = {...BookRepository.decodeList(b.userEditedFields), 'authors', 'translators'};
        await (db.update(db.books)..where((x) => x.id.equals(b.id))).write(BooksCompanion(
          authors: Value(jsonEncode(writers)),
          translators: Value(jsonEncode({...BookRepository.decodeList(b.translators), ...moved}.toList())),
          userEditedFields: Value(jsonEncode(edited.toList()..sort())),
          updatedAt: Value(DateTime.now()),
        ));
      }
    });
    return () => db.transaction(() async {
          for (final b in before) {
            await (db.update(db.books)..where((x) => x.id.equals(b.id))).write(BooksCompanion(
              authors: Value(b.authors),
              translators: Value(b.translators),
              userEditedFields: Value(b.userEditedFields),
            ));
          }
        });
  }

  /// Troca o autor que uma fonte errou pelo que as outras dizem. Quem traduziu só
  /// entra onde não havia ninguém. A pessoa confirmou: as consultas não mexem mais.
  Future<Undo> correctAuthors(Map<int, ({List<String> authors, List<String> translators})> names) async {
    final changed = <(BookRow, BookRow)>[];
    await db.transaction(() async {
      for (final b in await db.select(db.books).get()) {
        final to = names[b.id];
        if (to == null || to.authors.isEmpty) continue;
        final edited = BookRepository.decodeList(b.userEditedFields).toSet();
        final helpers = to.translators.isNotEmpty && BookRepository.decodeList(b.translators).isEmpty && !edited.contains('translators');
        final now = b.copyWith(
            authors: jsonEncode(to.authors),
            translators: helpers ? jsonEncode(to.translators) : b.translators,
            userEditedFields: jsonEncode({...edited, 'authors'}.toList()..sort()),
            updatedAt: DateTime.now());
        await _putNames(now);
        changed.add((b, now));
      }
    });
    return () => _backToNames(changed);
  }

  /// Estes autores estão resolvidos: o app não volta a perguntar por eles.
  Future<void> settleAuthors(Iterable<BookRow> books) => db.transaction(() async {
        final v = await (db.select(db.appSettings)..where((s) => s.key.equals(AuthorChecks.key))).getSingleOrNull();
        await putSetting(AuthorChecks.key, AuthorChecks.read(v?.value).settle(books).write());
      });

  Future<void> _putNames(BookRow b) => (db.update(db.books)..where((x) => x.id.equals(b.id))).write(BooksCompanion(
      authors: Value(b.authors), translators: Value(b.translators), userEditedFields: Value(b.userEditedFields), updatedAt: Value(b.updatedAt)));

  /// Desfaz uma troca de nomes sem mexer no que se tiver editado depois.
  Future<void> _backToNames(List<(BookRow, BookRow)> changed) => db.transaction(() async {
        for (final (was, then) in changed) {
          final b = await (db.select(db.books)..where((x) => x.id.equals(was.id))).getSingleOrNull();
          if (b == null) continue;
          await (db.update(db.books)..where((x) => x.id.equals(b.id))).write(BooksCompanion(
            authors: b.authors == then.authors ? Value(was.authors) : const Value.absent(),
            translators: b.translators == then.translators ? Value(was.translators) : const Value.absent(),
            userEditedFields: b.userEditedFields == then.userEditedFields ? Value(was.userEditedFields) : const Value.absent(),
          ));
        }
      });

  /// Muda o nome de quem escreveu (ou traduziu) em todos os livros. Se [to] já está na
  /// lista de um deles, fica uma vez só. É escolha da pessoa: as consultas não voltam
  /// ao nome de antes. Desfazer não mexe no que se tiver editado depois.
  Future<Undo> renameAuthor(String from, String to) async {
    final name = to.trim();
    if (name.isEmpty || name == from) return () async {};
    final changed = <(BookRow, BookRow)>[];
    await db.transaction(() async {
      for (final b in await db.select(db.books).get()) {
        final writers = BookRepository.decodeList(b.authors), helpers = BookRepository.decodeList(b.translators);
        if (!writers.contains(from) && !helpers.contains(from)) continue;
        List<String> swap(List<String> l) => {for (final a in l) a == from ? name : a}.toList();
        final edited = {...BookRepository.decodeList(b.userEditedFields), if (writers.contains(from)) 'authors', if (helpers.contains(from)) 'translators'};
        final now = b.copyWith(
            authors: jsonEncode(swap(writers)), translators: jsonEncode(swap(helpers)), userEditedFields: jsonEncode(edited.toList()..sort()), updatedAt: DateTime.now());
        await _putNames(now);
        changed.add((b, now));
      }
    });
    return () => _backToNames(changed);
  }

  /// Vários nomes de uma vez, de quem assina ou de editoras, numa gravação só. Um nome
  /// trocado aqui não é trocado de novo por outra linha da mesma lista.
  Future<Undo> renameNames(List<NameFix> fixes) async {
    final people = {for (final f in fixes) if (f.kind == NameKind.person) f.from: f.to};
    final houses = {for (final f in fixes) if (f.kind == NameKind.publisher) f.from: f.to};
    List<String> swap(List<String> l) => {for (final a in l) people[a] ?? a}.toList();
    final hit = [
      for (final b in _snap.books)
        if (houses.containsKey(b.publisher) || [..._snap.authorsOf(b), ..._snap.translatorsOf(b)].any(people.containsKey)) b.id,
    ];
    return undoableAll(hit, () => db.transaction(() async {
          for (final b in await (db.select(db.books)..where((x) => x.id.isIn(hit))).get()) {
            final writers = BookRepository.decodeList(b.authors), helpers = BookRepository.decodeList(b.translators);
            final a = writers.any(people.containsKey), t = helpers.any(people.containsKey), h = houses[b.publisher];
            await (db.update(db.books)..where((x) => x.id.equals(b.id))).write(BooksCompanion(
              authors: a ? Value(jsonEncode(swap(writers))) : const Value.absent(),
              translators: t ? Value(jsonEncode(swap(helpers))) : const Value.absent(),
              publisher: h == null ? const Value.absent() : Value(h),
              userEditedFields: Value(jsonEncode(
                  {...BookRepository.decodeList(b.userEditedFields), if (a) 'authors', if (t) 'translators', if (h != null) 'publisher'}.toList()..sort())),
              updatedAt: Value(DateTime.now()),
            ));
          }
        }));
  }

  /// O livro fica nestas coleções, e só nelas. Nas em que já estava, no mesmo lugar.
  Future<void> setBookCollections(int bookId, Set<int> ids) => db.transaction(() async {
        await (db.delete(db.collectionBooks)..where((c) => c.bookId.equals(bookId) & c.collectionId.isNotIn(ids))).go();
        for (final id in ids) {
          await addBooksToCollection(id, [bookId]);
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

  /// Apaga o móvel com as prateleiras; os livros continuam na biblioteca, sem
  /// lugar. Desfazer devolve tudo às mesmas posições.
  Future<Undo> deleteBookcase(int id) async {
    final row = await (db.select(db.bookcases)..where((b) => b.id.equals(id))).getSingleOrNull();
    final shelves = await (db.select(db.shelves)..where((s) => s.bookcaseId.equals(id))).get();
    final locs = await (db.select(db.bookLocations)..where((l) => l.shelfId.isIn([for (final s in shelves) s.id]))).get();
    await (db.delete(db.bookcases)..where((b) => b.id.equals(id))).go();
    return () => db.transaction(() async {
          if (row == null) return;
          await db.into(db.bookcases).insert(row);
          for (final s in shelves) {
            await db.into(db.shelves).insert(s);
          }
          await _restoreLocations(locs);
        });
  }

  /// Livro que nesse meio-tempo ganhou outro lugar (ou foi apagado) fica como está.
  Future<void> _restoreLocations(List<LocationRow> locs) async {
    final byShelf = <int, List<LocationRow>>{};
    for (final l in locs) {
      final free = await (db.select(db.bookLocations)..where((x) => x.bookId.equals(l.bookId))).getSingleOrNull() == null;
      final exists = await (db.select(db.books)..where((x) => x.id.equals(l.bookId))).getSingleOrNull() != null;
      if (free && exists) (byShelf[l.shelfId] ??= []).add(l);
    }
    for (final e in byShelf.entries) {
      e.value.sort((a, b) => a.position.compareTo(b.position));
      for (final l in e.value) {
        await assignLocation(l.bookId, e.key, position: l.position, pose: l.pose);
      }
    }
  }

  /// Nova ordem dos móveis / das prateleiras de um móvel.
  Future<void> reorderBookcases(List<int> ids) => db.transaction(() async {
        for (var i = 0; i < ids.length; i++) {
          await (db.update(db.bookcases)..where((b) => b.id.equals(ids[i]))).write(BookcasesCompanion(sortOrder: Value(i)));
        }
      });

  Future<void> reorderShelves(List<int> ids) => db.transaction(() async {
        for (var i = 0; i < ids.length; i++) {
          await (db.update(db.shelves)..where((b) => b.id.equals(ids[i]))).write(ShelvesCompanion(sortOrder: Value(i)));
        }
      });

  /// [up]: a fileira 1 embaixo, quando a estante ainda não diz.
  Future<int> addShelf(int bookcaseId, String label, {bool up = false}) => db.transaction(() async {
        final l = normalizeCode(label);
        if (l.isEmpty) throw ArgumentError('Rótulo da prateleira obrigatório.');
        final before = await _shelvesIn(bookcaseId);
        final id = await db.into(db.shelves).insert(ShelvesCompanion.insert(bookcaseId: bookcaseId, label: l, sortOrder: Value(before.length)));
        await _arrangeShelves(bookcaseId, ShelfGrid.direction(before) ?? up);
        return id;
      });

  Future<List<ShelfRow>> _shelvesIn(int bookcaseId) => (db.select(db.shelves)
        ..where((x) => x.bookcaseId.equals(bookcaseId))
        ..orderBy([(x) => OrderingTerm.asc(x.sortOrder), (x) => OrderingTerm.asc(x.label)]))
      .get();

  /// Guarda as prateleiras na ordem em que se veem: coluna por coluna, de cima para baixo.
  Future<void> _arrangeShelves(int bookcaseId, bool up) async {
    final now = await _shelvesIn(bookcaseId);
    // O sentido vem de fora: a que acabou de entrar está no fim e diria outra coisa.
    final spots = {for (final x in now) x.id: ShelfSpot.of(x.label)};
    final placed = [for (final x in now) if (spots[x.id] != null) x]
      ..sort((a, b) {
        final p = spots[a.id]!, q = spots[b.id]!;
        return p.column != q.column || !up ? p.compareTo(q) : q.compareTo(p);
      });
    await reorderShelves([for (final x in placed) x.id, for (final x in now) if (spots[x.id] == null) x.id]);
  }

  /// Põe a estante na forma pedida, de uma vez: [rename] troca rótulos, [add] cria e
  /// [remove] tira, e só tira a que está vazia. Desfazer devolve a forma de antes, sem
  /// mexer no lugar de nenhum livro.
  Future<Undo> shapeBookcase(int bookcaseId, {Map<int, String> rename = const {}, List<String> add = const [], Set<int> remove = const {}, required bool up}) async {
    late final List<ShelfRow> before;
    final made = <int>[];
    await db.transaction(() async {
      before = await _shelvesIn(bookcaseId);
      for (final id in remove) {
        if ((await _onShelf(id)).isEmpty) await (db.delete(db.shelves)..where((x) => x.id.equals(id))).go();
      }
      for (final e in rename.entries) {
        await (db.update(db.shelves)..where((x) => x.id.equals(e.key))).write(ShelvesCompanion(label: Value(normalizeCode(e.value))));
      }
      for (final l in add) {
        made.add(await db.into(db.shelves).insert(ShelvesCompanion.insert(bookcaseId: bookcaseId, label: normalizeCode(l), sortOrder: const Value(1 << 20))));
      }
      await _arrangeShelves(bookcaseId, up);
    });
    return () => db.transaction(() async {
          for (final id in made) {
            if ((await _onShelf(id)).isEmpty) await (db.delete(db.shelves)..where((x) => x.id.equals(id))).go();
          }
          final now = {for (final x in await _shelvesIn(bookcaseId)) x.id: x.label};
          for (final x in before) {
            // Uma criada nesse meio-tempo, já com livros, fica com o rótulo dela.
            if (now.entries.any((e) => e.key != x.id && e.value == x.label)) continue;
            await db.into(db.shelves).insertOnConflictUpdate(x);
          }
        });
  }

  Future<void> renameShelf(int id, String label) => db.transaction(() async {
        final row = await (db.select(db.shelves)..where((x) => x.id.equals(id))).getSingle();
        final up = ShelfGrid.direction(await _shelvesIn(row.bookcaseId)) ?? false;
        await (db.update(db.shelves)..where((s) => s.id.equals(id))).write(ShelvesCompanion(label: Value(normalizeCode(label))));
        await _arrangeShelves(row.bookcaseId, up);
      });

  Future<Undo> deleteShelf(int id) async {
    final row = await (db.select(db.shelves)..where((s) => s.id.equals(id))).getSingleOrNull();
    final locs = await _onShelf(id);
    await (db.delete(db.shelves)..where((s) => s.id.equals(id))).go();
    return () => db.transaction(() async {
          if (row == null) return;
          await db.into(db.shelves).insert(row);
          await _restoreLocations(locs);
        });
  }

  /// Aplica o resultado de catalogar/conferir uma prateleira: [ordered] fica
  /// nela, nesta ordem (livros de outras prateleiras são trazidos); o que estava
  /// nela e não foi visto vai para o fim ou, se estiver em [remove], perde o
  /// lugar. Atômico.
  Future<void> applyShelfOrder(int shelfId, List<int> ordered, {Set<int> remove = const {}}) => db.transaction(() async {
        for (final id in remove) {
          await removeLocation(id);
        }
        final wanted = <int>{...ordered};
        for (final id in wanted) {
          final loc = await (db.select(db.bookLocations)..where((l) => l.bookId.equals(id))).getSingleOrNull();
          if (loc?.shelfId != shelfId) await assignLocation(id, shelfId);
        }
        final rest = [for (final l in await _onShelf(shelfId)) if (!wanted.contains(l.bookId)) l.bookId];
        await _renumber(shelfId, [...wanted, ...rest]);
      });

  Future<List<LocationRow>> _onShelf(int shelfId) => (db.select(db.bookLocations)
        ..where((l) => l.shelfId.equals(shelfId))
        ..orderBy([(l) => OrderingTerm.asc(l.position)]))
      .get();

  /// Reescreve as posições 1..n da prateleira na ordem dada. Duas fases
  /// (negativos primeiro) para nunca violar o índice único (prateleira, posição).
  /// Só os que mudam de lugar são gravados.
  Future<void> _renumber(int shelfId, List<int> orderedBookIds) async {
    final was = {for (final l in await _onShelf(shelfId)) l.bookId: l.position};
    final moved = [for (final (i, id) in orderedBookIds.indexed) if (was[id] != i + 1) (id, i + 1)];
    for (final sign in const [-1, 1]) {
      for (final (id, at) in moved) {
        await (db.update(db.bookLocations)..where((l) => l.bookId.equals(id))).write(BookLocationsCompanion(position: Value(sign * at)));
      }
    }
  }

  /// Coloca o livro na prateleira. Sem [position] vai para o fim; com posição
  /// ocupada, os seguintes deslocam-se uma casa (inserção). Entra em pé, a não ser que
  /// se diga outra coisa em [pose] (veja `Pose`). Atômico.
  Future<void> assignLocation(int bookId, int shelfId, {int? position, String? pose}) => db.transaction(() async {
        await _putOnShelf(bookId, shelfId, position: position, pose: pose);
        // Está na estante: há um exemplar impresso.
        await (db.update(db.books)..where((b) => b.id.equals(bookId) & b.acquisition.equals('none')))
            .write(const BooksCompanion(acquisition: Value('owned')));
      });

  Future<void> _putOnShelf(int bookId, int shelfId, {int? position, String? pose}) => db.transaction(() async {
        await (db.delete(db.bookLocations)..where((l) => l.bookId.equals(bookId))).go();
        final current = (await _onShelf(shelfId)).map((l) => l.bookId).toList();
        final at = position == null ? current.length : (position - 1).clamp(0, current.length);
        await db.into(db.bookLocations)
            .insert(BookLocationsCompanion.insert(bookId: Value(bookId), shelfId: shelfId, position: 1 << 20, pose: Value(pose)));
        current.insert(at, bookId);
        await _renumber(shelfId, current);
      });

  Future<void> removeLocation(int bookId) => db.transaction(() async {
        final loc = await (db.select(db.bookLocations)..where((l) => l.bookId.equals(bookId))).getSingleOrNull();
        if (loc == null) return;
        await (db.delete(db.bookLocations)..where((l) => l.bookId.equals(bookId))).go();
        await _renumber(loc.shelfId, (await _onShelf(loc.shelfId)).map((l) => l.bookId).toList());
      });

  /// Diz como cada livro está na prateleira: em pé (nulo), deitado ou em cima dos
  /// outros. Ninguém muda de lugar.
  Future<Undo> setPoses(Map<int, String?> poses) => undoableAll(poses.keys, () => db.transaction(() async {
        for (final e in poses.entries) {
          await (db.update(db.bookLocations)..where((l) => l.bookId.equals(e.key))).write(BookLocationsCompanion(pose: Value(e.value)));
        }
      }));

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

/// Desfaz a última ação destrutiva.
typedef Undo = Future<void> Function();

/// Cópia de um livro e de tudo o que depende dele (ver [LibraryStore.capture]).
class BookMemento {
  final BookRow book;
  final List<ReadRow> reads;
  final List<SessionRow> sessions;
  final List<PageMarkRow> marks;
  final List<NoteRow> notes;
  final List<LoanRow> loans;
  final List<SkoobRow> skoob;
  final List<String> tags;

  /// Em que coleções está, e em que lugar de cada uma.
  final List<CollectionBookRow> collections;
  final LocationRow? location;
  final PendingRow? pending;
  const BookMemento({
    required this.book,
    required this.reads,
    required this.sessions,
    required this.marks,
    required this.notes,
    required this.loans,
    required this.skoob,
    required this.tags,
    required this.collections,
    required this.location,
    required this.pending,
  });

  /// Este estado (o de antes de uma ação) mais tudo o que mudou de [after] (logo
  /// depois dela) até [now]: o que se obtém tirando a ação, e só ela.
  BookMemento without(BookMemento after, BookMemento now) {
    Map<String, dynamic> row(Map<String, dynamic> a, Map<String, dynamic> b, Map<String, dynamic> c) =>
        {for (final k in a.keys) k: c[k] == b[k] ? a[k] : c[k]};
    List<T> rows<T>(List<T> a, List<T> b, List<T> c, int Function(T) id, Map<String, dynamic> Function(T) json, T Function(Map<String, dynamic>) of,
        {bool Function(T)? needed}) {
      final was = {for (final x in b) id(x): x}, here = {for (final x in c) id(x): x}, first = {for (final x in a) id(x)};
      return [
        for (final x in a)
          if (was[id(x)] == null) x else if (here[id(x)] case final h?) of(row(json(x), json(was[id(x)] as T), json(h))),
        for (final x in c)
          if (!first.contains(id(x)) && (was[id(x)] == null || (needed?.call(x) ?? false))) x,
      ];
    }

    List<T> set<T>(List<T> a, List<T> b, List<T> c) => {
          for (final x in a) if (!b.contains(x) || c.contains(x)) x,
          for (final x in c) if (!b.contains(x)) x,
        }.toList();

    final newSessions = rows(sessions, after.sessions, now.sessions, (r) => r.id, (r) => r.toJson(), SessionRow.fromJson);
    final newMarks = rows(marks, after.marks, now.marks, (r) => r.id, (r) => r.toJson(), PageMarkRow.fromJson);
    final merged = row(book.toJson(), after.book.toJson(), now.book.toJson());
    List<String> edited(BookRow b) => (jsonDecode(b.userEditedFields) as List).cast<String>();
    merged['userEditedFields'] = jsonEncode(set(edited(book), edited(after.book), edited(now.book))..sort());
    return BookMemento(
      book: BookRow.fromJson(merged),
      // A leitura que a ação começou fica, se já há registro novo nela.
      reads: rows(reads, after.reads, now.reads, (r) => r.id, (r) => r.toJson(), ReadRow.fromJson,
          needed: (r) => newSessions.any((x) => x.readId == r.id) || newMarks.any((x) => x.readId == r.id)),
      sessions: newSessions,
      marks: newMarks,
      notes: rows(notes, after.notes, now.notes, (r) => r.id, (r) => r.toJson(), NoteRow.fromJson),
      loans: rows(loans, after.loans, now.loans, (r) => r.id, (r) => r.toJson(), LoanRow.fromJson),
      skoob: rows(skoob, after.skoob, now.skoob, (r) => r.id, (r) => r.toJson(), SkoobRow.fromJson),
      tags: set(tags, after.tags, now.tags),
      collections: set(collections, after.collections, now.collections),
      location: now.location?.shelfId == after.location?.shelfId ? location : now.location,
      pending: now.pending == after.pending ? pending : now.pending,
    );
  }
}
