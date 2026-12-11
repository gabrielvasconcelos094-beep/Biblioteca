import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:isbn_core/isbn_core.dart';

import 'language_codes.dart';
import 'metadata.dart';
import 'provider.dart';

/// BrasilAPI (`/api/isbn/v1/{isbn}`): agrega CBL, Mercado Editorial, Open Library
/// e Google Books. Cobre bem livros brasileiros (978-65 / 978-85), onde o
/// Open Library costuma não ter registro e o Google Books sem chave limita o uso.
final class BrasilApiProvider implements BookMetadataProvider {
  static const providerId = 'brasil_api';

  final http.Client _client;
  final Uri _base;
  final Duration timeout;

  BrasilApiProvider(
    this._client, {
    String baseUrl = 'https://brasilapi.com.br/api/isbn/v1',
    this.timeout = const Duration(seconds: 10),
  }) : _base = Uri.parse(baseUrl);

  @override
  String get id => providerId;

  @override
  Future<ProviderResult> lookup(Isbn13 isbn) async {
    final http.Response res;
    try {
      res = await _client
          .get(Uri.parse('$_base/${isbn.value}'))
          .timeout(timeout);
    } on TimeoutException {
      return ProviderNetworkError(id, 'tempo esgotado');
    } on Exception catch (e) {
      return ProviderNetworkError(id, e.toString());
    }
    if (res.statusCode == 429) return ProviderRateLimited(id);
    if (res.statusCode == 404) return ProviderNotFound(id);
    // 400 com mensagem "ISBN inválido/não encontrado" e 5xx de provedores a montante.
    if (res.statusCode == 400) return ProviderNotFound(id);
    if (res.statusCode >= 500) return ProviderNetworkError(id, 'HTTP ${res.statusCode}');
    if (res.statusCode != 200) return ProviderParseError(id, 'HTTP ${res.statusCode}');
    return parse(isbn, utf8.decode(res.bodyBytes, allowMalformed: true));
  }

  @override
  ProviderResult parse(Isbn13 isbn, String body) {
    final dynamic json;
    try {
      json = jsonDecode(body);
    } on FormatException catch (e) {
      return ProviderParseError(id, e.message);
    }
    if (json is! Map<String, dynamic>) return ProviderParseError(id, 'JSON inesperado');
    // A resposta precisa ser do ISBN consultado.
    final returned = (json['isbn'] as String?)?.replaceAll(RegExp(r'[^0-9Xx]'), '');
    final wanted = {isbn.value, if (isbn.isbn10 != null) isbn.isbn10!};
    if (returned == null || !wanted.contains(returned.toUpperCase())) {
      return ProviderNotFound(id, identifierMismatch: returned != null);
    }
    String? str(String k) {
      final x = json[k];
      return x is String && x.trim().isNotEmpty ? x.trim() : null;
    }

    final authors = <String>[
      if (json['authors'] is List)
        for (final a in json['authors'] as List)
          if (a is String && a.trim().isNotEmpty) a.trim(),
    ];
    final pages = json['page_count'];
    final year = json['year'] is int ? json['year'] as int : parseYear(str('year'));
    final cover = str('cover_url')?.replaceFirst('http://', 'https://');
    final title = str('title');
    if (title == null) return ProviderNotFound(id);
    final lang = normalizeLanguageCode(str('language'));
    final fields = {
      for (final k in [
        'title',
        if (str('subtitle') != null) 'subtitle',
        if (authors.isNotEmpty) 'authors',
        if (str('publisher') != null) 'publisher',
        if (year != null) 'publishedYear',
        if (pages is int && pages > 0) 'pageCount',
        if (lang != null) 'languageCode',
        if (str('synopsis') != null) 'description',
        if (cover != null) 'coverUrl',
      ])
        k: providerId,
    };
    return ProviderFound(
      id,
      BookMetadata(
        isbn13: isbn,
        title: title,
        subtitle: str('subtitle'),
        authors: authors,
        publisher: str('publisher'),
        publishedYear: year,
        pageCount: pages is int && pages > 0 ? pages : null,
        languageCode: lang,
        description: str('synopsis'),
        coverUrl: cover,
        sources: fields,
      ),
      body,
    );
  }
}
