import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:isbn_core/isbn_core.dart';

import 'cover_candidates.dart';
import 'credited.dart';
import 'language_codes.dart';
import 'metadata.dart';
import 'provider.dart';
import 'tidy_text.dart';

final _translates = RegExp('translat|tradu|übersetz|vertaal|vertaler', caseSensitive: false);

/// Open Library (`/api/books?bibkeys=ISBN:…&jscmd=details`).
///
/// `jscmd=details` é usado (e não `data`) porque só ele traz `languages`.
/// Capa: `covers.openlibrary.org/b/isbn/{isbn}-L.jpg?default=false` (404 se não
/// houver capa, em vez de uma imagem em branco).
final class OpenLibraryProvider implements BookMetadataProvider {
  static const providerId = 'open_library';

  final http.Client _client;
  final Uri _base;
  final Duration timeout;

  OpenLibraryProvider(
    this._client, {
    String baseUrl = 'https://openlibrary.org/api/books',
    this.timeout = const Duration(seconds: 6),
  }) : _base = Uri.parse(baseUrl);

  @override
  String get id => providerId;

  @override
  Future<ProviderResult> lookup(Isbn13 isbn) async {
    final uri = _base.replace(
      queryParameters: {
        'bibkeys': 'ISBN:${isbn.value}',
        'format': 'json',
        'jscmd': 'details',
      },
    );
    final http.Response res;
    try {
      res = await _client.get(uri).timeout(timeout);
    } on TimeoutException {
      return ProviderNetworkError(id, 'tempo esgotado');
    } on Exception catch (e) {
      return ProviderNetworkError(id, e.toString());
    }
    if (res.statusCode == 429) {
      final ra = int.tryParse(res.headers['retry-after'] ?? '');
      return ProviderRateLimited(
        id,
        retryAfter: ra == null ? null : Duration(seconds: ra),
      );
    }
    if (res.statusCode >= 500) {
      return ProviderNetworkError(id, 'HTTP ${res.statusCode}');
    }
    if (res.statusCode != 200) {
      return ProviderParseError(id, 'HTTP ${res.statusCode}');
    }
    return parse(isbn, res.body);
  }

  @override
  ProviderResult parse(Isbn13 isbn, String body) {
    final dynamic json;
    try {
      json = jsonDecode(body);
    } on FormatException catch (e) {
      return ProviderParseError(id, e.message);
    }
    if (json is! Map<String, dynamic>) {
      return ProviderParseError(id, 'JSON inesperado');
    }
    if (json.isEmpty) return ProviderNotFound(id);
    final entry = json['ISBN:${isbn.value}'] ?? json.values.first;
    if (entry is! Map<String, dynamic>) {
      return ProviderParseError(id, 'entrada inesperada');
    }
    final d = entry['details'];
    if (d is! Map<String, dynamic>) {
      return ProviderParseError(id, 'sem details');
    }

    // Correspondência de edição pelos identificadores devolvidos, se presentes.
    final ids = <String>{
      for (final k in ['isbn_13', 'isbn_10'])
        if (d[k] is List)
          for (final e in d[k] as List)
            if (e is String) e.replaceAll('-', '').toUpperCase(),
    };
    final wanted = {isbn.value, if (isbn.isbn10 != null) isbn.isbn10!};
    if (ids.isNotEmpty && ids.intersection(wanted).isEmpty) {
      return ProviderNotFound(id, identifierMismatch: true);
    }

    String? str(Object? x) =>
        x is String && x.trim().isNotEmpty ? x.trim() : null;

    final authors = <String>[
      if (d['authors'] is List)
        for (final a in d['authors'] as List)
          if (a is Map)
            if (str(a['name']) case final n? when isAuthor(n, key: str(a['key']))) calm(n),
    ];
    final publishers = d['publishers'];
    final publisher = publishers is List && publishers.isNotEmpty
        ? (publishers.first is String
              ? str(publishers.first)
              : (publishers.first is Map
                    ? str((publishers.first as Map)['name'])
                    : null))
        : null;
    String? lang;
    final langs = d['languages'];
    if (langs is List && langs.isNotEmpty && langs.first is Map) {
      lang = normalizeLanguageCode(str((langs.first as Map)['key']));
    }
    final desc = d['description'];
    final description = str(desc) ?? (desc is Map ? str(desc['value']) : null);
    final pages = d['number_of_pages'];
    final coverIds = [
      if (d['covers'] is List)
        for (final c in d['covers'] as List)
          if (c is int && c > 0) c,
    ];
    final hasCover = entry['thumbnail_url'] is String || coverIds.isNotEmpty;
    final covers = hasCover
        ? dedupUrls([
            openLibraryIsbnCover(isbn),
            for (final c in coverIds) 'https://covers.openlibrary.org/b/id/$c-L.jpg',
          ])
        : const <String>[];
    final title = str(d['title']);
    // Quem traduziu vem em `contributions` ("Tony Ross (Illustrator)") ou em
    // `contributors` (nome e função separados).
    final helpers = [
      for (final c in d['contributions'] is List ? d['contributions'] as List : const [])
        if (c is String) RegExp(r'^(.+?)\s*\(([^)]*)\)$').firstMatch(c.trim()),
    ];
    final translators = {
      for (final m in helpers)
        if (m != null && _translates.hasMatch(m[2]!)) calm(m[1]!),
      for (final c in d['contributors'] is List ? d['contributors'] as List : const [])
        if (c is Map && _translates.hasMatch(str(c['role']) ?? '')) ?(str(c['name']) == null ? null : calm(str(c['name'])!)),
    }.toList();
    final from = d['translated_from'];

    return ProviderFound(
      id,
      BookMetadata.from(
        id,
        isbn,
        title: title == null ? null : tidyTitle(title),
        subtitle: switch (str(d['subtitle'])) { null => null, final s => calm(s) },
        authors: [
          for (final a in authors)
            if (!translators.contains(a)) a,
        ],
        translators: translators,
        originalLanguage: from is List && from.isNotEmpty && from.first is Map ? normalizeLanguageCode(str((from.first as Map)['key'])) : null,
        publisher: publisher,
        publishedYear: parseYear(str(d['publish_date'])),
        pageCount: plausiblePages(pages),
        languageCode: lang,
        description: synopsis(description, title: title),
        coverUrls: covers,
        weak: {if (title != null && isShouting(title)) 'title', if (authors.any(isForeignScript)) 'authors'},
      ),
      body,
    );
  }
}
