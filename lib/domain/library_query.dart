import '../core/languages.dart';
import '../core/text.dart';
import '../data/app_database.dart';
import 'days.dart';
import 'found_data.dart' show formatLabel;
import 'possession.dart';
import 'reread.dart';
import 'snapshot.dart';

/// Recorte fixo de uma lista (tela aberta a partir de um autor, série, tag…).
class BookFilter {
  final BookStatus? status;
  final String? acquisition; // purchased | rented (inclui borrowed)
  final int? tagId;

  /// Classificações: só os livros que têm todas.
  final Set<int>? classes;
  final int? collectionId;
  final String? series;
  final String? languageCode;
  final String? author;
  final String? publisher;

  /// País em que a obra foi escrita.
  final String? country;

  /// Um conjunto já contado em outra tela (uma época, uma intenção de releitura).
  final Set<int>? only;

  /// Emprestados a alguém agora.
  final bool lent;

  /// Por começar, e à mão: o que se quer ler e o resto da fila.
  final bool waiting;

  /// Tenho o impresso, mas sem lugar na estante.
  final bool unplaced;

  /// Ainda sem dados (salvos só com o ISBN).
  final bool pending;
  const BookFilter({
    this.status,
    this.acquisition,
    this.tagId,
    this.classes,
    this.collectionId,
    this.series,
    this.languageCode,
    this.author,
    this.publisher,
    this.country,
    this.only,
    this.lent = false,
    this.waiting = false,
    this.unplaced = false,
    this.pending = false,
  });

  /// A biblioteca inteira, sem recorte.
  bool get isWhole =>
      status == null && acquisition == null && tagId == null && classes == null && collectionId == null && series == null && languageCode == null &&
      author == null && publisher == null && country == null && only == null && !lent && !waiting && !unplaced && !pending;

  List<BookRow> apply(Snapshot s) {
    Iterable<BookRow> l = s.books;
    if (tagId != null) l = s.booksWithTag(tagId!);
    for (final id in classes ?? const <int>{}) {
      l = l.where((b) => s.bookIdsWithTag(id).contains(b.id));
    }
    if (collectionId != null) {
      final ids = {for (final b in s.booksInCollection(collectionId!)) b.id};
      l = l.where((b) => ids.contains(b.id));
    }
    if (status != null) l = l.where((b) => s.statusOf(b) == status);
    if (acquisition == 'purchased') l = l.where(isBought);
    if (acquisition == 'rented') l = l.where((b) => b.acquisition == 'rented' || b.acquisition == 'borrowed');
    if (series != null) l = l.where((b) => b.seriesName?.trim() == series);
    if (languageCode != null) l = l.where((b) => b.languageCode == languageCode);
    if (author != null) l = l.where((b) => s.authorsOf(b).contains(author));
    if (publisher != null) l = l.where((b) => b.publisher?.trim() == publisher);
    if (country != null) l = l.where((b) => b.originCountry == country);
    if (only case final ids?) l = l.where((b) => ids.contains(b.id));
    if (lent) l = l.where((b) => s.openLoan(b.id) != null);
    if (unplaced) l = l.where((b) => b.acquisition != 'none' && s.locationOf(b.id) == null);
    if (waiting) l = l.where(s.isWaiting);
    if (pending) l = l.where((b) => b.metadataStatus == 'pending');
    return l.toList();
  }
}

/// Critérios de filtro da biblioteca. Dentro de um critério as opções somam
/// (português ou francês); entre critérios, restringem. As classificações
/// restringem também entre si: Memória e Morte são os livros que têm as duas.
enum Facet {
  status('Situação'),
  readYear('Lido em'),
  language('Idioma'),
  rating('Nota'),
  translation('Edição'),
  place('Lugar'),
  classes('Classificações'),
  tag('Tags'),
  collection('Coleções'),
  format('Formato'),
  acquisition('Posse'),
  missing('Falta');

  final String label;
  const Facet(this.label);
}

class FacetOption {
  final String key, label;
  final int count;
  const FacetOption(this.key, this.label, this.count);
}

/// Entre as situações, a guia de tudo o que se tem em papel, lido ou não. É a única
/// que não exclui as outras: um livro lido e guardado conta nas duas.
const kShelfKey = 'shelf';

/// A guia das metas não é situação, mas tem o seu lugar entre elas.
const kGoalsTab = 'goals';

/// As guias de cima da biblioteca, na ordem de fábrica.
const kLibraryTabs = ['done', 'reading', 'wishlist', kGoalsTab, 'paused', 'gaveUp', 'notStarted', kShelfKey, 'again', 'never'];

/// A ordem guardada ("reading,done,…"), completa: uma guia que ela não conhece entra
/// logo depois da que vem antes dela de fábrica.
List<String> libraryTabs(String? saved) {
  final out = <String>[for (final id in {...?saved?.split(',')}) if (kLibraryTabs.contains(id)) id];
  String? before;
  for (final id in kLibraryTabs) {
    if (!out.contains(id)) out.insert(before == null ? 0 : out.indexOf(before) + 1, id);
    before = id;
  }
  return out;
}

/// [order] com a guia que estava em [from] levada para [to], contando só as que estão
/// à vista ([seen]); as escondidas ficam ao lado das vizinhas que tinham.
List<String> moveTab(List<String> order, List<String> seen, int from, int to) {
  final id = seen[from], rest = [...seen]..removeAt(from);
  final out = [...order]..remove(id);
  out.insert(to == 0 ? out.indexOf(rest.first) : out.indexOf(rest[to - 1]) + 1, id);
  return out;
}

String _tabLabel(String key) => switch (key) {
      kShelfKey => 'Na estante',
      'again' || 'never' => Reread.values.byName(key).label,
      _ => statusLabel(BookStatus.values.byName(key)),
    };

/// Opções em que o livro se encaixa num critério: chave e rótulo.
Iterable<(String, String)> facetValues(Facet f, Snapshot s, BookRow b) sync* {
  switch (f) {
    case Facet.status:
      final st = s.statusOf(b);
      // Não se tem, nem se leu, nem se marcou: não há situação a oferecer.
      if (st != BookStatus.notStarted || atHand(b)) yield (st.name, statusLabel(st));
      if (hasPrint(b)) yield (kShelfKey, 'Na estante');
      if (rereadOf(s, b) case final r?) yield (r.name, r.label);
    case Facet.language:
      yield (b.languageCode ?? '', b.languageCode == null ? 'Sem idioma' : languageLabel(b.languageCode));
    case Facet.readYear:
      final done = s.readsOf(b.id).where((r) => r.status == 'done');
      for (final y in {for (final r in done) r.finishedAt?.year}) {
        yield ('${y ?? ''}', y == null ? 'Sem data' : '$y');
      }
    case Facet.rating:
      final r = b.rating;
      yield r == null ? ('', 'Sem nota') : ('${r.floor()}', r.floor() == 1 ? '1 estrela' : '${r.floor()} estrelas');
    case Facet.translation:
      final o = b.originalLanguage;
      final translated = s.translatorsOf(b).isNotEmpty || (o != null && o != b.languageCode);
      if (translated) {
        yield ('t', 'Tradução');
      } else if (o != null) {
        yield ('o', 'No idioma original');
      }
    case Facet.place:
      final l = s.locationOf(b.id);
      final c = l == null ? null : s.bookcase(s.shelf(l.shelfId)!.bookcaseId);
      if (s.openLoan(b.id) != null) yield ('lent', 'Emprestado');
      if (c != null) {
        yield ('${c.id}', c.name);
      } else if (b.acquisition != 'none') {
        yield ('', 'Sem lugar');
      }
    case Facet.tag:
      for (final t in s.freeTagsOf(b.id)) {
        yield (t.name, '#${t.name}');
      }
    case Facet.classes:
      for (final id in s.allClassesOf(b.id)) {
        yield ('$id', s.tag(id)!.name);
      }
    case Facet.collection:
      for (final id in s.collectionIdsOf(b.id)) {
        final c = s.collections.where((c) => c.id == id).firstOrNull;
        if (c != null) yield ('$id', c.name);
      }
    case Facet.format:
      if (b.format case final x? when x.trim().isNotEmpty) yield (x.trim(), formatLabel(x));
    case Facet.acquisition:
      // Um livro pode estar nos dois acervos, e ter sido comprado em um deles.
      if (hasPrint(b)) yield ('owned', 'Na estante');
      if (b.digital case final d?) yield (d, digitalLabel(d));
      if (isBought(b)) yield ('purchased', 'Comprado');
      if (isBorrowed(b)) yield ('borrowed', 'Emprestado ou alugado');
      if (!atHand(b)) yield ('none', 'Não tenho');
    case Facet.missing:
      if (b.metadataStatus == 'pending') yield ('data', 'Dados do livro');
      if (b.coverFile == null) yield ('cover', 'Capa');
      if (b.languageCode == null) yield ('language', 'Idioma');
      if (b.pageCount == null) yield ('pages', 'Páginas');
      if (s.statusOf(b) == BookStatus.done && b.rating == null) yield ('rating', 'Nota');
  }
}

enum LibrarySort {
  added('Data de cadastro', true),
  read('Data de leitura', true),
  title('Título', false),
  author('Autor', false),
  rating('Nota', true),
  pages('Páginas', false),
  published('Ano da edição', true),
  place('Lugar na estante', false),
  series('Ordem da série', false);

  final String label;

  /// Sentido natural ao escolher (o mais recente ou a maior nota primeiro).
  final bool descFirst;
  const LibrarySort(this.label, this.descFirst);
}

/// Um trecho da lista com título ("2026", "C", "Sala, prateleira A1").
class LibrarySection {
  final String title;
  final List<BookRow> books;
  const LibrarySection(this.title, this.books);
}

class LibraryQuery {
  final String text;
  final Map<Facet, Set<String>> picked;
  final LibrarySort sort;
  final bool desc;

  /// Ordenar e agrupar autor pelo sobrenome.
  final bool authorLastFirst;

  /// Biblioteca inteira: o que é só desejo não se mistura ao que se tem.
  final bool ownedFirst;
  const LibraryQuery({
    this.text = '',
    this.picked = const {},
    this.sort = LibrarySort.added,
    this.desc = true,
    this.authorLastFirst = false,
    this.ownedFirst = false,
  });

  int get activeCount => picked.values.fold(0, (a, x) => a + x.length);

  static bool _fits(Facet f, Set<String> keys, Snapshot s, BookRow b) =>
      f == Facet.classes ? {for (final v in facetValues(f, s, b)) v.$1}.containsAll(keys) : facetValues(f, s, b).any((v) => keys.contains(v.$1));

  static bool matchesText(Snapshot s, BookRow b, String text) {
    final q = fold(text.trim());
    if (q.isEmpty) return true;
    if (b.isbn13 != null) {
      final digits = q.replaceAll(RegExp(r'[^0-9x]'), '');
      if (digits.length >= 5 && b.isbn13!.contains(digits)) return true;
      // Livro antigo traz o ISBN de 10 dígitos: o último muda no de 13.
      if (digits.length == 10 && b.isbn13!.startsWith('978${digits.substring(0, 9)}')) return true;
    }
    final hay = s.once('busca', () => <int, String>{})[b.id] ??= fold([
      b.title,
      b.subtitle ?? '',
      ...s.authorsOf(b),
      ...s.translatorsOf(b),
      b.publisher ?? '',
      b.seriesName ?? '',
      // Classificação não entra: "morte" traria todos os que tratam dela, e não A
      // Morte de Ivan Ilitch. A busca as oferece à parte.
      for (final t in s.freeTagsOf(b.id)) t.name,
      s.locationCode(b.id) ?? '',
    ].join(' '));
    // todas as palavras, em qualquer ordem: "assis casmurro"
    return q.split(RegExp(r'\s+')).every(hay.contains);
  }

  /// O que é só desejo ainda não está na biblioteca: aparece ao ser buscado ou
  /// quando se filtra por "Quero ler" ou por "Não tenho".
  bool get hidesWished => ownedFirst && text.trim().isEmpty && !_picksWished;
  bool get _picksWished => (picked[Facet.status]?.contains(BookStatus.wishlist.name) ?? false) || (picked[Facet.acquisition]?.contains('none') ?? false);

  /// Com um ano marcado, quem diz o que foi lido é o ano, e não a situação de agora:
  /// um livro lido naquele ano e já em releitura continua entre os lidos dele.
  bool get _saysYear => picked[Facet.readYear]?.isNotEmpty ?? false;

  List<BookRow> _filtered(Snapshot s, List<BookRow> base, {Facet? except}) => [
        for (final b in base)
          if (matchesText(s, b, text) &&
              !(hidesWished && except != Facet.status && except != Facet.acquisition && s.onlyWished(b)) &&
              picked.entries.every((e) => _skips(except, e.key) || e.value.isEmpty || (e.key == Facet.status && _saysYear) || _fits(e.key, e.value, s, b)))
            b,
      ];

  /// As opções de um critério não dependem do que já se marcou nele; e as situações
  /// e os anos não dependem um do outro, porque escolher de um lado solta o outro
  /// ([togglePicked]): as duas faixas ficam inteiras, com os números parados.
  static bool _skips(Facet? of, Facet picked) =>
      picked == of || (of == Facet.status && picked == Facet.readYear) || (of == Facet.readYear && picked == Facet.status);

  /// Marca ou desmarca [key] em [picked]. Os filtros somam escolhas; a situação e o
  /// ano não: escolher um solta o outro. Só os livros lidos têm ano: qualquer outra situação
  /// solta o ano, e o ano solta qualquer outra situação.
  static void togglePicked(Map<Facet, Set<String>> picked, Facet f, String key) {
    final set = picked[f] ??= {};
    if (!set.remove(key)) {
      if (f == Facet.readYear || f == Facet.status) set.clear();
      set.add(key);
      final done = BookStatus.done.name;
      if (f == Facet.status && key != done) picked.remove(Facet.readYear);
      if (f == Facet.readYear) picked[Facet.status]?.removeWhere((k) => k != done);
    }
    picked.removeWhere((_, v) => v.isEmpty);
  }

  /// Opções de um critério com a contagem que cada uma teria agora.
  List<FacetOption> options(Facet f, Snapshot s, List<BookRow> base) {
    final n = <String, int>{}, label = <String, String>{};
    for (final b in _filtered(s, base, except: f == Facet.classes ? null : f)) {
      for (final (k, l) in facetValues(f, s, b)) {
        n[k] = (n[k] ?? 0) + 1;
        label[k] = l;
      }
    }
    // o que já está marcado continua à vista, mesmo que zere
    for (final k in picked[f] ?? const <String>{}) {
      if (n.containsKey(k)) continue;
      n[k] = 0;
      for (final b in base) {
        for (final (key, l) in facetValues(f, s, b)) {
          if (key == k) label[k] = l;
        }
      }
      // Nenhum livro mais nela: o nome da situação continua o de sempre.
      label[k] ??= f != Facet.status ? k : _tabLabel(k);
    }
    final keys = n.keys.toList();
    switch (f) {
      case Facet.status:
        keys.sort((a, b) => kLibraryTabs.indexOf(a).compareTo(kLibraryTabs.indexOf(b)));
      case Facet.readYear || Facet.rating:
        keys.sort((a, b) => a.isEmpty ? 1 : (b.isEmpty ? -1 : b.compareTo(a)));
      default:
        keys.sort((a, b) => n[b] != n[a] ? n[b]!.compareTo(n[a]!) : label[a]!.compareTo(label[b]!));
    }
    return [for (final k in keys) FacetOption(k, label[k]!, n[k]!)];
  }

  List<BookRow> run(Snapshot s, List<BookRow> base) => [for (final x in sections(s, base)) ...x.books];

  /// Livros filtrados, em ordem e agrupados conforme o critério de ordenação.
  List<LibrarySection> sections(Snapshot s, List<BookRow> base) {
    final books = _filtered(s, base);
    final titles = s.once('titulos', () => {for (final b in s.books) b.id: sortTitle(b.title, b.languageCode)});
    int byTitle(BookRow a, BookRow b) {
      final c = titles[a.id]!.compareTo(titles[b.id]!);
      return c != 0 ? c : a.id.compareTo(b.id);
    }

    /// Ordena por uma chave que pode faltar: sem chave vai sempre para o fim.
    List<BookRow> by<K extends Comparable<Object?>>(K? Function(BookRow) key) {
      final keys = {for (final b in books) b.id: key(b)};
      return books
        ..sort((a, b) {
          final x = keys[a.id], y = keys[b.id];
          if (x == null || y == null) return x == null && y == null ? byTitle(a, b) : (x == null ? 1 : -1);
          final c = desc ? y.compareTo(x) : x.compareTo(y);
          return c != 0 ? c : byTitle(a, b);
        });
    }

    List<LibrarySection> group(List<BookRow> sorted, String Function(BookRow) title) {
      final out = <LibrarySection>[];
      for (final b in sorted) {
        final t = title(b);
        if (out.isEmpty || out.last.title != t) out.add(LibrarySection(t, []));
        out.last.books.add(b);
      }
      return out;
    }

    String initial(String x) {
      final c = x.isEmpty ? '#' : x[0].toUpperCase();
      return RegExp('[A-Z]').hasMatch(c) ? c : '#';
    }

    switch (sort) {
      case LibrarySort.added:
        return books.isEmpty ? [] : [LibrarySection('', by((b) => b.createdAt.millisecondsSinceEpoch))];
      case LibrarySort.read:
        // Com anos escolhidos, o livro fica no ano em que foi lido, e não no da
        // última vez; sem eles, o que está aberto vem à parte.
        final years = picked[Facet.readYear] ?? const <String>{};
        final at = <int, (int, DateTime?)>{for (final b in books) b.id: _readPlace(s, b, years)};
        const names = ['', 'Em andamento', 'Lidos sem data', 'Abandonados', 'Ainda não lidos'];
        // O que está em andamento é o mais recente: acompanha o sentido da ordem.
        int rank(BookRow b) => switch (at[b.id]!.$1) { 0 => 1, 1 => desc ? 0 : 2, final n => n + 1 };
        books.sort((a, b) {
          final r = rank(a).compareTo(rank(b));
          if (r != 0) return r;
          final x = at[a.id]!.$2, y = at[b.id]!.$2;
          final c = x == null || y == null ? 0 : (desc ? y.compareTo(x) : x.compareTo(y));
          return c != 0 ? c : byTitle(a, b);
        });
        return group(books, (b) => switch (at[b.id]!) { (0, final d) => '${d!.year}', (final n, _) => names[n] });
      case LibrarySort.title:
        return group(by((b) => titles[b.id]), (b) => initial(titles[b.id]!));
      case LibrarySort.author:
        String? key(BookRow b) {
          final a = s.authorsOf(b).firstOrNull;
          return a == null ? null : fold(authorLastFirst ? _lastFirst(a) : a);
        }
        return group(by(key), (b) {
          final k = key(b);
          return k == null ? 'Sem autor' : initial(k);
        });
      case LibrarySort.rating:
        return group(by((b) => b.rating), (b) {
          final r = b.rating;
          if (r == null) return 'Sem nota';
          final n = r % 1 == 0 ? '${r.toInt()}' : r.toStringAsFixed(1).replaceAll('.', ',');
          return r <= 1 ? '$n estrela' : '$n estrelas';
        });
      case LibrarySort.pages:
        return books.isEmpty ? [] : [LibrarySection('', by((b) => b.pageCount))];
      case LibrarySort.series:
        return books.isEmpty ? [] : [LibrarySection('', by((b) => b.seriesIndex))];
      case LibrarySort.published:
        return group(by((b) => b.publishedYear), (b) => b.publishedYear == null ? 'Sem ano' : 'Anos ${b.publishedYear! ~/ 10 * 10}');
      case LibrarySort.place:
        (int, int, int)? at(BookRow b) {
          final l = s.locationOf(b.id);
          final sh = l == null ? null : s.shelf(l.shelfId);
          return sh == null ? null : (s.bookcase(sh.bookcaseId)?.sortOrder ?? 0, sh.sortOrder, l!.position);
        }
        return group(by((b) => at(b) == null ? null : _Triple(at(b)!)), (b) {
          final l = s.locationOf(b.id);
          final sh = l == null ? null : s.shelf(l.shelfId);
          return sh == null ? 'Sem lugar' : '${s.bookcase(sh.bookcaseId)?.name}, prateleira ${sh.label}';
        });
    }
  }

  static String _lastFirst(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    return parts.length < 2 ? name : '${parts.last}, ${parts.sublist(0, parts.length - 1).join(' ')}';
  }
}

class _Triple implements Comparable<Object?> {
  final (int, int, int) v;
  const _Triple(this.v);
  @override
  int compareTo(Object? o) {
    final x = (o as _Triple).v;
    if (v.$1 != x.$1) return v.$1.compareTo(x.$1);
    if (v.$2 != x.$2) return v.$2.compareTo(x.$2);
    return v.$3.compareTo(x.$3);
  }
}

/// Quando o livro foi lido até o fim pela última vez. Largar não é ler.
/// [years]: só nos anos escolhidos ("2024"; vazio = todos).
DateTime? lastReadDate(Snapshot s, BookRow b, {Set<String> years = const {}}) {
  DateTime? best;
  for (final r in s.readsOf(b.id)) {
    final d = r.status == 'done' ? r.finishedAt : null;
    if (d == null || !isKnownDate(d) || (years.isNotEmpty && !years.contains('${d.year}'))) continue;
    if (best == null || d.isAfter(best)) best = d;
  }
  return best;
}

/// A última leitura terminada em [year].
ReadRow? readInYear(Snapshot s, BookRow b, int year) => s.readsOf(b.id).where((r) => r.status == 'done' && r.finishedAt?.year == year).lastOrNull;

/// O lugar do livro na ordem de leitura: 0 num ano, 1 em andamento, 2 lido sem
/// data, 3 abandonado, 4 por ler; e a data que o ordena.
(int, DateTime?) _readPlace(Snapshot s, BookRow b, Set<String> years) {
  final at = lastReadDate(s, b, years: years);
  if (years.isNotEmpty) return at != null ? (0, at) : (2, null);
  final last = s.latestRead(b.id);
  return switch (s.statusOf(b)) {
    BookStatus.reading || BookStatus.paused => (1, last!.startedAt),
    _ when at != null => (0, at),
    BookStatus.gaveUp => (3, last!.finishedAt),
    _ when s.wasRead(b) => (2, null),
    _ => (4, null),
  };
}
