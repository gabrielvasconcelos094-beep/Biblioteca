import 'dart:async';

import 'package:book_lookup/book_lookup.dart';
import 'package:flutter/material.dart';
import 'package:isbn_core/isbn_core.dart';
import 'package:provider/provider.dart';

import '../../core/languages.dart';
import '../../core/theme.dart';
import '../../data/app_database.dart';
import '../../data/book_repository.dart';
import '../shelves/location_fields.dart';
import '../../data/library_store.dart';
import '../diagnostics/diagnostic_log.dart';
import 'add_book_flow.dart';
import 'messages.dart';

/// Folha de confirmação do cadastro por ISBN. Devolve o id do livro salvo (ou do
/// livro já existente, se o usuário escolheu "Ver na biblioteca"); `null` se cancelou.
Future<int?> showAddBookSheet(BuildContext context, Isbn13 isbn) async {
  final flow = context.read<AddBookFlow>();
  unawaited(flow.start(isbn));
  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => ChangeNotifierProvider<AddBookFlow>.value(
      value: flow,
      child: const _AddBookSheet(),
    ),
  );
  final ok = saved ?? flow.state.phase == AddPhase.saved;
  final id = flow.state.savedBookId ?? flow.state.existing?.id;
  await flow.reset();
  return ok ? id : null;
}

class _AddBookSheet extends StatelessWidget {
  const _AddBookSheet();

  @override
  Widget build(BuildContext context) {
    final flow = context.watch<AddBookFlow>();
    final s = flow.state;
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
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
                  color: Colors.black26,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            if (s.isbn != null)
              Text('ISBN ${s.isbn}',
                  style: Theme.of(context)
                      .textTheme
                      .labelLarge
                      ?.copyWith(color: Colors.black54, letterSpacing: .5)),
            const SizedBox(height: 10),
            switch (s.phase) {
              AddPhase.idle || AddPhase.checking => const _Busy('Verificando…'),
              AddPhase.lookingUp => _LookingUp(isbn: s.isbn!),
              AddPhase.duplicate => _Duplicate(existing: s.existing!),
              AddPhase.result => _DraftForm(
                  key: ValueKey('form-${s.isbn}'),
                  isbn: s.isbn!,
                  metadata: s.metadata,
                  enriching: !s.lookupDone,
                  fromCache: s.fromCache,
                  manual: false,
                ),
              AddPhase.failed => _Failed(state: s),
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

class _LookingUp extends StatelessWidget {
  final Isbn13 isbn;
  const _LookingUp({required this.isbn});
  @override
  Widget build(BuildContext context) => Column(children: [
        const _Busy('Buscando dados do livro…'),
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancelar'),
        ),
      ]);
}

class _Duplicate extends StatelessWidget {
  final BookRow existing;
  const _Duplicate({required this.existing});
  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Este livro já está na sua biblioteca',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                const SizedBox(height: 8),
                Text(existing.title),
              ]),
            ),
          ),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Ver na biblioteca'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Continuar lendo códigos'),
          ),
        ],
      );
}

class _Failed extends StatelessWidget {
  final AddBookState state;
  const _Failed({required this.state});
  @override
  Widget build(BuildContext context) {
    final flow = context.read<AddBookFlow>();
    final f = state.failure ?? LookupFailure.network;
    if (f == LookupFailure.notFound) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _Notice(title: failureTitle(f), body: failureBody(f)),
        const SizedBox(height: 12),
        _DraftForm(
          key: ValueKey('manual-${state.isbn}'),
          isbn: state.isbn!,
          metadata: null,
          enriching: false,
          fromCache: false,
          manual: true,
        ),
      ]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _Notice(title: failureTitle(f), body: failureBody(f), icon: Icons.cloud_off),
      const SizedBox(height: 14),
      FilledButton(onPressed: flow.retry, child: const Text('Tentar de novo')),
      const SizedBox(height: 8),
      OutlinedButton(
        onPressed: () async {
          await flow.saveWithIsbnOnly(state.isbn!);
          DiagnosticLog.instance
              .add('saved', {'isbn': state.isbn!.value, 'mode': 'pending'});
          if (context.mounted) Navigator.pop(context, true);
        },
        child: const Text('Salvar com ISBN e completar depois'),
      ),
      TextButton(
        onPressed: () => showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          useSafeArea: true,
          builder: (_) => ChangeNotifierProvider<AddBookFlow>.value(
            value: flow,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                  20, 20, 20, MediaQuery.of(context).viewInsets.bottom + 20),
              child: SingleChildScrollView(
                child: _DraftForm(
                  isbn: state.isbn!,
                  metadata: null,
                  enriching: false,
                  fromCache: false,
                  manual: true,
                  popTwice: true,
                ),
              ),
            ),
          ),
        ),
        child: const Text('Preencher à mão'),
      ),
    ]);
  }
}

class _Notice extends StatelessWidget {
  final String title;
  final String body;
  final IconData icon;
  const _Notice({required this.title, required this.body, this.icon = Icons.search_off});
  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Text(body, style: const TextStyle(color: Colors.black87)),
              ]),
            ),
          ]),
        ),
      );
}

/// Formulário de confirmação/edição. Campos que o usuário mexeu NÃO são
/// sobrescritos por metadados que chegam depois (enriquecimento).
class _DraftForm extends StatefulWidget {
  final Isbn13 isbn;
  final BookMetadata? metadata;
  final bool enriching;
  final bool fromCache;
  final bool manual;
  final bool popTwice;
  const _DraftForm({
    super.key,
    required this.isbn,
    required this.metadata,
    required this.enriching,
    required this.fromCache,
    required this.manual,
    this.popTwice = false,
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
  String? _lang;
  LocationChoice _location = const LocationChoice(null);
  bool _langTouched = false;
  final _touched = <String>{};
  late BookMetadata? _fetched = widget.metadata;
  String? _titleError;
  bool _saving = false;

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
    for (final c in _byField.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _confirm() async {
    final title = _title.text.trim();
    if (title.isEmpty) {
      setState(() => _titleError = 'Informe o título');
      return;
    }
    setState(() => _saving = true);
    final fetched = _values(_fetched);
    final edited = <String>{
      for (final e in _byField.entries)
        if (e.value.text.trim() != fetched[e.key]) e.key,
      if (_langTouched && _lang != _fetched?.languageCode) 'languageCode',
    };
    final authors = _authors.text
        .split(RegExp(r'[,;]'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    String? nz(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
    final draft = BookDraft(
      isbn13: widget.isbn.value,
      title: title,
      subtitle: nz(_subtitle),
      authors: authors,
      publisher: nz(_publisher),
      publishedYear: int.tryParse(_year.text.trim()),
      pageCount: int.tryParse(_pages.text.trim()),
      languageCode: _lang,
      description: _fetched?.description,
      status: widget.manual || _fetched == null
          ? MetadataStatus.manual
          : (_fetched!.isComplete ? MetadataStatus.complete : MetadataStatus.partial),
      userEditedFields: edited,
    );
    final flow = context.read<AddBookFlow>();
    final newId = await flow.confirm(draft, coverUrl: _fetched?.coverUrl);
    if (_location.shelfId != null && mounted) {
      await context.read<LibraryStore>().assignLocation(newId, _location.shelfId!, position: _location.position);
    }
    DiagnosticLog.instance.add('saved', {
      'isbn': widget.isbn.value,
      'mode': draft.status.name,
      'edited': edited.toList(),
    });
    if (!mounted) return;
    Navigator.pop(context, true);
    if (widget.popTwice && Navigator.canPop(context)) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final m = _fetched;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (!widget.manual && m != null)
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _Cover(url: m.coverUrl),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Livro encontrado',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.primary)),
              const SizedBox(height: 4),
              Text(
                widget.fromCache ? 'Dados do cache (offline)' : 'Confira e confirme',
                style: const TextStyle(color: Colors.black54),
              ),
              if (widget.enriching)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Row(children: [
                    SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
                    SizedBox(width: 8),
                    Text('Completando dados…', style: TextStyle(fontSize: 12)),
                  ]),
                ),
              if (m.sources.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    'Fonte: ${m.sources.values.toSet().map(_sourceName).join(' + ')}',
                    style: const TextStyle(fontSize: 11, color: Colors.black45),
                  ),
                ),
            ]),
          ),
        ]),
      const SizedBox(height: 14),
      _field(_title, 'Título', 'title', error: _titleError, missing: !widget.manual && m != null && !m.hasTitle),
      _field(_subtitle, 'Subtítulo', 'subtitle'),
      _field(_authors, 'Autor(es) — separe por vírgula', 'authors',
          missing: !widget.manual && m != null && m.authors.isEmpty),
      _field(_publisher, 'Editora', 'publisher'),
      Row(children: [
        Expanded(child: _field(_year, 'Ano', 'publishedYear', number: true)),
        const SizedBox(width: 10),
        Expanded(child: _field(_pages, 'Páginas', 'pageCount', number: true)),
      ]),
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: DropdownButtonFormField<String?>(
          initialValue: kLanguageNames.containsKey(_lang) ? _lang : null,
          decoration: InputDecoration(
            labelText: 'Idioma da edição',
            helperText: _lang == null
                ? 'Não identificado — escolha para entrar nas estatísticas por idioma'
                : (_langTouched ? null : 'Sugestão automática — edite se precisar'),
          ),
          items: [
            const DropdownMenuItem(value: null, child: Text('Não informado')),
            for (final e in kLanguageNames.entries)
              DropdownMenuItem(value: e.key, child: Text(e.value)),
          ],
          onChanged: (v) => setState(() {
            _lang = v;
            _langTouched = true;
          }),
        ),
      ),
      LocationFields(onChanged: (c) => _location = c),
      const SizedBox(height: 10),
      FilledButton(
        onPressed: _saving ? null : _confirm,
        child: _saving
            ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
            : const Text('Confirmar'),
      ),
      TextButton(
        onPressed: _saving ? null : () => Navigator.pop(context, false),
        child: const Text('Cancelar'),
      ),
    ]);
  }

  static String _sourceName(String id) => switch (id) {
        'google_books' => 'Google Books',
        'open_library' => 'Open Library',
        _ => id,
      };

  Widget _field(TextEditingController c, String label, String key,
      {String? error, bool number = false, bool missing = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: c,
        keyboardType: number ? TextInputType.number : TextInputType.text,
        textCapitalization: number ? TextCapitalization.none : TextCapitalization.sentences,
        onChanged: (_) {
          _touched.add(key);
          if (_titleError != null && key == 'title') setState(() => _titleError = null);
        },
        decoration: InputDecoration(
          labelText: label,
          errorText: error,
          helperText: missing ? 'Não encontrado nos provedores — preencha se quiser' : null,
        ),
      ),
    );
  }
}

class _Cover extends StatelessWidget {
  final String? url;
  const _Cover({this.url});
  @override
  Widget build(BuildContext context) {
    const w = 84.0;
    const h = 124.0;
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        width: w,
        height: h,
        child: url == null
            ? const _NoCover()
            : Image.network(
                url!,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const _NoCover(),
                loadingBuilder: (c, child, p) =>
                    p == null ? child : const Center(child: CircularProgressIndicator(strokeWidth: 2)),
              ),
      ),
    );
  }
}

class _NoCover extends StatelessWidget {
  const _NoCover();
  @override
  Widget build(BuildContext context) => const ColoredBox(
        color: BibliotecaColors.primaryLight,
        child: Center(child: Icon(Icons.menu_book, color: Colors.white70, size: 36)),
      );
}
