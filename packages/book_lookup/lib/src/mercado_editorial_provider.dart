import 'dart:convert';

import 'package:isbn_core/isbn_core.dart';

import 'http_source.dart';
import 'language_codes.dart';
import 'metadata.dart';
import 'provider.dart';

/// Mercado Editorial: cadastro das editoras brasileiras (capa, sinopse,
/// páginas, tradutor). É uma das bases que a BrasilAPI consulta; aqui vai
/// direto, porque a BrasilAPI devolve só a primeira base que responder.
final class MercadoEditorialProvider extends HttpSource {
  static const providerId = 'mercado_editorial';
  MercadoEditorialProvider(super.client);

  @override
  String get id => providerId;

  @override
  Uri uriFor(Isbn13 isbn) => Uri.https('api.mercadoeditorial.org', '/api/v1.2/book', {'isbn': isbn.value});

  @override
  ProviderResult parse(Isbn13 isbn, String body) {
    final dynamic json;
    try {
      json = jsonDecode(body);
    } on FormatException catch (e) {
      return ProviderParseError(id, e.message);
    }
    if (json is! Map) return ProviderParseError(id, 'JSON inesperado');
    final books = json['books'];
    if (books is! List || books.isEmpty) return ProviderNotFound(id);
    String? str(Object? x) {
      final s = x is num ? '$x' : (x is String ? x.trim() : null);
      return s == null || s.isEmpty || s == '0' ? null : s;
    }

    for (final b in books) {
      if (b is! Map) continue;
      final res = parseManual(str(b['isbn']) ?? '');
      if (res is! IsbnAccepted || res.isbn != isbn) continue;
      final title = str(b['titulo']);
      if (title == null) continue;
      final authors = <String>[], translators = <String>[], others = <String>[];
      if (b['contribuicao'] is List) {
        for (final c in b['contribuicao'] as List) {
          if (c is! Map) continue;
          final name = [str(c['nome']), str(c['sobrenome'])].nonNulls.join(' ');
          if (name.isEmpty) continue;
          final role = '${str(c['tipo_de_contribuicao']) ?? ''} ${str(c['codigo_contribuicao']) ?? ''}'.toLowerCase();
          final list = role.contains('tradu') || RegExp(r'\bb06\b').hasMatch(role)
              ? translators
              : (role.trim().isEmpty || role.contains('autor') || RegExp(r'\ba0\d\b').hasMatch(role) ? authors : others);
          if (!list.contains(name)) list.add(name);
        }
      }
      final pub = b['editora'];
      final images = b['imagens'];
      final front = images is Map ? images['imagem_primeira_capa'] : null;
      final measures = b['medidas'];
      final pages = int.tryParse(str(b['paginas']) ?? str(measures is Map ? measures['paginas'] : null) ?? '');
      return ProviderFound(
        id,
        BookMetadata.from(
          id,
          isbn,
          title: title,
          subtitle: str(b['subtitulo']),
          authors: authors,
          translators: translators,
          publisher: pub is Map ? str(pub['nome_fantasia']) ?? str(pub['razao_social']) : null,
          publishedYear: parseYear(str(b['ano_edicao'])),
          pageCount: pages != null && pages > 0 ? pages : null,
          languageCode: normalizeLanguageCode(str(b['idioma'])),
          description: str(b['sinopse']),
          format: (str(b['formato']) ?? '').toLowerCase().contains('book') ? 'ebook' : null,
          coverUrls: [
            if (front is Map)
              for (final k in const ['grande', 'media', 'pequena'])
                if (str(front[k]) case final u? when u.startsWith('http')) u.replaceFirst('http://', 'https://'),
          ],
        ),
        body,
      );
    }
    return ProviderNotFound(id, identifierMismatch: true);
  }
}
