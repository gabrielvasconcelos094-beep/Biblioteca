import 'package:isbn_core/isbn_core.dart';
import 'package:xml/xml.dart';

import 'google_books_provider.dart';
import 'http_source.dart';
import 'language_codes.dart';
import 'metadata.dart';
import 'provider.dart';

/// Um volume do feed Atom do Google Books.
typedef FeedVolume = ({
  String title,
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
      // Dublin Core separam título e subtítulo.
      List<String> dc(String n) => [
            for (final c in e.childElements)
              if (c.name.local == n && (c.name.prefix == 'dc' || (c.name.namespaceUri ?? '').contains('purl.org/dc')))
                if (c.innerText.trim() case final t when t.isNotEmpty) t,
          ];
      final titles = dc('title');
      if (titles.isEmpty) continue;
      final gid = e.childElements.where((c) => c.name.local == 'id').firstOrNull?.innerText.split('/').last.trim();
      final hasThumb = e.childElements.any((c) => c.name.local == 'link' && (c.getAttribute('rel') ?? '').endsWith('/thumbnail'));
      out.add((
        title: titles.first,
        subtitle: titles.length > 1 ? titles.sublist(1).join(' — ') : null,
        authors: dc('creator'),
        publisher: dc('publisher').firstOrNull,
        year: parseYear(dc('date').firstOrNull),
        pages: dc('format').map(parsePages).nonNulls.firstOrNull,
        language: normalizeLanguageCode(dc('language').firstOrNull),
        description: dc('description').firstOrNull,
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
  ProviderResult parse(Isbn13 isbn, String body) {
    final List<FeedVolume> all;
    try {
      all = volumes(body);
    } on FormatException catch (e) {
      return ProviderParseError(id, e.message);
    }
    if (all.isEmpty) return ProviderNotFound(id);
    final wanted = {isbn.value, ?isbn.isbn10};
    for (final v in all) {
      if (!v.ids.any((i) => wanted.contains(i.replaceAll('-', '').toUpperCase()))) continue;
      return ProviderFound(
        id,
        BookMetadata.from(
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
        ),
        body,
      );
    }
    return ProviderNotFound(id, identifierMismatch: true);
  }
}
