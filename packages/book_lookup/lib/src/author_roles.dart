import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:isbn_core/isbn_core.dart';

import 'brasil_api_provider.dart';
import 'google_books_provider.dart';
import 'google_feed_provider.dart';
import 'metadata.dart';
import 'provider.dart';
import 'source_plan.dart';
import 'tidy_text.dart';

/// Separa quem escreveu de quem traduziu.
///
/// O Google Books e o registro brasileiro dão uma lista só de nomes ("George
/// Orwell, Heloisa Jahn, Alexandre Hubner"). A diferença aparece nas edições de
/// outros países: coautor de verdade assina todas; quem traduziu ou organizou só
/// existe nas edições deste idioma. Só decide quando o primeiro nome é publicado
/// no exterior; na dúvida, a lista fica como veio. Conferido ao vivo com 25
/// duplas reais em dezembro de 2026: todas separadas como deviam.
final class AuthorRoles {
  static const providerId = 'author_roles';
  final http.Client _client;
  final Duration timeout;
  AuthorRoles(this._client, {this.timeout = const Duration(seconds: 4)});

  /// Fontes que misturam autores com quem colaborou.
  static const _mixed = {GoogleBooksProvider.providerId, GoogleFeedProvider.providerId, BrasilApiProvider.providerId};

  /// Edições de fora que provam que um autor é publicado no exterior.
  static const _abroadEnough = 5;

  /// `null` quando não há o que separar: um autor só, tradutor já conhecido ou
  /// nomes de um catálogo que distingue as funções.
  Future<ProviderFound?>? ask(BookMetadata m) {
    if (m.authors.length < 2 || m.translators.isNotEmpty || !_mixed.contains(m.sources['authors'])) return null;
    final language = m.languageCode ??
        switch (isbnRegion(m.isbn13)) {
          IsbnRegion.brazil => 'pt',
          IsbnRegion.german => 'de',
          IsbnRegion.french => 'fr',
          IsbnRegion.other => null,
        };
    return language == null ? null : _ask(m, language);
  }

  Future<ProviderFound?> _ask(BookMetadata m, String language) async {
    bool abroad(FeedVolume v) => v.language != null && v.language != language;
    final lead = m.authors.first;
    final own = (await _signedBy([lead])).where((v) => v.authors.any((a) => samePerson(a, lead))).toList();
    final outside = own.where(abroad).length;
    if (outside < _abroadEnough || outside * 2 < own.length) return null;
    final others = m.authors.skip(1).take(6).toList();
    final together = await Future.wait([for (final o in others) _signedBy([lead, o])]);
    final helpers = [
      for (final (i, o) in others.indexed)
        if (!together[i].any((v) => abroad(v) && v.authors.any((a) => samePerson(a, o)))) o,
    ];
    if (helpers.isEmpty) return null;
    return ProviderFound(
        providerId, BookMetadata.from(providerId, m.isbn13, translators: helpers), jsonEncode({'translators': helpers}));
  }

  Future<List<FeedVolume>> _signedBy(List<String> names) async {
    final q = [for (final n in names) 'inauthor:"${n.replaceAll('"', '')}"'].join(' ');
    final res = await _client.get(GoogleFeedProvider.query(q, max: 20)).timeout(timeout);
    if (res.statusCode != 200) throw http.ClientException('HTTP ${res.statusCode}', res.request?.url);
    return GoogleFeedProvider.volumes(utf8.decode(res.bodyBytes, allowMalformed: true));
  }

  /// Refaz o resultado a partir do que ficou guardado.
  ProviderResult parse(Isbn13 isbn, String body) {
    try {
      final names = ((jsonDecode(body) as Map)['translators'] as List).whereType<String>().toList();
      return names.isEmpty
          ? const ProviderNotFound(providerId)
          : ProviderFound(providerId, BookMetadata.from(providerId, isbn, translators: names), body);
    } on Object catch (e) {
      return ProviderParseError(providerId, '$e');
    }
  }
}

/// "James Robinson" = "James A. Robinson" = "J. Robinson".
bool samePerson(String a, String b) {
  final ka = nameKey(a), kb = nameKey(b);
  if (ka.isEmpty || kb.isEmpty) return false;
  if (ka.contains(kb) || kb.contains(ka)) return true;
  List<String> parts(String s) => foldText(s).split(RegExp(r'[^a-z0-9]+')).where((w) => w.isNotEmpty).toList();
  final pa = parts(a), pb = parts(b);
  return pa.isNotEmpty && pb.isNotEmpty && pa.last == pb.last && pa.first[0] == pb.first[0];
}
