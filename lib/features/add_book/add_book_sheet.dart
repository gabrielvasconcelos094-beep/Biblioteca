import 'dart:async';

import 'package:book_lookup/book_lookup.dart';
import 'package:flutter/material.dart';
import 'package:isbn_core/isbn_core.dart';
import 'package:provider/provider.dart';

import '../../core/languages.dart';
import '../../core/prefs.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/book_repository.dart';
import '../../data/cover_store.dart';
import '../../data/library_store.dart';
import '../../domain/days.dart';
import '../../domain/snapshot.dart';
import '../books/cover_picker.dart';
import '../diagnostics/diagnostic_log.dart';
import '../shelves/location_fields.dart';
import '../settings/data_sources_page.dart';
import 'add_book_flow.dart';
import 'add_outcome.dart';
import 'book_search_page.dart';
import 'messages.dart';

export 'add_outcome.dart';

/// Situação com que o livro entra na biblioteca.
enum AddAs { shelf, wishlist, reading, done }

/// Folha de cadastro por ISBN: mostra o que as fontes acharam e grava só depois
/// de o usuário confirmar. `null` = desistiu (ou, com [onAnother], salvou e quer
/// ler outro código: o id vem por ali).
Future<AddOutcome?> showAddBookSheet(
  BuildContext context,
  Isbn13 isbn, {
  BookMetadata? seed,
  AddAs addAs = AddAs.shelf,
  ValueChanged<int>? onAnother,
}) async {
  final flow = context.read<AddBookFlow>();
  unawaited(flow.start(isbn, seed: seed));
  final r = await showModalBottomSheet<AddOutcome>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => ChangeNotifierProvider<AddBookFlow>.value(
      value: flow,
      child: _AddBookSheet(addAs: addAs, onAnother: onAnother),
    ),
  );
  await flow.reset();
  return r;
}

class _AddBookSheet extends StatefulWidget {
  final AddAs addAs;
  final ValueChanged<int>? onAnother;
  const _AddBookSheet({required this.addAs, required this.onAnother});
  @override
  State<_AddBookSheet> createState() => _AddBookSheetState();
}

class _AddBookSheetState extends State<_AddBookSheet> {
  /// O usuário preferiu digitar os dados em vez de esperar as fontes.
  bool _manual = false;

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
          onAnother: widget.onAnother,
        );
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 14,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 16,
      ),
      child: SingleChildScrollView(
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
            if (_manual && s.phase == AddPhase.failed)
              form(manual: true)
            else
              switch (s.phase) {
                AddPhase.idle || AddPhase.checking => const _Busy('Verificando…'),
                AddPhase.lookingUp => _LookingUp(isbn: isbn!, sources: s.sources),
                AddPhase.duplicate => _Duplicate(existing: s.existing!, canContinue: widget.onAnother != null),
                AddPhase.result => form(manual: false),
                AddPhase.failed => _Failed(
                    state: s,
                    onManual: () => setState(() => _manual = true),
                    onSearch: () => _searchByTitle(isbn!),
                  ),
                AddPhase.saved => const _Busy('Salvo!'),
              },
          ],
        ),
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
      final (icon, color, said) = switch (st) {
        SourceState.asking => (null, p.muted, 'consultando'),
        SourceState.found => (Icons.check_circle, BibliotecaColors.ok, 'encontrou'),
        SourceState.nothing => (Icons.remove_circle_outline, p.muted, 'não tem'),
        SourceState.limited => (Icons.hourglass_bottom, const Color(0xFFA06F12), 'limite de consultas'),
        SourceState.offline => (Icons.cloud_off, BibliotecaColors.danger, 'não respondeu'),
      };
      final c = p.dark && st != SourceState.nothing && st != SourceState.asking ? Color.lerp(color, Colors.white, .35)! : color;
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
/// ele agora (é o jeito mais rápido de achar um livro que está na mão).
class _Duplicate extends StatelessWidget {
  final BookRow existing;
  final bool canContinue;
  const _Duplicate({required this.existing, required this.canContinue});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final b = s.book(existing.id) ?? existing;
    final p = context.pal;
    final st = s.statusOf(b);
    final code = s.locationCode(b.id);
    final loan = s.openLoan(b.id);
    void go(AfterAdd next) => Navigator.pop(context, AddOutcome(b.id, added: false, next: next));
    final active = st == BookStatus.reading || st == BookStatus.paused;
    Widget action(IconData icon, String text, AfterAdd next) => ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
          leading: Icon(icon, color: p.dark ? p.primaryLight : p.primary),
          title: Text(text),
          onTap: () => go(next),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Este livro já é seu', style: TextStyle(color: p.muted)),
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
            Text(s.authorsOf(b).join(', '), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.muted)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
              StatusChip(st),
              if (code != null) Text(code, style: TextStyle(color: p.text, fontWeight: FontWeight.w700)),
              if (loan != null) Text('Emprestado para ${loan.person}', style: TextStyle(color: p.muted, fontSize: 13)),
            ]),
          ]),
        ),
      ]),
      const SizedBox(height: 10),
      if (active) action(Icons.menu_book, 'Atualizar a página (${s.currentPage(b)})', AfterAdd.updatePage),
      if (st != BookStatus.wishlist)
        action(Icons.timer_outlined, active ? 'Continuar lendo com o cronômetro' : 'Ler agora com o cronômetro', AfterAdd.readNow),
      action(Icons.place_outlined, code == null ? 'Definir o lugar na estante' : 'Mudar de lugar', AfterAdd.changePlace),
      const SizedBox(height: 8),
      FilledButton(onPressed: () => go(AfterAdd.open), child: const Text('Abrir a ficha')),
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(canContinue ? 'Ler outro código' : 'Fechar'),
      ),
    ]);
  }
}

class _Failed extends StatelessWidget {
  final AddBookState state;
  final VoidCallback onManual;
  final VoidCallback onSearch;
  const _Failed({required this.state, required this.onManual, required this.onSearch});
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
        Icon(icon, color: p.dark ? p.primaryLight : p.primary, size: 28),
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
          onPressed: () async {
            final id = await flow.saveWithIsbnOnly(state.isbn!);
            DiagnosticLog.instance.add('saved', {'isbn': state.isbn!.value, 'mode': 'pending'});
            if (context.mounted) Navigator.pop(context, AddOutcome(id));
          },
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
  final ValueChanged<int>? onAnother;
  const _DraftForm({
    super.key,
    required this.isbn,
    required this.metadata,
    required this.enriching,
    required this.fromCache,
    required this.manual,
    required this.sources,
    required this.addAs,
    required this.onAnother,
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
  final _page = TextEditingController();
  String? _lang;
  LocationChoice _location = const LocationChoice(null);
  bool _langTouched = false;
  final _touched = <String>{};
  late BookMetadata? _fetched = widget.metadata;
  String? _titleError;
  bool _saving = false;
  late bool _editing = widget.manual;
  late AddAs _as = widget.addAs;

  // Livro que já foi lido: data de término (nula = não lembra).
  bool _finishKnown = false;
  DateTime? _finishedAt;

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
      };

  void _fill(BookMetadata? m) {
    final v = _values(m);
    for (final e in _byField.entries) {
      if (_touched.contains(e.key)) continue;
      if (e.value.text.isEmpty) e.value.text = v[e.key]!;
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
    for (final c in [..._byField.values, _page]) {
      c.dispose();
    }
    super.dispose();
  }

  List<String> get _authorList =>
      _authors.text.split(RegExp(r'[,;]')).map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

  Future<void> _confirm({bool another = false}) async {
    final title = _title.text.trim();
    if (title.isEmpty) {
      setState(() {
        _titleError = 'Informe o título';
        _editing = true;
      });
      return;
    }
    setState(() => _saving = true);
    final m = _fetched;
    final fetched = _values(m);
    final edited = <String>{
      for (final e in _byField.entries)
        if (e.value.text.trim() != fetched[e.key]) e.key,
      if (_langTouched && _lang != m?.languageCode) 'languageCode',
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
      translators: m?.translators ?? const [],
      format: m?.format,
      seriesName: m?.seriesName,
      seriesIndex: m?.seriesIndex,
    );
    final flow = context.read<AddBookFlow>();
    final store = context.read<LibraryStore>();
    final nav = Navigator.of(context);
    final newId = await flow.confirm(draft, cover: _pickedCover, noCover: _coverRemoved);
    switch (_as) {
      case AddAs.shelf:
        break;
      case AddAs.wishlist:
        await store.setStatus(newId, BookStatus.wishlist);
      case AddAs.reading:
        await store.setStatus(newId, BookStatus.reading);
        final at = int.tryParse(_page.text.trim()) ?? 0;
        // Páginas lidas antes de o livro entrar no app: progresso, não "hoje".
        if (at > 0) await store.setCurrentPage(newId, at, undated: true);
      case AddAs.done:
        await store.addPastRead(newId, finishedAt: _finishKnown ? _finishedAt : null);
    }
    if (_as != AddAs.wishlist && _location.shelfId != null) {
      await store.assignLocation(newId, _location.shelfId!, position: _location.position);
      await store.setLastShelfId(_location.shelfId!);
    }
    DiagnosticLog.instance.add('saved', {
      'isbn': widget.isbn.value,
      'mode': draft.status.name,
      'edited': edited.toList(),
    });
    if (!mounted) return;
    if (another) {
      widget.onAnother?.call(newId);
      nav.pop();
    } else {
      nav.pop(AddOutcome(newId));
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
      if (m != null && m.translators.isNotEmpty) 'Tradução de ${m.translators.join(' e ')}',
      if (m?.seriesName != null)
        '${m!.seriesName}${m.seriesIndex == null ? '' : ', volume ${m.seriesIndex! % 1 == 0 ? m.seriesIndex!.toInt() : m.seriesIndex}'}',
    ].where((x) => x.isNotEmpty).toList();

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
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
                ]),
        ),
      ]),
      const SizedBox(height: 16),
      if (manual || _editing) ...[
        _field(_title, 'Título', 'title', error: _titleError),
        _field(_subtitle, 'Subtítulo', 'subtitle'),
        _field(_authors, 'Autores, separados por vírgula', 'authors'),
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
      Text('Como este livro entra?', style: TextStyle(color: p.muted, fontSize: 13)),
      const SizedBox(height: 4),
      Wrap(spacing: 8, runSpacing: 2, children: [
        for (final (v, label) in const [
          (AddAs.shelf, 'Na estante'),
          (AddAs.reading, 'Estou lendo'),
          (AddAs.done, 'Já li'),
          (AddAs.wishlist, 'Quero ler'),
        ])
          ChoiceChip(label: Text(label), selected: _as == v, onSelected: (_) => setState(() => _as = v)),
      ]),
      if (_as == AddAs.reading)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: TextField(
            controller: _page,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Já está em que página?', helperText: 'Vazio se vai começar agora'),
          ),
        ),
      if (_as == AddAs.done) _finishChips(),
      const SizedBox(height: 12),
      if (_as != AddAs.wishlist) LocationFields(onChanged: (c) => _location = c),
      const SizedBox(height: 14),
      FilledButton(
        onPressed: _saving ? null : _confirm,
        child: _saving
            ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
            : const Text('Adicionar à biblioteca'),
      ),
      if (widget.onAnother != null) ...[
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _saving ? null : () => _confirm(another: true),
          icon: const Icon(Icons.qr_code_scanner),
          label: const Text('Adicionar e ler outro'),
        ),
      ],
      OverflowBar(alignment: MainAxisAlignment.spaceBetween, overflowAlignment: OverflowBarAlignment.center, children: [
        TextButton(onPressed: _saving ? null : () => Navigator.pop(context), child: const Text('Cancelar')),
        if (!manual)
          TextButton(
            onPressed: () => setState(() => _editing = !_editing),
            child: Text(_editing ? 'Fechar edição' : 'Corrigir dados'),
          ),
      ]),
      if (widget.sources.isNotEmpty || widget.fromCache)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: widget.fromCache && widget.sources.isEmpty
              ? Text('Dados guardados de uma consulta anterior', style: TextStyle(color: p.muted, fontSize: 12))
              : SourceStatusRow(widget.sources),
        ),
    ]);
  }

  Widget _finishChips() {
    final fmt = Fmt.of(context.read<LibraryStore>());
    final now = DateTime.now();
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Wrap(spacing: 8, runSpacing: 2, crossAxisAlignment: WrapCrossAlignment.center, children: [
        Text('Terminou:', style: TextStyle(color: context.pal.muted, fontSize: 13)),
        ChoiceChip(
          label: const Text('Não lembro'),
          selected: !_finishKnown,
          onSelected: (_) => setState(() => _finishKnown = false),
        ),
        ChoiceChip(
          label: const Text('Hoje'),
          selected: _finishKnown && _finishedAt != null && daysBetween(_finishedAt!, now) == 0,
          onSelected: (_) => setState(() {
            _finishKnown = true;
            _finishedAt = now;
          }),
        ),
        ChoiceChip(
          label: Text(_finishKnown && _finishedAt != null && daysBetween(_finishedAt!, now) != 0 ? fmt.date(_finishedAt!) : 'Em outro dia'),
          selected: _finishKnown && _finishedAt != null && daysBetween(_finishedAt!, now) != 0,
          onSelected: (_) async {
            final d = await showDatePicker(
                context: context,
                initialDate: _finishedAt ?? now,
                firstDate: DateTime(1920),
                lastDate: now,
                helpText: 'Data de término');
            if (d != null) {
              setState(() {
                _finishKnown = true;
                _finishedAt = d.add(const Duration(hours: 12));
              });
            }
          },
        ),
      ]),
    );
  }

  Widget _language() => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: DropdownButtonFormField<String?>(
          initialValue: kLanguageNames.containsKey(_lang) ? _lang : null,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: 'Idioma da edição',
            helperText: _lang == null
                ? 'Entra nas estatísticas por idioma'
                : (_langTouched || widget.metadata?.languageCode != null ? null : 'Sugerido pelo ISBN'),
          ),
          items: [
            const DropdownMenuItem(value: null, child: Text('Não informado')),
            for (final e in kLanguageNames.entries) DropdownMenuItem(value: e.key, child: Text(e.value)),
          ],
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
