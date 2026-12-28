import 'package:isbn_core/isbn_core.dart';

import 'tidy_text.dart';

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
  /// a pior. A primeira capa VÁLIDA vence no app (`coverCandidates`).
  final List<String> coverUrls;

  /// Idioma em que a obra foi escrita. Igual a [languageCode] quando a fonte
  /// afirma que não é tradução; `null` quando ela não diz.
  final String? originalLanguage;
  final List<String> translators;

  /// `print` | `ebook` | `audio`, quando a fonte distingue.
  final String? format;
  final String? seriesName;
  final double? seriesIndex;

  /// Que edição é esta, por extenso: "Bilíngue", "2ª edição".
  final String? edition;

  /// Provedor de origem de cada campo (`title` → `google_books`…), para auditoria
  /// e para o "preenchimento tardio" não sobrescrever campos editados.
  final Map<String, String> sources;

  /// Campos em que a própria fonte não é de confiança: título que veio TODO EM
  /// MAIÚSCULAS (pode ter perdido os acentos), dado emprestado de outra base.
  /// Na fusão, qualquer outra fonte vence neles.
  final Set<String> weak;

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
    this.originalLanguage,
    this.translators = const [],
    this.format,
    this.seriesName,
    this.seriesIndex,
    this.edition,
    this.sources = const {},
    this.weak = const {},
  });

  /// Monta os metadados de um provedor marcando [providerId] como origem de
  /// todos os campos que vieram preenchidos.
  factory BookMetadata.from(
    String providerId,
    Isbn13 isbn, {
    String? title,
    String? subtitle,
    List<String> authors = const [],
    String? publisher,
    int? publishedYear,
    int? pageCount,
    String? languageCode,
    String? description,
    List<String> coverUrls = const [],
    String? originalLanguage,
    List<String> translators = const [],
    String? format,
    String? seriesName,
    double? seriesIndex,
    String? edition,
    Set<String> weak = const {},
  }) {
    final values = <String, Object?>{
      'title': title,
      'subtitle': subtitle,
      'authors': authors,
      'publisher': publisher,
      'publishedYear': publishedYear,
      'pageCount': pageCount,
      'languageCode': languageCode,
      'description': description,
      'coverUrl': coverUrls,
      'originalLanguage': originalLanguage,
      'translators': translators,
      'format': format,
      'seriesName': seriesName,
      'edition': edition,
    };
    return BookMetadata(
      isbn13: isbn,
      title: title,
      subtitle: subtitle,
      authors: authors,
      publisher: publisher,
      publishedYear: publishedYear,
      pageCount: pageCount,
      languageCode: languageCode,
      description: description,
      coverUrl: coverUrls.isEmpty ? null : coverUrls.first,
      coverUrls: coverUrls,
      originalLanguage: originalLanguage,
      translators: translators,
      format: format,
      seriesName: seriesName,
      seriesIndex: seriesName == null ? null : seriesIndex,
      edition: edition,
      sources: {
        for (final e in values.entries)
          if (e.value != null && !(e.value is List && (e.value as List).isEmpty)) e.key: providerId,
      },
      weak: weak,
    );
  }

  /// A ficha inteira é de segunda mão: não dá certeza nem de que livro é.
  bool get secondHand => sources.isNotEmpty && sources.keys.every(weak.contains);

  /// Os mesmos dados, mas como informação de segunda mão.
  BookMetadata asWeak() => BookMetadata(isbn13: isbn13, weak: sources.keys.toSet())._with(this);

  /// [coverUrl] seguida de [coverUrls], sem repetição.
  List<String> get allCoverUrls => dedupUrls([?coverUrl, ...coverUrls]);

  bool get hasTitle => title != null && title!.trim().isNotEmpty;

  /// "Completo" = título, autor e capa. Sem isso o card destaca campos faltantes.
  bool get isComplete => hasTitle && authors.isNotEmpty && coverUrl != null;

  /// Nada de essencial falta: páginas e idioma sustentam o plano de leitura e
  /// as estatísticas, então vale consultar mais fontes enquanto não vierem.
  bool get isEnough => isComplete && pageCount != null && languageCode != null;

  /// Os mesmos dados atribuídos a outro ISBN (o usuário leu o código e achou o
  /// livro pelo título: o código lido é o do exemplar dele).
  BookMetadata withIsbn(Isbn13 isbn) => BookMetadata(isbn13: isbn).filledFrom(this);

  /// Os mesmos dados com os nomes dos autores escritos de outro jeito.
  BookMetadata withAuthors(List<String> names) => BookMetadata(isbn13: isbn13, authors: names, sources: {'authors': ?sources['authors']}, weak: weak)._with(this);

  /// Completa os campos vazios com os de [o] (mesma edição, outra fonte).
  /// Capas: as deste primeiro, depois as de [o].
  BookMetadata filledFrom(BookMetadata? o) {
    if (o == null) return this;
    final missing = {
      if (!hasTitle) 'title',
      if (subtitle == null) 'subtitle',
      if (authors.isEmpty) 'authors',
      if (publisher == null) 'publisher',
      if (publishedYear == null) 'publishedYear',
      if (pageCount == null) 'pageCount',
      if (languageCode == null) 'languageCode',
      if (description == null) 'description',
      if (translators.isEmpty) 'translators',
      if (seriesName == null) 'seriesName',
      if (edition == null) 'edition',
    };
    return _with(o, weak: {...weak.difference(missing), ...o.weak.intersection(missing)});
  }

  BookMetadata _with(BookMetadata o, {Set<String>? weak}) {
    final covers = dedupUrls([...allCoverUrls, ...o.allCoverUrls]);
    return BookMetadata(
      isbn13: isbn13,
      title: hasTitle ? title : o.title,
      subtitle: subtitle ?? (repeatsTitle(title, o.subtitle) ? null : o.subtitle),
      authors: authors.isNotEmpty ? authors : o.authors,
      publisher: publisher ?? o.publisher,
      publishedYear: publishedYear ?? o.publishedYear,
      pageCount: pageCount ?? o.pageCount,
      languageCode: languageCode ?? o.languageCode,
      description: description ?? o.description,
      coverUrl: covers.isEmpty ? null : covers.first,
      coverUrls: covers.length > 1 ? covers.sublist(1) : const [],
      originalLanguage: originalLanguage ?? o.originalLanguage,
      translators: translators.isNotEmpty ? translators : o.translators,
      format: format ?? o.format,
      seriesName: seriesName ?? o.seriesName,
      seriesIndex: seriesName == null ? o.seriesIndex : seriesIndex,
      edition: edition ?? o.edition,
      sources: {...o.sources, ...sources},
      weak: weak ?? this.weak,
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

/// Páginas de uma descrição física de catálogo: "XV, 320 S.", "1 vol. (185 p.)",
/// "509 Seiten : Illustrationen". Entre vários números com unidade, o maior.
int? parsePages(String? raw) {
  if (raw == null) return null;
  int? best;
  // Trecho antes da unidade, até o separador anterior: "237, [2] p." → 237.
  for (final m in RegExp(r'([^(;:]*?\d[^(;:]*?)(?:\bpp?\b|\bpg\b|\bpágs?\b|\bpáginas|\bpages?\b|\bS\b|\bSeiten|\bBl\b)', caseSensitive: false)
      .allMatches(raw)) {
    for (final n in RegExp(r'\d{1,5}').allMatches(m.group(1)!)) {
      final v = int.parse(n.group(0)!);
      if (v > 0 && v < 20000 && (best == null || v > best)) best = v;
    }
  }
  return best;
}

/// Remove vazias e repetidas, preservando a ordem.
List<String> dedupUrls(Iterable<String> urls) {
  final seen = <String>{};
  return [
    for (final u in urls)
      if (u.trim().isNotEmpty && seen.add(u.trim())) u.trim(),
  ];
}

/// "Rosa, João Guimarães" → "João Guimarães Rosa" (forma dos catálogos de
/// biblioteca). Nome sem vírgula fica como está.
String personName(String raw) {
  var s = cleanCatalogText(raw).replaceAll(RegExp(r'[,;:/]+$'), '').trim();
  final parts = s.split(',');
  if (parts.length < 2) return s;
  final last = parts[0].trim(), first = parts[1].trim();
  // "Rosa, João Guimarães, 1908-1967": datas e qualificadores não são nome.
  if (first.isEmpty || RegExp(r'\d').hasMatch(first)) return last;
  return '$first $last'.trim();
}

/// Tira os marcadores invisíveis de "não ordenar" (o artigo inicial em
/// `\u0098Der\u009c Marsianer`) e a pontuação ISBD que sobra no fim do campo.
String cleanCatalogText(String raw) => raw
    .replaceAll(RegExp('[\u0088\u0089\u0098\u009c]'), '')
    .replaceAll(RegExp(r'\s+'), ' ')
    // "L' etranger": sobra do marcador do artigo.
    .replaceAllMapped(RegExp(r"(^|\s)([DdLl]['’]) (?=\S)"), (m) => '${m[1]}${m[2]}')
    .replaceAll(RegExp(r'\s*[/:;=,]\s*$'), '')
    .trim();
