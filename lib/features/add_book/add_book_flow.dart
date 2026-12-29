import 'dart:async';

import 'package:book_lookup/book_lookup.dart';
import 'package:flutter/foundation.dart';
import 'package:isbn_core/isbn_core.dart';

import '../../domain/found_data.dart' show onlyIsbn;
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
enum LookupFailure {
  /// Nenhuma fonte respondeu.
  network,

  /// As que têm o livro pediram para esperar.
  rateLimited,

  /// TODAS responderam que não têm.
  notFound,

  /// Umas não têm, outras não responderam.
  inconclusive,
}

/// Situação de uma fonte durante a consulta (a folha mostra uma por uma).
enum SourceState { asking, found, nothing, limited, offline }

final class AddBookState {
  final AddPhase phase;
  final Isbn13? isbn;
  final BookMetadata? metadata;
  final bool lookupDone;
  final bool fromCache;
  final LookupFailure? failure;
  final BookRow? existing;
  final int? savedBookId;

  /// Fontes acionadas e o que cada uma respondeu até agora.
  final Map<String, SourceState> sources;

  /// Quando a consulta será refeita sozinha (só em falha passageira).
  final DateTime? retryAt;

  /// Uma nova tentativa automática está em andamento.
  final bool retrying;

  const AddBookState({
    this.phase = AddPhase.idle,
    this.isbn,
    this.metadata,
    this.lookupDone = false,
    this.fromCache = false,
    this.failure,
    this.existing,
    this.savedBookId,
    this.sources = const {},
    this.retryAt,
    this.retrying = false,
  });
}

Map<String, SourceState> _sourcesOf(LookupSnapshot s) => {
      for (final id in s.asked) id: SourceState.asking,
      for (final r in s.results)
        if (r.providerId != AuthorRoles.providerId) r.providerId: switch (r) {
          ProviderFound() => SourceState.found,
          ProviderNotFound() => SourceState.nothing,
          ProviderRateLimited() => SourceState.limited,
          ProviderNetworkError() || ProviderParseError() => SourceState.offline,
        },
    };

/// Orquestra o caso de uso "adicionar livro por ISBN" na ordem aprovada na
/// Consulta 3: duplicata local → cache → rede → pendente offline.
/// NUNCA grava sem confirmação explícita do usuário (`confirm` / `saveWithIsbnOnly`).
class AddBookFlow extends ChangeNotifier {
  final BookRepository repo;
  final LookupOrchestrator orchestrator;
  final Map<String, BookMetadataProvider> providersById;
  final CoverStore covers;
  final String? Function(Isbn13 isbn)? languageHint;

  /// Procura capas de outras edições pelo título (`BookSearch.coversByTitle`).
  final Future<List<List<String>>> Function(String title, {String? author})? titleCovers;

  /// Esperas antes de cada nova tentativa automática (vazio = não tenta).
  final List<Duration> autoRetry;

  AddBookFlow({
    required this.repo,
    required this.orchestrator,
    required this.covers,
    this.languageHint,
    this.titleCovers,
    this.autoRetry = const [Duration(seconds: 8), Duration(seconds: 25)],
  }) : providersById = {for (final p in orchestrator.providers) p.id: p};

  AddBookState _state = const AddBookState();
  AddBookState get state => _state;
  StreamSubscription<LookupSnapshot>? _sub;
  int _generation = 0;
  Timer? _retryTimer;
  int _retries = 0;
  BookMetadata? _seed;

  /// O exemplar que já está na biblioteca, quando se cadastra outro com o mesmo ISBN.
  BookRow? get copyOf => _copyOf;
  BookRow? _copyOf;

  void _emit(AddBookState s) {
    _state = s;
    if (s.isbn != null &&
        (s.phase == AddPhase.result ||
            (s.phase == AddPhase.failed && s.failure == LookupFailure.notFound))) {
      _resolveCover(s.isbn!, s.metadata);
    }
    notifyListeners();
  }

  // ── capa ─────────────────────────────────────────────────────────────────
  // A capa é resolvida AQUI, uma vez, e a prévia mostra exatamente os bytes que
  // serão gravados (antes a prévia carregava uma URL e o salvamento baixava de
  // novo — podia aparecer capa e gravar sem, ou o contrário).

  CoverImageData? _autoCover;
  bool _coverSearching = false;
  String _coverKey = '';
  int _coverJob = 0;
  Future<void>? _coverFuture;
  final _coverMemo = <String, Future<CoverImageData?>>{};

  /// Melhor capa encontrada automaticamente para o ISBN em andamento.
  CoverImageData? get autoCover => _autoCover;
  bool get coverSearching => _coverSearching;

  /// URLs que a busca automática tenta, na ordem (provedores → ISBN).
  List<String> get coverUrls =>
      _state.isbn == null ? const [] : coverCandidates(_state.isbn!, _state.metadata);

  void _resolveCover(Isbn13 isbn, BookMetadata? m) {
    final urls = coverCandidates(isbn, m);
    final key = '${isbn.value}|${urls.join('|')}';
    if (key == _coverKey) return;
    _coverKey = key;
    final job = ++_coverJob;
    _coverSearching = true;
    _coverFuture = () async {
      final c = await covers.fetchFirst(urls, memo: _coverMemo);
      if (job != _coverJob) return;
      // Um provedor que chega depois pode trazer capa melhor; se a nova rodada
      // não achar nada, fica a que já estava.
      if (c != null) _autoCover = c;
      _coverSearching = false;
      notifyListeners();
    }();
  }

  void _clearCover() {
    _coverJob++;
    _autoCover = null;
    _coverSearching = false;
    _coverKey = '';
    _coverFuture = null;
    _coverMemo.clear();
  }

  /// Idioma pré-preenchido: provedor → pista do grupo do ISBN.
  String? suggestedLanguage(BookMetadata? m, Isbn13 isbn) =>
      m?.languageCode ?? languageHint?.call(isbn);

  /// [seed]: dados já conhecidos (ex.: vindos da busca por título). Aparecem
  /// na hora e são substituídos pelo que a consulta por ISBN trouxer; se a
  /// consulta não achar nada, o cadastro segue com eles.
  ///
  /// [copyOf]: a pessoa já viu que tem este ISBN e quer cadastrar mais um exemplar.
  Future<void> start(Isbn13 isbn, {BookMetadata? seed, BookRow? copyOf}) async {
    final gen = ++_generation;
    _retryTimer?.cancel();
    _retries = 0;
    // O que é da obra já se sabe, mesmo que nenhuma fonte responda.
    _seed = seed ??= copyOf == null ? null : _work(isbn, copyOf);
    _copyOf = copyOf;
    await _sub?.cancel();
    _clearCover();
    _emit(AddBookState(phase: AddPhase.checking, isbn: isbn));

    // 1) duplicata local
    final existing = copyOf == null ? await repo.findByIsbn(isbn) : null;
    if (gen != _generation) return;
    if (existing != null) {
      _emit(AddBookState(phase: AddPhase.duplicate, isbn: isbn, existing: existing));
      return;
    }

    // 2) cache (payload bruto por provedor, reparseado com as regras atuais)
    final cachedMerged = await _fromCache(isbn);
    if (gen != _generation) return;
    if (cachedMerged != null && cachedMerged.isEnough) {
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
    final known = cachedMerged?.filledFrom(seed) ?? seed;
    _emit(AddBookState(
      phase: known != null ? AddPhase.result : AddPhase.lookingUp,
      isbn: isbn,
      metadata: known,
      fromCache: cachedMerged != null,
    ));
    _lookup(isbn, gen, known: known, cached: cachedMerged != null);
  }

  Future<BookMetadata?> _fromCache(Isbn13 isbn) async {
    final cached = await repo.freshCache(isbn);
    return mergeMetadata(
      isbn,
      [
        for (final e in cached.entries)
          if ((e.key == AuthorRoles.providerId ? orchestrator.roles?.parse : providersById[e.key]?.parse)?.call(isbn, e.value)
              case final ProviderFound r)
            r,
      ],
      priority: orchestrator.priorityFor(isbn),
    );
  }

  Future<LookupSnapshot> _ask(Isbn13 isbn) async {
    final last = await orchestrator.lookup(isbn).last;
    for (final r in last.results.whereType<ProviderFound>()) {
      await repo.putCache(isbn, r.providerId, r.rawPayload);
    }
    return last;
  }

  /// Consulta sem mexer na folha de cadastro: o que já se sabe, depois as fontes.
  /// Usada pela leitura em série e pela importação.
  Future<({BookMetadata? metadata, LookupFailure? failure})> find(Isbn13 isbn) async {
    final known = await _fromCache(isbn);
    if (known != null && known.isEnough) return (metadata: known, failure: null);
    try {
      final last = await _ask(isbn);
      final m = last.metadata?.filledFrom(known) ?? known;
      return (metadata: m, failure: m == null ? _failureOf(last.status) : null);
    } on Object {
      return (metadata: known, failure: known == null ? LookupFailure.network : null);
    }
  }

  static LookupFailure _failureOf(LookupStatus s) => switch (s) {
        LookupStatus.notFound => LookupFailure.notFound,
        LookupStatus.failedRateLimited => LookupFailure.rateLimited,
        LookupStatus.inconclusive => LookupFailure.inconclusive,
        _ => LookupFailure.network,
      };

  /// Última resposta da consulta em andamento (para quem salva sem esperar).
  Completer<LookupSnapshot>? _ending;

  void _lookup(Isbn13 isbn, int gen, {BookMetadata? known, bool cached = false, bool auto = false}) {
    _sub?.cancel();
    final ending = _ending = Completer<LookupSnapshot>();
    _sub = orchestrator.lookup(isbn).listen((snap) async {
      if (snap.done && !ending.isCompleted) ending.complete(snap);
      if (gen != _generation) return;
      for (final r in snap.results.whereType<ProviderFound>()) {
        await repo.putCache(isbn, r.providerId, r.rawPayload);
      }
      if (gen != _generation) return;
      final sources = _sourcesOf(snap);
      final m = snap.metadata?.filledFrom(known ?? _seed) ?? known;
      if (m != null) {
        _emit(AddBookState(
          phase: AddPhase.result,
          isbn: isbn,
          metadata: m,
          lookupDone: snap.done,
          fromCache: snap.metadata == null && cached,
          sources: sources,
        ));
      } else if (snap.done) {
        // 4) falha → o usuário decide (tentar de novo, procurar pelo título,
        // salvar só com ISBN, digitar); enquanto isso o app tenta sozinho.
        final failure = _failureOf(snap.status);
        final wait = failure == LookupFailure.notFound || _retries >= autoRetry.length ? null : autoRetry[_retries];
        if (wait != null) {
          _retries++;
          _retryTimer = Timer(wait, () {
            if (gen != _generation || _state.phase != AddPhase.failed) return;
            _emit(AddBookState(
                phase: AddPhase.failed, isbn: isbn, failure: failure, sources: _state.sources, retrying: true));
            _lookup(isbn, gen, auto: true);
          });
        }
        _emit(AddBookState(
          phase: AddPhase.failed,
          isbn: isbn,
          lookupDone: true,
          failure: failure,
          sources: sources,
          retryAt: wait == null ? null : DateTime.now().add(wait),
        ));
      } else if (_state.phase == AddPhase.lookingUp || auto) {
        _emit(AddBookState(
          phase: _state.phase,
          isbn: isbn,
          failure: _state.failure,
          sources: sources,
          retrying: auto,
        ));
      }
    });
  }

  /// Confirma o que o usuário vê (já editado ou não) e grava.
  ///
  /// Capa: [cover] (escolhida pelo usuário) > capa automática já resolvida.
  /// [noCover] = o usuário tirou a capa de propósito. Se a busca ainda não
  /// achou nada, ela continua em segundo plano e a capa entra assim que vier.
  Future<int> confirm(BookDraft draft, {CoverImageData? cover, bool noCover = false}) async {
    _retryTimer?.cancel();
    final id = await repo.insert(draft);
    if (_copyOf case final b? when b.isbn13 == draft.isbn13) await repo.copyClasses(b.id, id);
    if (draft.isbn13 != null) await repo.removePending(draft.isbn13!);
    if (_state.phase == AddPhase.result && !_state.lookupDone && _sub != null) {
      // Salvou sem esperar todas as fontes: a consulta segue solta e completa o
      // que ficou em branco (o que o usuário escreveu não é tocado).
      final ending = _ending!.future;
      _sub = null;
      lateData = () async {
        final m = (await ending).metadata;
        final row = m == null ? null : await repo.byId(id);
        if (row != null) await repo.applyLateMetadata(row, m!);
      }();
    }
    if (noCover) {
      await repo.markCoverEdited(id);
    } else if (cover != null) {
      await repo.setCover(id, await covers.save(id, cover));
      if (cover.source == null) await repo.markCoverEdited(id);
    } else if (_autoCover != null) {
      await repo.setCover(id, await covers.save(id, _autoCover!));
    } else if (_state.isbn != null) {
      final isbn = _state.isbn!;
      final pending = _coverFuture;
      final job = _coverJob;
      final m = _state.metadata;
      lateCover = () async {
        // Espera a rodada em andamento. Só aproveita o resultado dela se ainda
        // for deste livro (a folha fecha e o usuário pode já estar no próximo
        // ISBN); senão, consulta de novo — provedores que não tinham
        // respondido na hora de salvar podem trazer a capa.
        await pending;
        CoverImageData? c = _coverJob == job ? _autoCover : null;
        if (c == null) {
          BookMetadata? fresh;
          try {
            fresh = (await orchestrator.lookup(isbn).last).metadata;
          } on Object {/* sem rede */}
          c = await covers.fetchFirst(coverCandidates(isbn, fresh ?? m));
        }
        if (c case final c?) await repo.fillCover(id, () => covers.save(id, c));
      }();
    }
    _emit(AddBookState(
        phase: AddPhase.saved, isbn: _state.isbn, savedBookId: id, lookupDone: true));
    return id;
  }

  /// Busca de capa que ficou correndo depois de salvar (exposta para testes).
  @visibleForTesting
  Future<void>? lateCover;

  /// Dados que ainda vinham quando o livro foi salvo (exposto para testes).
  @visibleForTesting
  Future<void>? lateData;

  /// Offline/sem dados: grava SÓ o ISBN como `pending` (só por ação explícita).
  Future<int> saveWithIsbnOnly(Isbn13 isbn) async {
    _retryTimer?.cancel();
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
    if (isbn != null) await start(isbn, seed: _seed, copyOf: _copyOf);
  }

  /// O que dois exemplares do mesmo livro têm em comum. Editora, tradução e capa são de cada um.
  static BookMetadata? _work(Isbn13 isbn, BookRow b) => onlyIsbn(b)
      ? null
      : BookMetadata(
          isbn13: isbn,
          title: b.title,
          subtitle: b.subtitle,
          authors: BookRepository.decodeList(b.authors),
          languageCode: b.languageCode,
          originalLanguage: b.originalLanguage,
          description: b.description,
          seriesName: b.seriesName,
          seriesIndex: b.seriesIndex,
        );

  /// Do aviso de que o ISBN já está na biblioteca para o cadastro de outro exemplar.
  Future<void> addAnother() async {
    final isbn = _state.isbn, existing = _state.existing;
    if (isbn != null && existing != null) await start(isbn, seed: _seed, copyOf: existing);
  }

  /// O código foi lido, mas as fontes não o conhecem (ou não respondem): usa os
  /// dados do livro que o usuário achou pelo título, com o ISBN do exemplar.
  void useMetadata(BookMetadata m) {
    final isbn = _state.isbn;
    if (isbn == null) return;
    _retryTimer?.cancel();
    _generation++;
    _sub?.cancel();
    _emit(AddBookState(
        phase: AddPhase.result, isbn: isbn, metadata: m.withIsbn(isbn), lookupDone: true, sources: _state.sources));
  }

  Future<void> reset() async {
    _generation++;
    _retryTimer?.cancel();
    _seed = null;
    _copyOf = null;
    await _sub?.cancel();
    _clearCover();
    _emit(const AddBookState());
  }

  bool _disposed = false;
  Future<int>? _completingNow;

  /// Pendentes já consultados nesta rodada, de quantos; nulo = parado.
  final completing = ValueNotifier<(int, int)?>(null);

  /// Preenchimento tardio dos livros que entraram sem dados ou sem capa. Devolve
  /// quantos foram completados. Uma rodada de cada vez: a abertura do app e a
  /// volta da internet chegam quase juntas.
  Future<int> completePending({bool force = false}) {
    final running = _completingNow;
    if (running != null) return force ? running.then((_) => completePending(force: true)) : running;
    return _completingNow = _completeAll(force).whenComplete(() {
      _completingNow = null;
      if (!_disposed) completing.value = null;
    });
  }

  Future<int> _completeAll(bool force) async {
    final due = await repo.duePending(force: force);
    var done = 0, seen = 0, offline = 0;
    Future<void> worker() async {
      // Três seguidos sem nenhuma resposta: não há internet, fica para depois.
      while (due.isNotEmpty && offline < 3 && !_disposed) {
        final p = due.removeAt(0);
        final status = await _completeOne(p.isbn13);
        if (_disposed) return;
        offline = status == LookupStatus.failedNetwork ? offline + 1 : 0;
        if (status == LookupStatus.complete) done++;
        completing.value = (++seen, seen + due.length);
      }
    }

    if (due.isNotEmpty) completing.value = (0, due.length);
    await Future.wait([worker(), worker()]);
    return done;
  }

  /// Pergunta agora por um livro que entrou só com o ISBN; `true` = completado.
  Future<bool> completeNow(Isbn13 isbn) async => await _completeOne(isbn.value) == LookupStatus.complete;

  /// `complete` = respondido e tirado da fila; `null` = não havia o que fazer.
  Future<LookupStatus?> _completeOne(String isbn13) async {
    final parsed = parseManual(isbn13);
    final all = parsed is IsbnAccepted ? await repo.allByIsbn(parsed.isbn) : const <BookRow>[];
    if (parsed is! IsbnAccepted || all.isEmpty) {
      await repo.removePending(isbn13);
      return null;
    }
    final isbn = parsed.isbn;
    final last = await _ask(isbn);
    // Um código errado na ficha não traz os dados de outro livro para ela.
    final books = [for (final b in all) if (!_isOther(b, last.metadata)) b];
    if (books.isEmpty) {
      await repo.removePending(isbn13);
      return null;
    }
    final m = last.metadata;
    // Mais de um exemplar com este código: cada um recebe só o que lhe falta.
    for (final book in books) {
      if (m != null) await repo.applyLateMetadata(book, m);
      if (book.coverFile == null && !BookRepository.coverEditedByUser(book)) {
        final c = await covers.fetchFirst(_coversOf(book, isbn, m));
        if (c != null) await repo.fillCover(book.id, () => covers.save(book.id, c));
      }
    }
    if (m == null) {
      await repo.bumpPending(isbn13, last.status.name);
      return last.status;
    }
    await repo.removePending(isbn13);
    return LookupStatus.complete;
  }

  /// O que as fontes têm neste código é outro livro? Só com título e autor diferentes, e
  /// numa edição brasileira: numa de fora, a ficha pode estar num idioma, e a fonte, noutro.
  static bool _isOther(BookRow b, BookMetadata? m) {
    final mine = BookRepository.decodeList(b.authors);
    if (!RegExp('^978(85|65)').hasMatch(b.isbn13 ?? '') || onlyIsbn(b) || m?.title == null || m!.authors.isEmpty || mine.isEmpty) return false;
    return !titlesAgree(b.title, m.title!) && !m.authors.any((a) => sameAuthor(mine, a));
  }

  /// Onde procurar a capa de um livro da biblioteca. O que a pessoa escreveu na ficha
  /// também diz que o exemplar é de um clube, quando nenhuma fonte sabe disso.
  List<String> _coversOf(BookRow b, Isbn13 isbn, BookMetadata? m) {
    final club = clubCovers(isbn: isbn, title: b.title, authors: BookRepository.decodeList(b.authors), publisher: b.publisher, year: b.publishedYear);
    return dedupUrls([...club.sure, if (m != null) ...coverCandidates(isbn, m), ...club.likely]);
  }

  /// Todas as URLs de capa conhecidas para uma edição: cache de consultas →
  /// (se não houver capa no cache) nova consulta aos provedores → derivadas do ISBN.
  Future<List<String>> editionCoverUrls(Isbn13 isbn) async {
    if (_state.isbn == isbn && _state.metadata != null) return coverCandidates(isbn, _state.metadata);
    var m = await _fromCache(isbn);
    if (m == null || m.allCoverUrls.isEmpty) {
      try {
        m = (await _ask(isbn)).metadata ?? m;
      } on Object {/* sem rede: fica com o que há */}
    }
    return coverCandidates(isbn, m);
  }

  /// Capas de outras edições (busca por título e autor).
  Future<List<List<String>>> otherEditionCovers(String title, String? author) async =>
      await titleCovers?.call(title, author: author) ?? const [];

  /// A fonte do Google, que muda de comportamento com a chave da pessoa.
  GoogleBooksProvider? get google => switch (providersById[GoogleBooksProvider.providerId]) {
        final GoogleBooksProvider g => g,
        _ => null,
      };

  /// Procura capa para os livros com ISBN que estão sem capa (e cuja capa o
  /// usuário não tirou de propósito). Usa o cache de consultas quando há;
  /// senão consulta os provedores. Devolve quantas capas foram encontradas.
  Future<int> findMissingCovers({void Function(int done, int total)? onProgress}) async {
    final books = (await repo.allBooks())
        .where((b) => b.isbn13 != null && b.coverFile == null && !BookRepository.coverEditedByUser(b))
        .toList();
    var found = 0;
    for (var i = 0; i < books.length; i++) {
      onProgress?.call(i, books.length);
      final b = books[i];
      final parsed = parseManual(b.isbn13!);
      if (parsed is! IsbnAccepted) continue;
      final c = await covers.fetchFirst(await editionCoverUrls(parsed.isbn));
      if (c == null) continue;
      if (await repo.fillCover(b.id, () => covers.save(b.id, c))) found++;
    }
    onProgress?.call(books.length, books.length);
    return found;
  }

  @override
  void dispose() {
    _disposed = true;
    completing.dispose();
    _generation++;
    _retryTimer?.cancel();
    _coverJob++; // descarta a busca de capa em andamento
    _sub?.cancel();
    super.dispose();
  }
}
