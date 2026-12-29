import 'dart:async';

import 'package:book_lookup/book_lookup.dart';
import 'package:isbn_core/isbn_core.dart';

import '../../core/text.dart' show fold;
import '../../data/cover_store.dart';
import '../../features/add_book/add_book_flow.dart';
import 'book_pack.dart';

/// Uma capa achada para um livro de pacote.
class PackCover {
  final CoverImageData image;

  /// A obra é a mesma, mas a capa é de outra edição.
  final bool otherEdition;
  const PackCover(this.image, {this.otherEdition = false});
}

/// As capas que o pacote não traz. Uma IA devolve textos, e não imagens: quem procura é o
/// app, enquanto se escolhe, pelo endereço que ela deu, pelo ISBN e, por fim, pelo título.
/// De passagem, confere se o ISBN é mesmo deste livro.
class PackCovers {
  final AddBookFlow flow;
  final CoverStore covers;
  final BookSearch? search;

  /// Só a lista de uma IA erra o ISBN; a dos clubes já foi conferida.
  final bool checkIsbn;
  PackCovers(this.flow, this.covers, {this.search, required this.checkIsbn});

  static const _workers = 3;
  final _jobs = <PackBook, Completer<PackCover?>>{};
  final _queue = <PackBook>[];
  int _busy = 0, _offline = 0;
  bool _closed = false;

  final _found = <PackBook, PackCover>{};
  final _wrong = <PackBook>{}, _again = <PackBook>{};
  PackCover? found(PackBook b) => _found[b];

  /// O código é de outro livro.
  bool wrongIsbn(PackBook b) => _wrong.contains(b);

  /// Sem internet: não adianta pedir mais nada agora.
  bool get offline => _offline >= 3;

  /// Procura uma vez só por livro. Os pedidos mais novos passam na frente: são os que
  /// estão na tela.
  Future<PackCover?> of(PackBook b) {
    final job = _jobs[b];
    if (job != null) {
      if (_queue.remove(b)) _queue.add(b);
      return job.future;
    }
    final c = _jobs[b] = Completer();
    _queue.add(b);
    _next();
    return c.future;
  }

  void close() {
    _closed = true;
    for (final b in _queue) {
      _jobs[b]!.complete(null);
    }
    _queue.clear();
  }

  void _next() {
    while (_busy < _workers && _queue.isNotEmpty) {
      final b = _queue.removeLast();
      if (offline) {
        _jobs.remove(b)!.complete(null);
        continue;
      }
      _busy++;
      unawaited(_search(b).then((c) {
        if (c != null) _found[b] = c;
        return c;
      }, onError: (Object _) => null).then((c) {
        final job = _jobs[b]!;
        // Uma fonte falhou e nada se achou: vale perguntar de novo.
        if (c == null && _again.remove(b)) _jobs.remove(b);
        job.complete(c);
        _busy--;
        if (!_closed) _next();
      }));
    }
  }

  Future<PackCover?> _search(PackBook b) async {
    if (b.coverUrl case final url?) {
      final c = await covers.fetch(url);
      // O ISBN de uma IA ainda se confere, mais adiante.
      if (c != null && (!checkIsbn || b.isbn13 == null)) return PackCover(c);
      if (c != null) {
        await _byIsbn(b, onlyCheck: true);
        return PackCover(c);
      }
    }
    return await _byIsbn(b) ?? (offline ? null : await _byTitle(b));
  }

  Future<PackCover?> _byIsbn(PackBook b, {bool onlyCheck = false}) async {
    if (parseManual(b.isbn13 ?? '') case IsbnAccepted(:final isbn)) {
      final r = await flow.find(isbn);
      _offline = r.failure == LookupFailure.network ? _offline + 1 : 0;
      if (r.metadata?.title case final t? when checkIsbn && !sameName(b.title, t)) {
        _wrong.add(b);
        return null;
      }
      if (onlyCheck || offline) return null;
      final c = await covers.fetchFirst(coverCandidates(isbn, r.metadata));
      return c == null ? null : PackCover(c);
    }
    return null;
  }

  Future<PackCover?> _byTitle(PackBook b) async {
    final author = b.authors.firstOrNull;
    // Só pelo título, um nome comum traria a capa de outro livro.
    if (search == null || author == null) return null;
    final r = await byTitle(search!, covers, b);
    if (r.failed) _again.add(b);
    return r.cover;
  }

  /// A capa pelo título e autor: a da mesma editora ou a de outra edição no mesmo idioma.
  /// [failed]: alguma fonte não respondeu, e pode valer perguntar de novo.
  static Future<({PackCover? cover, bool failed})> byTitle(BookSearch search, CoverStore covers, PackBook b, {bool sameEdition = false}) async {
    final author = b.authors.first;
    final answer = await search.watch('${b.title} $author', max: 30, readIn: [b.language ?? 'pt']).last;
    final results = [
      for (final r in answer.results)
        if ((r.coverUrls.isNotEmpty || r.isbn != null) && sameName(b.title, r.title) && sameAuthor(r.authors, author)) r,
    ];
    String plain(String? p) => fold(p ?? '').replaceAll(RegExp(r'\b(editora|edicoes|livros|companhia|cia)\b|[^a-z0-9]'), '');
    final house = plain(b.publisher);
    bool same(BookSearchResult r) => house.isNotEmpty && plain(r.publisher) == house;
    String? language(BookSearchResult r) => r.languageCode ?? (r.isbn == null ? null : languageHintFromIsbn(r.isbn!));
    // Primeiro as da mesma editora; depois, as do idioma do livro.
    for (final (other, list) in [
      (false, results.where(same)),
      if (!sameEdition) (true, results.where((r) => !same(r) && language(r) == (b.language ?? 'pt') && _exact(b.title, r.title))),
    ]) {
      final c = await covers.fetchFirst([
        for (final r in list.take(4)) ...[...r.coverUrls.take(2), if (r.isbn case final i?) ?amazonIsbnCover(i)],
      ]);
      if (c != null) return (cover: PackCover(c, otherEdition: other), failed: false);
    }
    return (cover: null, failed: answer.failures.isNotEmpty);
  }

  /// O mesmo título, com ou sem subtítulo: "Dom Casmurro e os discos voadores" é outro livro.
  static bool _exact(String a, String b) => {titleKey(a), titleKey(_head(a))}.intersection({titleKey(b), titleKey(_head(b))}).isNotEmpty;
  static String _head(String t) => t.split(RegExp(r'[:(\[]|\.\s|\s[-–—]\s')).first;

  /// Mais severo do que [titlesAgree], que deixa passar os títulos de palavras curtas.
  static bool sameName(String a, String b) {
    final x = titleKey(a).split(' ').toSet(), y = titleKey(b).split(' ').toSet();
    return titlesAgree(a, b) && (x.intersection(y).isNotEmpty || x.contains('') || y.contains(''));
  }
}
