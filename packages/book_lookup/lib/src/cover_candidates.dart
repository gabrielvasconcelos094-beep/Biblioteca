import 'package:isbn_core/isbn_core.dart';

import 'club_covers.dart';
import 'metadata.dart';

/// Capa grande da Open Library por ISBN. `default=false` faz o servidor
/// responder 404 quando não há capa (em vez de um pixel em branco).
String openLibraryIsbnCover(Isbn13 isbn) =>
    'https://covers.openlibrary.org/b/isbn/${isbn.value}-L.jpg?default=false';

/// Imagem de catálogo da Amazon pelo ISBN-10 (só existe para ISBN 978-).
/// Quando não há capa, a CDN responde 200 com um GIF de 1×1 — o app o rejeita
/// pela dimensão. Fica por último: é um recurso não documentado.
String? amazonIsbnCover(Isbn13 isbn) {
  final i10 = isbn.isbn10;
  return i10 == null ? null : 'https://m.media-amazon.com/images/P/$i10.01.L.jpg';
}

/// Lista ordenada de URLs a tentar para a capa: primeiro as dos provedores que
/// acharam o livro (na prioridade da fusão), depois as derivadas só do ISBN.
/// Mesmo sem metadados (ou sem `coverUrl`), ainda há o que tentar. A capa de um clube do
/// livro vem primeiro quando o exemplar é dele, e por último quando só parece ser.
List<String> coverCandidates(Isbn13 isbn, BookMetadata? merged) {
  final club = clubCovers(isbn: isbn, title: merged?.title, authors: merged?.authors ?? const [], publisher: merged?.publisher, year: merged?.publishedYear);
  return dedupUrls([
    ...club.sure,
    ...?merged?.allCoverUrls,
    openLibraryIsbnCover(isbn),
    ?amazonIsbnCover(isbn),
    ...club.likely,
  ]);
}
