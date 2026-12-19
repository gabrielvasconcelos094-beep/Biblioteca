import 'package:isbn_core/isbn_core.dart';

/// Metadados de um livro como devolvidos por UM provedor (ou fundidos).
final class BookMetadata {
  final Isbn13 isbn13;
  final String? title;
  final String? subtitle;
  final List<String> authors;
  final String? publisher;

  /// Ano de publicação (derivado de "2008", "2008-08", "Aug 2008"…).
  final int? publishedYear;
  final int? pageCount;

  /// ISO 639-1 em minúsculas (`pt`, `en`…), ou `null` se o provedor não disse.
  final String? languageCode;
  final String? description;
  final String? coverUrl;

  /// Outras URLs de capa do mesmo provedor (tamanhos/variações), da melhor para
  /// a pior. A primeira capa VÁLIDA vence no app ([coverCandidates]).
  final List<String> coverUrls;

  /// Provedor de origem de cada campo (`title` → `google_books`…), para auditoria
  /// e para o "preenchimento tardio" não sobrescrever campos editados.
  final Map<String, String> sources;

  const BookMetadata({
    required this.isbn13,
    this.title,
    this.subtitle,
    this.authors = const [],
    this.publisher,
    this.publishedYear,
    this.pageCount,
    this.languageCode,
    this.description,
    this.coverUrl,
    this.coverUrls = const [],
    this.sources = const {},
  });

  /// [coverUrl] seguida de [coverUrls], sem repetição.
  List<String> get allCoverUrls => dedupUrls([?coverUrl, ...coverUrls]);

  bool get hasTitle => title != null && title!.trim().isNotEmpty;

  /// "Completo" = título, autor e capa. Sem isso o card destaca campos faltantes.
  bool get isComplete => hasTitle && authors.isNotEmpty && coverUrl != null;

  /// Completa os campos vazios com os de [o] (mesma edição, outra fonte).
  /// Capas: as deste primeiro, depois as de [o].
  BookMetadata filledFrom(BookMetadata? o) {
    if (o == null) return this;
    final covers = dedupUrls([...allCoverUrls, ...o.allCoverUrls]);
    return BookMetadata(
      isbn13: isbn13,
      title: hasTitle ? title : o.title,
      subtitle: subtitle ?? o.subtitle,
      authors: authors.isNotEmpty ? authors : o.authors,
      publisher: publisher ?? o.publisher,
      publishedYear: publishedYear ?? o.publishedYear,
      pageCount: pageCount ?? o.pageCount,
      languageCode: languageCode ?? o.languageCode,
      description: description ?? o.description,
      coverUrl: covers.isEmpty ? null : covers.first,
      coverUrls: covers.length > 1 ? covers.sublist(1) : const [],
      sources: sources,
    );
  }
}

/// Extrai um ano plausível de datas livres: "2008", "2008-08-01", "Aug 2008", "c1999".
int? parseYear(String? raw) {
  if (raw == null) return null;
  final m = RegExp(r'(1[4-9]\d{2}|20\d{2}|21\d{2})').firstMatch(raw);
  if (m == null) return null;
  final y = int.parse(m.group(1)!);
  return y <= DateTime.now().year + 2 ? y : null;
}

/// Remove vazias e repetidas, preservando a ordem.
List<String> dedupUrls(Iterable<String> urls) {
  final seen = <String>{};
  return [
    for (final u in urls)
      if (u.trim().isNotEmpty && seen.add(u.trim())) u.trim(),
  ];
}
