import 'package:isbn_core/isbn_core.dart';
import 'package:xml/xml.dart';

import 'credited.dart';
import 'google_books_provider.dart';
import 'http_source.dart';
import 'language_codes.dart';
import 'lookup_orchestrator.dart' show titlesAgree;
import 'metadata.dart';
import 'provider.dart';
import 'tidy_text.dart';

/// Um volume do feed Atom do Google Books. [gid]: o código do volume, para pedir
/// a ficha inteira (a lista da busca costuma vir sem editora).
typedef FeedVolume = ({
  String? gid,
  String title,
  bool shouting,
  String? subtitle,
  List<String> authors,
  String? publisher,
  int? year,
  int? pages,
  String? language,
  String? description,
  List<String> ids,
  List<String> covers,
});

/// Google Books pelo feed antigo (Atom), que não usa a cota diária da API v1:
/// é a saída quando a API responde "limite atingido".
final class GoogleFeedProvider extends HttpSource {
  static const providerId = 'google_feed';
  GoogleFeedProvider(super.client);

  @override
  String get id => providerId;

  static Uri query(String q, {int max = 5}) => Uri.https('books.google.com', '/books/feeds/volumes', {
        'q': q,
        'max-results': '$max',
        'start-index': '1',
        'min-viewability': 'none',
      });

  @override
  Uri uriFor(Isbn13 isbn) => query('isbn:${isbn.value}');

  static List<FeedVolume> volumes(String body) {
    final XmlDocument doc;
    try {
      doc = XmlDocument.parse(body);
    } on XmlException catch (e) {
      throw FormatException(e.message);
    }
    final out = <FeedVolume>[];
    for (final e in doc.descendantElements.where((x) => x.name.local == 'entry')) {
      // `<title>` (Atom) e `<dc:title>` têm o mesmo nome local: só os do
      // Dublin Core separam título e subtítulo. O Google escapa os textos duas
      // vezes (`&amp;quot;`): o XML desfaz uma, `plainText` a outra.
      List<String> dc(String n) => [
            for (final c in e.childElements)
              if (c.name.local == n && (c.name.prefix == 'dc' || (c.name.namespaceUri ?? '').contains('purl.org/dc')))
                if (plainText(c.innerText) case final t when t.isNotEmpty) t,
          ];
      final titles = dc('title');
      if (titles.isEmpty) continue;
      final gid = e.childElements.where((c) => c.name.local == 'id').firstOrNull?.innerText.split('/').last.trim();
      final hasThumb = e.childElements.any((c) => c.name.local == 'link' && (c.getAttribute('rel') ?? '').endsWith('/thumbnail'));
      out.add((
        gid: gid == null || gid.isEmpty ? null : gid,
        title: tidyTitle(titles.first),
        shouting: isShouting(titles.first),
        subtitle: titles.length > 1 ? titles.sublist(1).map(calm).join(' — ') : null,
        authors: dc('creator').where(isAuthor).map((a) => calm(uninverted(a))).toList(),
        publisher: switch (dc('publisher').firstOrNull) { null => null, final p => calm(p) },
        year: parseYear(dc('date').firstOrNull),
        pages: plausiblePages(dc('format').map(parsePages).nonNulls.firstOrNull),
        language: normalizeLanguageCode(dc('language').firstOrNull),
        description: synopsis(dc('description').firstOrNull, title: titles.first),
        ids: [
          for (final i in dc('identifier'))
            if (i.toUpperCase().startsWith('ISBN:')) i.substring(5).trim(),
        ],
        covers: hasThumb && gid != null && gid.isNotEmpty
            ? googleCoverVariants({
                'thumbnail': 'https://books.google.com/books/content?id=$gid&printsec=frontcover&img=1&zoom=1&source=gbs_api',
              })
            : const <String>[],
      ));
    }
    return out;
  }

  @override
  ProviderResult parse(Isbn13 isbn, String body) => parseFeed(id, isbn, body);

  /// Lê uma resposta do feed (a lista da busca ou a ficha de um volume) à procura
  /// de [isbn].
  static ProviderResult parseFeed(String id, Isbn13 isbn, String body) {
    final List<FeedVolume> all;
    try {
      all = volumes(body);
    } on FormatException catch (e) {
      return ProviderParseError(id, e.message);
    }
    if (all.isEmpty) return ProviderNotFound(id);
    final wanted = {isbn.value, ?isbn.isbn10};
    bool mine(FeedVolume v) => v.ids.any((i) => wanted.contains(i.replaceAll('-', '').toUpperCase()));
    // Livros digitalizados em bibliotecas são achados pelo código, mas a ficha
    // não o mostra. Se for a única resposta, serve como dado de segunda mão.
    final v = all.where(mine).firstOrNull ?? (all.length == 1 && all.single.ids.isEmpty ? all.single : null);
    if (v == null) return ProviderNotFound(id, identifierMismatch: true);
    BookMetadata data(FeedVolume v) => BookMetadata.from(
          id,
          isbn,
          title: v.title,
          subtitle: v.subtitle,
          authors: v.authors,
          publisher: v.publisher,
          publishedYear: v.year,
          pageCount: v.pages,
          languageCode: v.language,
          description: v.description,
          coverUrls: v.covers,
          weak: {if (v.shouting) 'title'},
        );
    var m = data(v);
    if (!mine(v)) return ProviderFound(id, m.asWeak(), body);
    // O Google às vezes tem duas fichas do mesmo ISBN, uma sem páginas e a outra
    // com: as duas falam do mesmo livro.
    for (final o in all.where(mine).skip(1)) {
      if (titlesAgree(v.title, o.title)) m = m.filledFrom(data(o));
    }
    return ProviderFound(id, m, body);
  }
}
