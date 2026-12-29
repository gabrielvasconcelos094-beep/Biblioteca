import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:isbn_core/isbn_core.dart';
import 'package:provider/provider.dart';

import '../../core/cloth.dart';
import '../../core/book_tint.dart' show bookColor, inkOn;
import '../../core/country_field.dart';
import '../../core/language_field.dart';
import '../../core/prefs.dart';
import '../../core/suggest_field.dart';
import '../../core/text.dart' show parseMoney;
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/book_repository.dart';
import '../../data/library_store.dart';
import '../../domain/copies.dart';
import '../../domain/possession.dart';
import '../../domain/found_data.dart';
import '../../domain/series.dart' show volumeText;
import '../../services/catch_up.dart';
import '../add_book/add_book_flow.dart';
import '../add_book/entry_fields.dart';
import '../shelves/spine_color.dart';
import 'book_detail_page.dart';
import 'cover_picker.dart';

/// Cadastro à mão (livro sem ISBN ou que nenhuma fonte tem) e edição da ficha.
/// O que a pessoa muda entra em `user_edited_fields`: as buscas automáticas não
/// mexem nesses campos.
class BookEditPage extends StatefulWidget {
  final int? bookId;
  final bool startAsWishlist;

  /// Outro exemplar deste livro: o que é da obra já vem escrito; editora, tradução e capa,
  /// que são de cada exemplar, não.
  final BookRow? copyOf;
  const BookEditPage({super.key, this.bookId, this.startAsWishlist = false, this.copyOf});
  @override
  State<BookEditPage> createState() => _BookEditPageState();
}

/// Nomes já usados na biblioteca, os mais frequentes primeiro.
List<String> _mostUsed(Iterable<String?> names) {
  final n = <String, int>{};
  for (final x in names) {
    if (x != null && x.trim().isNotEmpty) n[x.trim()] = (n[x.trim()] ?? 0) + 1;
  }
  return n.keys.toList()..sort((a, b) => n[b] != n[a] ? n[b]!.compareTo(n[a]!) : a.compareTo(b));
}

class _BookEditPageState extends State<BookEditPage> {
  final _form = GlobalKey<FormState>();
  final _c = <String, TextEditingController>{};
  String? _lang, _original, _format;
  DateTime? _acquiredAt, _dueAt, _digitalAt;
  bool _digitalBought = false;
  BookRow? _orig;
  String? _isbnError;
  bool _saving = false;

  /// País e ano em que a obra foi escrita.
  late final OriginChoice _origin;

  /// A posse, em qualquer livro; e, só em livro novo, situação, página, término e
  /// lugar.
  late final EntryChoice _entry;

  // Capa escolhida nesta tela; só é gravada ao salvar.
  CoverPick? _coverPick;

  int? _spine;
  late final List<String> _people, _publishers, _seriesNames;

  @override
  void initState() {
    super.initState();
    final store = context.read<LibraryStore>();
    final s = store.snap;
    final b = widget.bookId == null ? null : s.book(widget.bookId!);
    _orig = b;
    final texts = {
      'title': b == null || onlyIsbn(b) ? '' : b.title,
      'subtitle': b?.subtitle ?? '',
      'authors': b == null ? '' : s.authorsOf(b).join(', '),
      'translators': b == null ? '' : s.translatorsOf(b).join(', '),
      'publisher': b?.publisher ?? '',
      'edition': b?.edition ?? '',
      'year': b?.publishedYear?.toString() ?? '',
      'pages': b?.pageCount?.toString() ?? '',
      'isbn': b?.isbn13 ?? '',
      'series': b?.seriesName ?? '',
      'seriesIndex': b?.seriesIndex == null ? '' : volumeText(b!.seriesIndex!),
      'price': _money(b?.price),
      'digitalPrice': _money(b?.digitalPrice),
      'description': b?.description ?? '',
      if (widget.copyOf case final w?) ...{
        'title': w.title,
        'subtitle': w.subtitle ?? '',
        'authors': s.authorsOf(w).join(', '),
        'series': w.seriesName ?? '',
        'seriesIndex': w.seriesIndex == null ? '' : volumeText(w.seriesIndex!),
        'description': w.description ?? '',
      },
    };
    for (final e in texts.entries) {
      _c[e.key] = TextEditingController(text: e.value)..addListener(_touch);
    }
    // Num livro que já existe, idioma em branco continua em branco: quem não viu
    // o campo não o preencheu.
    final work = b ?? widget.copyOf;
    _lang = work != null ? work.languageCode : (store.defaultLanguage.isEmpty ? null : store.defaultLanguage);
    _original = work?.originalLanguage;
    _origin = OriginChoice(work?.originCountry, work?.originalYear);
    _format = b?.format;
    _entry = b == null ? EntryChoice(widget.startAsWishlist ? AddAs.wishlist : AddAs.none) : EntryChoice.of(b);
    _spine = b?.spineColor;
    _digitalAt = b?.digitalAt;
    _digitalBought = b?.digitalBought ?? false;
    _acquiredAt = b?.acquiredAt;
    _dueAt = b?.dueAt;
    _people = _mostUsed([for (final b in s.books) ...{...s.authorsOf(b), ...s.translatorsOf(b)}]);
    _publishers = _mostUsed([for (final b in s.books) b.publisher]);
    _seriesNames = _mostUsed([for (final b in s.books) b.seriesName]);
    _before = _now;
  }

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  // ── mudanças por salvar ─────────────────────────────────────────────────
  late final String _before;
  bool _dirty = false;

  String get _now => jsonEncode([
        for (final c in _c.values) c.text.trim(),
        _lang, _original, _origin.country, _origin.year, _format, _acq, '$_acquiredAt', '$_dueAt', _entry.digital, _digitalBought, '$_digitalAt', _coverPick != null, _spine, //
      ]);

  void _touch() {
    final d = _now != _before;
    if (d != _dirty) setState(() => _dirty = d);
  }

  void _set(VoidCallback change) => setState(() {
        change();
        _dirty = _now != _before;
      });

  Future<void> _leave() async {
    final ok = await confirmDialog(context, 'Sair sem salvar?', 'O que você mudou nesta ficha se perde.', ok: 'Sair sem salvar');
    if (!ok || !mounted) return;
    setState(() => _dirty = false);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.pop(context);
    });
  }

  // ── capa ────────────────────────────────────────────────────────────────
  Future<void> _chooseCover() async {
    final flow = context.read<AddBookFlow>();
    final title = _c['title']!.text.trim();
    final author = _names('authors').firstOrNull;
    final isbn = switch (_nz('isbn') == null ? null : parseManual(_nz('isbn')!)) {
      IsbnAccepted(:final isbn) => isbn,
      _ => null,
    };
    final pick = await showCoverPicker(
      context,
      title: title.isEmpty ? 'Novo livro' : title,
      edition: isbn == null ? null : () => flow.editionCoverUrls(isbn),
      others: title.isEmpty ? null : () => flow.otherEditionCovers(title, author),
      hasCover: _coverPick != null ? !_coverPick!.remove : _orig?.coverFile != null,
    );
    if (pick != null && mounted) _set(() => _coverPick = pick);
  }

  Widget _coverSlot() {
    final p = context.pal;
    final pick = _coverPick;
    final Widget img;
    if (pick?.cover != null) {
      img = ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.memory(pick!.cover!.bytes, width: 84, height: 124, fit: BoxFit.cover),
      );
    } else if (pick == null && _orig?.coverFile != null) {
      img = CoverImage(_orig!, width: 84, radius: 8);
    } else {
      final t = _c['title']!.text.trim();
      img = ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: BookCoverArt(title: t.isEmpty ? '?' : t, author: _names('authors').firstOrNull, width: 84, height: 124),
      );
    }
    final has = pick != null ? !pick.remove : _orig?.coverFile != null;
    return Semantics(
      button: true,
      label: has ? 'Trocar capa' : 'Adicionar capa',
      excludeSemantics: true,
      onTap: _chooseCover,
      child: GestureDetector(
        onTap: _chooseCover,
        child: SizedBox(
          width: 92,
          height: 132,
          child: Stack(children: [
            DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 8, offset: Offset(0, 3))],
              ),
              child: img,
            ),
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(color: p.primary, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
                child: Icon(has ? Icons.edit : Icons.add_a_photo_outlined, size: 14, color: inkOn(p.primary)),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  // ── salvar ──────────────────────────────────────────────────────────────
  String? _nz(String k) => _c[k]!.text.trim().isEmpty ? null : _c[k]!.text.trim();
  int? _int(String k) => switch (int.tryParse(_c[k]!.text.trim())) { final n? when n > 0 => n, _ => null };
  double? get _volume => double.tryParse(_c['seriesIndex']!.text.trim().replaceAll(',', '.'));
  List<String> _names(String k) => [
        for (final x in _c[k]!.text.split(RegExp('[,;]')))
          if (x.trim().isNotEmpty) x.trim(),
      ];

  Future<void> _save() async {
    if (_saving) return;
    final store = context.read<LibraryStore>();
    // ISBN opcional; se informado precisa ser válido. Repetido, a pessoa confirma.
    String? isbn, wrong;
    BookRow? twin;
    if (_nz('isbn') case final raw?) {
      switch (parseManual(raw)) {
        case IsbnAccepted(isbn: final x):
          isbn = x.value;
          final other = store.snap.books.where((b) => b.isbn13 == isbn && b.id != widget.bookId).firstOrNull;
          if (other != null && isbn != _orig?.isbn13) twin = other;
        case IsbnRejected():
          wrong = 'O número não confere. Veja os dígitos no livro.';
      }
    }
    setState(() => _isbnError = wrong);
    if (!_form.currentState!.validate() || wrong != null) return;
    if (twin != null) {
      final details = copyDetails(store.snap, twin, BookRepository.decodeList(twin.translators));
      final ok = await confirmDialog(context, 'Este ISBN já está cadastrado',
          'Ele está em ${twin.title}${details.isEmpty ? '' : ', $details'}. É outro exemplar do mesmo livro?',
          ok: 'É outro exemplar');
      if (!ok || !mounted) return;
    }
    setState(() => _saving = true);
    final repo = context.read<BookRepository>();
    final catchUp = context.read<CatchUp?>();
    final nav = Navigator.of(context);
    final title = _c['title']!.text.trim();
    final authors = _names('authors'), translators = _names('translators');
    final o = _orig;
    // O que não se aplica ao novo jeito de ter o livro sai junto com a troca;
    // sem troca, nada some sem ser visto.
    final moved = _acq != o?.acquisition, digital = _entry.digital;
    final money = BooksCompanion(
      acquisition: Value(_acq),
      price: Value(moved && !_priced ? null : parseMoney(_c['price']!.text)),
      acquiredAt: Value(_acquiredAt),
      dueAt: Value(moved && !_returns ? null : _dueAt),
      digital: Value(digital),
      digitalBought: Value(digital == null ? null : _digitalBought),
      digitalPrice: Value(digital == null || !_digitalBought ? null : parseMoney(_c['digitalPrice']!.text)),
      digitalAt: Value(digital == null ? null : _digitalAt),
    );
    final int id;
    if (o == null) {
      id = await repo.insert(BookDraft(
        isbn13: isbn,
        title: title,
        subtitle: _nz('subtitle'),
        authors: authors,
        publisher: _nz('publisher'),
        publishedYear: _int('year'),
        pageCount: _int('pages'),
        languageCode: _lang,
        description: _nz('description'),
        status: MetadataStatus.manual,
        originalLanguage: _original,
        originCountry: _origin.country,
        originalYear: _origin.year,
        translators: translators,
        format: _format,
        seriesName: _nz('series'),
        seriesIndex: _volume,
        edition: _nz('edition'),
        userEditedFields: {
          'title',
          if (authors.isNotEmpty) 'authors',
          if (_lang != null) 'languageCode',
          if (_origin.country != null) 'originCountry',
          if (_origin.year != null) 'originalYear',
        },
      ));
      await store.updateBook(id, money);
      if (widget.copyOf case final w?) await repo.copyClasses(w.id, id);
      if (_coverPick?.cover != null) await store.setCover(id, _coverPick!.cover);
      await _entry.apply(store, id);
    } else {
      id = o.id;
      final edited = <String>{
        if (onlyIsbn(o) || title != o.title) 'title',
        if (_nz('subtitle') != o.subtitle) 'subtitle',
        if (jsonEncode(authors) != o.authors) 'authors',
        if (_nz('publisher') != o.publisher) 'publisher',
        if (_int('year') != o.publishedYear) 'publishedYear',
        if (_int('pages') != o.pageCount) 'pageCount',
        if (_lang != o.languageCode) 'languageCode',
        if (_nz('description') != o.description) 'description',
        if (_original != o.originalLanguage) 'originalLanguage',
        if (_origin.country != o.originCountry) 'originCountry',
        if (_origin.year != o.originalYear) 'originalYear',
        if (jsonEncode(translators) != o.translators) 'translators',
        if (_format != o.format) 'format',
        if (_nz('series') != o.seriesName) 'seriesName',
        if (_nz('edition') != o.edition) 'edition',
      };
      await store.updateBook(
        id,
        money.copyWith(
          isbn13: Value(isbn),
          title: Value(title),
          subtitle: Value(_nz('subtitle')),
          authors: Value(jsonEncode(authors)),
          publisher: Value(_nz('publisher')),
          publishedYear: Value(_int('year')),
          pageCount: Value(_int('pages')),
          languageCode: Value(_lang),
          description: Value(_nz('description')),
          originalLanguage: Value(_original),
          originCountry: Value(_origin.country),
          originalYear: Value(_origin.year),
          translators: Value(jsonEncode(translators)),
          format: Value(_format),
          edition: Value(_nz('edition')),
          spineColor: Value(_spine),
          seriesName: Value(_nz('series')),
          seriesIndex: Value(_nz('series') == null ? null : _volume),
          // Quem ganhou título à mão não está mais à espera de um.
          metadataStatus: onlyIsbn(o) ? Value(MetadataStatus.manual.name) : const Value.absent(),
        ),
        edited: edited,
        from: o,
      );
      if (_coverPick != null) await store.setCover(id, _coverPick!.cover);
      // Sem o impresso, o lugar na estante fica livre.
      if (_acq == 'none' && store.snap.locationOf(id) != null) await store.removeLocation(id);
    }
    // Com um ISBN novo, as fontes completam sozinhas o que ficou em branco.
    if (isbn != null && isbn != o?.isbn13) {
      final row = await repo.byId(id);
      if (row != null && missingData(row).isNotEmpty) {
        await repo.addPending((parseManual(isbn) as IsbnAccepted).isbn);
        unawaited(catchUp?.run(force: true));
      }
    }
    if (!mounted) return;
    setState(() => _dirty = false);
    // O aviso de "sair sem salvar" só é desarmado no próximo quadro.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      nav.pop();
      if (o == null) nav.push(MaterialPageRoute<void>(builder: (_) => BookDetailPage(bookId: id)));
    });
  }

  // ── campos ──────────────────────────────────────────────────────────────
  String get _acq => _entry.acquisition;
  static String _money(double? v) => v == null ? '' : v.toStringAsFixed(2).replaceAll('.', ',');
  bool get _priced => _acq == 'purchased' || _acq == 'rented';
  bool get _returns => _acq == 'borrowed' || _acq == 'rented';

  Widget _gap(Widget w) => Padding(padding: const EdgeInsets.only(bottom: 12), child: w);

  Widget _field(String k, String label, {bool required = false, int lines = 1, String? error, String? helper}) => _gap(TextFormField(
        controller: _c[k],
        minLines: 1,
        maxLines: lines,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(labelText: label, errorText: error, helperText: helper),
        validator: required ? (v) => (v == null || v.trim().isEmpty) ? 'Falta o título' : null : null,
      ));

  Widget _number(String k, String label, {int? digits, String? allow, String? prefix}) => _gap(TextFormField(
        controller: _c[k],
        keyboardType: allow == null ? TextInputType.number : const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [
          allow == null ? FilteringTextInputFormatter.digitsOnly : FilteringTextInputFormatter.allow(RegExp('[$allow]')),
          if (digits != null) LengthLimitingTextInputFormatter(digits),
        ],
        decoration: InputDecoration(labelText: label, prefixText: prefix),
      ));

  Widget _suggest(String k, String label, List<String> options, {bool many = false, String? helper}) =>
      _gap(SuggestField(controller: _c[k]!, label: label, options: options, many: many, helper: helper));

  Widget _head(String t) => Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 12),
        child: Text(t, style: context.display(TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: context.pal.text))),
      );

  Widget _date(String label, DateTime? at, String none, void Function(DateTime?) set) => ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(label),
        subtitle: Text(at == null ? none : context.read<LibraryStore>().dateFormatPatternFormat(at)),
        trailing: at == null
            ? const Icon(Icons.event_outlined)
            : IconButton(tooltip: 'Tirar a data', icon: const Icon(Icons.close), onPressed: () => _set(() => set(null))),
        onTap: () async {
          FocusScope.of(context).unfocus();
          final d = await showDatePicker(
              context: context, initialDate: at ?? DateTime.now(), firstDate: DateTime(1920), lastDate: DateTime(2100), helpText: label);
          if (d != null && mounted) _set(() => set(d));
        },
      );

  Widget _kind(String t) => Padding(padding: const EdgeInsets.only(bottom: 4), child: Text(t, style: TextStyle(color: context.pal.muted, fontSize: 13)));

  /// Como o livro chegou, no papel e na tela: um não exclui o outro.
  List<Widget> _arrival() => [
        _head('Aquisição'),
        _kind('Impresso'),
        Wrap(spacing: 8, runSpacing: 2, children: [
          for (final (v, label) in const [
            ('owned', 'Já tenho'),
            ('purchased', 'Comprei'),
            ('borrowed', 'Peguei emprestado'),
            ('rented', 'Aluguei'),
            ('none', 'Não tenho'),
          ])
            ChoiceChip(label: Text(label), selected: _acq == v, onSelected: (_) => _set(() => _entry.acquire(v))),
        ]),
        const SizedBox(height: 12),
        if (_priced || (_acq == _orig?.acquisition && _orig?.price != null))
          _number('price', 'Preço', allow: '0-9.,', prefix: 'R\$ '),
        if (_acq != 'none' || _acquiredAt != null) _date('Desde quando', _acquiredAt, 'Data não informada', (d) => _acquiredAt = d),
        if (_returns) _date('Devolver até', _dueAt, 'Sem prazo', (d) => _dueAt = d),
        const SizedBox(height: 8),
        _kind('Digital'),
        Wrap(spacing: 8, runSpacing: 2, children: [
          for (final e in kDigitalLabels.entries)
            ChoiceChip(label: Text(e.value), selected: _entry.digital == e.key, onSelected: (_) => _set(() => _entry.toggleDigital(e.key))),
          if (_entry.digital != null)
            FilterChip(label: const Text('Comprei'), selected: _digitalBought, onSelected: (on) => _set(() => _digitalBought = on)),
        ]),
        if (_entry.digital != null) ...[
          const SizedBox(height: 12),
          if (_digitalBought) _number('digitalPrice', 'Preço do digital', allow: '0-9.,', prefix: 'R\$ '),
          _date('Desde quando', _digitalAt, 'Data não informada', (d) => _digitalAt = d),
        ],
      ];

  @override
  Widget build(BuildContext context) {
    final editing = _orig != null;
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (did, _) {
        if (!did) unawaited(_leave());
      },
      child: Scaffold(
        appBar: ClothBar(
          title: Text(editing ? 'Editar livro' : 'Novo livro'),
          actions: [
            TextButton(
              onPressed: _saving ? null : _save,
              child: Text('Salvar', style: TextStyle(color: Theme.of(context).appBarTheme.foregroundColor)),
            ),
          ],
        ),
        body: Form(
          key: _form,
          // Todos os campos existem desde o começo: a validação vê o título
          // mesmo com a lista rolada até o fim.
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(16, 18, 16, bottomGap(context, 32)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                ListenableBuilder(listenable: Listenable.merge([_c['title'], _c['authors']]), builder: (_, _) => _coverSlot()),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(children: [
                    _field('title', 'Título', required: true, lines: 3),
                    _field('subtitle', 'Subtítulo', lines: 2),
                  ]),
                ),
              ]),
              const SizedBox(height: 4),
              _suggest('authors', 'Autores', _people, many: true, helper: 'Separe por vírgula'),
              _gap(LanguageField(label: 'Idioma da edição', value: _lang, onChanged: (v) => _set(() => _lang = v))),
              // O que basta para um livro novo entrar; o resto da ficha é opcional.
              if (!editing) EntryFields(choice: _entry, onChanged: () => setState(() {})),
              _head('Sobre a obra'),
              ListenableBuilder(
                listenable: _c['authors']!,
                builder: (_, _) => OriginFields(choice: _origin, authors: _names('authors'), bookId: widget.bookId, onChanged: () => _set(() {})),
              ),
              const SizedBox(height: 8),
              _head('Edição'),
              _gap(TextFormField(
                controller: _c['isbn'],
                keyboardType: TextInputType.text,
                textCapitalization: TextCapitalization.characters,
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp('[0-9xX -]'))],
                onChanged: (_) {
                  if (_isbnError != null) setState(() => _isbnError = null);
                },
                decoration: InputDecoration(labelText: 'ISBN', errorText: _isbnError, helperText: editing ? null : 'Se o livro tiver'),
              )),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: _number('pages', 'Páginas', digits: 5)),
                const SizedBox(width: 10),
                Expanded(child: _number('year', 'Ano', digits: 4)),
              ]),
              _suggest('publisher', 'Editora', _publishers),
              _field('edition', 'Edição', helper: 'Por exemplo: bilíngue, comemorativa, 2ª edição'),
              Wrap(spacing: 8, runSpacing: 2, crossAxisAlignment: WrapCrossAlignment.center, children: [
                for (final e in kFormatLabels.entries)
                  ChoiceChip(
                    label: Text(e.value),
                    selected: _format == e.key,
                    onSelected: (on) => _set(() => _format = on ? e.key : null),
                  ),
              ]),
              const SizedBox(height: 8),
              _head('Tradução'),
              _gap(LanguageField(
                label: 'Idioma original',
                value: _original,
                helper: _original != null && _original == _lang ? 'Lido no original' : null,
                onChanged: (v) => _set(() => _original = v),
              )),
              _suggest('translators', 'Quem traduziu ou colaborou', _people, many: true),
              _head('Série'),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(flex: 2, child: _suggest('series', 'Nome da série', _seriesNames)),
                const SizedBox(width: 10),
                Expanded(child: _number('seriesIndex', 'Volume', allow: '0-9.,')),
              ]),
              ..._arrival(),
              _head('Sinopse'),
              _field('description', 'Texto da contracapa', lines: 10),
              // Num livro novo, a cor é perguntada junto com o lugar na estante.
              if (_orig case final o?) SpineColorField(value: _spine, own: bookColor(o), onChanged: (c) => _set(() => _spine = c)),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: Text(editing ? 'Salvar' : 'Adicionar à biblioteca'),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
