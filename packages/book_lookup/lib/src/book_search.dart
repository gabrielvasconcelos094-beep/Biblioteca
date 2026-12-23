import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:isbn_core/isbn_core.dart';

import 'cover_candidates.dart';
import 'google_books_provider.dart';
import 'google_feed_provider.dart';
import 'language_codes.dart';
import 'library_catalogs.dart';
import 'metadata.dart';
import 'open_library_provider.dart';
import 'tidy_text.dart';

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

  /// Campos que só os catálogos de biblioteca trazem (tradutor, original…).
  final BookMetadata? extra;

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
    this.extra,
  });

  factory BookSearchResult.fromMetadata(String source, BookMetadata m) => BookSearchResult(
        title: m.title!,
        subtitle: m.subtitle,
        authors: m.authors,
        publisher: m.publisher,
        year: m.publishedYear,
        pageCount: m.pageCount,
        languageCode: m.languageCode,
        description: m.description,
        isbn: m.isbn13,
        coverUrls: m.allCoverUrls,
        sources: {source},
        extra: m,
      );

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
        extra: extra ?? o.extra,
      );

  /// Metadados no formato da busca por ISBN (para o cadastro). [forIsbn]: o
  /// código que o usuário leu no exemplar dele vence o da fonte.
  BookMetadata? toMetadata({Isbn13? forIsbn}) {
    final i = forIsbn ?? isbn;
    if (i == null) return null;
    return BookMetadata(
      isbn13: i,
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
    ).filledFrom(extra);
  }
}

/// Por que uma fonte não trouxe resultados na busca por título.
enum SearchFailure { network, rateLimited }

/// Estado da busca enquanto as fontes respondem.
final class SearchSnapshot {
  final List<BookSearchResult> results;
  final bool done;

  /// Fontes que falharam (as que responderam "nada" não entram aqui).
  final Map<String, SearchFailure> failures;

  /// Fontes que responderam, com ou sem resultados.
  final Set<String> answered;
  const SearchSnapshot(this.results, {required this.done, this.failures = const {}, this.answered = const {}});

  /// Nenhuma fonte conseguiu responder: não dá para dizer "não existe".
  bool get allFailed => done && answered.isEmpty && failures.isNotEmpty;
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

/// Uma palavra que quase todo livro de um idioma tem. O feed do Google procura
/// no texto e ignora o filtro de idioma: com "uma" na consulta, "1984 orwell"
/// passa de nenhuma para 19 edições em português entre as 20 primeiras
/// (conferido em dezembro de 2026). Só entram idiomas em que isso funcionou.
const _everyBookSays = {
  'pt': 'uma', 'en': 'the', 'es': 'los', 'fr': 'les', 'de': 'eine', 'it': 'della', //
  'ca': 'amb', 'nl': 'een', 'sv': 'och', 'pl': 'jest',
};

/// Palavras que dizem em que idioma a pessoa escreveu a consulta.
const _telling = {
  'the': 'en', 'of': 'en', 'and': 'en', 'les': 'fr', 'et': 'fr', 'une': 'fr', 'du': 'fr', 'der': 'de', 'die': 'de', //
  'und': 'de', 'los': 'es', 'el': 'es', 'las': 'es', 'y': 'es', 'il': 'it', 'della': 'it', 'gli': 'it', //
  'uma': 'pt', 'do': 'pt', 'dos': 'pt', 'os': 'pt', 'ao': 'pt', 'um': 'pt',
};

/// Resumos, guias e cadernos sobre um livro, que não são o livro.
final _about = RegExp(
    r'\b(resumo|resumen|summary|sumario|analise|analisis|analysis|fiche de lecture|zusammenfassung|workbook|caderno de (exercicios|atividades)|guia de (estudo|leitura)|study guide|sparknotes|cliffsnotes|bookrags|quicklet)\b');

/// Busca livre por título, autor ou os dois ("dom casmurro machado"), nas
/// fontes em paralelo. Os resultados aparecem conforme chegam; a mesma edição
/// (mesmo ISBN) vinda de duas fontes é fundida. Se o Google estiver sem cota,
/// entra o feed reserva; se vier pouca coisa, o catálogo K10plus.
///
/// Cada fonte entrega primeiro o que mais combina com a consulta e com os
/// idiomas de quem lê ([watch]); o que já apareceu não muda de lugar.
final class BookSearch {
  final http.Client _client;
  final GoogleBooksProvider? google;
  final Duration timeout;
  final Uri _openLibrary;

  /// Usa também os catálogos reserva (feed do Google e K10plus).
  final bool fallbacks;

  /// Abaixo disto vale perguntar também ao K10plus.
  static const _few = 6;

  BookSearch(
    this._client, {
    this.google,
    this.timeout = const Duration(seconds: 8),
    this.fallbacks = true,
    String openLibraryUrl = 'https://openlibrary.org/search.json',
  }) : _openLibrary = Uri.parse(openLibraryUrl);

  Future<List<BookSearchResult>> search(String query, {int max = 40, List<String> readIn = const ['pt'], String? only}) async =>
      (await watch(query, max: max, readIn: readIn, only: only).last).results;

  /// [readIn]: idiomas de quem lê, do mais para o menos usado; o primeiro ganha
  /// uma consulta só para ele. [only]: traz apenas edições neste idioma.
  Stream<SearchSnapshot> watch(String query, {int max = 40, List<String> readIn = const ['pt'], String? only}) {
    final q = query.trim();
    if (q.length < 2) return Stream.value(const SearchSnapshot([], done: true));
    final said = [for (final w in foldText(q).split(RegExp(r'\s+'))) ?_telling[w]].firstOrNull;
    final langs = {?only, ?said, ...readIn}.toList();
    final ranking = _Ranking(q, langs);
    final focus = langs.firstOrNull;
    final controller = StreamController<SearchSnapshot>();
    final out = <BookSearchResult>[];
    final byIsbn = <String, int>{};
    final byTitle = <String, int>{};
    final failures = <String, SearchFailure>{};
    final answered = <String>{};

    String key(BookSearchResult r) => '${nameKey(r.title)}|${r.authors.isEmpty ? '' : nameKey(r.authors.first)}';
    void add(List<BookSearchResult> list) {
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
        if (out.length >= max) continue;
        if (r.isbn != null) byIsbn[r.isbn!.value] = out.length;
        byTitle.putIfAbsent(key(r), () => out.length);
        out.add(r);
      }
    }

    void emit(bool done) {
      if (controller.isClosed) return;
      controller.add(SearchSnapshot(List.unmodifiable(out),
          done: done, failures: Map.unmodifiable(failures), answered: Set.unmodifiable(answered)));
    }

    Future<bool> run(String id, Future<List<BookSearchResult>> Function() f) async {
      var ok = true;
      try {
        final r = await f();
        answered.add(id);
        add(ranking.sort(only == null ? r : r.where((x) => x.languageCode == only)));
      } on _Limited {
        failures[id] = SearchFailure.rateLimited;
        ok = false;
      } on Object {
        failures[id] = SearchFailure.network;
        ok = false;
      }
      emit(false);
      return ok;
    }

    controller.onListen = () async {
      await Future.wait([
        if (google != null)
          () async {
            // Sem chave a API não responde: vai direto ao feed.
            final ok = google!.hasKey &&
                await run(
                    GoogleBooksProvider.providerId,
                    () => _both(ranking, only == null ? () => _google(q) : null, focus == null ? null : () => _google(q, language: focus)));
            if (!ok && fallbacks) {
              final hint = _everyBookSays[focus];
              await run(GoogleFeedProvider.providerId,
                  () => _both(ranking, only == null || hint == null ? () => _feed(q) : null, hint == null ? null : () => _feed('$q $hint')));
            }
          }(),
        run(OpenLibraryProvider.providerId, () => _openLib(q, focus, only: only != null)),
      ]);
      if (fallbacks && out.length < _few) await run(K10plusProvider.providerId, () => _k10plus(q));
      emit(true);
      await controller.close();
    };
    return controller.stream;
  }

  /// A consulta como foi escrita e a do idioma de quem lê, juntas. A segunda
  /// procura também no texto dos livros: só fica o que combina com a consulta.
  /// Uma pode falhar sem derrubar a outra.
  Future<List<BookSearchResult>> _both(
    _Ranking ranking,
    Future<List<BookSearchResult>> Function()? plain,
    Future<List<BookSearchResult>> Function()? focused,
  ) async {
    Object? failure;
    Future<List<BookSearchResult>> safely(Future<List<BookSearchResult>> Function()? f) async {
      try {
        return f == null ? const [] : await f();
      } on Object catch (e) {
        failure = e;
        return const [];
      }
    }

    final (a, b) = await (safely(plain), safely(focused)).wait;
    final all = [...a, ...b.where(ranking.fits)];
    if (all.isEmpty && failure != null) throw failure!;
    return all;
  }

  Future<http.Response> _get(Uri uri) async => _checked(await _client.get(uri).timeout(timeout));

  http.Response _checked(http.Response res) {
    if (res.statusCode == 429) throw const _Limited();
    if (res.statusCode != 200) throw http.ClientException('HTTP ${res.statusCode}', res.request?.url);
    return res;
  }

  /// Capas de outras edições pelo título (e autor). Cada item são as variações
  /// de URL de uma mesma capa, da maior para a menor. As fontes respondem em
  /// paralelo e as capas se intercalam: a que falhar não esconde a outra.
  Future<List<List<String>>> coversByTitle(String title, {String? author, int max = 12}) async {
    final t = title.trim(), a = author?.trim() ?? '';
    if (t.isEmpty) return const [];
    Future<List<List<String>>> safely(Future<List<List<String>>> Function() f) async {
      try {
        return await f();
      } on Object {
        return const [];
      }
    }

    final found = await Future.wait([
      safely(() async {
        final api = google?.hasKey ?? false ? await google!.searchCovers(t, author: a, max: max) : const <List<String>>[];
        if (api.isNotEmpty || !fallbacks) return api;
        final res = await _get(GoogleFeedProvider.query(a.isEmpty ? 'intitle:$t' : 'intitle:$t inauthor:$a', max: 20));
        return [
          for (final v in GoogleFeedProvider.volumes(utf8.decode(res.bodyBytes, allowMalformed: true)))
            if (v.covers.isNotEmpty) v.covers,
        ];
      }),
      safely(() async {
        final res = await _get(_openLibrary.replace(queryParameters: {'title': t, if (a.isNotEmpty) 'author': a, 'limit': '20', 'fields': 'cover_i'}));
        final json = jsonDecode(utf8.decode(res.bodyBytes));
        return [
          for (final d in (json is Map && json['docs'] is List ? json['docs'] as List : const []))
            if (d is Map)
              if (d['cover_i'] case final int c when c > 0) ['https://covers.openlibrary.org/b/id/$c-L.jpg'],
        ];
      }),
    ]);
    final out = <List<String>>[];
    final seen = <String>{};
    for (var i = 0; i < 20 && out.length < max; i++) {
      for (final list in found) {
        if (i < list.length && out.length < max && seen.add(list[i].last)) out.add(list[i]);
      }
    }
    return out;
  }

  Future<List<BookSearchResult>> _google(String q, {String? language}) async {
    final g = google!;
    if (g.blocked) throw const _Limited();
    final res = _checked(await g.ask({'q': q, 'maxResults': '20', 'printType': 'books', 'langRestrict': ?language}));
    final json = jsonDecode(utf8.decode(res.bodyBytes));
    final items = json is Map ? json['items'] : null;
    if (items is! List) return const [];
    return [
      for (final it in items)
        if (it is Map && it['volumeInfo'] is Map) ?_fromGoogle(it['volumeInfo'] as Map),
    ];
  }

  Future<List<BookSearchResult>> _feed(String q) async {
    final res = await _get(GoogleFeedProvider.query(q, max: 20));
    return [
      for (final v in GoogleFeedProvider.volumes(utf8.decode(res.bodyBytes, allowMalformed: true)))
        BookSearchResult(
          title: v.title,
          subtitle: v.subtitle,
          authors: v.authors,
          publisher: v.publisher,
          year: v.year,
          pageCount: v.pages,
          languageCode: v.language,
          description: v.description,
          isbn: _isbnFrom(v.ids),
          coverUrls: v.covers,
          sources: const {GoogleFeedProvider.providerId},
        ),
    ];
  }

  Future<List<BookSearchResult>> _k10plus(String q) async {
    final res = await _get(K10plusProvider.searchUri(q));
    return [
      for (final m in K10plusProvider(_client).searchResults(utf8.decode(res.bodyBytes, allowMalformed: true)))
        BookSearchResult.fromMetadata(K10plusProvider.providerId, m),
    ];
  }

  BookSearchResult? _fromGoogle(Map v) {
    String? str(Object? x) => x is String && x.trim().isNotEmpty ? plainText(x) : null;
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
      title: tidyTitle(title),
      subtitle: str(v['subtitle']),
      authors: [
        if (v['authors'] is List)
          for (final a in v['authors'] as List)
            if (str(a) != null) calm(str(a)!),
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

  /// A Open Library acha OBRAS, com o título da língua original. Com `lang` ela
  /// aponta a edição de cada obra que melhor serve a quem lê; essa é a que vale.
  /// [only]: só obras que têm edição no idioma pedido.
  Future<List<BookSearchResult>> _openLib(String q, String? language, {bool only = false}) async {
    final marc = only && language != null ? marcLanguage(language) : null;
    final res = await _get(_openLibrary.replace(queryParameters: {
      'q': marc == null ? q : '$q language:$marc',
      'lang': ?language,
      'limit': '20',
      'fields': 'title,subtitle,author_name,first_publish_year,isbn,cover_i,number_of_pages_median,language,publisher,'
          'editions,editions.title,editions.subtitle,editions.isbn,editions.language,editions.publisher,editions.publish_year,editions.cover_i',
    }));
    final json = jsonDecode(utf8.decode(res.bodyBytes));
    final docs = json is Map ? json['docs'] : null;
    if (docs is! List) return const [];
    String? str(Object? x) => x is String && x.trim().isNotEmpty ? x.trim() : null;
    List<String> strings(Object? l) => [if (l is List) for (final x in l) ?str(x)];
    final out = <BookSearchResult>[];
    for (final d in docs.whereType<Map>()) {
      final found = d['editions'] is Map ? (d['editions'] as Map)['docs'] : null;
      final e = found is List ? found.whereType<Map>().where((e) => str(e['title']) != null).firstOrNull : null;
      final b = e ?? d;
      final title = str(b['title']);
      if (title == null) continue;
      final isbn = _isbnFrom(strings(b['isbn']), preferBrazil: true);
      final langs = strings(b['language']);
      final years = e?['publish_year'];
      final pages = d['number_of_pages_median'];
      out.add(BookSearchResult(
        title: tidyTitle(title),
        subtitle: switch (str(b['subtitle'])) { null => null, final s => calm(s) },
        authors: [for (final a in strings(d['author_name'])) calm(a)],
        publisher: strings(b['publisher']).firstOrNull,
        year: switch (e == null ? d['first_publish_year'] : (years is List ? years.firstOrNull : years)) { final int y => y, _ => null },
        // A média das edições não diz quantas páginas tem ESTA.
        pageCount: e == null && pages is int && pages > 0 ? pages : null,
        // A obra lista os idiomas de TODAS as edições: só vale se houver um só.
        languageCode: langs.length == 1 ? normalizeLanguageCode(langs.first) : null,
        isbn: isbn,
        coverUrls: [
          for (final c in {b['cover_i'], if (e != null && b['cover_i'] == null) d['cover_i']})
            if (c is int && c > 0) 'https://covers.openlibrary.org/b/id/$c-L.jpg',
          if (isbn != null) openLibraryIsbnCover(isbn),
        ],
        sources: const {OpenLibraryProvider.providerId},
      ));
    }
    return out;
  }
}

/// Põe na frente o que mais combina com a consulta e com quem lê.
final class _Ranking {
  final List<String> words;
  final String _key;
  final bool _wantsAbout;
  final List<String> languages;

  _Ranking(String query, this.languages)
      : words = _wordsOf(query),
        _key = nameKey(query),
        _wantsAbout = _about.hasMatch(foldText(query));

  static List<String> _wordsOf(String s) {
    final all = foldText(s).split(RegExp(r'[^a-z0-9]+')).where((w) => w.isNotEmpty).toList();
    final strong = all.where((w) => w.length >= 3 && !_telling.containsKey(w)).toList();
    return strong.isEmpty ? all : strong;
  }

  /// Fração das palavras da consulta que aparecem no título ou nos autores.
  double _hits(BookSearchResult r) {
    if (words.isEmpty) return 1;
    final text = foldText([r.title, ?r.subtitle, ...r.authors].join(' '));
    return words.where(text.contains).length / words.length;
  }

  bool fits(BookSearchResult r) => _hits(r) >= .5;

  double _score(BookSearchResult r) {
    final lang = languages.indexOf(r.languageCode ?? '');
    final title = nameKey(r.title), authors = foldText(r.authors.join(' '));
    return _hits(r) * 100 +
        (lang == 0 ? 30 : (lang > 0 ? 18 : (r.languageCode == null ? 5 : 0))) +
        // Procurou por uma pessoa: os livros dela vêm antes dos livros sobre ela.
        (words.isNotEmpty && words.every(authors.contains) ? 30 : 0) +
        // O livro com esse nome, mesmo noutro idioma, antes de um livro sobre ele.
        (title.isNotEmpty && _key.contains(title) ? 25 : 0) +
        (r.isbn == null ? 0 : 6) +
        (r.coverUrls.isEmpty ? 0 : 4) -
        (!_wantsAbout && _about.hasMatch(foldText('${r.title} ${r.subtitle ?? ''} ${r.authors.join(' ')}')) ? 60 : 0);
  }

  /// Ordem estável: empates ficam como a fonte mandou. Havendo o que se pediu,
  /// sai o que não tem nenhuma palavra em comum.
  List<BookSearchResult> sort(Iterable<BookSearchResult> list) {
    final enough = list.where((r) => _hits(r) == 1).length >= 3;
    final scored = [
      for (final (i, r) in list.indexed)
        if (!enough || _hits(r) > 0) (i, _score(r), r),
    ]..sort((a, b) => a.$2 == b.$2 ? a.$1.compareTo(b.$1) : b.$2.compareTo(a.$2));
    return [for (final s in scored) s.$3];
  }
}

final class _Limited implements Exception {
  const _Limited();
}
