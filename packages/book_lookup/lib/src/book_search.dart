import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:isbn_core/isbn_core.dart';

import 'cover_candidates.dart';
import 'google_books_provider.dart';
import 'google_feed_provider.dart';
import 'language_codes.dart';
import 'library_catalogs.dart';
import 'lookup_orchestrator.dart' show nameKey;
import 'metadata.dart';
import 'open_library_provider.dart';

/// Um livro encontrado na busca por título/autor (sem ISBN digitado).
final class BookSearchResult {
  final String title;
  final String? subtitle;
  final List<String> authors;
  final String? publisher;
  final int? year;
  final int? pageCount;
  final String? languageCode;
  final String? description;

  /// ISBN-13 da edição, quando a fonte informa (convertido de ISBN-10 se preciso).
  final Isbn13? isbn;
  final List<String> coverUrls;

  /// `google_books` / `open_library` (ou os dois, se fundidos).
  final Set<String> sources;

  /// Campos que só os catálogos de biblioteca trazem (tradutor, original…).
  final BookMetadata? extra;

  const BookSearchResult({
    required this.title,
    this.subtitle,
    this.authors = const [],
    this.publisher,
    this.year,
    this.pageCount,
    this.languageCode,
    this.description,
    this.isbn,
    this.coverUrls = const [],
    this.sources = const {},
    this.extra,
  });

  factory BookSearchResult.fromMetadata(String source, BookMetadata m) => BookSearchResult(
        title: m.title!,
        subtitle: m.subtitle,
        authors: m.authors,
        publisher: m.publisher,
        year: m.publishedYear,
        pageCount: m.pageCount,
        languageCode: m.languageCode,
        description: m.description,
        isbn: m.isbn13,
        coverUrls: m.allCoverUrls,
        sources: {source},
        extra: m,
      );

  BookSearchResult _mergedWith(BookSearchResult o) => BookSearchResult(
        title: title,
        subtitle: subtitle ?? o.subtitle,
        authors: authors.isNotEmpty ? authors : o.authors,
        publisher: publisher ?? o.publisher,
        year: year ?? o.year,
        pageCount: pageCount ?? o.pageCount,
        languageCode: languageCode ?? o.languageCode,
        description: description ?? o.description,
        isbn: isbn ?? o.isbn,
        coverUrls: dedupUrls([...coverUrls, ...o.coverUrls]),
        sources: {...sources, ...o.sources},
        extra: extra ?? o.extra,
      );

  /// Metadados no formato da busca por ISBN (para o cadastro). [forIsbn]: o
  /// código que o usuário leu no exemplar dele vence o da fonte.
  BookMetadata? toMetadata({Isbn13? forIsbn}) {
    final i = forIsbn ?? isbn;
    if (i == null) return null;
    return BookMetadata(
      isbn13: i,
      title: title,
      subtitle: subtitle,
      authors: authors,
      publisher: publisher,
      publishedYear: year,
      pageCount: pageCount,
      languageCode: languageCode,
      description: description,
      coverUrl: coverUrls.isEmpty ? null : coverUrls.first,
      coverUrls: coverUrls,
    ).filledFrom(extra);
  }
}

/// Por que uma fonte não trouxe resultados na busca por título.
enum SearchFailure { network, rateLimited }

/// Estado da busca enquanto as fontes respondem.
final class SearchSnapshot {
  final List<BookSearchResult> results;
  final bool done;

  /// Fontes que falharam (as que responderam "nada" não entram aqui).
  final Map<String, SearchFailure> failures;

  /// Fontes que responderam, com ou sem resultados.
  final Set<String> answered;
  const SearchSnapshot(this.results, {required this.done, this.failures = const {}, this.answered = const {}});

  /// Nenhuma fonte conseguiu responder: não dá para dizer "não existe".
  bool get allFailed => done && answered.isEmpty && failures.isNotEmpty;
}

/// A Open Library lista os ISBNs de todas as edições da obra: dá preferência
/// às edições brasileiras (prefixos 978-65 e 978-85), depois a qualquer ISBN-13.
Isbn13? _isbnFrom(Iterable<String> raw, {bool preferBrazil = false}) {
  if (preferBrazil) {
    for (final r in raw) {
      final res = parseManual(r);
      if (res is IsbnAccepted && (res.isbn.value.startsWith('97865') || res.isbn.value.startsWith('97885'))) {
        return res.isbn;
      }
    }
  }
  Isbn13? ten;
  for (final r in raw) {
    final res = parseManual(r);
    if (res is IsbnAccepted) {
      final digits = r.replaceAll(RegExp(r'[^0-9Xx]'), '');
      if (digits.length == 13) return res.isbn;
      ten ??= res.isbn;
    }
  }
  return ten;
}

/// Busca livre por título, autor ou os dois ("dom casmurro machado"), nas
/// fontes em paralelo. Os resultados aparecem conforme chegam; a mesma edição
/// (mesmo ISBN) vinda de duas fontes é fundida. Se o Google estiver sem cota,
/// entra o feed reserva; se vier pouca coisa, o catálogo K10plus.
final class BookSearch {
  final http.Client _client;
  final GoogleBooksProvider? google;
  final Duration timeout;
  final Uri _openLibrary;

  /// Usa também os catálogos reserva (feed do Google e K10plus).
  final bool fallbacks;

  /// Abaixo disto vale perguntar também ao K10plus.
  static const _few = 6;

  BookSearch(
    this._client, {
    this.google,
    this.timeout = const Duration(seconds: 8),
    this.fallbacks = true,
    String openLibraryUrl = 'https://openlibrary.org/search.json',
  }) : _openLibrary = Uri.parse(openLibraryUrl);

  Future<List<BookSearchResult>> search(String query, {int max = 30}) async =>
      (await watch(query, max: max).last).results;

  Stream<SearchSnapshot> watch(String query, {int max = 30}) {
    final q = query.trim();
    if (q.length < 2) return Stream.value(const SearchSnapshot([], done: true));
    final controller = StreamController<SearchSnapshot>();
    final out = <BookSearchResult>[];
    final byIsbn = <String, int>{};
    final byTitle = <String, int>{};
    final failures = <String, SearchFailure>{};
    final answered = <String>{};

    String key(BookSearchResult r) => '${nameKey(r.title)}|${r.authors.isEmpty ? '' : nameKey(r.authors.first)}';
    void add(List<BookSearchResult> list) {
      for (final r in list) {
        final i = r.isbn != null ? byIsbn[r.isbn!.value] : null;
        if (i != null) {
          out[i] = out[i]._mergedWith(r);
          continue;
        }
        // Sem ISBN na Open Library: funde com a mesma obra do Google só se
        // aquele resultado também não tiver ISBN (não mistura edições).
        final t = byTitle[key(r)];
        if (r.isbn == null && t != null) {
          out[t] = out[t]._mergedWith(r);
          continue;
        }
        if (out.length >= max) continue;
        if (r.isbn != null) byIsbn[r.isbn!.value] = out.length;
        byTitle.putIfAbsent(key(r), () => out.length);
        out.add(r);
      }
    }

    void emit(bool done) {
      if (controller.isClosed) return;
      controller.add(SearchSnapshot(List.unmodifiable(out),
          done: done, failures: Map.unmodifiable(failures), answered: Set.unmodifiable(answered)));
    }

    Future<bool> run(String id, Future<List<BookSearchResult>> Function() f) async {
      var ok = true;
      try {
        final r = await f();
        answered.add(id);
        add(r);
      } on _Limited {
        failures[id] = SearchFailure.rateLimited;
        ok = false;
      } on Object {
        failures[id] = SearchFailure.network;
        ok = false;
      }
      emit(false);
      return ok;
    }

    controller.onListen = () async {
      await Future.wait([
        if (google != null)
          () async {
            // Sem chave a API não responde: vai direto ao feed.
            final ok = google!.hasKey && await run(GoogleBooksProvider.providerId, () => _google(q));
            if (!ok && fallbacks) await run(GoogleFeedProvider.providerId, () => _feed(q));
          }(),
        run(OpenLibraryProvider.providerId, () => _openLib(q)),
      ]);
      if (fallbacks && out.length < _few) await run(K10plusProvider.providerId, () => _k10plus(q));
      emit(true);
      await controller.close();
    };
    return controller.stream;
  }

  Future<http.Response> _get(Uri uri) async => _checked(await _client.get(uri).timeout(timeout));

  http.Response _checked(http.Response res) {
    if (res.statusCode == 429) throw const _Limited();
    if (res.statusCode != 200) throw http.ClientException('HTTP ${res.statusCode}', res.request?.url);
    return res;
  }

  /// Capas de outras edições pelo título (e autor). Cada item são as variações
  /// de URL de uma mesma capa, da maior para a menor. As fontes respondem em
  /// paralelo e as capas se intercalam: a que falhar não esconde a outra.
  Future<List<List<String>>> coversByTitle(String title, {String? author, int max = 12}) async {
    final t = title.trim(), a = author?.trim() ?? '';
    if (t.isEmpty) return const [];
    Future<List<List<String>>> safely(Future<List<List<String>>> Function() f) async {
      try {
        return await f();
      } on Object {
        return const [];
      }
    }

    final found = await Future.wait([
      safely(() async {
        final api = google?.hasKey ?? false ? await google!.searchCovers(t, author: a, max: max) : const <List<String>>[];
        if (api.isNotEmpty || !fallbacks) return api;
        final res = await _get(GoogleFeedProvider.query(a.isEmpty ? 'intitle:$t' : 'intitle:$t inauthor:$a', max: 20));
        return [
          for (final v in GoogleFeedProvider.volumes(utf8.decode(res.bodyBytes, allowMalformed: true)))
            if (v.covers.isNotEmpty) v.covers,
        ];
      }),
      safely(() async {
        final res = await _get(_openLibrary.replace(queryParameters: {'title': t, if (a.isNotEmpty) 'author': a, 'limit': '20', 'fields': 'cover_i'}));
        final json = jsonDecode(utf8.decode(res.bodyBytes));
        return [
          for (final d in (json is Map && json['docs'] is List ? json['docs'] as List : const []))
            if (d is Map)
              if (d['cover_i'] case final int c when c > 0) ['https://covers.openlibrary.org/b/id/$c-L.jpg'],
        ];
      }),
    ]);
    final out = <List<String>>[];
    final seen = <String>{};
    for (var i = 0; i < 20 && out.length < max; i++) {
      for (final list in found) {
        if (i < list.length && out.length < max && seen.add(list[i].last)) out.add(list[i]);
      }
    }
    return out;
  }

  Future<List<BookSearchResult>> _google(String q) async {
    final g = google!;
    if (g.blocked) throw const _Limited();
    final res = _checked(await g.ask({'q': q, 'maxResults': '20', 'printType': 'books'}));
    final json = jsonDecode(utf8.decode(res.bodyBytes));
    final items = json is Map ? json['items'] : null;
    if (items is! List) return const [];
    return [
      for (final it in items)
        if (it is Map && it['volumeInfo'] is Map) ?_fromGoogle(it['volumeInfo'] as Map),
    ];
  }

  Future<List<BookSearchResult>> _feed(String q) async {
    final res = await _get(GoogleFeedProvider.query(q, max: 20));
    return [
      for (final v in GoogleFeedProvider.volumes(utf8.decode(res.bodyBytes, allowMalformed: true)))
        BookSearchResult(
          title: v.title,
          subtitle: v.subtitle,
          authors: v.authors,
          publisher: v.publisher,
          year: v.year,
          pageCount: v.pages,
          languageCode: v.language,
          description: v.description,
          isbn: _isbnFrom(v.ids),
          coverUrls: v.covers,
          sources: const {GoogleFeedProvider.providerId},
        ),
    ];
  }

  Future<List<BookSearchResult>> _k10plus(String q) async {
    final res = await _get(K10plusProvider.searchUri(q));
    return [
      for (final m in K10plusProvider(_client).searchResults(utf8.decode(res.bodyBytes, allowMalformed: true)))
        BookSearchResult.fromMetadata(K10plusProvider.providerId, m),
    ];
  }

  BookSearchResult? _fromGoogle(Map v) {
    String? str(Object? x) => x is String && x.trim().isNotEmpty ? x.trim() : null;
    final title = str(v['title']);
    if (title == null) return null;
    final ids = [
      if (v['industryIdentifiers'] is List)
        for (final e in v['industryIdentifiers'] as List)
          if (e is Map && e['identifier'] is String) e['identifier'] as String,
    ];
    final links = v['imageLinks'];
    final pages = v['pageCount'];
    return BookSearchResult(
      title: title,
      subtitle: str(v['subtitle']),
      authors: [
        if (v['authors'] is List)
          for (final a in v['authors'] as List)
            if (str(a) != null) str(a)!,
      ],
      publisher: str(v['publisher']),
      year: parseYear(str(v['publishedDate'])),
      pageCount: pages is int && pages > 0 ? pages : null,
      languageCode: normalizeLanguageCode(str(v['language'])),
      description: str(v['description']),
      isbn: _isbnFrom(ids),
      coverUrls: links is Map ? googleCoverVariants(links) : const [],
      sources: const {GoogleBooksProvider.providerId},
    );
  }

  Future<List<BookSearchResult>> _openLib(String q) async {
    final res = await _get(_openLibrary.replace(queryParameters: {
      'q': q,
      'limit': '20',
      'fields': 'title,subtitle,author_name,first_publish_year,isbn,cover_i,number_of_pages_median,language,publisher',
    }));
    final json = jsonDecode(utf8.decode(res.bodyBytes));
    final docs = json is Map ? json['docs'] : null;
    if (docs is! List) return const [];
    final out = <BookSearchResult>[];
    for (final d in docs) {
      if (d is! Map) continue;
      final title = d['title'];
      if (title is! String || title.trim().isEmpty) continue;
      final isbns = [
        if (d['isbn'] is List)
          for (final i in d['isbn'] as List)
            if (i is String) i,
      ];
      final isbn = _isbnFrom(isbns, preferBrazil: true);
      final cover = d['cover_i'];
      final langs = d['language'];
      final pubs = d['publisher'];
      final pages = d['number_of_pages_median'];
      out.add(BookSearchResult(
        title: title.trim(),
        subtitle: d['subtitle'] is String ? (d['subtitle'] as String).trim() : null,
        authors: [
          if (d['author_name'] is List)
            for (final a in d['author_name'] as List)
              if (a is String && a.trim().isNotEmpty) a.trim(),
        ],
        publisher: pubs is List && pubs.isNotEmpty && pubs.first is String ? pubs.first as String : null,
        year: d['first_publish_year'] is int ? d['first_publish_year'] as int : null,
        pageCount: pages is int && pages > 0 ? pages : null,
        // A obra lista os idiomas de TODAS as edições: só vale se houver um só.
        languageCode: langs is List && langs.length == 1 && langs.first is String
            ? normalizeLanguageCode(langs.first as String)
            : null,
        isbn: isbn,
        coverUrls: [
          if (cover is int && cover > 0) 'https://covers.openlibrary.org/b/id/$cover-L.jpg',
          if (isbn != null) openLibraryIsbnCover(isbn),
        ],
        sources: const {OpenLibraryProvider.providerId},
      ));
    }
    return out;
  }
}

final class _Limited implements Exception {
  const _Limited();
}
