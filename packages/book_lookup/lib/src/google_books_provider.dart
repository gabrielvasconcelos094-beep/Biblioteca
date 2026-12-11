import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:isbn_core/isbn_core.dart';

import 'language_codes.dart';
import 'metadata.dart';
import 'provider.dart';

/// Google Books (`/books/v1/volumes?q=isbn:`). Sem chave funciona com quota
/// baixa por IP (HTTP 429 é tratado como [ProviderRateLimited]); chave opcional
/// via `--dart-define=GOOGLE_BOOKS_API_KEY=…` (restrinja por pacote + SHA-1).
final class GoogleBooksProvider implements BookMetadataProvider {
  static const providerId = 'google_books';

  final http.Client _client;
  final String? apiKey;

  /// Chave lida a cada consulta (permite o usuário informá-la nas configurações
  /// sem reiniciar o app). Tem precedência sobre [apiKey].
  final String? Function()? apiKeyProvider;
  final Uri _base;
  final Duration timeout;
  final Duration retryDelay;

  GoogleBooksProvider(
    this._client, {
    this.apiKey,
    this.apiKeyProvider,
    String baseUrl = 'https://www.googleapis.com/books/v1/volumes',
    this.timeout = const Duration(seconds: 6),
    this.retryDelay = const Duration(milliseconds: 1200),
  }) : _base = Uri.parse(baseUrl);

  @override
  String get id => providerId;

  @override
  Future<ProviderResult> lookup(Isbn13 isbn) async {
    final key = (apiKeyProvider?.call()?.trim().isNotEmpty ?? false) ? apiKeyProvider!()!.trim() : apiKey;
    final uri = _base.replace(
      queryParameters: {
        'q': 'isbn:${isbn.value}',
        'maxResults': '5',
        if (key != null && key.isNotEmpty) 'key': key,
      },
    );
    http.Response res;
    try {
      res = await _client.get(uri).timeout(timeout);
      // 429 sem chave é comum (quota por IP): uma nova tentativa curta antes de desistir.
      if (res.statusCode == 429) {
        await Future<void>.delayed(retryDelay);
        res = await _client.get(uri).timeout(timeout);
      }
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
    final items = json['items'];
    if (items == null || (items is List && items.isEmpty)) {
      return ProviderNotFound(id);
    }
    if (items is! List) return ProviderParseError(id, 'items não é lista');

    // Correspondência de edição: só aceitamos volumes cujos identificadores
    // contenham o ISBN-13 consultado (ou o ISBN-10 equivalente).
    final wanted = {isbn.value, if (isbn.isbn10 != null) isbn.isbn10!};
    for (final item in items) {
      if (item is! Map<String, dynamic>) continue;
      final info = item['volumeInfo'];
      if (info is! Map<String, dynamic>) continue;
      final ids = <String>{};
      final raw = info['industryIdentifiers'];
      if (raw is List) {
        for (final e in raw) {
          if (e is Map && e['identifier'] is String) {
            ids.add(
              (e['identifier'] as String).replaceAll('-', '').toUpperCase(),
            );
          }
        }
      }
      if (ids.intersection(wanted).isEmpty) continue;
      return ProviderFound(id, _toMetadata(isbn, info), body);
    }
    return ProviderNotFound(id, identifierMismatch: true);
  }

  BookMetadata _toMetadata(Isbn13 isbn, Map<String, dynamic> v) {
    String? str(String k) {
      final x = v[k];
      return x is String && x.trim().isNotEmpty ? x.trim() : null;
    }

    final authors = <String>[
      if (v['authors'] is List)
        for (final a in v['authors'] as List)
          if (a is String && a.trim().isNotEmpty) a.trim(),
    ];
    String? cover;
    final links = v['imageLinks'];
    if (links is Map) {
      cover = (links['thumbnail'] ?? links['smallThumbnail']) as String?;
      // Google devolve http:// e zoom=1; forçamos https (cleartext é bloqueado no Android).
      cover = cover?.replaceFirst('http://', 'https://');
    }
    final pages = v['pageCount'];
    final fields = {
      for (final k in [
        if (str('title') != null) 'title',
        if (str('subtitle') != null) 'subtitle',
        if (authors.isNotEmpty) 'authors',
        if (str('publisher') != null) 'publisher',
        if (parseYear(str('publishedDate')) != null) 'publishedYear',
        if (pages is int && pages > 0) 'pageCount',
        if (normalizeLanguageCode(str('language')) != null) 'languageCode',
        if (str('description') != null) 'description',
        if (cover != null) 'coverUrl',
      ])
        k: providerId,
    };
    return BookMetadata(
      isbn13: isbn,
      title: str('title'),
      subtitle: str('subtitle'),
      authors: authors,
      publisher: str('publisher'),
      publishedYear: parseYear(str('publishedDate')),
      pageCount: pages is int && pages > 0 ? pages : null,
      languageCode: normalizeLanguageCode(str('language')),
      description: str('description'),
      coverUrl: cover,
      sources: fields,
    );
  }
}
