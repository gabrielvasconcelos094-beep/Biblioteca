import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:isbn_core/isbn_core.dart';

import 'cover_candidates.dart';
import 'google_books_provider.dart';
import 'language_codes.dart';
import 'metadata.dart';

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
  });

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
      );

  /// Metadados no formato da busca por ISBN (para o cadastro).
  BookMetadata? toMetadata() => isbn == null
      ? null
      : BookMetadata(
          isbn13: isbn!,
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
        );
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
/// fontes em paralelo. Resultados da mesma edição (mesmo ISBN) são fundidos;
/// a ordem é a de relevância do Google, completada pela Open Library.
final class BookSearch {
  final http.Client _client;
  final GoogleBooksProvider? google;
  final Duration timeout;
  final Uri _openLibrary;

  BookSearch(
    this._client, {
    this.google,
    this.timeout = const Duration(seconds: 8),
    String openLibraryUrl = 'https://openlibrary.org/search.json',
  }) : _openLibrary = Uri.parse(openLibraryUrl);

  Future<List<BookSearchResult>> search(String query, {int max = 30}) async {
    final q = query.trim();
    if (q.length < 2) return const [];
    final parts = await Future.wait([
      _google(q),
      _openLib(q),
    ]);
    final out = <BookSearchResult>[];
    final byIsbn = <String, int>{};
    final byTitle = <String, int>{};
    String key(BookSearchResult r) =>
        '${r.title.toLowerCase().replaceAll(RegExp(r'[^a-z0-9à-ú]'), '')}|${r.authors.isEmpty ? '' : r.authors.first.toLowerCase()}';
    for (final list in parts) {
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
        if (r.isbn != null) byIsbn[r.isbn!.value] = out.length;
        byTitle.putIfAbsent(key(r), () => out.length);
        out.add(r);
        if (out.length >= max) return out;
      }
    }
    return out;
  }

  Future<List<BookSearchResult>> _google(String q) async {
    final g = google;
    if (g == null) return const [];
    try {
      final key = g.currentKey;
      final uri = Uri.parse(g.baseUrl).replace(queryParameters: {
        'q': q,
        'maxResults': '20',
        'printType': 'books',
        if (key != null && key.isNotEmpty) 'key': key,
      });
      final res = await _client.get(uri).timeout(timeout);
      if (res.statusCode != 200) return const [];
      final json = jsonDecode(utf8.decode(res.bodyBytes));
      final items = json is Map ? json['items'] : null;
      if (items is! List) return const [];
      return [
        for (final it in items)
          if (it is Map && it['volumeInfo'] is Map) ?_fromGoogle(it['volumeInfo'] as Map),
      ];
    } on Object {
      return const [];
    }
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
    try {
      final uri = _openLibrary.replace(queryParameters: {
        'q': q,
        'limit': '20',
        'fields': 'title,subtitle,author_name,first_publish_year,isbn,cover_i,number_of_pages_median,language,publisher',
      });
      final res = await _client.get(uri).timeout(timeout);
      if (res.statusCode != 200) return const [];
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
          languageCode: langs is List && langs.isNotEmpty && langs.first is String
              ? normalizeLanguageCode(langs.first as String)
              : null,
          isbn: isbn,
          coverUrls: [
            if (cover is int && cover > 0) 'https://covers.openlibrary.org/b/id/$cover-L.jpg',
            if (isbn != null) openLibraryIsbnCover(isbn),
          ],
          sources: const {'open_library'},
        ));
      }
      return out;
    } on Object {
      return const [];
    }
  }
}
