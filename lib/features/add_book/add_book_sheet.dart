import 'dart:async';

import 'package:book_lookup/book_lookup.dart';
import 'package:flutter/material.dart';
import 'package:isbn_core/isbn_core.dart';
import 'package:provider/provider.dart';

import '../../core/country_field.dart';
import '../../core/language_field.dart';
import '../../core/languages.dart';
import '../../core/prefs.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/book_repository.dart';
import '../../data/cover_store.dart';
import '../../data/library_store.dart';
import '../../domain/copies.dart';
import '../../domain/found_data.dart';
import '../../domain/possession.dart';
import '../../domain/snapshot.dart';
import '../books/possession_chips.dart';
import '../books/cover_picker.dart';
import '../diagnostics/diagnostic_log.dart';
import '../settings/data_sources_page.dart';
import 'add_book_flow.dart';
import 'add_done.dart';
import 'add_outcome.dart';
import 'book_search_page.dart';
import 'entry_fields.dart';
import 'messages.dart';

export 'add_outcome.dart';
export 'entry_fields.dart' show AddAs;

/// Folha de cadastro por ISBN: mostra o que as fontes acharam e grava só depois
/// de o usuário confirmar. `null` = desistiu (ou, com [onAnother], salvou e quer
/// ler outro código: o id vem por ali). [passing]: o cadastro é um passo de outra
/// tarefa; mostra que salvou e volta sozinho para ela. [copyOf]: outro exemplar deste.
Future<AddOutcome?> showAddBookSheet(
  BuildContext context,
  Isbn13 isbn, {
  BookMetadata? seed,
  AddAs addAs = AddAs.none,
  ValueChanged<int>? onAnother,
  bool passing = false,
  BookRow? copyOf,
}) async {
  final flow = context.read<AddBookFlow>();
  unawaited(flow.start(isbn, seed: seed, copyOf: copyOf));
  AddOutcome? saved; // vale também para quem fecha a folha arrastando
  final r = await showSheet<AddOutcome>(
    context: context,
    builder: (_) => ChangeNotifierProvider<AddBookFlow>.value(
      value: flow,
      child: _AddBookSheet(
        addAs: addAs,
        onAnother: onAnother == null
            ? null
            : (id) {
                saved = null;
                onAnother(id);
              },
        passing: passing,
        onSaved: (o) => saved = o,
      ),
    ),
  );
  await flow.reset();
  return r ?? saved;
}

class _AddBookSheet extends StatefulWidget {
  final AddAs addAs;
  final ValueChanged<int>? onAnother;
  final bool passing;
  final ValueChanged<AddOutcome> onSaved;
  const _AddBookSheet({required this.addAs, required this.onAnother, required this.passing, required this.onSaved});
  @override
  State<_AddBookSheet> createState() => _AddBookSheetState();
}

class _AddBookSheetState extends State<_AddBookSheet> {
  /// O usuário preferiu digitar os dados em vez de esperar as fontes.
  bool _manual = false;

  /// Gravado: o id, o que ficou feito e o que não deu certo.
  ({int id, List<String> facts, String? trouble})? _done;

  /// Grava o livro e o que foi escolhido com ele. Fica aqui, e não no formulário,
  /// porque ele sai da tela no instante em que o livro é gravado.
  Future<bool> _save(BookDraft draft, EntryChoice entry, {CoverImageData? cover, required bool noCover, required bool another}) async {
    final flow = context.read<AddBookFlow>();
    final store = context.read<LibraryStore>();
    final nav = Navigator.of(context);
    final int id;
    try {
      id = await flow.confirm(draft, cover: cover, noCover: noCover);
    } on Object catch (e) {
      DiagnosticLog.instance.add('save_failed', {'isbn': '${draft.isbn13}', 'error': '${e.runtimeType}'});
      return false;
    }
    widget.onSaved(AddOutcome(id, next: widget.passing ? AfterAdd.open : AfterAdd.stay));
    String? trouble;
    try {
      await entry.apply(store, id);
    } on Object catch (e) {
      DiagnosticLog.instance.add('entry_failed', {'error': '${e.runtimeType}'});
      trouble = 'O livro foi salvo, mas a situação ou o lugar não. Confira na ficha.';
    }
    await store.reload();
    DiagnosticLog.instance.add('saved', {
      'isbn': '${draft.isbn13}',
      'mode': draft.status.name,
      'edited': draft.userEditedFields.toList(),
    });
    if (!mounted) return true;
    if (another) {
      widget.onAnother?.call(id);
      nav.pop();
    } else {
      setState(() => _done = (id: id, facts: entry.facts(store.snap, id, Fmt.of(store)), trouble: trouble));
    }
    return true;
  }

  Future<void> _saveIsbnOnly(Isbn13 isbn) async {
    final flow = context.read<AddBookFlow>();
    final store = context.read<LibraryStore>();
    final id = await flow.saveWithIsbnOnly(isbn);
    widget.onSaved(AddOutcome(id, next: widget.passing ? AfterAdd.open : AfterAdd.stay));
    await store.reload();
    DiagnosticLog.instance.add('saved', {'isbn': isbn.value, 'mode': 'pending'});
    if (!mounted) return;
    setState(() => _done = (id: id, facts: const ['Título, autor e capa entram sozinhos quando uma fonte responder.'], trouble: null));
  }

  Future<void> _searchByTitle(Isbn13 isbn) async {
    final flow = context.read<AddBookFlow>();
    final r = await Navigator.of(context)
        .push<BookSearchResult>(MaterialPageRoute(builder: (_) => BookSearchPage(forIsbn: isbn)));
    final m = r?.toMetadata(forIsbn: isbn);
    if (m != null) flow.useMetadata(m);
  }

  @override
  Widget build(BuildContext context) {
    final flow = context.watch<AddBookFlow>();
    final s = flow.state;
    final isbn = s.isbn;
    Widget form({required bool manual}) => _DraftForm(
          key: ValueKey('form-$isbn'),
          isbn: isbn!,
          metadata: s.metadata,
          enriching: !s.lookupDone,
          fromCache: s.fromCache,
          manual: manual,
          sources: s.sources,
          addAs: widget.addAs,
          passing: widget.passing,
          canContinue: widget.onAnother != null,
          onSave: _save,
        );
    Widget rolling(Widget child) => Flexible(child: SingleChildScrollView(child: child));
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 14,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 16,
      ),
      child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: context.pal.muted.withValues(alpha: .5),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            if (_done case final d?)
              rolling(AddDone(
                bookId: d.id,
                facts: d.facts,
                trouble: d.trouble,
                passing: widget.passing,
                another: widget.onAnother != null ? 'Ler outro código' : 'Adicionar outro livro',
                onOpen: () => Navigator.pop(context, AddOutcome(d.id)),
                onClose: () => Navigator.pop(context, AddOutcome(d.id, next: widget.passing ? AfterAdd.open : AfterAdd.stay)),
                onAnother: () {
                  final again = widget.onAnother;
                  if (again == null) return Navigator.pop(context, AddOutcome(d.id, next: AfterAdd.another));
                  again(d.id);
                  Navigator.pop(context);
                },
              ))
            else if (_manual && s.phase == AddPhase.failed)
              Flexible(child: form(manual: true))
            else
              switch (s.phase) {
                AddPhase.idle || AddPhase.checking => rolling(const _Busy('Verificando…')),
                AddPhase.lookingUp => rolling(_LookingUp(isbn: isbn!, sources: s.sources)),
                AddPhase.duplicate => rolling(_Duplicate(existing: s.existing!, isbn: isbn!, canContinue: widget.onAnother != null)),
                AddPhase.result => Flexible(child: form(manual: false)),
                AddPhase.failed => rolling(_Failed(
                    state: s,
                    onManual: () => setState(() => _manual = true),
                    onSearch: () => _searchByTitle(isbn!),
                    onIsbnOnly: () => _saveIsbnOnly(isbn!),
                  )),
                AddPhase.saved => rolling(const _Busy('Guardando…')),
              },
          ],
        ),
    );
  }
}

class _Busy extends StatelessWidget {
  final String text;
  const _Busy(this.text);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 36),
        child: Column(children: [
          const CircularProgressIndicator(),
          const SizedBox(height: 14),
          Text(text),
        ]),
      );
}

/// O que cada fonte respondeu: dá para ver onde o app está procurando, e qual
/// delas falhou quando algo não vem.
class SourceStatusRow extends StatelessWidget {
  final Map<String, SourceState> sources;
  final WrapAlignment alignment;
  const SourceStatusRow(this.sources, {super.key, this.alignment = WrapAlignment.start});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    if (sources.isEmpty) return const SizedBox.shrink();
    Widget chip(String id, SourceState st) {
      final (icon, c, said) = switch (st) {
        SourceState.asking => (null, p.muted, 'consultando'),
        SourceState.found => (Icons.check_circle, p.ok, 'encontrou'),
        SourceState.nothing => (Icons.remove_circle_outline, p.muted, 'não tem'),
        SourceState.limited => (Icons.hourglass_bottom, p.warn, 'limite de consultas'),
        SourceState.offline => (Icons.cloud_off, p.danger, 'não respondeu'),
      };
      return Semantics(
        label: '${sourceLabel(id)}: $said',
        excludeSemantics: true,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon == null)
            SizedBox(width: 11, height: 11, child: CircularProgressIndicator(strokeWidth: 1.6, color: c))
          else
            Icon(icon, size: 14, color: c),
          const SizedBox(width: 5),
          Text(sourceShortLabel(id), style: TextStyle(fontSize: 12, color: p.muted)),
        ]),
      );
    }

    return Wrap(
      alignment: alignment,
      spacing: 14,
      runSpacing: 6,
      children: [for (final e in sources.entries) chip(e.key, e.value)],
    );
  }
}

class _LookingUp extends StatelessWidget {
  final Isbn13 isbn;
  final Map<String, SourceState> sources;
  const _LookingUp({required this.isbn, required this.sources});
  @override
  Widget build(BuildContext context) => Column(children: [
        const SizedBox(height: 22),
        const CircularProgressIndicator(),
        const SizedBox(height: 16),
        Text('Código lido. Buscando o livro…', style: TextStyle(color: context.pal.text, fontWeight: FontWeight.w600)),
        Text('ISBN $isbn', style: TextStyle(color: context.pal.muted)),
        const SizedBox(height: 16),
        SourceStatusRow(sources, alignment: WrapAlignment.center),
        const SizedBox(height: 14),
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
      ]);
}

/// O livro lido já é da biblioteca: em vez de um beco, o que dá para fazer com
/// ele agora (é o jeito mais rápido de achar um livro que está na mão). Se dele
/// só se conhece o ISBN, pergunta de novo às fontes na mesma hora.
class _Duplicate extends StatefulWidget {
  final BookRow existing;
  final Isbn13 isbn;
  final bool canContinue;
  const _Duplicate({required this.existing, required this.isbn, required this.canContinue});
  @override
  State<_Duplicate> createState() => _DuplicateState();
}

class _DuplicateState extends State<_Duplicate> {
  late bool _asking = onlyIsbn(widget.existing);

  @override
  void initState() {
    super.initState();
    if (_asking) unawaited(_ask());
  }

  Future<void> _ask() async {
    await context.read<AddBookFlow>().completeNow(widget.isbn);
    if (mounted) setState(() => _asking = false);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final b = s.book(widget.existing.id) ?? widget.existing;
    final p = context.pal;
    final st = s.statusOf(b);
    final code = s.locationCode(b.id);
    void go(AfterAdd next) => Navigator.pop(context, AddOutcome(b.id, added: false, next: next));
    final active = st == BookStatus.reading || st == BookStatus.paused;
    Widget action(IconData icon, String text, AfterAdd next) => ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
          leading: Icon(icon, color: p.accent),
          title: Text(text),
          onTap: () => go(next),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AlreadyHere(b, asking: _asking, same: s.books.where((x) => x.isbn13 == widget.isbn.value).length),
      const SizedBox(height: 10),
      PossessionChips(b),
      const SizedBox(height: 4),
      if (active) action(Icons.menu_book, 'Atualizar o progresso (${s.percentOf(b) != null ? '${s.percentOf(b)}%' : 'página ${s.currentPage(b)}'})', AfterAdd.updatePage),
      if (st != BookStatus.reading) action(Icons.play_arrow_outlined, st == BookStatus.done ? 'Ler de novo' : st == BookStatus.paused || st == BookStatus.gaveUp ? 'Voltar a ler' : 'Começar a ler', AfterAdd.start),
      action(Icons.place_outlined, code == null ? 'Definir o lugar na estante' : 'Mudar de lugar', AfterAdd.changePlace),
      const SizedBox(height: 8),
      FilledButton(onPressed: () => go(AfterAdd.open), child: const Text('Abrir a ficha')),
      const SizedBox(height: 8),
      // Outra capa, outra tradução: às vezes a editora repete o código numa edição nova.
      OutlinedButton.icon(
        onPressed: () => context.read<AddBookFlow>().addAnother(),
        icon: const Icon(Icons.library_add_outlined),
        label: const Text('Cadastrar outro exemplar'),
      ),
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(widget.canContinue ? 'Ler outro código' : 'Fechar'),
      ),
    ]);
  }
}

/// O livro que já está na biblioteca, com a capa e o que diz qual edição é.
class AlreadyHere extends StatelessWidget {
  final BookRow book;

  /// As fontes ainda estão dizendo que livro é este.
  final bool asking;

  /// Quantos exemplares há com este ISBN.
  final int same;
  const AlreadyHere(this.book, {super.key, this.asking = false, this.same = 1});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final p = context.pal, b = book;
    final code = s.locationCode(b.id), loan = s.openLoan(b.id);
    final authors = s.authorsOf(b).join(', '), edition = copyDetails(s, b, BookRepository.decodeList(b.translators));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(
          same > 1
              ? 'Você já tem $same exemplares deste livro'
              : s.onlyWished(b)
                  ? 'Este livro já está em “Quero ler”'
                  : atHand(b)
                      ? 'Você já tem este livro'
                      : 'Este livro já está na biblioteca',
          style: TextStyle(color: p.muted)),
      const SizedBox(height: 8),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        CoverImage(b, width: 72, radius: 8),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(b.title,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: context.display(TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: p.text, height: 1.2))),
            if (onlyIsbn(b))
              Semantics(
                liveRegion: true,
                child: Text(
                  asking ? 'Buscando título, autor e capa…' : 'Título, autor e capa entram sozinhos quando uma fonte responder.',
                  style: TextStyle(color: p.muted, height: 1.3),
                ),
              )
            else if (authors.isNotEmpty)
              Text(authors, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.muted)),
            if (edition.isNotEmpty) Text(toSentence(edition), style: TextStyle(color: p.muted, fontSize: 13, height: 1.35)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
              StatusChip(s.statusOf(b)),
              if (code != null) Text(code, style: TextStyle(color: p.text, fontWeight: FontWeight.w700)),
              if (loan != null) Text('Emprestado para ${loan.person}', style: TextStyle(color: p.muted, fontSize: 13)),
            ]),
          ]),
        ),
      ]),
    ]);
  }
}

class _Failed extends StatelessWidget {
  final AddBookState state;
  final VoidCallback onManual;
  final VoidCallback onSearch;
  final VoidCallback onIsbnOnly;
  const _Failed({required this.state, required this.onManual, required this.onSearch, required this.onIsbnOnly});
  @override
  Widget build(BuildContext context) {
    final flow = context.read<AddBookFlow>();
    final p = context.pal;
    final f = state.failure ?? LookupFailure.network;
    final known = f == LookupFailure.notFound;
    final icon = switch (f) {
      LookupFailure.network => Icons.wifi_off,
      LookupFailure.rateLimited => Icons.hourglass_bottom,
      LookupFailure.notFound => Icons.search_off,
      LookupFailure.inconclusive => Icons.cloud_off,
    };
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: p.accent, size: 28),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(failureTitle(f),
                style: context.display(TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: p.text, height: 1.2))),
            Text('ISBN ${state.isbn}', style: TextStyle(color: p.muted, fontSize: 13)),
            const SizedBox(height: 6),
            Text(failureBody(f), style: TextStyle(color: p.text, height: 1.35)),
          ]),
        ),
      ]),
      const SizedBox(height: 12),
      SourceStatusRow(state.sources),
      GoogleKeyHint(margin: const EdgeInsets.only(top: 12), onSaved: flow.retry),
      if (state.retrying || state.retryAt != null) ...[
        const SizedBox(height: 12),
        _RetryCountdown(at: state.retryAt, retrying: state.retrying),
      ],
      const SizedBox(height: 16),
      if (!known) ...[
        FilledButton.icon(
          onPressed: state.retrying ? null : flow.retry,
          icon: const Icon(Icons.refresh),
          label: const Text('Tentar agora'),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: onIsbnOnly,
          icon: const Icon(Icons.bookmark_add_outlined),
          label: const Text('Salvar com ISBN e completar depois'),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(onPressed: onSearch, icon: const Icon(Icons.search), label: const Text('Procurar pelo título')),
      ] else ...[
        FilledButton.icon(onPressed: onSearch, icon: const Icon(Icons.search), label: const Text('Procurar pelo título')),
        const SizedBox(height: 8),
      ],
      if (known)
        OutlinedButton.icon(onPressed: onManual, icon: const Icon(Icons.edit_outlined), label: const Text('Preencher à mão'))
      else
        TextButton(onPressed: onManual, child: const Text('Preencher à mão')),
    ]);
  }
}

class _RetryCountdown extends StatefulWidget {
  final DateTime? at;
  final bool retrying;
  const _RetryCountdown({required this.at, required this.retrying});
  @override
  State<_RetryCountdown> createState() => _RetryCountdownState();
}

class _RetryCountdownState extends State<_RetryCountdown> {
  late final Timer _t = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));

  @override
  void initState() {
    super.initState();
    _t; // inicia
  }

  @override
  void dispose() {
    _t.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final left = widget.at == null ? 0 : widget.at!.difference(DateTime.now()).inSeconds + 1;
    final waiting = !widget.retrying && left > 0;
    return Row(children: [
      SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: p.muted)),
      const SizedBox(width: 10),
      Expanded(
        child: Text(waiting ? 'Nova tentativa automática em $left s' : 'Tentando de novo…', style: TextStyle(color: p.muted)),
      ),
    ]);
  }
}

typedef SaveBook = Future<bool> Function(BookDraft draft, EntryChoice entry, {CoverImageData? cover, required bool noCover, required bool another});

/// Confirmação do cadastro. Campos que o usuário mexeu NÃO são sobrescritos por
/// metadados que chegam depois (enriquecimento).
class _DraftForm extends StatefulWidget {
  final Isbn13 isbn;
  final BookMetadata? metadata;
  final bool enriching;
  final bool fromCache;
  final bool manual;
  final Map<String, SourceState> sources;
  final AddAs addAs;
  final bool passing, canContinue;
  final SaveBook onSave;
  const _DraftForm({
    super.key,
    required this.isbn,
    required this.metadata,
    required this.enriching,
    required this.fromCache,
    required this.manual,
    required this.sources,
    required this.addAs,
    required this.passing,
    required this.canContinue,
    required this.onSave,
  });

  @override
  State<_DraftForm> createState() => _DraftFormState();
}

class _DraftFormState extends State<_DraftForm> {
  final _title = TextEditingController();
  final _subtitle = TextEditingController();
  final _authors = TextEditingController();
  final _publisher = TextEditingController();
  final _year = TextEditingController();
  final _pages = TextEditingController();
  final _translators = TextEditingController();
  String? _lang;
  bool _langTouched = false;
  final _touched = <String>{};

  /// O que as fontes puseram em cada campo, para saber se alguém mexeu nele.
  final _filled = <String, String>{};
  late BookMetadata? _fetched = widget.metadata;
  String? _titleError;
  bool _saving = false;
  late bool _editing = widget.manual;
  late final _entry = EntryChoice(widget.addAs);
  late final _origin = switch (context.read<AddBookFlow>().copyOf) {
    final b? when b.originCountry != null || b.originalYear != null => OriginChoice(b.originCountry, b.originalYear),
    _ => switch (clubEditionByIsbn(widget.isbn)) { final e? => OriginChoice(e.country, e.written), _ => OriginChoice() },
  };
  bool _failed = false;

  // Capa escolhida pelo usuário nesta folha (vence a automática); ou tirada.
  CoverImageData? _pickedCover;
  bool _coverRemoved = false;

  Future<void> _pickCover(CoverImageData? shown) async {
    final flow = context.read<AddBookFlow>();
    final title = _title.text.trim();
    final author = _authors.text.split(RegExp(r'[,;]')).first.trim();
    final pick = await showCoverPicker(
      context,
      title: title.isEmpty ? 'ISBN ${widget.isbn}' : title,
      edition: () async => flow.coverUrls.isEmpty ? coverCandidates(widget.isbn, _fetched) : flow.coverUrls,
      others: title.isEmpty ? null : () => flow.otherEditionCovers(title, author.isEmpty ? null : author),
      hasCover: shown != null,
    );
    if (pick == null || !mounted) return;
    setState(() {
      _pickedCover = pick.cover;
      _coverRemoved = pick.remove;
    });
  }

  Map<String, TextEditingController> get _byField => {
        'title': _title,
        'subtitle': _subtitle,
        'authors': _authors,
        'publisher': _publisher,
        'publishedYear': _year,
        'pageCount': _pages,
        'translators': _translators,
      };

  @override
  void initState() {
    super.initState();
    _fill(widget.metadata);
    final flow = context.read<AddBookFlow>();
    _lang = flow.suggestedLanguage(widget.metadata, widget.isbn);
  }

  Map<String, String> _values(BookMetadata? m) => {
        'title': m?.title ?? '',
        'subtitle': m?.subtitle ?? '',
        'authors': m?.authors.join(', ') ?? '',
        'publisher': m?.publisher ?? '',
        'publishedYear': m?.publishedYear?.toString() ?? '',
        'pageCount': m?.pageCount?.toString() ?? '',
        'translators': m?.translators.join(', ') ?? '',
      };

  void _fill(BookMetadata? m) {
    final v = _values(m);
    for (final e in _byField.entries) {
      if (_touched.contains(e.key)) continue;
      // Cada fonte que responde pode corrigir a anterior; o que se digitou fica.
      if (v[e.key]!.isEmpty || e.value.text != (_filled[e.key] ?? '')) continue;
      e.value.text = _filled[e.key] = v[e.key]!;
    }
  }

  @override
  void didUpdateWidget(covariant _DraftForm old) {
    super.didUpdateWidget(old);
    if (widget.metadata != old.metadata && widget.metadata != null) {
      _fetched = widget.metadata;
      _fill(widget.metadata);
      if (!_langTouched) {
        final hint = context
            .read<AddBookFlow>()
            .suggestedLanguage(widget.metadata, widget.isbn);
        setState(() => _lang = hint);
      }
    }
  }

  @override
  void dispose() {
    for (final c in _byField.values) {
      c.dispose();
    }
    super.dispose();
  }

  static List<String> _names(TextEditingController c) => c.text.split(RegExp(r'[,;]')).map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
  List<String> get _authorList => _names(_authors);

  Future<void> _confirm({bool another = false}) async {
    final title = _title.text.trim();
    if (title.isEmpty) {
      setState(() {
        _titleError = 'Informe o título';
        _editing = true;
      });
      return;
    }
    setState(() {
      _saving = true;
      _failed = false;
    });
    final m = _fetched;
    final fetched = _values(m);
    final edited = <String>{
      for (final e in _byField.entries)
        if (e.value.text.trim() != fetched[e.key]) e.key,
      if (_langTouched && _lang != m?.languageCode) 'languageCode',
      if (_origin.country != null) 'originCountry',
      if (_origin.year != null) 'originalYear',
    };
    String? nz(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
    final pages = int.tryParse(_pages.text.trim());
    final draft = BookDraft(
      isbn13: widget.isbn.value,
      title: title,
      subtitle: nz(_subtitle),
      authors: _authorList,
      publisher: nz(_publisher),
      publishedYear: int.tryParse(_year.text.trim()),
      pageCount: pages != null && pages > 0 ? pages : null,
      languageCode: _lang,
      description: m?.description,
      status: widget.manual || m == null
          ? MetadataStatus.manual
          : (m.isComplete ? MetadataStatus.complete : MetadataStatus.partial),
      userEditedFields: edited,
      originalLanguage: m?.originalLanguage,
      translators: _names(_translators),
      format: m?.format,
      seriesName: m?.seriesName,
      seriesIndex: m?.seriesIndex,
      edition: m?.edition,
      originCountry: _origin.country,
      originalYear: _origin.year,
    );
    final ok = await widget.onSave(draft, _entry, cover: _pickedCover, noCover: _coverRemoved, another: another);
    if (!ok && mounted) {
      setState(() {
        _saving = false;
        _failed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = _fetched;
    final p = context.pal;
    final flow = context.watch<AddBookFlow>();
    final shown = _coverRemoved ? null : (_pickedCover ?? flow.autoCover);
    final searching = !_coverRemoved && _pickedCover == null && flow.coverSearching;
    final manual = widget.manual || m == null;
    // Só pergunta o que faltou, e só depois que as fontes terminaram.
    final ask = {
      if (!manual && !widget.enriching) ...{
        if (!m.hasTitle || _titleError != null) 'title',
        if (m.authors.isEmpty) 'authors',
        if (m.pageCount == null) 'pageCount',
      },
      ..._touched,
    };
    final askLang = !manual && !widget.enriching && (m.languageCode == null || _langTouched);

    final facts = <String>[
      [
        if (_pages.text.trim().isNotEmpty) '${_pages.text.trim()} páginas',
        if (_publisher.text.trim().isNotEmpty) _publisher.text.trim(),
        if (_year.text.trim().isNotEmpty) _year.text.trim(),
      ].join(', '),
      if (_lang != null)
        m?.originalLanguage != null && m!.originalLanguage != _lang
            ? '${languageLabel(_lang)}, traduzido do ${languageLabel(m.originalLanguage).toLowerCase()}'
            : languageLabel(_lang),
      if (_names(_translators) case final t when t.isNotEmpty) '${helpersLabel(t.length)} de ${joinWords(t)}',
      if (m?.seriesName != null)
        '${m!.seriesName}${m.seriesIndex == null ? '' : ', volume ${m.seriesIndex! % 1 == 0 ? m.seriesIndex!.toInt() : m.seriesIndex}'}',
    ].where((x) => x.isNotEmpty).toList();

    // Os campos rolam; o botão de salvar fica sempre à vista.
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
     Flexible(child: SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _CoverSlot(cover: shown, searching: searching, title: _title.text, onTap: () => _pickCover(shown)),
        const SizedBox(width: 16),
        Expanded(
          child: manual
              ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Preencha os dados',
                      style: context.display(TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: p.text))),
                  Text('ISBN ${widget.isbn}', style: TextStyle(color: p.muted, fontSize: 13)),
                  const SizedBox(height: 6),
                  Text(
                    shown != null
                        ? (_pickedCover != null ? 'Capa escolhida por você' : 'Achamos esta capa pelo ISBN')
                        : (searching
                            ? 'Procurando capa pelo ISBN…'
                            : 'Toque para fotografar, escolher da galeria ou colar um link'),
                    style: TextStyle(color: p.muted),
                  ),
                ])
              : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(_title.text.trim().isEmpty ? 'Título não informado' : _title.text.trim(),
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                      style: context.display(TextStyle(fontSize: 21, fontWeight: FontWeight.w600, color: p.text, height: 1.18))),
                  if (_subtitle.text.trim().isNotEmpty)
                    Text(_subtitle.text.trim(), maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.muted)),
                  if (_authorList.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Text(_authorList.join(', '), style: TextStyle(color: p.text, fontWeight: FontWeight.w500)),
                    ),
                  const SizedBox(height: 6),
                  for (final f in facts) Text(f, style: TextStyle(color: p.muted, fontSize: 13.5, height: 1.35)),
                  if (shown == null && !searching)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text('Sem capa nas fontes. Toque no quadro para pôr a sua.',
                          style: TextStyle(color: p.muted, fontSize: 12.5)),
                    ),
                  Transform.translate(
                    offset: const Offset(-12, 0),
                    child: TextButton.icon(
                      onPressed: () => setState(() => _editing = !_editing),
                      icon: Icon(_editing ? Icons.expand_less : Icons.edit_outlined, size: 18),
                      label: Text(_editing ? 'Fechar edição' : 'Corrigir dados'),
                    ),
                  ),
                ]),
        ),
      ]),
      const SizedBox(height: 10),
      if (flow.copyOf != null) ...[
        Text('Outro exemplar com o mesmo ISBN. As fontes descrevem uma edição só: confira a tradução e toque na capa para pôr a deste.',
            style: TextStyle(color: p.text, height: 1.35)),
        const SizedBox(height: 12),
        if (!manual && !_editing) _field(_translators, 'Tradução deste exemplar', 'translators'),
      ],
      if (manual || _editing) ...[
        _field(_title, 'Título', 'title', error: _titleError),
        _field(_subtitle, 'Subtítulo', 'subtitle'),
        _field(_authors, 'Autores, separados por vírgula', 'authors'),
        _field(_translators, 'Tradução, se houver', 'translators'),
        _field(_publisher, 'Editora', 'publisher'),
        Row(children: [
          Expanded(child: _field(_year, 'Ano', 'publishedYear', number: true)),
          const SizedBox(width: 10),
          Expanded(child: _field(_pages, 'Páginas', 'pageCount', number: true)),
        ]),
        _language(),
      ] else ...[
        if (ask.contains('title')) _field(_title, 'Título', 'title', error: _titleError),
        if (ask.contains('authors')) _field(_authors, 'Autores, separados por vírgula', 'authors'),
        if (ask.contains('pageCount') || askLang)
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (ask.contains('pageCount')) SizedBox(width: askLang ? 110 : 160, child: _field(_pages, 'Páginas', 'pageCount', number: true)),
            if (ask.contains('pageCount') && askLang) const SizedBox(width: 10),
            if (askLang) Expanded(child: _language()),
          ]),
      ],
      EntryFields(choice: _entry, goals: !widget.passing),
      const SizedBox(height: 18),
      Text('Sobre a obra, se quiser contar', style: TextStyle(color: p.muted, fontSize: 13)),
      const SizedBox(height: 6),
      OriginFields(choice: _origin, authors: _authorList),
      Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 12),
        child: widget.sources.isEmpty && widget.fromCache
            ? Text('Dados guardados de uma consulta anterior', style: TextStyle(color: p.muted, fontSize: 12))
            : SourceStatusRow(widget.sources),
      ),
     ]))),
     const SizedBox(height: 10),
      if (_failed)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text('Não deu para salvar. Tente de novo.', textAlign: TextAlign.center, style: TextStyle(color: p.danger)),
        ),
      FilledButton(
        onPressed: _saving ? null : _confirm,
        child: _saving
            ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
            : const Text('Adicionar à biblioteca'),
      ),
      // Com o teclado aberto, os campos precisam do espaço.
      if (widget.canContinue && MediaQuery.viewInsetsOf(context).bottom == 0) ...[
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _saving ? null : () => _confirm(another: true),
          icon: const Icon(Icons.qr_code_scanner),
          label: const Text('Adicionar e ler outro'),
        ),
      ],
      if (MediaQuery.viewInsetsOf(context).bottom == 0)
        TextButton(onPressed: _saving ? null : () => Navigator.pop(context), child: const Text('Cancelar')),
    ]);
  }

  Widget _language() => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: LanguageField(
          label: 'Idioma da edição',
          value: _lang,
          helper: _lang == null
              ? 'Entra nas estatísticas por idioma'
              : (_langTouched || widget.metadata?.languageCode != null ? null : 'Sugerido pelo ISBN'),
          onChanged: (v) => setState(() {
            _lang = v;
            _langTouched = true;
          }),
        ),
      );

  Widget _field(TextEditingController c, String label, String key, {String? error, bool number = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: c,
        keyboardType: number ? TextInputType.number : TextInputType.text,
        textCapitalization: number ? TextCapitalization.none : TextCapitalization.sentences,
        onChanged: (_) => setState(() {
          _touched.add(key);
          if (key == 'title') _titleError = null;
        }),
        decoration: InputDecoration(labelText: label, errorText: error),
      ),
    );
  }
}

/// Quadro da capa na folha de cadastro: mostra exatamente os bytes que serão
/// gravados; toque abre a escolha (fontes, foto, galeria, link).
class _CoverSlot extends StatelessWidget {
  final CoverImageData? cover;
  final bool searching;
  final String title;
  final VoidCallback onTap;
  const _CoverSlot({required this.cover, required this.searching, required this.title, required this.onTap});
  @override
  Widget build(BuildContext context) {
    const w = 96.0;
    const h = 142.0;
    final c = cover;
    return Semantics(
      button: true,
      label: c == null ? 'Adicionar capa' : 'Trocar capa',
      child: GestureDetector(
        onTap: onTap,
        child: SizedBox(
          width: w + 6,
          height: h + 6,
          child: Stack(children: [
            DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 10, offset: Offset(0, 4))],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: w,
                  height: h,
                  child: c != null
                      ? Image.memory(c.bytes, fit: BoxFit.cover, gaplessPlayback: true)
                      : Stack(fit: StackFit.expand, children: [
                          BookCoverArt(title: title, width: w, height: h),
                          if (searching)
                            const ColoredBox(
                              color: Colors.black38,
                              child: Center(
                                  child: SizedBox(
                                      width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))),
                            ),
                        ]),
                ),
              ),
            ),
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                ),
                child: Icon(c == null ? Icons.add_a_photo_outlined : Icons.edit, size: 14, color: Colors.white),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
