import '../core/text.dart' show fold;
import '../data/app_database.dart';
import 'snapshot.dart';

/// Os outros exemplares de [b] que estão na biblioteca: com o mesmo ISBN, ou com o mesmo
/// título e autor numa outra edição. Cada um é um livro à parte, com a sua capa, a sua
/// tradução, o seu lugar na estante e as suas leituras.
List<BookRow> copiesOf(Snapshot s, BookRow b) {
  final title = fold(b.title.trim()), first = s.authorsOf(b).firstOrNull;
  return [
    for (final x in s.books)
      if (x.id != b.id)
        if ((b.isbn13 != null && x.isbn13 == b.isbn13) ||
            (first != null && fold(x.title.trim()) == title && fold(s.authorsOf(x).firstOrNull ?? '') == fold(first)))
          x,
  ];
}

/// O que distingue um exemplar do outro, em poucas palavras: tradução, editora e ano.
String copyDetails(Snapshot s, BookRow b, List<String> translators) => [
      if (translators.isNotEmpty) 'tradução de ${translators.join(' e ')}',
      ?b.publisher,
      if (b.publishedYear != null) '${b.publishedYear}',
    ].join(', ');
