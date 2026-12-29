import '../core/countries.dart' show countryName;
import '../core/languages.dart';
import '../core/text.dart';
import '../data/app_database.dart';
import '../data/book_repository.dart';
import 'origins.dart' show originalYearText;
import 'series.dart' show volumeText;

/// Como o formato guardado aparece para a pessoa.
const kFormatLabels = <String, String>{'print': 'Impresso', 'ebook': 'Digital', 'audio': 'Audiolivro'};

String formatLabel(String code) => kFormatLabels[code.trim()] ?? toSentence(code.trim());

/// Só o ISBN é conhecido: o título ainda é "ISBN 978…".
bool onlyIsbn(BookRow b) => b.metadataStatus == 'pending';

/// O que falta na ficha, com artigo ("a capa", "as páginas"). Vazio quando o
/// essencial está lá: capa, autor, idioma e páginas (editora e ano sozinhos não
/// pedem uma busca).
List<String> missingData(BookRow b) {
  final essential = [
    if (b.coverFile == null && !BookRepository.coverEditedByUser(b)) 'a capa',
    if (BookRepository.decodeList(b.authors).isEmpty) 'o autor',
    if (b.languageCode == null) 'o idioma',
    if (b.pageCount == null) 'as páginas',
  ];
  return essential.isEmpty
      ? const []
      : [...essential, if (b.publisher == null) 'a editora', if (b.publishedYear == null) 'o ano'];
}

/// Um dado que uma fonte trouxe para um livro que já está na biblioteca.
class FoundField {
  /// Mesmo nome da coluna em `books`.
  final String key;
  final String label, found;

  /// O que está na ficha hoje; nulo = em branco.
  final String? now;
  const FoundField(this.key, this.label, this.now, this.found);

  /// Só preenche um espaço vazio (e por isso entra sem perguntar).
  bool get fills => now == null;
}

/// O que [d] traz de novo ou de diferente para a ficha de [b]. Diferença só de
/// maiúscula, acento ou pontuação não conta.
List<FoundField> foundFields(BookRow b, BookDraft d, {bool isbnTaken = false}) {
  String plain(String x) => fold(x).replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ').trim();
  String? series(String? name, double? n) =>
      name == null || name.trim().isEmpty ? null : (n == null ? name.trim() : '${name.trim()}, volume ${volumeText(n)}');
  final out = <FoundField>[];
  void add(String key, String label, String? now, String? found) {
    if (found == null || found.trim().isEmpty) return;
    final has = now != null && now.trim().isNotEmpty;
    if (has && plain(now) == plain(found)) return;
    out.add(FoundField(key, label, has ? now : null, found.trim()));
  }

  add('title', 'Título', onlyIsbn(b) ? null : b.title, d.title);
  add('subtitle', 'Subtítulo', b.subtitle, d.subtitle);
  add('authors', d.authors.length > 1 ? 'Autores' : 'Autor', BookRepository.decodeList(b.authors).join(', '), d.authors.join(', '));
  add('pageCount', 'Páginas', b.pageCount?.toString(), d.pageCount?.toString());
  add('languageCode', 'Idioma', b.languageCode == null ? null : languageLabel(b.languageCode),
      d.languageCode == null ? null : languageLabel(d.languageCode));
  add('publisher', 'Editora', b.publisher, d.publisher);
  add('edition', 'Edição', b.edition, d.edition);
  add('publishedYear', 'Ano', b.publishedYear?.toString(), d.publishedYear?.toString());
  add('originalLanguage', 'Idioma original', b.originalLanguage == null ? null : languageLabel(b.originalLanguage),
      d.originalLanguage == null ? null : languageLabel(d.originalLanguage));
  add('originCountry', 'País da obra', b.originCountry == null ? null : countryName(b.originCountry!), d.originCountry == null ? null : countryName(d.originCountry!));
  add('originalYear', 'Ano da obra', b.originalYear == null ? null : originalYearText(b.originalYear!), d.originalYear == null ? null : originalYearText(d.originalYear!));
  add('translators', helpersLabel(d.translators.length), BookRepository.decodeList(b.translators).join(', '), d.translators.join(', '));
  add('format', 'Formato', b.format == null ? null : formatLabel(b.format!), d.format == null ? null : formatLabel(d.format!));
  add('seriesName', 'Série', series(b.seriesName, b.seriesIndex), series(d.seriesName, d.seriesIndex));
  add('description', 'Sinopse', b.description, d.description);
  if (b.isbn13 == null && !isbnTaken) add('isbn13', 'ISBN', null, d.isbn13);
  return out;
}
