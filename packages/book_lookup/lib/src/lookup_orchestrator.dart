import 'dart:async';

import 'package:isbn_core/isbn_core.dart';

import 'author_roles.dart';
import 'club_covers.dart' show withClub;
import 'metadata.dart';
import 'provider.dart';
import 'tidy_text.dart';

/// Estado final/parcial de uma consulta, já distinguindo as causas de falha.
enum LookupStatus {
  /// Ainda há provedores respondendo.
  inProgress,

  /// Título + autor + capa presentes.
  complete,

  /// Algum provedor achou o livro, mas faltam campos.
  partial,

  /// TODOS os provedores responderam "não existe". Só aqui se diz "não encontrado".
  notFound,

  /// Nenhum achou e houve falha de rede/resposta ilegível: não dá para concluir.
  failedNetwork,

  /// Nenhum achou e houve limite de uso: tentar mais tarde.
  failedRateLimited,

  /// Algumas fontes responderam "não tenho" e outras não responderam: há
  /// internet, mas ainda não dá para dizer que o livro não existe.
  inconclusive,
}

final class LookupSnapshot {
  final BookMetadata? metadata;
  final List<ProviderResult> results;
  final bool done;
  final LookupStatus status;

  /// Fontes já acionadas (responderam ou não), na ordem.
  final List<String> asked;
  const LookupSnapshot(this.metadata, this.results, this.done, this.status, {this.asked = const []});
}

/// Funde por campo: para cada campo vale o primeiro valor não vazio na ordem de
/// [priority]. Listas (autores) não são misturadas entre provedores.
///
/// Só recebe resultados já verificados quanto ao ISBN (ver provedores), mas uma
/// base pode ter ligado o código ao livro errado: quem fala de outro título fica
/// de fora por inteiro, para não emprestar capa e páginas de outro livro.
BookMetadata? mergeMetadata(
  Isbn13 isbn,
  List<ProviderFound> found, {
  List<String> priority = const [],
}) {
  if (found.isEmpty) return withClub(isbn, null);
  int rank(String id) {
    final i = priority.indexOf(id);
    return i < 0 ? priority.length : i;
  }

  final ordered = _sameBook([...found]..sort((a, b) => rank(a.providerId).compareTo(rank(b.providerId))));
  final sources = <String, String>{};
  final weak = <String>{};

  // Primeiro quem tem certeza do campo; depois, os dados de segunda mão.
  T? pick<T>(String field, T? Function(BookMetadata) get) {
    for (final unsure in const [false, true]) {
      for (final f in ordered) {
        if (f.metadata.weak.contains(field) != unsure) continue;
        final v = get(f.metadata);
        if (v == null) continue;
        if (v is String && v.trim().isEmpty) continue;
        if (v is List && v.isEmpty) continue;
        sources[field] = f.providerId;
        if (unsure) weak.add(field);
        return v;
      }
    }
    return null;
  }

  // O Google costuma listar o tradutor como coautor; quando um catálogo diz
  // quem traduziu, ele sai da lista de autores (a menos que sobre ninguém).
  final translators = pick<List<String>>('translators', (m) => m.translators) ?? const <String>[];
  var authors = pick<List<String>>('authors', (m) => m.authors) ?? const <String>[];
  final trKeys = translators.map(nameKey).toSet();
  final onlyAuthors = [
    for (final a in authors)
      if (!trKeys.contains(nameKey(a))) a,
  ];
  if (onlyAuthors.isNotEmpty) authors = onlyAuthors;
  final signed = [for (final f in ordered) if (!f.metadata.weak.contains('authors')) ...f.metadata.authors];
  authors = {for (final a in authors) _bestSpelling(a, signed)}.toList();

  // Título e subtítulo vêm da MESMA fonte sempre que ela tiver os dois:
  // misturar dá "Der Marsianer: a novel". Os em maiúsculas ficam por último.
  final title = pick('title', (m) => m.weak.contains('title') && !m.secondHand ? null : m.title) ?? pick('title', (m) => m.title);
  final titleOwner = sources['title'];
  final owner = ordered.where((f) => f.providerId == titleOwner).firstOrNull?.metadata;
  final subtitle = owner?.subtitle ??
      ordered
          .where((f) => title != null && _sameTitle(f.metadata.title, title))
          .map((f) {
            final s = repeatsTitle(title, f.metadata.subtitle) ? null : f.metadata.subtitle;
            if (s != null) sources['subtitle'] = f.providerId;
            return s;
          })
          .nonNulls
          .firstOrNull;
  if (owner?.subtitle != null) sources['subtitle'] = titleOwner!;

  final language = pick('languageCode', (m) => m.languageCode);
  // Entre as sinopses, a que está no idioma do livro.
  final description = pick('description',
          (m) => language != null && m.description != null && textLanguage(m.description!) == language ? m.description : null) ??
      pick('description', (m) => m.description);

  final series = ordered.where((f) => f.metadata.seriesName != null).firstOrNull;
  if (series != null) sources['seriesName'] = series.providerId;
  return withClub(isbn, BookMetadata(
    isbn13: isbn,
    title: title,
    subtitle: subtitle,
    authors: authors,
    publisher: pick('publisher', (m) => m.publisher),
    publishedYear: pick('publishedYear', (m) => m.publishedYear),
    pageCount: pick('pageCount', (m) => m.pageCount),
    languageCode: language,
    description: description,
    coverUrl: pick('coverUrl', (m) => m.coverUrl),
    // Todas as capas oferecidas, na ordem de prioridade: se a primeira falhar
    // no download (404, placeholder), o app tenta as seguintes.
    coverUrls: dedupUrls([for (final f in ordered) ...f.metadata.allCoverUrls]),
    originalLanguage: pick('originalLanguage', (m) => m.originalLanguage),
    translators: translators,
    format: pick('format', (m) => m.format),
    seriesName: series?.metadata.seriesName,
    seriesIndex: series?.metadata.seriesIndex,
    edition: pick('edition', (m) => m.edition),
    sources: sources,
    weak: weak,
  ));
}

/// O nome como a pessoa assina. O registro brasileiro perde os acentos ("Joao
/// Guimaraes Rosa") e às vezes traz o nome do documento ("Raphael Montes de
/// Carvalho") ou come a última letra ("Johann Wolfgang von Goeth"): havendo quem
/// escreva melhor, vale essa grafia.
String _bestSpelling(String name, List<String> signed) {
  final key = nameKey(name);
  int accents(String s) => s.runes.where((c) => c > 127).length;
  var best = name;
  for (final o in signed) {
    if (nameKey(o) == key && accents(o) > accents(best)) best = o;
  }
  if (best != name) return best;
  for (final o in signed) {
    final k = nameKey(o);
    if (key.length >= 8 && k.length == key.length + 1 && k.startsWith(key) && o.trim().split(RegExp(r'\s+')).length == name.trim().split(RegExp(r'\s+')).length) return o;
  }
  Set<String> words(String s) => foldText(s).split(RegExp(r'[^a-z0-9]+')).where((w) => w.isNotEmpty).toSet();
  final own = words(name);
  for (final o in signed) {
    final w = words(o);
    if (w.length >= 2 && w.length < own.length && own.containsAll(w) && foldText(name).startsWith(foldText(o))) return o;
  }
  return name;
}

/// Tira quem fala de outro livro. Entre duas versões vence a de mais fontes;
/// empatadas, a da fonte de maior confiança ([ordered] já vem nessa ordem).
List<ProviderFound> _sameBook(List<ProviderFound> ordered) {
  final titled = [
    for (final unsure in const [false, true])
      for (final f in ordered)
        if (f.metadata.hasTitle && f.metadata.secondHand == unsure) f,
  ];
  if (titled.length < 2) return ordered;
  String full(BookMetadata m) => [m.title, ?m.subtitle].join(' ');
  List<ProviderFound> best = const [];
  for (final a in titled) {
    final group = titled.where((b) => titlesAgree(full(a.metadata), full(b.metadata))).toList();
    if (group.length > best.length) best = group;
  }
  return [
    for (final f in ordered)
      if (!f.metadata.hasTitle || best.contains(f)) f,
  ];
}

/// Os dois títulos podem ser do mesmo livro? Basta um conter o outro ou terem
/// uma palavra de peso (ou um número) em comum.
bool titlesAgree(String a, String b) {
  final ka = nameKey(a), kb = nameKey(b);
  if (ka.isEmpty || kb.isEmpty || ka.contains(kb) || kb.contains(ka)) return true;
  Set<String> words(String s) => {
        for (final w in foldText(s).split(RegExp(r'[^a-z0-9]+')))
          if (w.length >= 4 || RegExp(r'^\d+$').hasMatch(w)) w,
      };
  final wa = words(a), wb = words(b);
  return wa.isEmpty || wb.isEmpty || wa.intersection(wb).isNotEmpty;
}

bool _sameTitle(String? a, String b) => a != null && nameKey(a) == nameKey(b);

/// Quem consultar para um ISBN, e em que ordem de confiança.
final class LookupPlan {
  /// Consultados já, em paralelo.
  final List<String> first;

  /// Só se os primeiros não bastarem ([BookMetadata.isEnough]) ou demorarem.
  final List<String> then;

  /// Ordem de confiança na fusão por campo.
  final List<String> priority;
  const LookupPlan({required this.first, this.then = const [], required this.priority});
}

/// Consulta os provedores em paralelo e emite um [LookupSnapshot] a cada
/// resposta: a UI mostra o card no primeiro resultado válido e o enriquece
/// conforme os demais chegam, sem esperar o mais lento.
///
/// Com [plan], a consulta é em duas etapas: primeiro as fontes certas para
/// aquele ISBN; as outras só entram se faltar algo ou se as primeiras passarem
/// de [hedgeAfter] sem achar nada.
final class LookupOrchestrator {
  final List<BookMetadataProvider> providers;
  final List<String> priority;
  final Duration providerTimeout;
  final LookupPlan Function(Isbn13 isbn)? plan;
  final Duration hedgeAfter;

  /// Última etapa, com o livro já conhecido: tira dos autores quem traduziu.
  /// Se falhar, vale a lista como veio.
  final AuthorRoles? roles;

  LookupOrchestrator(
    this.providers, {
    this.priority = const [],
    this.providerTimeout = const Duration(seconds: 8),
    this.plan,
    this.hedgeAfter = const Duration(milliseconds: 2500),
    this.roles,
  }) : assert(providers.isNotEmpty);

  List<String> priorityFor(Isbn13 isbn) => plan?.call(isbn).priority ?? priority;

  /// Pergunta a uma fonte, com limite de tempo. Qualquer erro vira resposta.
  Future<ProviderResult> _askOne(BookMetadataProvider p, Isbn13 isbn) async {
    try {
      return await p.lookup(isbn).timeout(providerTimeout);
    } on TimeoutException {
      return ProviderNetworkError(p.id, 'tempo esgotado');
    } on Object catch (e) {
      return ProviderNetworkError(p.id, e.toString());
    }
  }

  Stream<LookupSnapshot> lookup(Isbn13 isbn) {
    final byId = {for (final p in providers) p.id: p};
    final chosen = plan?.call(isbn);
    var first = [for (final id in chosen?.first ?? byId.keys) ?byId[id]];
    var rest = (chosen?.then ?? const <String>[]).map((id) => byId[id]).nonNulls.where((p) => !first.contains(p)).toList();
    if (first.isEmpty) (first, rest) = (rest.isEmpty ? providers : rest, <BookMetadataProvider>[]);
    final order = chosen?.priority ?? priority;

    final controller = StreamController<LookupSnapshot>();
    final results = <ProviderResult>[];
    final asked = <String>[];
    Timer? hedge;
    var pending = 0;
    var closed = false;

    BookMetadata? merged() => mergeMetadata(isbn, results.whereType<ProviderFound>().toList(), priority: order);

    void emit(bool done) => controller.add(_snapshot(merged(), results, done, asked));

    late final void Function(List<BookMetadataProvider>) ask;

    void onResult(ProviderResult r) {
      if (closed) return;
      results.add(r);
      pending--;
      final enough = merged()?.isEnough ?? false;
      if (enough) {
        rest = [];
        hedge?.cancel();
      } else if (pending == 0 && rest.isNotEmpty) {
        hedge?.cancel();
        final next = rest;
        rest = [];
        ask(next);
      }
      if (pending > 0) return emit(false);
      closed = true;
      hedge?.cancel();
      final m = merged();
      final split = m == null ? null : roles?.ask(m);
      if (split == null) {
        emit(true);
        controller.close();
        return;
      }
      emit(false);
      split.then((r) => r == null ? null : results.add(r)).catchError((_) => null).whenComplete(() {
        emit(true);
        controller.close();
      });
    }

    ask = (list) {
      pending += list.length;
      asked.addAll(list.map((p) => p.id));
      for (final p in list) {
        _askOne(p, isbn).then(onResult);
      }
    };

    controller.onListen = () {
      ask(first);
      if (rest.isNotEmpty) {
        hedge = Timer(hedgeAfter, () {
          if (closed || rest.isEmpty || (merged()?.hasTitle ?? false)) return;
          final next = rest;
          rest = [];
          ask(next);
          emit(false);
        });
      }
    };
    controller.onCancel = () {
      closed = true;
      hedge?.cancel();
    };
    return controller.stream;
  }

  LookupSnapshot _snapshot(BookMetadata? merged, List<ProviderResult> results, bool done, List<String> asked) {
    final LookupStatus status;
    if (merged != null) {
      status = (done || merged.isComplete)
          ? (merged.isComplete ? LookupStatus.complete : LookupStatus.partial)
          : LookupStatus.inProgress;
    } else if (!done) {
      status = LookupStatus.inProgress;
    } else if (results.every((r) => r is ProviderNotFound)) {
      status = LookupStatus.notFound;
    } else if (results.any((r) => r is ProviderRateLimited) &&
        !results.any((r) => r is ProviderNetworkError || r is ProviderParseError)) {
      status = LookupStatus.failedRateLimited;
    } else if (results.any((r) => r is ProviderNotFound || r is ProviderRateLimited)) {
      status = LookupStatus.inconclusive;
    } else {
      status = LookupStatus.failedNetwork;
    }
    return LookupSnapshot(merged, List.unmodifiable(results), done, status, asked: List.unmodifiable(asked));
  }
}
