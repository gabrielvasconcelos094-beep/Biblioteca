import 'dart:math' show log, ln2, max, min;

import 'book_search.dart' show BookSearchResult;
import 'google_books_provider.dart';
import 'google_feed_provider.dart';
import 'open_library_provider.dart';
import 'search_query.dart';
import 'tidy_text.dart';

/// Resumos, guias e cadernos sobre um livro, que não são o livro.
final _about = RegExp(
    r'\b(resumo|resumen|summary|sumario|analise|analisis|analysis|fiche de lecture|zusammenfassung|workbook|caderno de (exercicios|atividades)|guia de (estudo|leitura)|study guide|sparknotes|cliffsnotes|bookrags|quicklet|companion to)\b');

/// Quem imprime por encomenda textos em domínio público ou do próprio autor:
/// existem, mas quase nunca são a edição que se tem na mão.
final _onDemand = RegExp(r'\b(independent(ly)? publish\w*|clube de autores|createspace|books on demand|bod|legare street|lebooks|nobooks|kessinger|forgotten books|wentworth|amazon digital|lulu|blurb|edwards jonathan|uiclap|viseu|digitaliza)\b');

/// Põe na frente o que mais combina com a consulta e com quem lê.
final class SearchRanking {
  final SearchQuery query;

  /// Do mais para o menos usado.
  final List<String> languages;
  final String _key;
  final bool _wantsAbout;

  /// De onde vêm as edições dos clubes do livro: da tabela que o app traz.
  static const clubs = 'clubes';

  /// Do catálogo de uma editora, também na tabela que o app traz.
  static const houses = 'editoras';

  SearchRanking(this.query, this.languages)
      : _key = nameKey(query.text),
        _wantsAbout = _about.hasMatch(foldText(query.text));

  /// Qual ficha manda quando duas falam da mesma edição.
  static int _trust(BookSearchResult r) => r.sources.contains(GoogleBooksProvider.providerId)
      ? 0
      : r.sources.contains(GoogleFeedProvider.providerId)
          ? 1
          : r.sources.contains(OpenLibraryProvider.providerId)
              ? 3
              : 2;

  static bool _brazilian(BookSearchResult r) => r.isbn != null && (r.isbn!.value.startsWith('97885') || r.isbn!.value.startsWith('97865'));

  bool _fromPublisher(BookSearchResult r) {
    if (query.publisher == null) return false;
    if (query.registered(r.isbn?.value)) return true;
    if (r.publisher == null) return false;
    // No Brasil a Penguin é da Companhia das Letras, que assina o livro digital.
    if (query.publisher == 'penguin' && _brazilian(r) && RegExp('companhia|schwarcz').hasMatch(foldText(r.publisher!))) return true;
    final has = tokensOf(r.publisher!);
    return query.publisherWords.every(has.contains) || foldText(r.publisher!).contains(foldText(query.publisher!)) && query.publisher!.length > 2;
  }

  /// Fração das palavras da consulta que aparecem no título, nos autores ou na editora.
  double _hits(BookSearchResult r) {
    if (query.words.isEmpty) return 1;
    final text = foldText([r.title, ?r.subtitle, ...r.authors].join(' '));
    final house = _fromPublisher(r) ? query.publisherWords.toSet() : const <String>{};
    return query.words.where((w) => house.contains(w) || text.contains(w) || SearchQuery.isHouseIn(w, r.publisher)).length / query.words.length;
  }

  /// Tem tudo o que se escreveu.
  bool isAsked(BookSearchResult r) => _hits(r) == 1;

  bool fits(BookSearchResult r) => _hits(r) >= .5;

  /// Quem escreveu, para juntar "Dostoiévski", "Dostoievski" e "Dostoyevsky".
  static String _writer(BookSearchResult r) {
    if (r.authors.isEmpty) return '';
    final name = tokensOf(r.authors.first).where((w) => !const {'jr', 'junior', 'filho', 'neto', 'sobrinho'}.contains(w)).lastOrNull ?? '';
    return name.length > 4 ? name.substring(0, 4) : name;
  }

  /// "Fausto: uma tragédia" → "fausto". "Grande sertão: veredas" também perde o
  /// fim, dos dois lados da comparação.
  static List<String> _main(String title) => withoutArticle(tokensOf(title.split(RegExp(r'\s*[:;(\[/]\s*|\s+[–—-]\s+')).firstWhere((p) => p.trim().isNotEmpty, orElse: () => title)));

  /// "Neve" e "A neve", "Fausto" e "Fausto: uma tragédia".
  static bool sameName(String title, String asked) => _main(title).join(' ') == withoutArticle(tokensOf(asked)).join(' ');

  static String _work(BookSearchResult r) => '${_main(r.title).join(' ')}|${_writer(r)}';

  /// Quanto o título é o que se pediu, já sem o autor e a editora da consulta.
  double _named(BookSearchResult r, bool person) {
    if (person) return 0;
    final by = tokensOf(r.authors.join(' ')).toSet();
    final asked = [for (final w in query.restTokens) if (!by.contains(w)) w];
    final title = withoutArticle(tokensOf(r.title)), main = _main(r.title);
    if (asked.isNotEmpty) {
      for (final want in {asked.join(' '), query.restTokens.join(' ')}.map((s) => withoutArticle(s.split(' ')).join(' '))) {
        if (want.isEmpty) continue;
        if (title.join(' ') == want) return 45;
        if (main.join(' ') == want) return 40;
        // A última palavra pode estar pela metade: "torto ar".
        if (title.join(' ').startsWith(want)) return 25;
      }
    }
    final whole = nameKey(r.title);
    return whole.length > 3 && _key.contains(whole) ? 25 : 0;
  }

  double _score(BookSearchResult r, int popular, {required bool person, required int? typical}) {
    final pages = r.pageCount;
    final lang = languages.indexOf(r.languageCode ?? '');
    final isbn = r.isbn?.value ?? '';
    final about = !_wantsAbout && _about.hasMatch(foldText('${r.title} ${r.subtitle ?? ''} ${r.authors.join(' ')}'));
    return _hits(r) * 100 +
        (lang == 0 ? 30 : (lang > 0 ? 18 : (r.languageCode == null ? 5 : 0))) +
        (about ? 0 : _named(r, person)) +
        // Procurou por uma pessoa: os livros dela vêm antes dos livros sobre ela.
        (_by(r) ? (person ? 60 : 30) : 0) +
        (_fromPublisher(r) ? 50 : 0) +
        min(30, 5 * log(max(popular, 1)) / ln2) +
        // Quem lê em português daqui procura a edição daqui.
        (languages.firstOrNull == 'pt' && _brazilian(r) ? 12 : 0) +
        (languages.firstOrNull == 'pt' && SearchQuery.knownHouse(r.publisher, isbn) ? (isbn.isEmpty ? 5 : 10) : 0) +
        (isbn.isEmpty ? 0 : 10) +
        (r.coverUrls.isEmpty ? 0 : 4) +
        (r.pageCount == null ? 0 : 2) +
        (r.publisher == null ? 0 : 2) +
        // As da tabela estão em catálogo, mesmo sem dizer o ano.
        (r.sources.contains(houses) ? 5 : ((r.year ?? 0) >= 2010 ? 3 : 0)) -
        (r.authors.isEmpty ? 8 : 0) -
        // Muito mais fino que as outras edições: adaptação ou quadrinhos.
        (pages != null && typical != null && pages < typical * .4 ? 20 : 0) -
        (_onDemand.hasMatch(foldText(r.publisher ?? '')) ? 20 : 0) -
        (about ? 60 : 0);
  }

  /// A lista inteira, sem repetição: a mesma edição vinda de duas fontes vira uma
  /// só. Empates ficam como chegaram. Havendo o que se pediu, sai o que mal tem a
  /// ver com a consulta.
  List<BookSearchResult> order(Iterable<BookSearchResult> found) {
    final books = _merged(found);
    final popular = <String, int>{};
    final named = <String, int>{};
    for (final r in books) {
      final w = _work(r);
      popular[w] = (popular[w] ?? 0) + 1;
    }
    for (final r in books) {
      final w = _work(r);
      // As edições que a Open Library conta valem menos que as que se veem aqui.
      if (r.editions > 1) popular[w] = max(popular[w]!, min(r.editions, 24));
      final t = w.substring(0, w.indexOf('|'));
      named[t] = max(named[t] ?? 0, popular[w]!);
    }
    int count(BookSearchResult r) {
      final w = _work(r);
      return r.authors.isEmpty ? named[w.substring(0, w.indexOf('|'))]! ~/ 2 : popular[w]!;
    }

    final pages = <String, List<int>>{};
    for (final r in books) {
      if (r.pageCount case final n?) (pages[_work(r)] ??= []).add(n);
    }
    int? typical(BookSearchResult r) {
      final all = pages[_work(r)];
      return all == null || all.length < 4 ? null : (all..sort())[all.length ~/ 2];
    }

    final person = isPerson(books);
    final hits = [for (final r in books) _hits(r)];
    final full = hits.where((h) => h == 1).length;
    final least = full >= 3 ? .5 : (full > 0 ? .3 : 0);
    final scored = [
      for (final (i, r) in books.indexed)
        if (hits[i] >= least) (i, _score(r, count(r), person: person, typical: typical(r)), r),
    ]..sort((a, b) => a.$2 == b.$2 ? a.$1.compareTo(b.$1) : b.$2.compareTo(a.$2));
    return _spread([for (final s in scored) (s.$2, s.$3)]);
  }

  /// Um clássico tem dez edições de cada casa: cada uma mostra primeiro a sua melhor, e
  /// as repetidas descem um pouco. Assim a da Editora 34 não fica atrás de seis
  /// digitais da mesma editora.
  List<BookSearchResult> _spread(List<(double, BookSearchResult)> scored) {
    if (query.publisher != null) return [for (final s in scored) s.$2];
    final seen = <String, int>{};
    final out = [
      for (final (i, (score, r)) in scored.indexed)
        (i, score - 11 * min(3, (seen.update('${_work(r)}|${_house(r)}', (n) => n + 1, ifAbsent: () => 0))), r),
    ]..sort((a, b) => a.$2 == b.$2 ? a.$1.compareTo(b.$1) : b.$2.compareTo(a.$2));
    return [for (final o in out) o.$3];
  }

  /// A casa, sem o jeito de escrever: "Editora Autêntica", "Autêntica Editora Lt".
  static String _house(BookSearchResult r) =>
      houseOf(r.isbn?.value) ??
      tokensOf(r.publisher ?? '').where((w) => !const {'editora', 'editorial', 'edicoes', 'ed', 'livros', 'books', 'ltda', 'sa', 's', 'a', 'grupo', 'brasil'}.contains(w)).join(' ');

  bool _by(BookSearchResult r) => query.words.isNotEmpty && query.words.every(foldText(r.authors.join(' ')).contains);

  /// Procurou por uma pessoa, e não por um título: vários livros são dela, e mais
  /// do que os que têm esse nome.
  bool isPerson(List<BookSearchResult> books) {
    // "Neve" também é sobrenome, mas de muita gente com um livro só cada.
    final works = <String, Set<String>>{};
    for (final r in books.where(_by)) {
      (works['${tokensOf(r.authors.first).firstOrNull?[0]}${_writer(r)}'] ??= {}).add(_main(r.title).join(' '));
    }
    final by = works.values.fold(0, (n, s) => max(n, s.length));
    return by >= 2 && by > books.where((r) => sameName(r.title, query.rest)).length;
  }

  static bool _isTag(BookSearchResult r) => tokensOf(r.publisher ?? '').contains('tag');

  static List<BookSearchResult> _merged(Iterable<BookSearchResult> found) {
    final sorted = [for (final (i, r) in found.indexed) (i, _trust(r), r)]..sort((a, b) => a.$2 == b.$2 ? a.$1.compareTo(b.$1) : a.$2.compareTo(b.$2));
    final out = <BookSearchResult>[];
    final at = <String, int>{};
    for (final (_, _, r) in sorted) {
      if (r.club != null) continue;
      final i = r.isbn == null ? null : at[r.isbn!.value];
      if (i != null) {
        out[i] = out[i].mergedWith(r);
      } else if (r.isbn != null) {
        at[r.isbn!.value] = out.length;
        out.add(r);
      }
    }
    for (final (i, r) in out.indexed) {
      // O digital sai às vezes com o nome de um selo, ou da loja que o converteu.
      if (r.publisher != null && !const {'harlequin', 'buobooks', 'buobooks com'}.contains(tokensOf(r.publisher!).join(' '))) continue;
      if (houseOf(r.isbn?.value) case final house?) out[i] = r.publishedBy(house);
    }
    String name(BookSearchResult r) => '${nameKey(r.title)}|${_writer(r)}';
    // Sem ISBN não dá para saber que edição é: só fica se acrescentar alguma coisa às
    // que as fontes trouxeram (a de um clube, sozinha, não toma o lugar de ninguém).
    final years = <String, Set<int?>>{};
    final told = [for (final r in out) if (r.sources.length > 1 || !r.sources.contains(clubs)) r];
    final titles = {for (final r in told) nameKey(r.title)};
    for (final r in told) {
      (years[name(r)] ??= {}).add(r.year);
    }
    final loose = <String, int>{};
    for (final (_, _, r) in sorted) {
      if (r.isbn != null || r.sources.contains(clubs)) continue;
      if (r.authors.isEmpty && titles.contains(nameKey(r.title))) continue;
      final n = name(r), seen = years[n];
      if (seen != null && (r.year == null || seen.contains(r.year))) continue;
      final i = loose['$n|${r.year}'] ?? loose['$n|null'] ?? (r.year == null ? loose[n] : null);
      if (i != null) {
        out[i] = out[i].mergedWith(r);
      } else {
        loose[n] ??= out.length;
        loose['$n|${r.year}'] = out.length;
        out.add(r);
      }
    }
    // A edição de um clube é uma só, com ou sem ISBN: junta-se à ficha dela, se outra
    // fonte a tem.
    for (final (_, _, r) in sorted) {
      if (r.club == null) continue;
      if (at[r.isbn?.value] case final i?) {
        out[i] = r.mergedWith(out[i]);
        continue;
      }
      final house = foldText(r.publisher!), n = _work(r);
      final i = out.indexWhere((o) => o.publisher != null && _work(o) == n && (foldText(o.publisher!) == house || _isTag(o) && _isTag(r)));
      i < 0 ? out.add(r) : out[i] = out[i].mergedWith(r);
    }
    return out;
  }

  /// Com a obra (ou a pessoa) reconhecida no alto da lista, como pedir ao Google
  /// as outras edições dela.
  List<String> deeper(List<BookSearchResult> ranked, String? language) {
    final top = ranked.where((r) => r.authors.isNotEmpty && _hits(r) == 1).firstOrNull;
    if (top == null) return const [];
    String quoted(String s) => '"${s.replaceAll('"', '')}"';
    final by = 'inauthor:${quoted(top.authors.first.split(' ').last)}';
    final houses = [if (query.publisher case final p?) 'inpublisher:"$p"', if (language == 'pt') 'inpublisher:editora' else if (query.publisher == null) ''];
    final what = isPerson(ranked) ? 'inauthor:${quoted(query.rest)}' : 'intitle:${quoted(top.title)} $by';
    final hint = everyBookSays(language);
    return {what, if (hint != null) '$what $hint', if (language == 'pt') '$what para', for (final h in houses) '$what $h'.trim()}.toList();
  }
}
