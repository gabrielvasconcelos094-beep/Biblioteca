import 'dart:async';
import 'dart:convert';

import 'package:book_lookup/book_lookup.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart';
import 'package:isbn_core/isbn_core.dart';

import '../../data/app_database.dart';
import '../../data/book_repository.dart';
import '../../data/cover_store.dart';
import '../../data/library_store.dart';
import '../add_book/add_book_flow.dart';

enum ScannedState {
  /// Consultando as fontes.
  searching,

  /// Com dados: entra completo.
  found,

  /// Nenhuma fonte respondeu: entra com o ISBN e o app completa depois.
  offline,

  /// As fontes responderam que não têm: entra com o ISBN, ou a pessoa procura
  /// pelo título.
  unknown,

  /// Já está na biblioteca.
  owned,
}

class ScannedBook {
  final Isbn13? isbn;
  ScannedState state;

  /// Livro da biblioteca (só em [ScannedState.owned]).
  final int? bookId;
  BookSearchResult? data;
  CoverImageData? cover;

  /// Entra na biblioteca já como lido.
  bool read = false;

  ScannedBook({this.isbn, this.bookId, this.data, required this.state});
}

/// Para onde vão os livros que já estavam na prateleira e não foram lidos agora.
enum RestOfShelf {
  before('Ficam antes dos lidos agora'),
  after('Ficam depois dos lidos agora'),
  out('Saem desta prateleira');

  final String label;
  const RestOfShelf(this.label);
}

/// Leitura de uma prateleira inteira, livro após livro. A ordem é anotada na
/// hora, os dados chegam em segundo plano e nada entra na biblioteca antes de
/// [save]. O que foi lido fica guardado se a pessoa sair no meio.
class ShelfScan extends ChangeNotifier {
  final AddBookFlow flow;
  final LibraryStore store;

  /// Onde a leitura começou: cada prateleira tem o seu rascunho.
  final int? origin;

  /// Consultas ao mesmo tempo: mais que isso e as fontes pedem para esperar.
  final int parallel;

  ShelfScan({required this.flow, required this.store, this.origin, this.parallel = 2});

  final items = <ScannedBook>[];
  final _queue = <ScannedBook>[];
  int _running = 0;
  bool _closed = false;

  static String _key(int? shelfId) => 'scan.draft.${shelfId ?? 0}';

  /// Quantos livros foram lidos e ainda não guardados.
  static int pendingIn(LibraryStore store, int? shelfId) {
    final raw = store.setting(_key(shelfId));
    return raw == null ? 0 : (jsonDecode(raw) as List).length;
  }

  int get searching => items.where((b) => b.state == ScannedState.searching).length;
  Iterable<ScannedBook> get fresh => items.where((b) => b.bookId == null);

  int? _ownedId(Isbn13 isbn) {
    // Com mais de um exemplar, vale o que já está nesta prateleira; depois, um sem lugar.
    final all = [for (final b in store.snap.books) if (b.isbn13 == isbn.value) b.id];
    if (all.length < 2) return all.firstOrNull;
    int? at(int id) => store.snap.locationOf(id)?.shelfId;
    return all.where((id) => origin != null && at(id) == origin).firstOrNull ?? all.where((id) => at(id) == null).firstOrNull ?? all.first;
  }

  /// Anota o livro no fim. `null` = ele já estava na lista.
  ScannedBook? add(Isbn13 isbn) {
    if (positionOf(isbn) != null) return null;
    final own = _ownedId(isbn);
    if (own != null) return addOwned(own, isbn: isbn);
    final b = ScannedBook(isbn: isbn, state: ScannedState.searching);
    _put(b);
    _look(b);
    return b;
  }

  /// Posição (a partir de 1) de um código já lido.
  int? positionOf(Isbn13 isbn) {
    final own = _ownedId(isbn);
    final i = items.indexWhere((b) => b.isbn == isbn || (own != null && b.bookId == own));
    return i < 0 ? null : i + 1;
  }

  ScannedBook? addOwned(int bookId, {Isbn13? isbn}) {
    if (items.any((b) => b.bookId == bookId)) return null;
    final b = ScannedBook(isbn: isbn, bookId: bookId, state: ScannedState.owned);
    _put(b);
    return b;
  }

  /// Livro sem código de barras, achado pelo título ou só com o nome escrito.
  ScannedBook? addFound(BookSearchResult r) {
    final isbn = r.isbn;
    if (isbn != null && positionOf(isbn) != null) return null;
    final own = isbn == null ? null : _ownedId(isbn);
    if (own != null) return addOwned(own, isbn: isbn);
    final b = ScannedBook(isbn: isbn, data: r, state: ScannedState.found);
    _put(b);
    unawaited(_fetchCover(b));
    return b;
  }

  /// Dá ao código lido os dados do livro que a pessoa achou pelo título.
  void describe(ScannedBook b, BookSearchResult r) {
    b
      ..data = r
      ..cover = null
      ..state = ScannedState.found;
    _changed();
    unawaited(_fetchCover(b));
  }

  void _put(ScannedBook b) {
    items.add(b);
    _changed();
  }

  void remove(ScannedBook b) {
    items.remove(b);
    _queue.remove(b);
    _changed();
  }

  void move(int from, int to) {
    items.insert(to, items.removeAt(from));
    _changed();
  }

  void setRead(Iterable<ScannedBook> books, bool read) {
    for (final b in books) {
      b.read = read;
    }
    _changed();
  }

  void retry(ScannedBook b) {
    if (b.isbn == null || b.state == ScannedState.searching) return;
    b.state = ScannedState.searching;
    notifyListeners();
    _look(b);
  }

  void retryOffline() => [for (final b in items) if (b.state == ScannedState.offline) b].forEach(retry);

  // ── consultas ──────────────────────────────────────────────────────────
  void _look(ScannedBook b) {
    _queue.add(b);
    _next();
  }

  void _next() {
    while (_running < parallel && _queue.isNotEmpty) {
      final b = _queue.removeAt(0);
      _running++;
      unawaited(_search(b).whenComplete(() {
        _running--;
        if (!_closed) _next();
      }));
    }
  }

  Future<void> _search(ScannedBook b) async {
    final r = await flow.find(b.isbn!);
    if (_closed || !items.contains(b) || b.state != ScannedState.searching) return;
    if (r.metadata case final m? when m.hasTitle) {
      b
        ..data = BookSearchResult.fromMetadata('isbn', m)
        ..state = ScannedState.found;
    } else {
      b.state = r.failure == LookupFailure.notFound ? ScannedState.unknown : ScannedState.offline;
    }
    _changed();
    unawaited(_fetchCover(b));
  }

  Future<void> _fetchCover(ScannedBook b) async {
    final urls = b.isbn == null ? (b.data?.coverUrls ?? const <String>[]) : coverCandidates(b.isbn!, b.data?.toMetadata(forIsbn: b.isbn));
    final c = await flow.covers.fetchFirst(urls);
    if (_closed || c == null) return;
    b.cover = c;
    notifyListeners();
  }

  // ── rascunho ───────────────────────────────────────────────────────────
  void _changed() {
    if (_closed) return;
    notifyListeners();
    unawaited(_saveDraft());
  }

  Future<void> _saveDraft() => items.isEmpty
      ? store.removeSetting(_key(origin))
      : store.putSetting(
          _key(origin),
          jsonEncode([
            for (final b in items)
              {
                if (b.isbn != null) 'isbn': b.isbn!.value,
                if (b.bookId != null) 'id': b.bookId,
                if (b.read) 'read': true,
                if (b.data case final d?)
                  'data': {
                    'title': d.title,
                    'subtitle': ?d.subtitle,
                    'authors': d.authors,
                    'publisher': ?d.publisher,
                    'year': ?d.year,
                    'pages': ?d.pageCount,
                    'lang': ?d.languageCode,
                    'covers': d.coverUrls,
                  },
              },
          ]));

  /// Continua a leitura que ficou por guardar. Devolve quantos livros voltaram.
  int restore() {
    final raw = store.setting(_key(origin));
    if (raw == null || items.isNotEmpty) return 0;
    for (final j in (jsonDecode(raw) as List).cast<Map<String, dynamic>>()) {
      final parsed = j['isbn'] == null ? null : parseManual(j['isbn'] as String);
      final isbn = parsed is IsbnAccepted ? parsed.isbn : null;
      final own = isbn == null ? j['id'] as int? : (_ownedId(isbn) ?? j['id'] as int?);
      if (own != null && store.snap.book(own) != null) {
        items.add(ScannedBook(isbn: isbn, bookId: own, state: ScannedState.owned));
        continue;
      }
      final d = (j['data'] as Map?)?.cast<String, dynamic>();
      if (isbn == null && d == null) continue;
      final b = ScannedBook(
        isbn: isbn,
        state: d == null ? ScannedState.searching : ScannedState.found,
        data: d == null
            ? null
            : BookSearchResult(
                title: d['title'] as String,
                subtitle: d['subtitle'] as String?,
                authors: (d['authors'] as List).cast(),
                publisher: d['publisher'] as String?,
                year: d['year'] as int?,
                pageCount: d['pages'] as int?,
                languageCode: d['lang'] as String?,
                coverUrls: (d['covers'] as List).cast(),
                isbn: isbn,
              ),
      )..read = j['read'] == true;
      items.add(b);
      if (d == null) {
        _look(b);
      } else {
        unawaited(_fetchCover(b));
      }
    }
    notifyListeners();
    return items.length;
  }

  Future<void> discard() async {
    items.clear();
    _queue.clear();
    await store.removeSetting(_key(origin));
    if (!_closed) notifyListeners();
  }

  // ── conferência ────────────────────────────────────────────────────────
  /// Livros da prateleira que não passaram pela câmera.
  List<BookRow> restOf(int? shelfId) {
    if (shelfId == null) return const [];
    final seen = {for (final b in items) ?b.bookId};
    return [for (final b in store.snap.booksOnShelf(shelfId)) if (!seen.contains(b.id)) b];
  }

  /// Sem nenhum livro repetido, a leitura acrescentou livros; com repetidos, a
  /// pessoa está refazendo a ordem da prateleira.
  RestOfShelf defaultRest(int? shelfId) =>
      shelfId != null && items.any((b) => b.bookId != null && store.snap.locationOf(b.bookId!)?.shelfId == shelfId)
          ? RestOfShelf.after
          : RestOfShelf.before;

  /// Idioma que será gravado: o da fonte ou, na falta, o do grupo do ISBN (a
  /// conferência mostra qual é).
  String? languageOf(ScannedBook b) => b.data == null ? null : b.data!.languageCode ?? (b.isbn == null ? null : flow.languageHint?.call(b.isbn!));

  /// Grava tudo de uma vez: cria os novos, põe na ordem lida e devolve como
  /// desfazer. As capas que faltam chegam depois.
  Future<({Undo undo, int added, int placed})> save({int? shelfId, RestOfShelf rest = RestOfShelf.after}) async {
    final scanned = [...items];
    final others = [for (final b in restOf(shelfId)) b.id];
    final created = <int, ScannedBook>{};
    // Um momento só para a prateleira toda: em "mais recentes", ela fica junta.
    final at = DateTime.now();
    final undo = await store.undoableAll([for (final b in scanned) ?b.bookId, ...others], () => store.db.transaction(() async {
          final order = <int>[];
          for (final b in scanned) {
            var id = b.bookId;
            if (id == null) {
              id = await _insert(b, at);
              created[id] = b;
              if (b.read) await store.addPastRead(id);
            } else if (store.snap.book(id)?.acquisition == 'none') {
              // Está na mão: há um impresso. A vontade de ler continua a mesma.
              await store.updateBook(id, const BooksCompanion(acquisition: Value('owned')));
            }
            order.add(id);
          }
          if (shelfId != null) {
            await store.applyShelfOrder(shelfId, [if (rest == RestOfShelf.before) ...others, ...order],
                remove: rest == RestOfShelf.out ? others.toSet() : const {});
          }
        }));
    unawaited(_storeCovers(created));
    await discard();
    return (
      undo: () async {
        await store.deleteBooks([...created.keys]);
        await undo();
      },
      added: created.length,
      placed: shelfId == null ? 0 : scanned.length,
    );
  }

  Future<int> _insert(ScannedBook b, DateTime at) async {
    final d = b.data;
    if (d == null) {
      final id = await flow.repo.insert(BookDraft(isbn13: b.isbn!.value, title: 'ISBN ${b.isbn!.value}', status: MetadataStatus.pending), now: at);
      await flow.repo.addPending(b.isbn!);
      return id;
    }
    return flow.repo.insert(BookDraft.fromResult(d, isbn13: b.isbn?.value, languageCode: languageOf(b)), now: at);
  }

  Future<void> _storeCovers(Map<int, ScannedBook> books) async {
    for (final MapEntry(key: id, value: b) in books.entries) {
      final c = b.cover ??
          await flow.covers.fetchFirst(b.isbn == null
              ? (b.data?.coverUrls ?? const [])
              : coverCandidates(b.isbn!, b.data?.toMetadata(forIsbn: b.isbn)));
      if (c == null) continue;
      await flow.repo.fillCover(id, () => flow.covers.save(id, c)); // nada muda se foi desfeito ou já tem capa
    }
  }

  @override
  void dispose() {
    _closed = true;
    _queue.clear();
    super.dispose();
  }
}
