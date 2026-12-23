import 'package:isbn_core/isbn_core.dart';

import 'brasil_api_provider.dart';
import 'google_books_provider.dart';
import 'google_feed_provider.dart';
import 'library_catalogs.dart';
import 'lookup_orchestrator.dart';
import 'mercado_editorial_provider.dart';
import 'open_library_provider.dart';

/// Escolhe as fontes pelo grupo de registro do ISBN: o país/idioma onde o
/// livro foi publicado diz qual catálogo o conhece melhor.
LookupPlan planByIsbnGroup(Isbn13 isbn) {
  const google = GoogleBooksProvider.providerId;
  const feed = GoogleFeedProvider.providerId;
  const open = OpenLibraryProvider.providerId;
  const brasil = BrasilApiProvider.providerId;
  const mercado = MercadoEditorialProvider.providerId;
  const dnb = DnbProvider.providerId;
  const bnf = BnfProvider.providerId;
  const k10 = K10plusProvider.providerId;
  final v = isbn.value;
  bool group(List<String> prefixes) => prefixes.any(v.startsWith);

  if (group(const ['97865', '97885'])) {
    // Brasil
    return const LookupPlan(
      first: [google, mercado, brasil, open],
      then: [feed, k10],
      priority: [mercado, google, feed, brasil, open, k10],
    );
  }
  if (group(const ['9783'])) {
    // Alemanha, Áustria, Suíça
    return const LookupPlan(
      first: [dnb, google, open],
      then: [feed, k10, brasil],
      priority: [dnb, k10, google, feed, open, brasil],
    );
  }
  if (group(const ['9782', '97910'])) {
    // França, Bélgica, Suíça, Quebec
    return const LookupPlan(
      first: [bnf, google, open],
      then: [feed, k10, brasil],
      priority: [bnf, google, feed, open, k10, brasil],
    );
  }
  return const LookupPlan(
    first: [google, open],
    then: [feed, k10, brasil, dnb, bnf],
    priority: [google, feed, open, k10, brasil, dnb, bnf],
  );
}

/// Nome de cada fonte para o usuário.
String sourceLabel(String id) => switch (id) {
      GoogleBooksProvider.providerId => 'Google Books',
      GoogleFeedProvider.providerId => 'Google Books (reserva)',
      OpenLibraryProvider.providerId => 'Open Library',
      BrasilApiProvider.providerId => 'BrasilAPI',
      MercadoEditorialProvider.providerId => 'Mercado Editorial',
      DnbProvider.providerId => 'Biblioteca Nacional da Alemanha',
      BnfProvider.providerId => 'Biblioteca Nacional da França',
      K10plusProvider.providerId => 'K10plus (bibliotecas europeias)',
      _ => id,
    };

/// Versão curta, para etiquetas pequenas.
String sourceShortLabel(String id) => switch (id) {
      GoogleBooksProvider.providerId => 'Google Books',
      GoogleFeedProvider.providerId => 'Google (reserva)',
      DnbProvider.providerId => 'DNB',
      BnfProvider.providerId => 'BnF',
      K10plusProvider.providerId => 'K10plus',
      _ => sourceLabel(id),
    };
