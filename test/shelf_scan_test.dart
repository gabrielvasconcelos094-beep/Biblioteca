// Leitura de uma prateleira inteira: ordem, dados em segundo plano, rascunho,
// conferência e desfazer.
import 'dart:io';

import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/data/book_repository.dart';
import 'package:biblioteca/data/cover_store.dart';
import 'package:biblioteca/data/library_store.dart';
import 'package:biblioteca/domain/snapshot.dart';
import 'package:biblioteca/features/add_book/add_book_flow.dart';
import 'package:biblioteca/features/scanner/shelf_scan.dart';
import 'package:book_lookup/book_lookup.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:isbn_core/isbn_core.dart';

Isbn13 isbn(String s) => (parseManual(s) as IsbnAccepted).isbn;
final a = isbn('9788535914849'), b = isbn('9780140328721'), c = isbn('9782070360024'), d = isbn('9783518188279');

class _Source implements BookMetadataProvider {
  @override
  String get id => 'p1';
  final titles = <String, String>{a.value: 'Um', b.value: 'Dois', c.value: 'Três'};
  bool offline = false;
  int asked = 0, now = 0, most = 0;

  @override
  Future<ProviderResult> lookup(Isbn13 i) async {
    asked++;
    most = most < ++now ? now : most;
    await Future<void>.delayed(const Duration(milliseconds: 5));
    now--;
    if (offline) return const ProviderNetworkError('p1', 'sem rede');
    final t = titles[i.value];
    return t == null ? const ProviderNotFound('p1') : parse(i, t);
  }

  @override
  ProviderResult parse(Isbn13 i, String body) =>
      ProviderFound('p1', BookMetadata(isbn13: i, title: body, authors: const ['Autora'], pageCount: 100), body);
}

void main() {
  late AppDatabase db;
  late BookRepository repo;
  late LibraryStore store;
  late Directory tmp;
  late _Source source;
  late AddBookFlow flow;
  late int shelf;
  final scans = <ShelfScan>[];

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    repo = BookRepository(db);
    store = LibraryStore(db)..start();
    tmp = await Directory.systemTemp.createTemp('bib_scan');
    source = _Source();
    flow = AddBookFlow(
      repo: repo,
      orchestrator: LookupOrchestrator([source], priority: const ['p1']),
      covers: CoverStore(tmp, MockClient((_) async => http.Response('', 404))),
      languageHint: (i) => i.value.startsWith('9782') ? 'fr' : null,
      autoRetry: const [],
    );
    final room = await store.createBookcase('Sala', 'SA');
    shelf = await store.addShelf(room, '1');
    await store.reload();
  });

  tearDown(() async {
    for (final s in scans) {
      s.dispose();
    }
    scans.clear();
    flow.dispose();
    store.dispose();
    await db.close();
    await tmp.delete(recursive: true);
  });

  ShelfScan open([int? origin]) {
    final s = ShelfScan(flow: flow, store: store, origin: origin);
    scans.add(s);
    return s;
  }

  Future<void> idle(ShelfScan s) async {
    for (var i = 0; i < 200 && s.searching > 0; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    await Future<void>.delayed(const Duration(milliseconds: 60));
    await store.reload();
  }

  Future<int> owned(String title, {String? code, int? on}) async {
    final id = await repo.insert(BookDraft(isbn13: code, title: title, status: MetadataStatus.manual));
    if (on != null) await store.assignLocation(id, on);
    await store.reload();
    return id;
  }

  List<String> onShelf() => [for (final b in store.snap.booksOnShelf(shelf)) b.title];

  test('anota na ordem, busca em segundo plano com no máximo duas consultas e avisa repetido', () async {
    final s = open(shelf);
    s..add(a)..add(b)..add(c)..add(d);
    expect(s.items.map((x) => x.isbn), [a, b, c, d]);
    expect(s.add(b), isNull);
    expect(s.positionOf(b), 2);
    await idle(s);
    expect(s.items.map((x) => x.state), [ScannedState.found, ScannedState.found, ScannedState.found, ScannedState.unknown]);
    expect(source.most, 2);
  });

  test('guardar cria os livros na ordem lida; o que não tem dados entra como pendente', () async {
    final s = open(shelf);
    s..add(c)..add(a)..add(d);
    await idle(s);
    s.setRead([s.items[1]], true);
    final r = await s.save(shelfId: shelf);
    await store.reload();
    expect(r.added, 3);
    expect(onShelf(), ['Três', 'Um', 'ISBN ${d.value}']);
    final snap = store.snap;
    expect(snap.statusOf(snap.books.firstWhere((x) => x.title == 'Um')), BookStatus.done);
    expect(snap.books.firstWhere((x) => x.title == 'Três').languageCode, 'fr', reason: 'dica do grupo do ISBN, mostrada na conferência');
    expect(await db.select(db.pendingLookups).get(), hasLength(1));
    expect(ShelfScan.pendingIn(store, shelf), 0);
    // Guardados juntos, têm o mesmo momento: em "mais recentes", a prateleira não
    // se espalha.
    expect(snap.books.map((b) => b.createdAt).toSet(), hasLength(1));

    await r.undo();
    await store.reload();
    expect(store.snap.books, isEmpty);
    expect(await db.select(db.pendingLookups).get(), isEmpty);
  });

  test('livro da biblioteca vem de outra prateleira e volta ao desfazer', () async {
    final other = await store.addShelf(store.snap.bookcases.single.id, '2');
    final id = await owned('Meu', code: a.value, on: other);
    await owned('Vizinho', on: other);
    final s = open(shelf);
    expect(s.add(a)!.state, ScannedState.owned);
    expect(s.addOwned(id), isNull, reason: 'o mesmo livro não entra duas vezes');
    s.add(b);
    await idle(s);
    final r = await s.save(shelfId: shelf);
    await store.reload();
    expect(onShelf(), ['Meu', 'Dois']);
    expect(store.snap.booksOnShelf(other).map((x) => x.title), ['Vizinho']);
    await r.undo();
    await store.reload();
    expect(onShelf(), isEmpty);
    expect(store.snap.booksOnShelf(other).map((x) => x.title), ['Meu', 'Vizinho']);
  });

  group('livros que já estavam na prateleira', () {
    setUp(() async {
      await owned('Velho 1', on: shelf);
      await owned('Velho 2', code: a.value, on: shelf);
    });

    test('só livros novos: entram depois dos que já estavam', () async {
      final s = open(shelf)..add(b);
      await idle(s);
      expect(s.defaultRest(shelf), RestOfShelf.before);
      expect(s.restOf(shelf).map((x) => x.title), ['Velho 1', 'Velho 2']);
      await s.save(shelfId: shelf, rest: s.defaultRest(shelf));
      await store.reload();
      expect(onShelf(), ['Velho 1', 'Velho 2', 'Dois']);
    });

    test('refazendo a ordem: os não vistos vão para o fim, ou saem', () async {
      final s = open(shelf)..add(b)..add(a);
      await idle(s);
      expect(s.defaultRest(shelf), RestOfShelf.after);
      final r = await s.save(shelfId: shelf, rest: RestOfShelf.after);
      await store.reload();
      expect(onShelf(), ['Dois', 'Velho 2', 'Velho 1']);
      await r.undo();
      await store.reload();
      expect(onShelf(), ['Velho 1', 'Velho 2']);

      final again = open(shelf)..add(a);
      await again.save(shelfId: shelf, rest: RestOfShelf.out);
      await store.reload();
      expect(onShelf(), ['Velho 2']);
      expect(store.snap.books, hasLength(2), reason: 'sair da prateleira não apaga o livro');
    });
  });

  test('sair no meio guarda a leitura; outra prateleira tem o seu rascunho', () async {
    final s = open(shelf)..add(a)..add(d);
    s.addFound(const BookSearchResult(title: 'Sem código', authors: ['Alguém'], pageCount: 80, languageCode: 'pt'));
    await idle(s);
    expect(ShelfScan.pendingIn(store, shelf), 3);
    expect(ShelfScan.pendingIn(store, null), 0);
    s.dispose();
    scans.remove(s);

    final back = open(shelf);
    expect(back.restore(), 3);
    await idle(back);
    expect(back.items.map((x) => x.data?.title), ['Um', null, 'Sem código']);
    expect(back.items[1].state, ScannedState.unknown);
    await back.save(shelfId: shelf);
    await store.reload();
    expect(onShelf(), ['Um', 'ISBN ${d.value}', 'Sem código']);
    expect(store.snap.books.last.languageCode ?? store.snap.books.first.languageCode, 'pt');
  });

  test('sem rede: fica anotado e a nova tentativa completa', () async {
    source.offline = true;
    final s = open()..add(a);
    await idle(s);
    expect(s.items.single.state, ScannedState.offline);
    source.offline = false;
    s.retryOffline();
    await idle(s);
    expect(s.items.single.data?.title, 'Um');
  });

  test('livro que se queria ler e não se tinha: está na estante, passa a ser do acervo e continua em “quero ler”', () async {
    final id = await owned('Desejado', code: a.value);
    await store.setStatus(id, BookStatus.wishlist);
    await store.setPossession([id], print: false);
    await store.reload();
    final s = open(shelf)..add(a);
    final r = await s.save(shelfId: shelf);
    await store.reload();
    expect((store.snap.book(id)!.wishlist, store.snap.book(id)!.acquisition), (true, 'owned'));
    await r.undo();
    await store.reload();
    expect((store.snap.book(id)!.wishlist, store.snap.book(id)!.acquisition), (true, 'none'));
  });
}
