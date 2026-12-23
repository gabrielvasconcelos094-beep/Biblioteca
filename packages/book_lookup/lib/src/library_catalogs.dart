import 'package:isbn_core/isbn_core.dart';

import 'http_source.dart';
import 'language_codes.dart';
import 'marc.dart';
import 'metadata.dart';
import 'provider.dart';

/// Catálogos de bibliotecas por SRU (protocolo aberto, sem chave nem cota
/// diária). São fontes de primeira linha para livros alemães e franceses: além
/// de título e páginas, trazem o tradutor e o idioma original da obra.
abstract base class SruCatalogProvider extends HttpSource {
  SruCatalogProvider(super.client, {super.timeout = const Duration(seconds: 8)});

  /// Interpreta um registro já conferido ([matches]).
  BookMetadata toMetadata(Isbn13 isbn, MarcRecord r);

  /// ISBNs que o registro declara para a edição.
  Iterable<String> isbnsOf(MarcRecord r);

  bool _isOnline(MarcRecord r);

  bool matches(Isbn13 isbn, MarcRecord r) => isbnsOf(r).any((raw) {
        final res = parseManual(raw);
        return res is IsbnAccepted && res.isbn == isbn;
      });

  /// A mesma consulta pode trazer mais de um registro (impresso e digital):
  /// prefere o impresso e o que diz as páginas.
  List<MarcRecord> records(String body) => parseMarcXml(body);

  @override
  ProviderResult parse(Isbn13 isbn, String body) {
    final List<MarcRecord> all;
    try {
      all = records(body);
    } on FormatException catch (e) {
      return ProviderParseError(id, e.message);
    }
    if (all.isEmpty) {
      final d = sruDiagnostic(body);
      return d == null ? ProviderNotFound(id) : ProviderParseError(id, d);
    }
    final mine = all.where((r) => matches(isbn, r)).toList();
    if (mine.isEmpty) return ProviderNotFound(id, identifierMismatch: true);
    int score(MarcRecord r) => (_isOnline(r) ? 0 : 2) + (toMetadata(isbn, r).pageCount == null ? 0 : 1);
    mine.sort((a, b) => score(b).compareTo(score(a)));
    final m = toMetadata(isbn, mine.first);
    return m.hasTitle ? ProviderFound(id, m, body) : ProviderNotFound(id);
  }
}

// ── MARC 21 (Alemanha, K10plus) ──────────────────────────────────────────

abstract base class _Marc21Provider extends SruCatalogProvider {
  _Marc21Provider(super.client);

  @override
  Iterable<String> isbnsOf(MarcRecord r) => [
        for (final f in r.tag('020')) ...[...f.all('a'), ...f.all('9')],
      ];

  @override
  bool _isOnline(MarcRecord r) =>
      RegExp(r'online', caseSensitive: false).hasMatch(r.first('300')?['a'] ?? '') ||
      (r.control['007'] ?? '').startsWith('cr');

  /// Título, subtítulo e série de um 245, com volumes ("Harry Potter", "1",
  /// "Harry Potter und der Stein der Weisen").
  static ({String? title, String? subtitle, String? series, double? index}) titleOf(MarcRecord r) {
    final f = r.first('245');
    final a = f?['a'] == null ? null : cleanCatalogText(f!['a']!);
    if (f == null || a == null || a.isEmpty) return (title: null, subtitle: null, series: null, index: null);
    return composeTitle(a, number: f['n'], part: f['p'], subtitle: f['b']);
  }

  @override
  BookMetadata toMetadata(Isbn13 isbn, MarcRecord r) {
    final t = titleOf(r);
    final people = [...r.tag('100'), ...r.tag('700')];
    String role(MarcField f) => f['4']?.toLowerCase() ?? '';
    bool translator(MarcField f) =>
        f.all('4').any((x) => x.toLowerCase().endsWith('trl')) ||
        RegExp(r'übersetz|translat|traduct|tradut', caseSensitive: false).hasMatch(f['e'] ?? '');
    bool author(MarcField f) =>
        !translator(f) &&
        (f.tag == '100' && (role(f).isEmpty || role(f).endsWith('aut') || role(f).endsWith('cre')) ||
            f.all('4').any((x) => x.toLowerCase().endsWith('aut')) ||
            (role(f).isEmpty && RegExp(r'^(verf|autor|author|auteur)', caseSensitive: false).hasMatch(f['e'] ?? '')));
    final lang041 = r.first('041');
    final fixed = r.control['008'];
    final lang = normalizeLanguageCode(lang041?['a']) ??
        (fixed != null && fixed.length >= 38 ? normalizeLanguageCode(fixed.substring(35, 38)) : null);
    final original = normalizeLanguageCode(lang041?['h']);
    final extent = r.tag('300').expand((f) => f.all('a')).join(' ; ');
    final imprint = [...r.tag('264').where((f) => f.ind2 == '1' || f.ind2 == ' '), ...r.tag('260'), ...r.tag('264')];
    return BookMetadata.from(
      id,
      isbn,
      title: t.title,
      subtitle: t.subtitle,
      authors: uniqueNames(people.where(author).map((f) => f['a'])),
      translators: uniqueNames(people.where(translator).map((f) => f['a'])),
      publisher: _clean(imprint.map((f) => f['b']).nonNulls.firstOrNull),
      publishedYear: imprint.map((f) => parseYear(f['c'])).nonNulls.firstOrNull,
      pageCount: parsePages(extent),
      languageCode: lang,
      // 1º indicador 0 = "não é tradução": o original é o próprio idioma.
      originalLanguage: original ?? (lang041?.ind1 == '0' ? lang : null),
      description: _clean(r.first('520')?['a']),
      format: _isOnline(r) ? 'ebook' : (RegExp(r'\b(CDs?|MP3|Audio)', caseSensitive: false).hasMatch(extent) ? 'audio' : null),
      seriesName: t.series,
      seriesIndex: t.index,
      coverUrls: coversFor(isbn, r),
    );
  }

  List<String> coversFor(Isbn13 isbn, MarcRecord r) => const [];
}

/// Biblioteca Nacional da Alemanha: tudo o que se publica em alemão.
final class DnbProvider extends _Marc21Provider {
  static const providerId = 'dnb';
  DnbProvider(super.client);
  @override
  String get id => providerId;
  @override
  Uri uriFor(Isbn13 isbn) => Uri.https('services.dnb.de', '/sru/dnb', {
        'version': '1.1',
        'operation': 'searchRetrieve',
        'query': 'num=${isbn.value}',
        'recordSchema': 'MARC21-xml',
        'maximumRecords': '5',
      });
}

/// Catálogo coletivo K10plus (centenas de bibliotecas da Alemanha e vizinhos):
/// acervo enorme também em inglês, francês, espanhol e português.
final class K10plusProvider extends _Marc21Provider {
  static const providerId = 'k10plus';
  K10plusProvider(super.client);
  @override
  String get id => providerId;

  static Uri query(String q, {int max = 5}) => Uri.https('sru.k10plus.de', '/opac-de-627', {
        'version': '1.1',
        'operation': 'searchRetrieve',
        'query': q,
        'recordSchema': 'marcxml',
        'maximumRecords': '$max',
      });

  @override
  Uri uriFor(Isbn13 isbn) => query('pica.isb=${isbn.value}');

  /// Consulta por palavras (título, autor), todas obrigatórias.
  static Uri searchUri(String text, {int max = 20}) => query(
        [
          for (final w in text.split(RegExp(r'[^\p{L}\p{N}]+', unicode: true)))
            if (w.isNotEmpty) 'pica.all=$w',
        ].join(' and '),
        max: max,
      );

  /// Edições (com ISBN) de uma resposta de busca por palavras.
  List<BookMetadata> searchResults(String body) => [
        for (final r in records(body))
          if (isbnsOf(r).map(parseManual).whereType<IsbnAccepted>().firstOrNull case final i?)
            if (toMetadata(i.isbn, r) case final m when m.hasTitle) m,
      ];
}

// ── UNIMARC (França) ─────────────────────────────────────────────────────

/// Biblioteca Nacional da França: depósito legal de tudo o que sai em francês.
final class BnfProvider extends SruCatalogProvider {
  static const providerId = 'bnf';
  BnfProvider(super.client);
  @override
  String get id => providerId;
  @override
  Uri uriFor(Isbn13 isbn) => Uri.https('catalogue.bnf.fr', '/api/SRU', {
        'version': '1.2',
        'operation': 'searchRetrieve',
        // Registros antigos só são achados pelo ISBN de 10 dígitos.
        'query': 'bib.isbn any "${[isbn.value, ?isbn.isbn10].join(' ')}"',
        'recordSchema': 'unimarcXchange',
        'maximumRecords': '5',
      });

  @override
  Iterable<String> isbnsOf(MarcRecord r) => [for (final f in r.tag('010')) ...f.all('a')];

  @override
  bool _isOnline(MarcRecord r) =>
      RegExp(r'électronique|numérique', caseSensitive: false).hasMatch(r.pick(['200\$b', '215\$a']) ?? '');

  @override
  BookMetadata toMetadata(Isbn13 isbn, MarcRecord r) {
    final f = r.first('200');
    final a = f?['a'] == null ? null : cleanCatalogText(f!['a']!);
    final t = a == null || a.isEmpty
        ? (title: null, subtitle: null, series: null, index: null)
        : composeTitle(a, number: f!['h'], part: f['i'], subtitle: f['e']);
    // Função da pessoa: 070 = autor, 730 = tradutor (a BnF às vezes escreve
    // com quatro dígitos: 0070, 0680).
    String role(MarcField p) {
      final c = p['4'] ?? '';
      return c.length > 3 ? c.substring(c.length - 3) : c;
    }

    final people = [...r.tag('700'), ...r.tag('701'), ...r.tag('702')];
    String? name(MarcField p) => p['a'] == null ? null : [p['a']!, if (p['b'] != null) p['b']!].join(', ');
    bool translator(MarcField p) => role(p) == '730' || role(p) == '680';
    final langs = r.first('101');
    final lang = normalizeLanguageCode(langs?['a']);
    final imprint = [...r.tag('214').where((p) => p.ind2 == '0' || p.ind2 == ' '), ...r.tag('210'), ...r.tag('214')];
    return BookMetadata.from(
      id,
      isbn,
      title: t.title,
      subtitle: t.subtitle,
      authors: uniqueNames(people.where((p) => !translator(p) && (role(p) == '070' || (role(p).isEmpty && p.tag == '700'))).map(name)),
      translators: uniqueNames(people.where(translator).map(name)),
      publisher: _clean(imprint.map((p) => p['c']).nonNulls.firstOrNull),
      publishedYear: imprint.map((p) => parseYear(p['d'])).nonNulls.firstOrNull,
      pageCount: parsePages(r.tag('215').expand((p) => p.all('a')).join(' ; ')),
      languageCode: lang,
      originalLanguage: normalizeLanguageCode(langs?['c']) ?? (langs?.ind1 == '0' ? lang : null),
      description: _clean(r.first('330')?['a']),
      format: _isOnline(r) ? 'ebook' : null,
      seriesName: t.series,
      seriesIndex: t.index,
    );
  }
}

// ── comuns ───────────────────────────────────────────────────────────────

String? _clean(String? s) {
  if (s == null) return null;
  final c = cleanCatalogText(s).replaceAll(RegExp(r'^\[|\]$'), '').trim();
  return c.isEmpty ? null : c;
}

/// Gêneros que os catálogos alemães e franceses põem no lugar do subtítulo.
const _genres = {
  'roman', 'romans', 'romane', 'a novel', 'novel', 'thriller', 'kriminalroman', 'erzählung', 'erzählungen', //
  'gedichte', 'novelle', 'nouvelle', 'nouvelles', 'poésie', 'poèmes', 'récit', 'texte imprimé', 'romance',
};

/// Título de exibição a partir das partes catalogadas. Quando o registro é um
/// volume com nome próprio, o título da obra vira a SÉRIE.
({String? title, String? subtitle, String? series, double? index}) composeTitle(
  String main, {
  String? number,
  String? part,
  String? subtitle,
}) {
  final sub = subtitle == null ? null : cleanCatalogText(subtitle);
  final shown = sub == null || sub.isEmpty || _genres.contains(sub.toLowerCase()) ? null : sub;
  final p = part == null ? null : cleanCatalogText(part);
  // "[Hauptbd.]": anotação de quem catalogou, não número de volume.
  if (number != null && !RegExp(r'\d').hasMatch(number) && number.trim().startsWith('[')) number = null;
  final n = number == null ? null : RegExp(r'\d+(?:[.,]\d+)?').firstMatch(number)?.group(0);
  final idx = n == null ? null : double.tryParse(n.replaceAll(',', '.'));
  if (p != null && p.isNotEmpty) return (title: p, subtitle: shown, series: main, index: idx);
  if (number != null && number.trim().isNotEmpty) {
    return (title: '$main, ${cleanCatalogText(number)}', subtitle: shown, series: main, index: idx);
  }
  return (title: main, subtitle: shown, series: null, index: null);
}

/// Nomes na ordem natural, sem repetir.
List<String> uniqueNames(Iterable<String?> raw) {
  final seen = <String>{};
  return [
    for (final r in raw)
      if (r != null)
        if (personName(r) case final n when n.isNotEmpty && seen.add(n.toLowerCase())) n,
  ];
}
