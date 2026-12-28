import 'package:isbn_core/isbn_core.dart';

import 'brasil_api_provider.dart';
import 'google_books_provider.dart';
import 'google_feed_provider.dart';
import 'google_volume_provider.dart';
import 'library_catalogs.dart';
import 'lookup_orchestrator.dart';
import 'open_library_provider.dart';
import 'search_ranking.dart' show SearchRanking;

/// Escolhe as fontes pelo grupo de registro do ISBN: o país/idioma onde o
/// livro foi publicado diz qual catálogo o conhece melhor. Sem [googleKey] a
/// API do Google não aceita consultas: o feed ocupa o lugar dela.
LookupPlan planByIsbnGroup(Isbn13 isbn, {bool googleKey = true}) {
  const api = GoogleBooksProvider.providerId;
  const feed = GoogleFeedProvider.providerId;
  // Pelo código exato: acha edições que a busca do Google esconde.
  const exact = GoogleVolumeProvider.providerId;
  const open = OpenLibraryProvider.providerId;
  const brasil = BrasilApiProvider.providerId;
  const dnb = DnbProvider.providerId;
  const bnf = BnfProvider.providerId;
  const k10 = K10plusProvider.providerId;
  final google = googleKey ? api : feed;
  final reserve = [if (googleKey) feed];
  return switch (isbnRegion(isbn)) {
    IsbnRegion.brazil => LookupPlan(
      first: [exact, google, brasil, open],
      then: [...reserve, k10],
      // O registro de ISBN manda: às vezes o Google liga o código a outro livro.
      priority: [brasil, exact, google, ...reserve, open, k10],
    ),
    IsbnRegion.german => LookupPlan(
      first: [dnb, exact, google, open],
      then: [...reserve, k10, brasil],
      priority: [dnb, k10, exact, google, ...reserve, open, brasil],
    ),
    IsbnRegion.french => LookupPlan(
      first: [bnf, exact, google, open],
      then: [...reserve, k10, brasil],
      priority: [bnf, exact, google, ...reserve, open, k10, brasil],
    ),
    IsbnRegion.other => LookupPlan(
      first: [exact, google, open],
      then: [...reserve, k10, brasil, dnb, bnf],
      priority: [exact, google, ...reserve, open, k10, brasil, dnb, bnf],
    ),
  };
}

/// Onde o ISBN foi registrado, no que importa para escolher as fontes.
enum IsbnRegion {
  brazil('do Brasil'),
  german('de língua alemã'),
  french('de língua francesa'),
  other('de outro país');

  /// "Este ISBN é …".
  final String label;
  const IsbnRegion(this.label);
}

IsbnRegion isbnRegion(Isbn13 isbn) {
  bool group(List<String> prefixes) => prefixes.any(isbn.value.startsWith);
  if (group(const ['97865', '97885'])) return IsbnRegion.brazil;
  if (group(const ['9783'])) return IsbnRegion.german; // Alemanha, Áustria, Suíça
  if (group(const ['9782', '97910'])) return IsbnRegion.french; // França, Bélgica, Suíça, Quebec
  return IsbnRegion.other;
}

/// Nome de cada fonte para o usuário.
String sourceLabel(String id) => switch (id) {
      GoogleBooksProvider.providerId => 'Google Books',
      GoogleFeedProvider.providerId => 'Google Books (reserva)',
      GoogleVolumeProvider.providerId => 'Google Books (pelo código)',
      OpenLibraryProvider.providerId => 'Open Library',
      BrasilApiProvider.providerId => 'BrasilAPI',
      DnbProvider.providerId => 'Biblioteca Nacional da Alemanha',
      BnfProvider.providerId => 'Biblioteca Nacional da França',
      K10plusProvider.providerId => 'K10plus (bibliotecas europeias)',
      SearchRanking.clubs => 'Catálogos dos clubes de livro',
      _ => id,
    };

/// Versão curta, para etiquetas pequenas.
String sourceShortLabel(String id) => switch (id) {
      GoogleBooksProvider.providerId => 'Google Books',
      GoogleFeedProvider.providerId => 'Google (reserva)',
      GoogleVolumeProvider.providerId => 'Google (código)',
      DnbProvider.providerId => 'DNB',
      BnfProvider.providerId => 'BnF',
      K10plusProvider.providerId => 'K10plus',
      _ => sourceLabel(id),
    };

/// Um livro que cada fonte deve ter, para testar se ela responde: "Akira" no
/// Brasil (o exemplo da documentação da BrasilAPI), "Der Steppenwolf",
/// "L'Étranger" e "Fantastic Mr Fox".
Isbn13 probeIsbn(String id) {
  final raw = switch (id) {
    BrasilApiProvider.providerId => '9788545702870',
    DnbProvider.providerId || K10plusProvider.providerId => '9783518366752',
    BnfProvider.providerId => '9782070360024',
    _ => '9780140328721',
  };
  return (parseManual(raw) as IsbnAccepted).isbn;
}

/// O que se acha em cada fonte, numa linha.
String sourceAbout(String id) => switch (id) {
      GoogleBooksProvider.providerId => 'Livros do mundo todo, com sinopse e capa. Precisa de uma chave.',
      GoogleFeedProvider.providerId => 'O acervo do Google pelo caminho antigo, sem chave.',
      GoogleVolumeProvider.providerId => 'A ficha exata de um ISBN, com páginas e editora. Sem chave.',
      OpenLibraryProvider.providerId => 'Catálogo aberto, forte em livros em inglês.',
      BrasilApiProvider.providerId => 'O registro brasileiro de ISBN e outras bases.',
      DnbProvider.providerId => 'O que se publica em alemão.',
      BnfProvider.providerId => 'O que se publica em francês.',
      K10plusProvider.providerId => 'Bibliotecas da Alemanha, com livros de muitos países.',
      _ => '',
    };
