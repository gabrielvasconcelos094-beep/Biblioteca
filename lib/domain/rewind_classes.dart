import 'dart:math' as math;

import '../core/countries.dart';
import '../data/app_database.dart';
import 'classes.dart';
import 'snapshot.dart';
import 'vocabulary.dart';

/// Dois livros do ano que o acaso não juntaria e que falam da mesma coisa.
class Encounter {
  /// O mais antigo primeiro, quando se sabe.
  final BookRow a, b;

  /// Os temas dos dois, do mais raro no ano ao mais comum. No máximo três.
  final List<TagRow> about;

  /// Anos entre uma obra e outra; nulo se falta a data de alguma.
  final int? years;
  const Encounter(this.a, this.b, this.about, this.years);
}

/// O que as classificações dizem de um ano. Cada parte fica vazia enquanto não há
/// o bastante para ela: melhor um quadro a menos do que um quadro sem assunto.
class YearClasses {
  /// Uma forma por livro, da mais lida à menos: Romance, Conto, Poesia…
  final List<TagCount> shelves;

  /// Os movimentos com mais livros, na ordem do tempo; e quantos foram ao todo.
  final List<TagCount> currents;
  final int currentCount;

  /// O tema que mais voltou, e os outros que voltaram.
  final TagCount? thread;
  final List<TagCount> alongside;
  final Encounter? encounter;

  /// O que apareceu pela primeira vez entre as leituras registradas.
  final List<({TagRow tag, BookRow book})> doors;

  /// Os jeitos de contar.
  final List<TagCount> voices;

  /// A ficha do ano.
  final YearCard? card;
  const YearClasses({
    this.shelves = const [],
    this.currents = const [],
    this.currentCount = 0,
    this.thread,
    this.alongside = const [],
    this.encounter,
    this.doors = const [],
    this.voices = const [],
    this.card,
  });
}

/// O perfil do ano, como na ficha de catalogação de um livro.
class YearCard {
  /// Quanto era ficção, de 0 a 1; nulo se ninguém disse.
  final double? fiction;
  final List<TagRow> forms, movements;

  /// O que iria nos assuntos: temas, tradições e jeitos de contar.
  final List<TagRow> subjects;
  const YearCard(this.fiction, this.forms, this.movements, this.subjects);
}

YearClasses yearClasses(Snapshot s, int year, List<BookRow> books) {
  final pic = classPicture(s, books);
  if (pic.classified.length < 3) return const YearClasses();
  List<TagCount> of(String code) {
    final d = s.dimensions.where((d) => d.code == code).firstOrNull;
    return d == null ? const [] : pic.of(d);
  }

  final currents = _currents(s, of(kDimMovement));
  final themes = _own(s, of(kDimTheme));
  final again = [for (final t in themes) if (t.books.length > 1) t];
  // Um tema em quase todos os livros não é um fio, é o tecido.
  final thread = [for (final t in again) if (t.books.length >= 3 && t.books.length <= books.length * .8) t].firstOrNull;
  return YearClasses(
    shelves: _shelves(s, pic, of(kDimForm)),
    currents: currents.$1,
    currentCount: currents.$2,
    thread: thread,
    alongside: [for (final t in again) if (t != thread) t],
    encounter: _encounter(s, pic.classified, themes),
    doors: _doors(s, year, pic),
    voices: _voices(s, of(kDimStyle)),
    card: _card(s, pic, of),
  );
}

/// Sem as mais amplas que só repetem uma parte delas: com Fotografia em três
/// livros, Arte nos mesmos três já está dita.
List<TagCount> _own(Snapshot s, List<TagCount> l) =>
    [for (final t in l) if (!l.any((u) => u != t && u.books.length == t.books.length && s.withBroader(u.tag.id).contains(t.tag.id))) t];

// ── Prateleiras ──

const _genres = 'genero.narrativos', _readers = 'genero.leitores';

List<TagCount> _shelves(Snapshot s, ClassPicture pic, List<TagCount> forms) {
  final size = {for (final t in forms) t.tag.id: t.books.length};
  final group = {for (final c in s.allCategories) c.id: c.code};
  TagRow top(TagRow t) {
    var at = t;
    // Sobe enquanto não troca de assunto: Soneto é Poesia, Mangá é Quadrinhos.
    for (final id in s.withBroader(t.id)) {
      final x = s.tag(id)!;
      if (size.containsKey(id) && x.broaderId == null) at = x;
    }
    return at;
  }

  List<TagCount> sort(TagRow Function(TagRow) say, bool Function(String? group) fits) {
    final out = <int, List<BookRow>>{};
    for (final b in pic.classified) {
      final l = {for (final t in s.classesOf(b.id)) if (size.containsKey(t.id)) say(t)}.toList();
      if (l.isEmpty) continue;
      final best = [for (final t in l) if (fits(group[t.categoryId])) t];
      final from = best.isEmpty ? l : best;
      from.sort((x, y) => size[x.id] != size[y.id] ? size[y.id]!.compareTo(size[x.id]!) : x.name.compareTo(y.name));
      (out[from.first.id] ??= []).add(b);
    }
    return [for (final e in out.entries) TagCount(s.tag(e.key)!, e.value)]
      ..sort((a, b) => a.books.length != b.books.length ? b.books.length.compareTo(a.books.length) : a.tag.name.compareTo(b.tag.name));
  }

  // Primeiro pela forma do texto; se todos são romances, pelo gênero da história.
  bool form(String? g) => g != _genres && g != _readers;
  for (final (say, fits) in [(top, form), ((TagRow t) => t, (String? g) => g == _genres)]) {
    final l = sort(say, fits);
    if (l.length > 1 && l.fold(0, (a, t) => a + t.books.length) >= 5) return l;
  }
  return const [];
}

// ── Correntes ──

(List<TagCount>, int) _currents(Snapshot s, List<TagCount> moves) {
  final ids = {for (final t in moves) t.tag.id};
  // Com Surrealismo, Vanguardas europeias já está dito.
  final own = <int, List<BookRow>>{};
  for (final t in moves) {
    for (final b in t.books) {
      if (mostSpecific(s, s.allClassesOf(b.id).intersection(ids)).contains(t.tag.id)) (own[t.tag.id] ??= []).add(b);
    }
  }
  final l = [for (final t in moves) if (own[t.tag.id] case final b?) TagCount(t.tag, b)]..sort((a, b) => b.books.length.compareTo(a.books.length));
  if (l.length < 3 || {for (final t in l) for (final b in t.books) b.id}.length < 4) return (const [], 0);
  // Vale a data das obras lidas; sem ela, a do nascimento do movimento.
  int at(TagCount t) =>
      ([for (final b in t.books) ?b.originalYear]..sort()).firstOrNull ?? kSeedTags[t.tag.code]?.since ?? (t.tag.code == 'classica' ? -800 : 1950);

  final shown = l.take(6).toList()..sort((a, b) => at(a) != at(b) ? at(a).compareTo(at(b)) : a.tag.name.compareTo(b.tag.name));
  return (shown, l.length);
}

// ── Uma conversa improvável ──

Encounter? _encounter(Snapshot s, List<BookRow> books, List<TagCount> themes) {
  final n = books.length;
  final rare = {for (final t in themes) t.tag.id: math.log((n + 1) / t.books.length)};
  final on = {for (final b in books) b.id: mostSpecific(s, s.allClassesOf(b.id).intersection(rare.keys.toSet()))};
  Encounter? best;
  var top = 0.0;
  for (var i = 0; i < n; i++) {
    for (var j = i + 1; j < n; j++) {
      final a = books[i], b = books[j];
      final both = on[a.id]!.intersection(on[b.id]!);
      if (both.isEmpty || s.authorsOf(a).toSet().intersection(s.authorsOf(b).toSet()).isNotEmpty) continue;
      final years = a.originalYear == null || b.originalYear == null ? null : (a.originalYear! - b.originalYear!).abs();
      final x = a.originCountry, y = b.originCountry;
      final far = (years == null ? 0.0 : math.min(years, 300) / 100) +
          (x == null || y == null || x == y ? 0.0 : (continentOf(x) == continentOf(y) ? .6 : 1.4)) +
          (a.originalLanguage != null && b.originalLanguage != null && a.originalLanguage != b.originalLanguage ? .3 : 0);
      // Do mesmo lugar e da mesma época não há o que estranhar.
      if (far < 1) continue;
      final w = both.fold(0.0, (t, id) => t + rare[id]!) * far;
      if (w <= top) continue;
      top = w;
      final about = both.toList()..sort((p, q) => rare[p] != rare[q] ? rare[q]!.compareTo(rare[p]!) : s.tag(p)!.name.compareTo(s.tag(q)!.name));
      final flip = years != null && a.originalYear! > b.originalYear!;
      best = Encounter(flip ? b : a, flip ? a : b, [for (final id in about.take(3)) s.tag(id)!], years);
    }
  }
  return best;
}

// ── Portas ──

List<({TagRow tag, BookRow book})> _doors(Snapshot s, int year, ClassPicture pic) {
  final start = DateTime(year);
  final now = {for (final b in pic.books) b.id};
  bool earlier(BookRow b) => s.readsOf(b.id).any((r) => r.status == 'done' && (r.finishedAt == null ? !now.contains(b.id) : r.finishedAt!.isBefore(start)));
  final before = [for (final b in s.books) if (s.classesOf(b.id).isNotEmpty && earlier(b)) b];
  // Sem um antes, tudo seria primeira vez.
  if (before.length < 5) return const [];
  final known = {for (final b in before) ...s.allClassesOf(b.id)};
  final fresh = {
    for (final t in pic.all)
      if (!known.contains(t.tag.id) && const {kDimTradition, kDimMovement, kDimForm}.contains(s.rootOf(t.tag)?.code)) t.tag.id: t,
  };
  // A mais ampla diz mais: a primeira poesia, e não o primeiro soneto.
  fresh.removeWhere((id, t) => s.withBroader(id).any((o) => o != id && fresh.containsKey(o)));
  final queues = [
    for (final code in const [kDimTradition, kDimMovement, kDimForm])
      [for (final t in fresh.values) if (s.rootOf(t.tag)!.code == code) t]..sort((a, b) => a.books.length != b.books.length ? b.books.length.compareTo(a.books.length) : a.tag.name.compareTo(b.tag.name)),
  ];
  final out = <({TagRow tag, BookRow book})>[];
  final used = <int>{};
  // Uma de cada dimensão por vez, e cada livro abre uma porta só.
  while (out.length < 4 && queues.any((q) => q.isNotEmpty)) {
    for (final q in queues) {
      if (q.isEmpty || out.length == 4) continue;
      final t = q.removeAt(0);
      final b = t.books.where((b) => !used.contains(b.id)).firstOrNull;
      if (b != null && used.add(b.id)) out.add((tag: t.tag, book: b));
    }
  }
  return out.length < 2 ? const [] : out;
}

// ── Vozes ──

List<TagCount> _voices(Snapshot s, List<TagCount> l) => l.length < 3 ? const [] : _own(s, l).take(5).toList();

// ── Ficha ──

YearCard? _card(Snapshot s, ClassPicture pic, List<TagCount> Function(String) of) {
  if (pic.classified.length < 4) return null;
  final fic = pic.withCode(kFiction)?.books.length ?? 0, non = pic.withCode(kNonFiction)?.books.length ?? 0;
  List<TagRow> top(String code, int max) {
    final l = _own(s, of(code));
    // Sem repetir a mais ampla e a parte dela.
    final out = <TagRow>[];
    for (final t in l) {
      if (out.length == max) break;
      if (!out.any((o) => related(s, o, t.tag))) out.add(t.tag);
    }
    return out;
  }

  final subjects = [...top(kDimTheme, 5), ...top(kDimTradition, 2), ...top(kDimStyle, 2)];
  if (subjects.length < 3) return null;
  return YearCard(fic + non == 0 ? null : fic / (fic + non), top(kDimForm, 2), top(kDimMovement, 2), subjects);
}
