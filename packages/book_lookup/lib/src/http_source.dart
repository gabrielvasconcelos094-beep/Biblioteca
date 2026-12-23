import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:isbn_core/isbn_core.dart';

import 'provider.dart';

/// Base das fontes que são "um GET e interpreta": traduz falha de rede, limite
/// de uso e resposta inesperada para os resultados tipados do pacote.
abstract base class HttpSource implements BookMetadataProvider {
  final http.Client client;
  final Duration timeout;
  HttpSource(this.client, {this.timeout = const Duration(seconds: 8)});

  Uri uriFor(Isbn13 isbn);

  /// Códigos que significam "não tenho este livro" (além de lista vazia).
  Set<int> get notFoundCodes => const {404};

  @override
  Future<ProviderResult> lookup(Isbn13 isbn) async {
    final http.Response res;
    try {
      res = await client.get(uriFor(isbn)).timeout(timeout);
    } on TimeoutException {
      return ProviderNetworkError(id, 'tempo esgotado');
    } on Exception catch (e) {
      return ProviderNetworkError(id, e.toString());
    }
    return switch (res.statusCode) {
      200 => parse(isbn, utf8.decode(res.bodyBytes, allowMalformed: true)),
      429 => ProviderRateLimited(id, retryAfter: retryAfterOf(res)),
      final c when notFoundCodes.contains(c) => ProviderNotFound(id),
      final c when c >= 500 => ProviderNetworkError(id, 'HTTP $c'),
      final c => ProviderParseError(id, 'HTTP $c'),
    };
  }
}

Duration? retryAfterOf(http.Response res) {
  final s = int.tryParse(res.headers['retry-after'] ?? '');
  return s == null ? null : Duration(seconds: s);
}
