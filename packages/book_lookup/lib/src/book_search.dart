import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:isbn_core/isbn_core.dart';

import 'club_covers.dart';
import 'cover_candidates.dart';
import 'credited.dart';
import 'google_books_provider.dart';
import 'google_feed_provider.dart';
import 'google_volume_provider.dart';
import 'house_table.dart';
import 'house_table_others.dart';
import 'language_codes.dart';
import 'library_catalogs.dart';
import 'metadata.dart';
import 'open_library_provider.dart';
import 'search_query.dart';
import 'search_ranking.dart';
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

  /// O livro do clube que este resultado é.
  final ClubEdition? club;

  /// O volume no Google Books, quando veio de lá.
  final String? gid;

  /// De quantas edições da obra a fonte sabe: um livro muito publicado é quase
  /// sempre o que se procura.
  final int editions;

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
    this.club,
    this.gid,
    this.editions = 1,
  });

  /// A edição, para reconhecê-la de uma resposta para outra.
  String get key => isbn?.value ?? '${nameKey(title)}|${authors.isEmpty ? '' : nameKey(authors.first)}|${year ?? ''}${sources.contains(SearchRanking.clubs) ? '|$publisher' : ''}';

  /// Já dá para saber que edição é esta.
  bool get isDetailed => authors.isNotEmpty && publisher != null && pageCount != null;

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

  BookSearchResult publishedBy(String house) => BookSearchResult(title: title, publisher: house).mergedWith(this);

  /// Os dados deste e, no que faltar, os de [o].
  BookSearchResult mergedWith(BookSearchResult o) => BookSearchResult(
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
        club: club ?? o.club,
        gid: gid ?? o.gid,
        editions: editions > o.editions ? editions : o.editions,
      );

  /// Metadados no formato da busca por ISBN (para o cadastro). [forIsbn]: o
  /// código que o usuário leu no exemplar dele vence o da fonte.
  BookMetadata? toMetadata({Isbn13? forIsbn}) {
    final i = forIsbn ?? isbn;
    if (i == null) return null;
    final own = BookMetadata(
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
    return club == null ? own : own.filledFrom(clubMetadata(club!, i));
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

  /// Os mesmos livros com os de [shown] no lugar em que já estavam: quem está
  /// lendo a lista não a vê pular. O que chegou depois entra no fim.
  SearchSnapshot keeping(List<BookSearchResult> shown) {
    final now = {for (final r in results) r.key: r};
    final order = [for (final r in shown) ?now.remove(r.key)];
    return SearchSnapshot([...order, ...now.values], done: done, failures: failures, answered: answered);
  }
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

/// Busca livre por título, autor ou os dois ("dom casmurro machado"), com a
/// editora se a pessoa quiser ("fausto 34").
///
/// Uma consulta só não basta: a busca do Google esconde a maioria das edições
/// brasileiras e a Open Library mostra uma por obra. Por isso são três rodadas:
///
/// 1. várias perguntas ao Google e uma à Open Library, ao mesmo tempo;
/// 2. com a obra reconhecida, as outras edições dela: pelo título e autor, e
///    pelos ISBNs brasileiros que a Open Library conhece;
/// 3. a ficha inteira das que vieram sem editora ou sem páginas.
///
/// Tudo entra numa lista só, na ordem do que mais combina com a consulta e com
/// quem lê; uma fonte lenta não segura as outras. Quem deixa de ouvir a busca a
/// interrompe.
final class BookSearch {
  final http.Client _client;
  final GoogleBooksProvider? google;
  final Duration timeout;
  final Uri _openLibrary;

  /// Usa também os catálogos reserva (feed do Google e K10plus).
  final bool fallbacks;

  /// Abaixo disto vale perguntar também ao K10plus.
  static const _few = 3;

  BookSearch(
    this._client, {
    this.google,
    this.timeout = const Duration(seconds: 8),
    this.fallbacks = true,
    String openLibraryUrl = 'https://openlibrary.org/search.json',
  }) : _openLibrary = Uri.parse(openLibraryUrl);

  Future<List<BookSearchResult>> search(String query, {int max = 60, List<String> readIn = const ['pt'], String? only, bool clubs = false}) async =>
      (await watch(query, max: max, readIn: readIn, only: only, clubs: clubs).last).results;

  /// Espera por mais respostas antes de mostrar as primeiras, para a lista já
  /// nascer quase na ordem.
  static const _gather = Duration(milliseconds: 600);

  /// Depois disso, de quanto em quanto tempo a lista muda, no máximo.
  static const _pause = Duration(milliseconds: 250);

  /// Quantos livros do alto da lista têm a ficha completada.
  static const _detailed = 16;

  /// [readIn]: idiomas de quem lê, do mais para o menos usado; o primeiro ganha
  /// consultas só para ele. [only]: traz apenas edições neste idioma. [clubs]: mostra
  /// também as edições dos clubes do livro; quem só quer saber de quem é uma obra não
  /// deve pedi-las, porque a tabela conhece um livro de cada nome.
  Stream<SearchSnapshot> watch(String query, {int max = 60, List<String> readIn = const ['pt'], String? only, bool clubs = false}) {
    if (query.trim().length < 2) return Stream.value(const SearchSnapshot([], done: true));
    final q = SearchQuery(query);
    final langs = {?only, ?q.language, ...readIn}.toList();
    final focus = langs.firstOrNull;
    final ranking = SearchRanking(q, langs);
    final controller = StreamController<SearchSnapshot>();
    final found = <BookSearchResult>[];
    final failures = <String, SearchFailure>{};
    final answered = <String>{};
    Timer? soon;
    var showing = false;

    List<BookSearchResult> ranked() => ranking.order(found).take(max).toList();

    void emit({bool done = false}) {
      soon?.cancel();
      soon = null;
      if (controller.isClosed) return;
      showing |= found.isNotEmpty;
      controller.add(SearchSnapshot(List.unmodifiable(ranked()),
          done: done,
          failures: Map.unmodifiable({for (final f in failures.entries) if (!answered.contains(f.key)) f.key: f.value}),
          answered: Set.unmodifiable(answered)));
    }

    /// Uma pergunta: o que vier entra na lista; uma falha não derruba as outras.
    Future<bool> ask(String id, Future<List<BookSearchResult>> Function() f, {bool loose = false}) async {
      if (controller.isClosed) return false;
      try {
        final r = await f();
        answered.add(id);
        found.addAll([
          for (final x in r)
            if ((only == null || x.languageCode == only) && (loose || ranking.fits(x))) x,
        ]);
      } on _Limited {
        failures[id] = SearchFailure.rateLimited;
        return false;
      } on Object {
        failures[id] ??= SearchFailure.network;
        return false;
      }
      if (found.isNotEmpty && !controller.isClosed) soon ??= Timer(showing ? _pause : _gather, emit);
      return true;
    }

    const feed = GoogleFeedProvider.providerId;

    /// Completa as fichas do alto da lista: "Mrs. Dalloway, 2017" não diz de quem é
    /// a edição.
    final detailed = <String>{}, volumes = <String>{};
    Future<void> detail() async {
      if (google == null || !fallbacks || controller.isClosed) return;
      final bare = [
        for (final r in ranked().take(_detailed))
          // As da tabela do app vêm sem ano e sem capa.
          if ((!r.isDetailed || r.gid == null && r.sources.contains(SearchRanking.houses)) && detailed.add(r.key)) r,
      ];
      await _volumes([for (final r in bare) if (r.gid == null) ?r.isbn], [for (final r in bare) ?r.gid], volumes, (r) => ask(feed, () async => [r], loose: true));
    }

    Future<void> askGoogle() async {
      if (google == null) return;
      Future<void> several(bool plain) => Future.wait([
            for (final x in q.feedQueries(focus, plain: plain, anyLanguage: only == null)) ask(feed, () => _feed(x), loose: x == q.text),
          ]);
      // Sem chave a API não responde: vai direto ao feed.
      var api = false;
      if (google!.hasKey) {
        final more = fallbacks ? several(false) : null;
        final all = await Future.wait([
          if (only == null) ask(GoogleBooksProvider.providerId, () => _google(q.text), loose: true),
          if (focus != null) ask(GoogleBooksProvider.providerId, () => _google(q.text, language: focus)),
        ]);
        api = all.contains(true);
        await more;
      }
      if (!fallbacks) return;
      if (!api) await several(true);
      if (found.isNotEmpty) emit();
      // A obra já é conhecida: as outras edições dela.
      await Future.wait([for (final x in ranking.deeper(ranked(), focus)) ask(feed, () => _feed(x))]);
      await detail();
    }

    Future<void> askOpenLibrary() async {
      var shelf = const <Isbn13>[];
      // As edições daqui das obras com esse nome: a busca de cima traz as obras mais
      // conhecidas do mundo, e a edição da Nova Fronteira fica de fora.
      final here = focus == 'pt' && fallbacks ? _hereOf(q) : null;
      await ask(OpenLibraryProvider.providerId, () async {
        final r = await _openLib(q.rest, focus, only: only != null);
        if (focus == 'pt') shelf = r.brazilian;
        return r.books;
      }, loose: true);
      if (google == null || !fallbacks || controller.isClosed) return;
      // Ela só diz o ISBN das edições daqui: a ficha delas está no Google.
      final known = {for (final x in found) if (x.gid != null) ?x.isbn?.value};
      final all = {for (final i in [...shelf, ...?await here]) i.value: i}.values.where((i) => !known.contains(i.value)).toList();
      // Primeiro as das editoras que se conhecem, e antes delas a que se pediu.
      int rank(Isbn13 i) => q.registered(i.value) ? 0 : (houseOf(i.value) != null ? 1 : 2);
      final order = [for (final (n, i) in all.indexed) (rank(i), n, i)]..sort((a, b) => a.$1 != b.$1 ? a.$1 - b.$1 : a.$2 - b.$2);
      await _volumes([for (final o in order.take(36)) o.$3], const [], volumes, (r) => ask(feed, () async => [r]));
    }

    Future<void> run() async {
      final own = clubs ? [..._clubs(ranking, only), ..._houses(ranking, only)] : const <BookSearchResult>[];
      found.addAll(own);
      await Future.wait([askGoogle(), askOpenLibrary()]);
      if (fallbacks && found.where(ranking.isAsked).length - own.length < _few) {
        await ask(K10plusProvider.providerId, () => _k10plus(q.text), loose: true);
      }
      await detail();
      emit(done: true);
      await controller.close();
    }

    controller
      ..onListen = () {
        unawaited(run());
      }
      ..onCancel = () {
        soon?.cancel();
        if (!controller.isClosed) unawaited(controller.close());
      };
    return controller.stream;
  }

  /// O que as editoras daqui têm em catálogo e nenhuma fonte mostra na busca.
  static List<BookSearchResult> _houses(SearchRanking ranking, String? only) => only != null && only != 'pt'
      ? const []
      : [
          for (final (house, list) in [('Editora 34', editora34), ...otherEditions])
            for (final (isbn, title, authors, pages) in list)
              if (_catalogued(house, isbn, title, authors, pages) case final r when ranking.isAsked(r)) r,
        ];

  /// "Eneida (edição de bolso)": o que está entre parênteses diz qual das edições é.
  static BookSearchResult _catalogued(String house, String isbn, String title, String authors, int pages) {
    final m = RegExp(r'^(.+?)\s*\((.+)\)$').firstMatch(title);
    final note = switch (m?[2]) {
      null => null,
      final n when foldText(n).contains('bilingue') => 'edição bilíngue',
      final n => n,
    };
    final i = (parseManual(isbn) as IsbnAccepted).isbn;
    return BookSearchResult(
      title: calm((note == null ? title : m![1]!).replaceAll('"', '')),
      subtitle: note,
      authors: [for (final a in authors.split('; ')) if (a.isNotEmpty) calm(a)],
      publisher: house,
      pageCount: plausiblePages(pages),
      languageCode: 'pt',
      isbn: i,
      coverUrls: [openLibraryIsbnCover(i)],
      sources: const {SearchRanking.houses},
    );
  }

  /// Os ISBNs do Brasil que a Open Library guarda das obras com o nome procurado.
  /// Ela é lenta nesta pergunta: o que não vier a tempo fica de fora.
  Future<List<Isbn13>> _hereOf(SearchQuery q) async {
    try {
      final name = q.rest.replaceAll(RegExp(r'[^\p{L}\p{N} ]+', unicode: true), ' ').trim();
      if (name.isEmpty) return const [];
      final res = await _get(_openLibrary.replace(queryParameters: {
        'q': '$name (isbn:97885* OR isbn:97865*)',
        'fields': 'title,author_name,isbn',
        'limit': '40',
      }));
      final json = jsonDecode(utf8.decode(res.bodyBytes));
      return [
        for (final d in (json is Map && json['docs'] is List ? json['docs'] as List : const []).whereType<Map>())
          for (final i in d['isbn'] is List ? (d['isbn'] as List).whereType<String>().where((i) => i.startsWith('97865') || i.startsWith('97885')).take(24) : const <String>[])
            if (parseManual(i) case IsbnAccepted(:final isbn)) isbn,
      ];
    } on Object {
      return const [];
    }
  }

  /// As edições dos clubes que têm tudo o que se escreveu.
  static List<BookSearchResult> _clubs(SearchRanking ranking, String? only) => only != null && only != 'pt'
      ? const []
      : [
          for (final e in clubEditions)
            if (BookSearchResult(
              title: e.title,
              authors: [?e.author],
              publisher: e.club,
              year: e.year,
              pageCount: e.pages,
              languageCode: 'pt',
              description: e.synopsis,
              isbn: e.isbn,
              coverUrls: [e.cover],
              sources: const {SearchRanking.clubs},
              club: e,
            )
                case final r when ranking.isAsked(r))
              r,
        ];

  /// As fichas inteiras de [isbns] e dos volumes [gids], conforme chegam. O que
  /// falhar fica de fora: é um complemento. [asked]: os volumes já pedidos.
  Future<void> _volumes(List<Isbn13> isbns, List<String> gids, Set<String> asked, void Function(BookSearchResult) onFound) async {
    try {
      final links = isbns.isEmpty ? const <String, String>{} : GoogleVolumeProvider.links(utf8.decode((await _get(GoogleVolumeProvider.linksUri(isbns))).bodyBytes));
      final queue = [...gids, ...links.values].where(asked.add).toList();
      Future<void> work() async {
        while (queue.isNotEmpty) {
          final gid = queue.removeAt(0);
          try {
            final res = await _get(GoogleVolumeProvider.volumeUri(gid));
            _fromFeed(res).forEach(onFound);
          } on Object {/* sem a ficha, fica o que já se sabe */}
        }
      }

      await Future.wait([for (var i = 0; i < 6; i++) work()]);
    } on Object {/* idem */}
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
    final out = <List<String>>[for (final u in clubCoversByTitle(t, a)) [u]];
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

  Future<List<BookSearchResult>> _feed(String q) async => _fromFeed(await _get(GoogleFeedProvider.query(q, max: 20)));

  List<BookSearchResult> _fromFeed(http.Response res) => [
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
            gid: v.gid,
          ),
      ];

  Future<List<BookSearchResult>> _k10plus(String q) async {
    final res = _checked(await _client.get(K10plusProvider.searchUri(q)).timeout(const Duration(seconds: 5)));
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
    return BookSearchResult(
      title: tidyTitle(title),
      subtitle: str(v['subtitle']),
      authors: [
        if (v['authors'] is List)
          for (final a in v['authors'] as List)
            if (str(a) case final n? when isAuthor(n)) calm(uninverted(n)),
      ],
      publisher: str(v['publisher']),
      year: parseYear(str(v['publishedDate'])),
      pageCount: plausiblePages(v['pageCount']),
      languageCode: normalizeLanguageCode(str(v['language'])),
      description: str(v['description']),
      isbn: _isbnFrom(ids),
      coverUrls: links is Map ? googleCoverVariants(links) : const [],
      sources: const {GoogleBooksProvider.providerId},
    );
  }

  /// A Open Library acha OBRAS, com o título da língua original. Com `lang` ela
  /// aponta a edição de cada obra que melhor serve a quem lê; essa é a que vale.
  /// [only]: só obras que têm edição no idioma pedido. `brazilian`: os ISBNs do
  /// Brasil que ela conhece dessas obras, das mais próximas para as outras.
  Future<({List<BookSearchResult> books, List<Isbn13> brazilian})> _openLib(String q, String? language, {bool only = false}) async {
    final marc = only && language != null ? marcLanguage(language) : null;
    final res = await _get(_openLibrary.replace(queryParameters: {
      'q': marc == null ? q : '$q language:$marc',
      'lang': ?language,
      'limit': '20',
      'fields': 'title,subtitle,author_name,author_key,edition_count,first_publish_year,isbn,cover_i,number_of_pages_median,language,publisher,'
          'editions,editions.title,editions.subtitle,editions.isbn,editions.language,editions.publisher,editions.publish_year,editions.cover_i',
    }));
    final json = jsonDecode(utf8.decode(res.bodyBytes));
    final docs = json is Map ? json['docs'] : null;
    if (docs is! List) return (books: const <BookSearchResult>[], brazilian: const <Isbn13>[]);
    String? str(Object? x) => x is String && x.trim().isNotEmpty ? x.trim() : null;
    List<String> strings(Object? l) => [if (l is List) for (final x in l) ?str(x)];
    final out = <BookSearchResult>[];
    final shelf = <String, Isbn13>{};
    // Primeiro as obras com esse nome: "neve" também é o "Snow" de Orhan Pamuk.
    final exact = docs.whereType<Map>().where((d) {
      final e = d['editions'] is Map ? (d['editions'] as Map)['docs'] : null;
      return [d, if (e is List) ...e.whereType<Map>()].any((x) => SearchRanking.sameName(str(x['title']) ?? '', q));
    });
    for (final d in {...exact, ...docs.whereType<Map>().take(5)}) {
      for (final i in strings(d['isbn']).where((i) => RegExp('^978-?(65|85)').hasMatch(i)).take(30)) {
        if (parseManual(i) case IsbnAccepted(:final isbn)) shelf[isbn.value] = isbn;
      }
    }
    // A mesma pessoa pode estar em cirílico numa obra e em letras latinas noutra.
    final byKey = <String, String>{};
    List<String> writers(Map d) {
      final names = strings(d['author_name']), keys = strings(d['author_key']);
      String? key(int i) => keys.length == names.length ? keys[i] : null;
      return [
        for (final (i, n) in names.indexed)
          if (isAuthor(n, key: key(i))) ?(isForeignScript(n) ? byKey[key(i)] : calm(n)),
      ];
    }

    for (final d in docs.whereType<Map>()) {
      final names = strings(d['author_name']), keys = strings(d['author_key']);
      for (final (i, k) in keys.indexed) {
        if (keys.length == names.length && !isForeignScript(names[i])) byKey[k] ??= calm(names[i]);
      }
    }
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
      final editions = switch (d['edition_count']) { final int n when n > 0 => n, _ => 1 };
      // Sem a edição, a editora e o ano podem ser de qualquer uma das centenas da
      // obra: "Crime e castigo" da Editora 34 saía como "Read Books, 1866".
      final whole = e == null && editions > 1;
      out.add(BookSearchResult(
        title: tidyTitle(title),
        subtitle: switch (str(b['subtitle'])) { null => null, final s => calm(s) },
        authors: writers(d),
        publisher: whole ? null : strings(b['publisher']).firstOrNull,
        year: switch (whole ? null : e == null ? d['first_publish_year'] : (years is List ? years.firstOrNull : years)) { final int y => y, _ => null },
        // A média das edições não diz quantas páginas tem ESTA.
        pageCount: e == null && !whole ? plausiblePages(pages) : null,
        // A obra lista os idiomas de TODAS as edições: só vale se houver um só.
        languageCode: langs.length == 1 ? normalizeLanguageCode(langs.first) : null,
        isbn: isbn,
        coverUrls: [
          for (final c in {b['cover_i'], if (e != null && b['cover_i'] == null) d['cover_i']})
            if (c is int && c > 0) 'https://covers.openlibrary.org/b/id/$c-L.jpg',
          if (isbn != null) openLibraryIsbnCover(isbn),
        ],
        sources: const {OpenLibraryProvider.providerId},
        editions: editions,
      ));
    }
    return (books: out, brazilian: shelf.values.toList());
  }
}

final class _Limited implements Exception {
  const _Limited();
}
