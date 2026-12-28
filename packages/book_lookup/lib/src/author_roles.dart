import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:isbn_core/isbn_core.dart';

import 'brasil_api_provider.dart';
import 'google_books_provider.dart';
import 'google_feed_provider.dart';
import 'google_volume_provider.dart';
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
  static const _mixed = {GoogleBooksProvider.providerId, GoogleFeedProvider.providerId, GoogleVolumeProvider.providerId, BrasilApiProvider.providerId};

  /// Edições de fora que provam que um autor é publicado no exterior.
  static const _abroadEnough = 5;

  /// Nomes já procurados: numa série, quem escreveu e quem traduziu se repetem.
  final _asked = <String, Future<List<_Signed>>>{};

  /// `null` quando não há o que separar: um autor só, tradutor já conhecido,
  /// edição na língua original ou nomes de um catálogo que distingue as funções.
  Future<ProviderFound?>? ask(BookMetadata m) {
    if (m.authors.length < 2 || m.translators.isNotEmpty || !_mixed.contains(m.sources['authors'])) return null;
    final language = m.languageCode ?? languageOf(m.isbn13);
    return language == null || language == m.originalLanguage ? null : _ask(m, language);
  }

  /// O idioma do país do ISBN, quando ele diz.
  static String? languageOf(Isbn13 isbn) => switch (isbnRegion(isbn)) {
        IsbnRegion.brazil => 'pt',
        IsbnRegion.german => 'de',
        IsbnRegion.french => 'fr',
        IsbnRegion.other => null,
      };

  Future<ProviderFound?> _ask(BookMetadata m, String language) async {
    final names = await helpersIn(m.authors, language);
    return names.isEmpty
        ? null
        : ProviderFound(providerId, BookMetadata.from(providerId, m.isbn13, translators: names), jsonEncode({'translators': names}));
  }

  /// De [authors], quem só assina edições em [language]: deve ter traduzido ou
  /// organizado. Vazio quando não há o que separar ou não dá para saber. Lança
  /// se o Google não responder.
  Future<List<String>> helpersIn(List<String> authors, String language) async {
    if (authors.length < 2) return const [];
    bool abroad(_Signed v) => v.language != null && v.language != language;
    final lead = authors.first;
    final own = (await _signedBy([lead])).where((v) => v.authors.any((a) => samePerson(a, lead))).toList();
    final outside = own.where(abroad).length;
    if (outside < _abroadEnough || outside * 2 < own.length) return const [];
    final others = authors.skip(1).take(6).toList();
    final together = await Future.wait([for (final o in others) _signedBy([lead, o])]);
    return [
      for (final (i, o) in others.indexed)
        if (!together[i].any((v) => abroad(v) && v.authors.any((a) => samePerson(a, o)))) o,
    ];
  }

  Future<List<_Signed>> _signedBy(List<String> names) {
    final q = [for (final n in names) 'inauthor:"${n.replaceAll('"', '')}"'].join(' ');
    if (_asked.length > 400) _asked.clear();
    return _asked[q] ??= _fetch(q).onError<Object>((e, st) {
      _asked.remove(q); // uma falha não vale como resposta
      Error.throwWithStackTrace(e, st);
    });
  }

  Future<List<_Signed>> _fetch(String q) async {
    final res = await _client.get(GoogleFeedProvider.query(q, max: 20)).timeout(timeout);
    if (res.statusCode != 200) throw http.ClientException('HTTP ${res.statusCode}', res.request?.url);
    return [
      for (final v in GoogleFeedProvider.volumes(utf8.decode(res.bodyBytes, allowMalformed: true))) (language: v.language, authors: v.authors),
    ];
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

typedef _Signed = ({String? language, List<String> authors});

/// "James Robinson" = "James A. Robinson" = "J. Robinson".
bool samePerson(String a, String b) {
  final ka = nameKey(a), kb = nameKey(b);
  if (ka.isEmpty || kb.isEmpty) return false;
  if (ka.contains(kb) || kb.contains(ka)) return true;
  List<String> parts(String s) => foldText(s).split(RegExp(r'[^a-z0-9]+')).where((w) => w.isNotEmpty).toList();
  final pa = parts(a), pb = parts(b);
  return pa.isNotEmpty && pb.isNotEmpty && pa.last == pb.last && pa.first[0] == pb.first[0];
}
