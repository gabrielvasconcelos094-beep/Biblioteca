import 'dart:async';

import 'package:book_lookup/book_lookup.dart';
import 'package:flutter/foundation.dart';
import 'package:isbn_core/isbn_core.dart';

import '../../data/app_database.dart';
import '../../data/book_repository.dart';
import '../../data/cover_store.dart';

enum AddPhase {
  idle,

  /// Verificando duplicata local e cache.
  checking,

  /// ISBN já cadastrado: só "abrir existente" (exemplares → Consulta 5).
  duplicate,

  /// Consultando provedores; pode já haver metadados parciais.
  lookingUp,

  /// Há metadados para confirmar (a consulta pode ainda estar enriquecendo).
  result,

  /// Nenhum provedor deu dados — ver [AddBookState.failure].
  failed,

  /// Livro gravado.
  saved,
}

/// Por que a consulta falhou. São situações DIFERENTES para o usuário.
enum LookupFailure { network, rateLimited, notFound }

final class AddBookState {
  final AddPhase phase;
  final Isbn13? isbn;
  final BookMetadata? metadata;
  final bool lookupDone;
  final bool fromCache;
  final LookupFailure? failure;
  final BookRow? existing;
  final int? savedBookId;

  const AddBookState({
    this.phase = AddPhase.idle,
    this.isbn,
    this.metadata,
    this.lookupDone = false,
    this.fromCache = false,
    this.failure,
    this.existing,
    this.savedBookId,
  });
}

/// Orquestra o caso de uso "adicionar livro por ISBN" na ordem aprovada na
/// Consulta 3: duplicata local → cache → rede → pendente offline.
/// NUNCA grava sem confirmação explícita do usuário (`confirm` / `saveWithIsbnOnly`).
class AddBookFlow extends ChangeNotifier {
  final BookRepository repo;
  final LookupOrchestrator orchestrator;
  final Map<String, BookMetadataProvider> providersById;
  final CoverStore covers;
  final String? Function(Isbn13 isbn)? languageHint;

  AddBookFlow({
    required this.repo,
    required this.orchestrator,
    required this.covers,
    this.languageHint,
  }) : providersById = {for (final p in orchestrator.providers) p.id: p};

  AddBookState _state = const AddBookState();
  AddBookState get state => _state;
  StreamSubscription<LookupSnapshot>? _sub;
  int _generation = 0;

  void _emit(AddBookState s) {
    _state = s;
    notifyListeners();
  }

  /// Idioma pré-preenchido: provedor → pista do grupo do ISBN.
  String? suggestedLanguage(BookMetadata? m, Isbn13 isbn) =>
      m?.languageCode ?? languageHint?.call(isbn);

  Future<void> start(Isbn13 isbn) async {
    final gen = ++_generation;
    await _sub?.cancel();
    _emit(AddBookState(phase: AddPhase.checking, isbn: isbn));

    // 1) duplicata local
    final existing = await repo.findByIsbn(isbn);
    if (gen != _generation) return;
    if (existing != null) {
      _emit(AddBookState(phase: AddPhase.duplicate, isbn: isbn, existing: existing));
      return;
    }

    // 2) cache (payload bruto por provedor, reparseado com as regras atuais)
    final cached = await repo.freshCache(isbn);
    if (gen != _generation) return;
    final fromCache = <ProviderFound>[];
    for (final e in cached.entries) {
      final p = providersById[e.key];
      if (p == null) continue;
      final r = p.parse(isbn, e.value);
      if (r is ProviderFound) fromCache.add(r);
    }
    final cachedMerged =
        mergeMetadata(isbn, fromCache, priority: orchestrator.priority);
    if (cachedMerged != null && cachedMerged.isComplete) {
      _emit(AddBookState(
        phase: AddPhase.result,
        isbn: isbn,
        metadata: cachedMerged,
        lookupDone: true,
        fromCache: true,
      ));
      return;
    }

    // 3) rede
    _emit(AddBookState(
      phase: cachedMerged != null ? AddPhase.result : AddPhase.lookingUp,
      isbn: isbn,
      metadata: cachedMerged,
      fromCache: cachedMerged != null,
    ));
    _sub = orchestrator.lookup(isbn).listen((snap) async {
      if (gen != _generation) return;
      for (final r in snap.results.whereType<ProviderFound>()) {
        await repo.putCache(isbn, r.providerId, r.rawPayload);
      }
      if (gen != _generation) return;
      final m = snap.metadata ?? cachedMerged;
      if (m != null) {
        _emit(AddBookState(
          phase: AddPhase.result,
          isbn: isbn,
          metadata: m,
          lookupDone: snap.done,
          fromCache: snap.metadata == null,
        ));
      } else if (snap.done) {
        // 4) falha → o usuário decide (salvar só com ISBN, tentar de novo, digitar)
        _emit(AddBookState(
          phase: AddPhase.failed,
          isbn: isbn,
          lookupDone: true,
          failure: switch (snap.status) {
            LookupStatus.notFound => LookupFailure.notFound,
            LookupStatus.failedRateLimited => LookupFailure.rateLimited,
            _ => LookupFailure.network,
          },
        ));
      }
    });
  }

  /// Confirma o que o usuário vê (já editado ou não) e grava.
  Future<int> confirm(BookDraft draft, {String? coverUrl}) async {
    final id = await repo.insert(draft);
    if (draft.isbn13 != null) await repo.removePending(draft.isbn13!);
    if (coverUrl != null) {
      final rel = await covers.download(id, coverUrl);
      if (rel != null) await repo.setCover(id, rel);
    }
    _emit(AddBookState(
        phase: AddPhase.saved, isbn: _state.isbn, savedBookId: id, lookupDone: true));
    return id;
  }

  /// Offline/sem dados: grava SÓ o ISBN como `pending` (só por ação explícita).
  Future<int> saveWithIsbnOnly(Isbn13 isbn) async {
    final id = await repo.insert(BookDraft(
      isbn13: isbn.value,
      title: 'ISBN ${isbn.value}',
      status: MetadataStatus.pending,
      // Idioma NÃO é chutado aqui: o usuário não o viu. A dica do grupo do ISBN
      // só pré-preenche o campo visível/editável do card, nunca grava em silêncio
      // (senão poluiria as estatísticas por idioma).
    ));
    await repo.addPending(isbn);
    _emit(AddBookState(phase: AddPhase.saved, isbn: isbn, savedBookId: id));
    return id;
  }

  Future<void> retry() async {
    final isbn = _state.isbn;
    if (isbn != null) await start(isbn);
  }

  Future<void> reset() async {
    _generation++;
    await _sub?.cancel();
    _emit(const AddBookState());
  }

  /// Preenchimento tardio dos livros `pending`. Devolve quantos foram completados.
  Future<int> completePending({bool force = false}) async {
    final due = await repo.duePending(force: force);
    var done = 0;
    for (final p in due) {
      final parsed = parseManual(p.isbn13);
      if (parsed is! IsbnAccepted) {
        await repo.removePending(p.isbn13);
        continue;
      }
      final isbn = parsed.isbn;
      final book = await repo.findByIsbn(isbn);
      if (book == null) {
        await repo.removePending(p.isbn13);
        continue;
      }
      final last = await orchestrator.lookup(isbn).last;
      for (final r in last.results.whereType<ProviderFound>()) {
        await repo.putCache(isbn, r.providerId, r.rawPayload);
      }
      final m = last.metadata;
      if (m == null) {
        await repo.bumpPending(p.isbn13, last.status.name);
        continue;
      }
      await repo.applyLateMetadata(book, m);
      if (book.coverFile == null && m.coverUrl != null) {
        final rel = await covers.download(book.id, m.coverUrl!);
        if (rel != null) await repo.setCover(book.id, rel);
      }
      await repo.removePending(p.isbn13);
      done++;
    }
    return done;
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
