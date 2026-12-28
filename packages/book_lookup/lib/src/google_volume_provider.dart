import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:isbn_core/isbn_core.dart';

import 'google_feed_provider.dart';
import 'http_source.dart';
import 'provider.dart';

/// Google Books pelo código exato: pergunta que volume é este ISBN (os "Dynamic
/// Links", o recurso documentado para sites ligarem um ISBN à página do livro) e
/// lê a ficha dele.
///
/// A busca do Google esconde muitas edições brasileiras: "isbn:9788582850572"
/// não acha o "Mrs. Dalloway" da Penguin, que está lá, com autora e páginas.
final class GoogleVolumeProvider implements BookMetadataProvider {
  static const providerId = 'google_volume';
  final http.Client client;
  final Duration timeout;
  GoogleVolumeProvider(this.client, {this.timeout = const Duration(seconds: 6)});

  @override
  String get id => providerId;

  /// Aceita vários códigos de uma vez.
  static Uri linksUri(Iterable<Isbn13> isbns) =>
      Uri.https('books.google.com', '/books', {'jscmd': 'viewapi', 'bibkeys': isbns.map((i) => 'ISBN:${i.value}').join(',')});

  static Uri volumeUri(String gid) => Uri.https('books.google.com', '/books/feeds/volumes/$gid');

  /// O volume de cada ISBN na resposta: `var _GBSBookInfo = {"ISBN:…": {…}};`.
  static Map<String, String> links(String body) {
    final a = body.indexOf('{'), b = body.lastIndexOf('}');
    if (a < 0 || b < a) throw const FormatException('resposta inesperada');
    final json = jsonDecode(body.substring(a, b + 1));
    return {
      if (json is Map)
        for (final e in json.entries)
          if (e.value case {'info_url': final String url})
            '${e.key}'.replaceFirst('ISBN:', ''): ?Uri.tryParse(url)?.queryParameters['id'],
    };
  }

  @override
  Future<ProviderResult> lookup(Isbn13 isbn) async {
    try {
      final link = await client.get(linksUri([isbn])).timeout(timeout);
      if (_problem(link) case final p?) return p;
      final gid = links(utf8.decode(link.bodyBytes, allowMalformed: true))[isbn.value];
      if (gid == null) return const ProviderNotFound(providerId);
      final res = await client.get(volumeUri(gid)).timeout(timeout);
      if (_problem(res) case final p?) return p;
      final body = utf8.decode(res.bodyBytes, allowMalformed: true);
      final r = parse(isbn, body);
      return r is ProviderFound && r.metadata.pageCount == null ? await _withPages(isbn, r, body) : r;
    } on TimeoutException {
      return const ProviderNetworkError(providerId, 'tempo esgotado');
    } on FormatException catch (e) {
      return ProviderParseError(providerId, e.message);
    } on Exception catch (e) {
      return ProviderNetworkError(providerId, e.toString());
    }
  }

  static final _brazilian = RegExp(r'^978(85|65)');

  /// O Google às vezes tem outra ficha do mesmo ISBN, esta com as páginas: o
  /// "Fausto" da Editora 34 (413) só aparece assim. As duas ficam guardadas juntas.
  Future<ProviderResult> _withPages(Isbn13 isbn, ProviderFound r, String body) async {
    final m = r.metadata;
    if (!m.hasTitle || m.authors.isEmpty) return r;
    try {
      final q = 'intitle:"${m.title!.replaceAll('"', '')}" inauthor:"${m.authors.first.split(' ').last.replaceAll('"', '')}"${_brazilian.hasMatch(isbn.value) ? ' inpublisher:editora' : ''}';
      final more = await client.get(GoogleFeedProvider.query(q, max: 20)).timeout(const Duration(seconds: 3));
      if (more.statusCode != 200) return r;
      String bare(String xml) => xml.replaceFirst(RegExp(r'^\s*<\?xml[^>]*\?>'), '');
      final both = parse(isbn, '<both>${bare(body)}${bare(utf8.decode(more.bodyBytes, allowMalformed: true))}</both>');
      return both is ProviderFound && both.metadata.pageCount != null ? both : r;
    } on Exception {
      return r;
    }
  }

  ProviderResult? _problem(http.Response res) => switch (res.statusCode) {
        200 => null,
        429 => ProviderRateLimited(providerId, retryAfter: retryAfterOf(res)),
        404 => const ProviderNotFound(providerId),
        final c when c >= 500 => ProviderNetworkError(providerId, 'HTTP $c'),
        final c => ProviderParseError(providerId, 'HTTP $c'),
      };

  /// O volume pode ser de outra edição: sem este ISBN na ficha, não serve.
  @override
  ProviderResult parse(Isbn13 isbn, String body) => GoogleFeedProvider.parseFeed(id, isbn, body);
}
