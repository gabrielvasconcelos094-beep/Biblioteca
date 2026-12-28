import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:isbn_core/isbn_core.dart';

import 'credited.dart';
import 'language_codes.dart';
import 'lookup_orchestrator.dart' show titlesAgree;
import 'metadata.dart';
import 'provider.dart';
import 'tidy_text.dart';

/// BrasilAPI (`/api/isbn/v1/{isbn}`): o registro brasileiro de ISBN (CBL) e,
/// quando ele não tem o livro, a Open Library. É a fonte de referência para
/// livros do Brasil (978-65 e 978-85).
///
/// Os registros antigos da CBL trazem só título e editora. Nesse caso pergunta
/// de novo pela Open Library, que costuma ter autor, páginas e capa; as duas
/// respostas ficam guardadas numa lista JSON.
final class BrasilApiProvider implements BookMetadataProvider {
  static const providerId = 'brasil_api';

  final http.Client _client;
  final Uri _base;
  final Duration timeout;

  BrasilApiProvider(
    this._client, {
    String baseUrl = 'https://brasilapi.com.br/api/isbn/v1',
    this.timeout = const Duration(seconds: 8),
  }) : _base = Uri.parse(baseUrl);

  @override
  String get id => providerId;

  @override
  Future<ProviderResult> lookup(Isbn13 isbn) async {
    final first = await _ask(isbn, timeout);
    if (first is! ProviderFound || first.metadata.authors.isNotEmpty) return first;
    final more = await _ask(isbn, const Duration(seconds: 4), providers: 'open-library');
    if (more is! ProviderFound) return first;
    final both = parse(isbn, '[${first.rawPayload},${more.rawPayload}]');
    return both is ProviderFound ? both : first;
  }

  Future<ProviderResult> _ask(Isbn13 isbn, Duration limit, {String? providers}) async {
    final http.Response res;
    try {
      final uri = Uri.parse('$_base/${isbn.value}');
      res = await _client
          .get(providers == null ? uri : uri.replace(queryParameters: {'providers': providers}))
          .timeout(limit);
    } on TimeoutException {
      return ProviderNetworkError(id, 'tempo esgotado');
    } on Exception catch (e) {
      return ProviderNetworkError(id, e.toString());
    }
    return switch (res.statusCode) {
      200 => parse(isbn, utf8.decode(res.bodyBytes, allowMalformed: true)),
      429 => ProviderRateLimited(id),
      // 400 = "ISBN inválido/não encontrado".
      404 || 400 => ProviderNotFound(id),
      final c when c >= 500 => ProviderNetworkError(id, 'HTTP $c'),
      final c => ProviderParseError(id, 'HTTP $c'),
    };
  }

  @override
  ProviderResult parse(Isbn13 isbn, String body) {
    final Object? json;
    try {
      json = jsonDecode(body);
    } on FormatException catch (e) {
      return ProviderParseError(id, e.message);
    }
    BookMetadata? all;
    var other = false;
    for (final j in json is List ? json : [json]) {
      if (j is! Map<String, dynamic>) return ProviderParseError(id, 'JSON inesperado');
      // A resposta precisa ser do ISBN consultado.
      final returned = (j['isbn'] as String?)?.replaceAll(RegExp(r'[^0-9Xx]'), '').toUpperCase();
      if (returned == null || !{isbn.value, ?isbn.isbn10}.contains(returned)) {
        other |= returned != null;
        continue;
      }
      var m = _toMetadata(isbn, j);
      if (!m.hasTitle) continue;
      // A Open Library por outro caminho não vale como registro.
      if (j['provider'] == 'open-library') m = m.asWeak();
      // A segunda resposta não é o registro: completa, mas não manda.
      all = all == null ? m : (titlesAgree(all.title!, m.title!) ? all.filledFrom(m.asWeak()) : all);
    }
    return all == null ? ProviderNotFound(id, identifierMismatch: other) : ProviderFound(id, all, body);
  }

  BookMetadata _toMetadata(Isbn13 isbn, Map<String, dynamic> json) {
    String? str(String k) {
      final x = json[k];
      return x is String && x.trim().isNotEmpty ? plainText(x) : null;
    }

    final raw = str('title'), cover = str('cover_url'), borrowed = json['provider'] == 'open-library';
    // `format` não é usado: a CBL marca como digitais livros antigos de papel.
    final split = raw == null ? null : splitTitle(tidyTitle(raw));
    final sub = str('subtitle');
    return BookMetadata.from(
      id,
      isbn,
      title: sub == null ? split?.title : tidyTitle(raw!),
      subtitle: sub == null ? split?.subtitle : calm(sub),
      authors: [
        if (json['authors'] is List)
          for (final a in json['authors'] as List)
            if (a is String && isAuthor(a) && !(borrowed && isSuspectWithoutKey(a))) calm(a.trim().replaceAll(RegExp(r'\s+'), ' ')),
      ],
      publisher: switch (str('publisher')) { null => null, final p => calm(p) },
      publishedYear: json['year'] is int ? json['year'] as int : parseYear(str('year')),
      pageCount: plausiblePages(json['page_count']),
      languageCode: normalizeLanguageCode(str('language')),
      description: synopsis(json['synopsis'] is String ? json['synopsis'] as String : null, title: raw),
      coverUrls: [if (cover != null) cover.replaceFirst('http://', 'https://')],
      weak: {if (raw != null && isShouting(raw)) 'title'},
    );
  }
}
