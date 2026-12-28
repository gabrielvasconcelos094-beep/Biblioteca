import 'dart:async';

import 'package:book_lookup/book_lookup.dart';
import 'package:isbn_core/isbn_core.dart';

import '../data/app_database.dart';
import '../data/book_repository.dart';
import '../domain/suspect_authors.dart';
import '../features/add_book/add_book_flow.dart';

typedef Credits = ({List<String> authors, List<String> translators});

/// Pergunta às fontes quem escreveu os livros com autor suspeito e guarda o que
/// elas disserem. Não muda nenhuma ficha: quem corrige é a pessoa.
class AuthorCheck {
  final AppDatabase db;
  final AddBookFlow flow;
  final BookSearch? search;
  AuthorCheck(this.db, this.flow, this.search);

  Future<AuthorChecks> _read() async =>
      AuthorChecks.read((await (db.select(db.appSettings)..where((s) => s.key.equals(AuthorChecks.key))).getSingleOrNull())?.value);

  /// Relê antes de gravar: a pessoa pode ter resolvido outra ficha enquanto isso.
  Future<void> _change(AuthorChecks Function(AuthorChecks) f) => db.transaction(() async {
        final now = f(await _read());
        await db.into(db.appSettings).insertOnConflictUpdate(AppSettingsCompanion.insert(key: AuthorChecks.key, value: now.write()));
      });

  Future<void> run() async {
    final books = await db.select(db.books).get();
    final todo = (await _read()).unasked(books);
    if (todo.isEmpty) return;
    // A pessoa já tem outros livros dele: fica a grafia da biblioteca, com os acentos.
    final known = <String, String>{
      for (final b in books)
        if (!suspectAuthors(b))
          for (final a in BookRepository.decodeList(b.authors)) nameKey(a): a,
    };
    var silent = 0;
    Future<void> work() async {
      // Três seguidos sem resposta: não há internet, fica para depois.
      while (todo.isNotEmpty && silent < 3) {
        final b = todo.removeAt(0);
        final who = await whoWrote(b);
        if (who == null) {
          silent++;
          continue;
        }
        silent = 0;
        final fix = fixFor(b, (authors: [for (final a in who.authors) known[nameKey(a)] ?? a], translators: who.translators));
        await _change((c) => fix == null ? c.settle([b]) : c.propose(fix));
      }
    }

    await Future.wait([work(), work()]);
  }

  /// O que mudar em [b], um livro suspeito, sabendo que [who] o escreveu. Nulo =
  /// as fontes confirmam a ficha.
  static AuthorFix? fixFor(BookRow b, Credits who) {
    final was = BookRepository.decodeList(b.authors);
    final same = was.any(isSuspectWithoutKey)
        ? who.authors.any(isSuspectWithoutKey)
        : who.authors.isEmpty || who.authors.any((a) => !isAuthor(a) || isForeignScript(a));
    if (same) return null;
    return AuthorFix(bookId: b.id, title: b.title, was: was, authors: who.authors, translators: who.translators);
  }

  /// Quem escreveu [b], pelo ISBN e, se ele não bastar, pelo título. Nulo = as
  /// fontes não responderam; lista vazia = responderam sem dizer.
  Future<Credits?> whoWrote(BookRow b, {bool byTitle = true}) async {
    var answered = false;
    if (b.isbn13 != null) {
      if (parseManual(b.isbn13!) case IsbnAccepted(:final isbn)) {
        final r = await flow.find(isbn);
        if (r.metadata case final m? when m.authors.isNotEmpty) return (authors: m.authors, translators: m.translators);
        answered = r.metadata != null || r.failure == LookupFailure.notFound;
      }
    }
    if (search == null || !byTitle) return answered ? (authors: const <String>[], translators: const <String>[]) : null;
    try {
      final s = await search!.watch(b.title).last;
      answered |= !s.allFailed;
      final same = [for (final r in s.results) if (nameKey(r.title) == nameKey(b.title) && r.authors.isNotEmpty) r.authors];
      // Pode haver outro livro com o mesmo nome: se algum é de quem está na ficha, é este.
      final was = BookRepository.decodeList(b.authors);
      final names = same.where((l) => !otherPeople(was, l)).firstOrNull ?? same.firstOrNull;
      if (names != null) return (authors: names, translators: const <String>[]);
    } on Object {/* sem rede */}
    return answered ? (authors: const <String>[], translators: const <String>[]) : null;
  }
}
