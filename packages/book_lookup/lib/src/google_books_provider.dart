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

  /// Depois de um 429 a API fica de fora por este tempo: insistir só atrasa a
  /// consulta (a cota sem chave é diária e dividida com o mundo todo).
  final Duration cooldown;
  DateTime? _blockedUntil;
  String? _blockedKey;

  GoogleBooksProvider(
    this._client, {
    this.apiKey,
    this.apiKeyProvider,
    String baseUrl = 'https://www.googleapis.com/books/v1/volumes',
    this.timeout = const Duration(seconds: 6),
    this.retryDelay = const Duration(milliseconds: 1200),
    this.cooldown = const Duration(minutes: 10),
  }) : _base = Uri.parse(baseUrl);

  @override
  String get id => providerId;

  /// Chave em uso agora (configurações têm precedência sobre [apiKey]).
  String? get currentKey =>
      (apiKeyProvider?.call()?.trim().isNotEmpty ?? false) ? apiKeyProvider!()!.trim() : apiKey;

  String get baseUrl => _base.toString();

  /// Sem cota agora (com a chave atual). Trocar a chave libera na hora.
  bool get blocked =>
      _blockedUntil != null && _blockedKey == (currentKey ?? '') && DateTime.now().isBefore(_blockedUntil!);

  void _block() {
    _blockedUntil = DateTime.now().add(cooldown);
    _blockedKey = currentKey ?? '';
  }

  @override
  Future<ProviderResult> lookup(Isbn13 isbn) async {
    if (blocked) return ProviderRateLimited(id, retryAfter: _blockedUntil!.difference(DateTime.now()));
    final key = currentKey;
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
      _block();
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

  /// Capas de OUTRAS edições/volumes pelo título (e autor): para livros sem
  /// ISBN ou cuja edição não tem capa cadastrada. Devolve, por volume e na
  /// ordem de relevância do Google, as variações de URL da capa (a primeira
  /// válida vale). Falhas viram lista vazia.
  Future<List<List<String>>> searchCovers(String title, {String? author, int max = 12}) async {
    final t = title.trim();
    if (t.isEmpty) return const [];
    final key = currentKey;
    final a = author?.trim() ?? '';
    final uri = _base.replace(queryParameters: {
      'q': a.isEmpty ? 'intitle:$t' : 'intitle:$t inauthor:$a',
      'maxResults': '20',
      'printType': 'books',
      if (key != null && key.isNotEmpty) 'key': key,
    });
    try {
      final res = await _client.get(uri).timeout(timeout);
      if (res.statusCode != 200) return const [];
      final json = jsonDecode(res.body);
      final items = json is Map ? json['items'] : null;
      if (items is! List) return const [];
      final out = <List<String>>[];
      final seen = <String>{};
      for (final item in items) {
        final links = item is Map && item['volumeInfo'] is Map ? (item['volumeInfo'] as Map)['imageLinks'] : null;
        if (links is! Map) continue;
        final v = googleCoverVariants(links);
        if (v.isNotEmpty && seen.add(v.last)) out.add(v);
        if (out.length >= max) break;
      }
      return out;
    } on Object {
      return const [];
    }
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
    final links = v['imageLinks'];
    final covers = links is Map ? googleCoverVariants(links) : const <String>[];
    final cover = covers.isEmpty ? null : covers.first;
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
      coverUrls: covers,
      sources: fields,
    );
  }
}

/// URLs de capa do Google Books, da maior para a menor. O Google devolve
/// `http://`, `zoom=1` (≈128 px) e às vezes `edge=curl` (canto "dobrado"):
/// forçamos https (cleartext é bloqueado no Android), tiramos a dobra e pedimos
/// uma versão maior via `fife=w800`, mantendo a original como reserva.
List<String> googleCoverVariants(Map<dynamic, dynamic> links) {
  final out = <String>[];
  for (final k in const [
    'extraLarge',
    'large',
    'medium',
    'small',
    'thumbnail',
    'smallThumbnail',
  ]) {
    final u = links[k];
    if (u is! String || u.trim().isEmpty) continue;
    final s = u
        .trim()
        .replaceFirst('http://', 'https://')
        .replaceAll('&edge=curl', '')
        .replaceAll('edge=curl&', '');
    if (s.contains('books/content') && !s.contains('fife=')) {
      out.add('$s&fife=w800');
    }
    out.add(s);
  }
  return dedupUrls(out);
}
