import 'dart:convert';
import 'dart:math';

import 'package:book_lookup/book_lookup.dart' show isAuthor, isForeignScript, isSuspectWithoutKey, samePerson;

import '../core/text.dart';
import '../data/app_database.dart';
import '../data/book_repository.dart';
import 'snapshot.dart';

/// Línguas que se escrevem noutro alfabeto: nelas "Фёдор Достоевский" está certo.
const _otherScripts = {'ru', 'uk', 'bg', 'sr', 'mk', 'be', 'el', 'he', 'yi', 'ar', 'fa', 'ur', 'hi', 'bn', 'ta', 'th', 'ka', 'hy', 'ja', 'zh', 'ko'};

/// O autor desta ficha pode ter vindo errado de uma fonte. Em 2026 a Open Library
/// pôs "Raphael Montes" em centenas de livros de outras pessoas; os que ele
/// escreveu mesmo também caem aqui, e as fontes desfazem a dúvida.
bool suspectAuthors(BookRow b) {
  final names = BookRepository.decodeList(b.authors);
  // O campo podia ficar marcado como escrito à mão sem que ninguém o tocasse.
  if (names.any(isSuspectWithoutKey)) return true;
  if (BookRepository.decodeList(b.userEditedFields).contains('authors')) return false;
  return names.any((n) => !isAuthor(n) || (isForeignScript(n) && !_otherScripts.contains(b.languageCode)));
}

/// [found] fala de outra gente, e não das mesmas pessoas com outra grafia
/// ("Dostoevsky", "Dostoiévski").
bool otherPeople(List<String> saved, List<String> found) =>
    saved.isNotEmpty && found.isNotEmpty && !saved.any((a) => found.any((f) => samePerson(a, f) || _alike(a, f)));

bool _alike(String a, String b) {
  List<String> words(String s) => fold(s).split(RegExp(r'[^\p{L}]+', unicode: true)).where((w) => w.length >= 4).toList();
  return words(a).any((x) => words(b).any((y) => _distance(x, y) <= min(x.length, y.length) ~/ 3));
}

int _distance(String a, String b) {
  var row = List.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final next = [i];
    for (var j = 1; j <= b.length; j++) {
      next.add([row[j] + 1, next[j - 1] + 1, row[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1)].reduce(min));
    }
    row = next;
  }
  return row.last;
}

/// Um livro cujo autor, segundo as fontes, é outro. Nada muda sem o sim da pessoa.
class AuthorFix {
  final int bookId;

  /// Como a ficha estava quando se perguntou: se mudou, a proposta não vale mais.
  final String title;
  final List<String> was;

  /// Quem escreveu, segundo as fontes; vazio = nenhuma soube dizer.
  final List<String> authors;
  final List<String> translators;
  const AuthorFix({required this.bookId, required this.title, required this.was, required this.authors, this.translators = const []});

  bool holds(BookRow b) => b.id == bookId && b.title == title && jsonEncode(BookRepository.decodeList(b.authors)) == jsonEncode(was);

  Map<String, Object?> toJson() => {'id': bookId, 'title': title, 'was': was, 'authors': authors, 'translators': translators};
  factory AuthorFix.fromJson(Map<String, dynamic> j) => AuthorFix(
        bookId: j['id'] as int,
        title: j['title'] as String,
        was: (j['was'] as List).cast<String>(),
        authors: (j['authors'] as List).cast<String>(),
        translators: (j['translators'] as List).cast<String>(),
      );
}

/// O que já se perguntou sobre os autores: as propostas à espera da pessoa e os
/// livros resolvidos, que não voltam a ser oferecidos.
class AuthorChecks {
  static const key = 'authors.fixes';
  final List<AuthorFix> fixes;
  final Set<String> settled;
  const AuthorChecks([this.fixes = const [], this.settled = const {}]);

  factory AuthorChecks.read(String? json) {
    if (json == null) return const AuthorChecks();
    try {
      final j = jsonDecode(json) as Map<String, dynamic>;
      return AuthorChecks(
          [for (final f in j['fixes'] as List) AuthorFix.fromJson(f as Map<String, dynamic>)], (j['settled'] as List).cast<String>().toSet());
    } on Object {
      return const AuthorChecks(); // ilegível: pergunta de novo
    }
  }
  String write() => jsonEncode({'fixes': fixes, 'settled': settled.toList()..sort()});

  /// O número do livro sozinho não basta: depois de restaurar uma cópia ele pode
  /// ser de outro.
  static String mark(BookRow b) => '${b.id}|${b.title}';

  AuthorChecks propose(AuthorFix f) => AuthorChecks([...fixes.where((x) => x.bookId != f.bookId), f], settled);
  AuthorChecks settle(Iterable<BookRow> books) {
    final ids = {for (final b in books) b.id};
    return AuthorChecks([for (final f in fixes) if (!ids.contains(f.bookId)) f], {...settled, ...books.map(mark)});
  }

  /// As propostas que ainda valem, com o livro de cada uma.
  List<(BookRow, AuthorFix)> open(Snapshot s) => [
        for (final f in fixes)
          if (s.book(f.bookId) case final b? when f.holds(b)) (b, f),
      ];

  /// Livros suspeitos sobre os quais ainda não se perguntou.
  List<BookRow> unasked(Iterable<BookRow> books) => [
        for (final b in books)
          if (suspectAuthors(b) && !settled.contains(mark(b)) && !fixes.any((f) => f.holds(b))) b,
      ];
}
