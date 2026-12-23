import 'package:book_lookup/book_lookup.dart' show AuthorRoles;
import 'package:isbn_core/isbn_core.dart';

import '../data/app_database.dart';
import '../data/book_repository.dart';
import 'snapshot.dart';

/// Idioma da edição para comparar com as de outros países.
String? editionLanguage(BookRow b) {
  if (b.languageCode != null) return b.languageCode;
  final r = b.isbn13 == null ? null : parseManual(b.isbn13!);
  return r is IsbnAccepted ? AuthorRoles.languageOf(r.isbn) : null;
}

/// Livros em que quem traduziu pode estar entre os autores: mais de um nome,
/// ninguém como tradução, nada dizendo que é a edição original, e a lista do
/// jeito que veio da fonte. [checked] são os que a pessoa já conferiu.
List<BookRow> mixedAuthors(Snapshot s, {Set<int> checked = const {}}) => [
      for (final b in s.books)
        if (!checked.contains(b.id) &&
            s.authorsOf(b).length > 1 &&
            s.translatorsOf(b).isEmpty &&
            editionLanguage(b) != null &&
            (b.originalLanguage == null || b.originalLanguage != editionLanguage(b)) &&
            !BookRepository.decodeList(b.userEditedFields).contains('authors'))
          b,
    ];
