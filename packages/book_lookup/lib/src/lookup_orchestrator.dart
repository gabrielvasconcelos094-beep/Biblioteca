import 'dart:async';

import 'package:isbn_core/isbn_core.dart';

import 'metadata.dart';
import 'provider.dart';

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
}

final class LookupSnapshot {
  final BookMetadata? metadata;
  final List<ProviderResult> results;
  final bool done;
  final LookupStatus status;
  const LookupSnapshot(this.metadata, this.results, this.done, this.status);
}

/// Funde por campo: para cada campo vale o primeiro valor não vazio na ordem de
/// [priority]. Listas (autores) não são misturadas entre provedores.
/// Só recebe resultados já verificados quanto ao ISBN (ver provedores).
BookMetadata? mergeMetadata(
  Isbn13 isbn,
  List<ProviderFound> found, {
  List<String> priority = const [],
}) {
  if (found.isEmpty) return null;
  int rank(String id) {
    final i = priority.indexOf(id);
    return i < 0 ? priority.length : i;
  }

  final ordered = [...found]
    ..sort((a, b) => rank(a.providerId).compareTo(rank(b.providerId)));
  final sources = <String, String>{};

  T? pick<T>(String field, T? Function(BookMetadata) get) {
    for (final f in ordered) {
      final v = get(f.metadata);
      if (v == null) continue;
      if (v is String && v.trim().isEmpty) continue;
      if (v is List && v.isEmpty) continue;
      sources[field] = f.providerId;
      return v;
    }
    return null;
  }

  return BookMetadata(
    isbn13: isbn,
    title: pick('title', (m) => m.title),
    subtitle: pick('subtitle', (m) => m.subtitle),
    authors: pick<List<String>>('authors', (m) => m.authors) ?? const [],
    publisher: pick('publisher', (m) => m.publisher),
    publishedYear: pick('publishedYear', (m) => m.publishedYear),
    pageCount: pick('pageCount', (m) => m.pageCount),
    languageCode: pick('languageCode', (m) => m.languageCode),
    description: pick('description', (m) => m.description),
    coverUrl: pick('coverUrl', (m) => m.coverUrl),
    // Todas as capas oferecidas, na ordem de prioridade: se a primeira falhar
    // no download (404, placeholder), o app tenta as seguintes.
    coverUrls: dedupUrls([for (final f in ordered) ...f.metadata.allCoverUrls]),
    sources: sources,
  );
}

/// Consulta todos os provedores em paralelo e emite um [LookupSnapshot] a cada
/// resposta: a UI mostra o card no primeiro resultado válido e o enriquece
/// conforme os demais chegam, sem esperar o mais lento.
final class LookupOrchestrator {
  final List<BookMetadataProvider> providers;
  final List<String> priority;
  final Duration providerTimeout;

  LookupOrchestrator(
    this.providers, {
    this.priority = const [],
    this.providerTimeout = const Duration(seconds: 8),
  }) : assert(providers.isNotEmpty);

  Stream<LookupSnapshot> lookup(Isbn13 isbn) {
    final controller = StreamController<LookupSnapshot>();
    final results = <ProviderResult>[];
    var pending = providers.length;

    void onResult(ProviderResult r) {
      if (controller.isClosed) return;
      results.add(r);
      pending--;
      final done = pending == 0;
      controller.add(_snapshot(isbn, results, done));
      if (done) controller.close();
    }

    for (final p in providers) {
      p
          .lookup(isbn)
          .timeout(
            providerTimeout,
            onTimeout: () => ProviderNetworkError(p.id, 'tempo esgotado'),
          )
          .catchError((Object e) => ProviderNetworkError(p.id, e.toString()))
          .then(onResult);
    }
    return controller.stream;
  }

  LookupSnapshot _snapshot(
    Isbn13 isbn,
    List<ProviderResult> results,
    bool done,
  ) {
    final found = results.whereType<ProviderFound>().toList();
    final merged = mergeMetadata(isbn, found, priority: priority);
    final LookupStatus status;
    if (merged != null) {
      status = (done || merged.isComplete)
          ? (merged.isComplete ? LookupStatus.complete : LookupStatus.partial)
          : LookupStatus.inProgress;
    } else if (!done) {
      status = LookupStatus.inProgress;
    } else if (results.every((r) => r is ProviderNotFound)) {
      status = LookupStatus.notFound;
    } else if (results.any(
      (r) => r is ProviderNetworkError || r is ProviderParseError,
    )) {
      status = LookupStatus.failedNetwork;
    } else {
      status = LookupStatus.failedRateLimited;
    }
    return LookupSnapshot(merged, List.unmodifiable(results), done, status);
  }
}
