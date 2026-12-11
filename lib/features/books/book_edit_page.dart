import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:isbn_core/isbn_core.dart';
import 'package:provider/provider.dart';

import '../../core/languages.dart';
import '../../core/prefs.dart';
import '../../data/app_database.dart';
import '../../data/book_repository.dart';
import '../../data/library_store.dart';
import '../../domain/snapshot.dart';
import 'book_detail_page.dart';

/// Cadastro manual (sem ISBN ou sem dados na internet) e edição de dados.
/// Campos editados entram em `user_edited_fields` (a busca tardia não os sobrescreve).
class BookEditPage extends StatefulWidget {
  final int? bookId;
  final bool startAsWishlist;
  const BookEditPage({super.key, this.bookId, this.startAsWishlist = false});
  @override
  State<BookEditPage> createState() => _BookEditPageState();
}

class _BookEditPageState extends State<BookEditPage> {
  final _form = GlobalKey<FormState>();
  final _c = <String, TextEditingController>{};
  String? _lang;
  String _acq = 'owned';
  DateTime? _acquiredAt;
  DateTime? _dueAt;
  bool _wishlist = false;
  BookRow? _orig;
  String? _isbnError;

  TextEditingController _ctl(String k, [String v = '']) => _c.putIfAbsent(k, () => TextEditingController(text: v));

  @override
  void initState() {
    super.initState();
    final store = context.read<LibraryStore>();
    final b = widget.bookId == null ? null : store.snap.book(widget.bookId!);
    _orig = b;
    _wishlist = b?.wishlist ?? widget.startAsWishlist;
    _ctl('title', b?.title ?? '');
    _ctl('subtitle', b?.subtitle ?? '');
    _ctl('authors', b == null ? '' : BookRepository.decodeList(b.authors).join(', '));
    _ctl('publisher', b?.publisher ?? '');
    _ctl('year', b?.publishedYear?.toString() ?? '');
    _ctl('pages', b?.pageCount?.toString() ?? '');
    _ctl('isbn', b?.isbn13 ?? '');
    _ctl('series', b?.seriesName ?? '');
    _ctl('seriesIndex', b?.seriesIndex == null ? '' : b!.seriesIndex!.toString().replaceAll(RegExp(r'\.0$'), ''));
    _ctl('price', b?.price == null ? '' : b!.price!.toStringAsFixed(2));
    _ctl('description', b?.description ?? '');
    _lang = b?.languageCode ?? (store.defaultLanguage.isEmpty ? null : store.defaultLanguage);
    _acq = b?.acquisition ?? 'owned';
    _acquiredAt = b?.acquiredAt;
    _dueAt = b?.dueAt;
  }

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  String? _nz(String k) => _c[k]!.text.trim().isEmpty ? null : _c[k]!.text.trim();

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final store = context.read<LibraryStore>();
    // ISBN opcional; se informado precisa ser válido e não duplicado.
    String? isbn;
    final raw = _nz('isbn');
    if (raw != null) {
      final r = parseManual(raw);
      if (r is IsbnRejected) {
        setState(() => _isbnError = 'ISBN inválido (confira os dígitos)');
        return;
      }
      isbn = (r as IsbnAccepted).isbn.value;
      final dup = store.snap.books.where((b) => b.isbn13 == isbn && b.id != widget.bookId);
      if (dup.isNotEmpty) {
        setState(() => _isbnError = 'Já cadastrado: ${dup.first.title}');
        return;
      }
    }
    final authors = _c['authors']!.text.split(RegExp(r'[,;]')).map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    final price = double.tryParse(_c['price']!.text.trim().replaceAll(',', '.'));
    final idx = double.tryParse(_c['seriesIndex']!.text.trim().replaceAll(',', '.'));
    if (_orig == null) {
      final repo = context.read<BookRepository>();
      final id = await repo.insert(BookDraft(
        isbn13: isbn,
        title: _c['title']!.text.trim(),
        subtitle: _nz('subtitle'),
        authors: authors,
        publisher: _nz('publisher'),
        publishedYear: int.tryParse(_c['year']!.text.trim()),
        pageCount: int.tryParse(_c['pages']!.text.trim()),
        languageCode: _lang,
        description: _nz('description'),
        status: MetadataStatus.manual,
        userEditedFields: const {'title', 'authors', 'languageCode'},
      ));
      await store.updateBook(id, BooksCompanion(
        seriesName: Value(_nz('series')),
        seriesIndex: Value(idx),
        acquisition: Value(_acq),
        price: Value(price),
        acquiredAt: Value(_acquiredAt),
        dueAt: Value(_dueAt),
      ));
      if (_wishlist) await store.setStatus(id, BookStatus.wishlist);
      if (!mounted) return;
      Navigator.pop(context);
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => BookDetailPage(bookId: id)));
    } else {
      final o = _orig!;
      final edited = <String>{
        if (_c['title']!.text.trim() != o.title) 'title',
        if ((_nz('subtitle')) != o.subtitle) 'subtitle',
        if (jsonEncode(authors) != o.authors) 'authors',
        if (_nz('publisher') != o.publisher) 'publisher',
        if (int.tryParse(_c['year']!.text.trim()) != o.publishedYear) 'publishedYear',
        if (int.tryParse(_c['pages']!.text.trim()) != o.pageCount) 'pageCount',
        if (_lang != o.languageCode) 'languageCode',
        if (_nz('description') != o.description) 'description',
      };
      await store.updateBook(
        o.id,
        BooksCompanion(
          isbn13: Value(isbn),
          title: Value(_c['title']!.text.trim()),
          subtitle: Value(_nz('subtitle')),
          authors: Value(jsonEncode(authors)),
          publisher: Value(_nz('publisher')),
          publishedYear: Value(int.tryParse(_c['year']!.text.trim())),
          pageCount: Value(int.tryParse(_c['pages']!.text.trim())),
          languageCode: Value(_lang),
          description: Value(_nz('description')),
          seriesName: Value(_nz('series')),
          seriesIndex: Value(idx),
          acquisition: Value(_acq),
          price: Value(price),
          acquiredAt: Value(_acquiredAt),
          dueAt: Value(_dueAt),
        ),
        edited: edited,
      );
      if (!mounted) return;
      Navigator.pop(context);
    }
  }

  Widget _field(String k, String label, {TextInputType? type, bool required = false, int lines = 1, String? error}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextFormField(
          controller: _ctl(k),
          keyboardType: type,
          maxLines: lines,
          decoration: InputDecoration(labelText: label, errorText: error),
          onChanged: k == 'isbn' ? (_) => setState(() => _isbnError = null) : null,
          validator: required ? (v) => (v == null || v.trim().isEmpty) ? 'Obrigatório' : null : null,
        ),
      );

  Future<DateTime?> _pick(DateTime? initial) => showDatePicker(
        context: context,
        initialDate: initial ?? DateTime.now(),
        firstDate: DateTime(1970),
        lastDate: DateTime(2100),
      );

  @override
  Widget build(BuildContext context) {
    final editing = _orig != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(editing ? 'Editar livro' : 'Novo livro'),
        actions: [TextButton(onPressed: _save, child: Text('Salvar', style: TextStyle(color: Theme.of(context).appBarTheme.foregroundColor)))],
      ),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          _field('title', 'Título *', required: true),
          _field('subtitle', 'Subtítulo'),
          _field('authors', 'Autores (separe por vírgula)'),
          _field('isbn', 'ISBN (opcional)', type: TextInputType.number, error: _isbnError),
          Row(children: [
            Expanded(child: _field('pages', 'Páginas', type: TextInputType.number)),
            const SizedBox(width: 10),
            Expanded(child: _field('year', 'Ano', type: TextInputType.number)),
          ]),
          _field('publisher', 'Editora'),
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: DropdownButtonFormField<String?>(
              initialValue: kLanguageNames.containsKey(_lang) ? _lang : null,
              decoration: const InputDecoration(labelText: 'Idioma da edição'),
              items: [
                const DropdownMenuItem(value: null, child: Text('Não informado')),
                for (final e in kLanguageNames.entries) DropdownMenuItem(value: e.key, child: Text(e.value)),
              ],
              onChanged: (v) => setState(() => _lang = v),
            ),
          ),
          Row(children: [
            Expanded(flex: 3, child: _field('series', 'Série')),
            const SizedBox(width: 10),
            Expanded(child: _field('seriesIndex', 'Nº', type: const TextInputType.numberWithOptions(decimal: true))),
          ]),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Lista de desejos (ainda não li)'),
            value: _wishlist,
            onChanged: editing && !(_orig!.wishlist) ? null : (v) => setState(() => _wishlist = v),
          ),
          DropdownButtonFormField<String>(
            initialValue: _acq,
            decoration: const InputDecoration(labelText: 'Aquisição'),
            items: const [
              DropdownMenuItem(value: 'owned', child: Text('Tenho')),
              DropdownMenuItem(value: 'purchased', child: Text('Comprado')),
              DropdownMenuItem(value: 'rented', child: Text('Alugado')),
              DropdownMenuItem(value: 'borrowed', child: Text('Emprestado')),
            ],
            onChanged: (v) => setState(() => _acq = v ?? 'owned'),
          ),
          const SizedBox(height: 12),
          if (_acq != 'owned') ...[
            _field('price', 'Preço (R\$)', type: const TextInputType.numberWithOptions(decimal: true)),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Data da aquisição'),
              subtitle: Text(_acquiredAt == null ? 'Não informada' : Fmt2.date(context, _acquiredAt!)),
              trailing: const Icon(Icons.calendar_today),
              onTap: () async {
                final d = await _pick(_acquiredAt);
                if (d != null) setState(() => _acquiredAt = d);
              },
            ),
          ],
          if (_acq == 'rented' || _acq == 'borrowed')
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Devolver até'),
              subtitle: Text(_dueAt == null ? 'Sem prazo' : Fmt2.date(context, _dueAt!)),
              trailing: _dueAt == null
                  ? const Icon(Icons.event)
                  : IconButton(icon: const Icon(Icons.clear), onPressed: () => setState(() => _dueAt = null)),
              onTap: () async {
                final d = await _pick(_dueAt);
                if (d != null) setState(() => _dueAt = d);
              },
            ),
          _field('description', 'Sinopse', lines: 4),
          const SizedBox(height: 12),
          FilledButton(onPressed: _save, child: Text(editing ? 'Salvar alterações' : 'Cadastrar livro')),
        ]),
      ),
    );
  }
}

/// Atalho de formatação de data com as preferências atuais.
class Fmt2 {
  static String date(BuildContext c, DateTime d) {
    final store = c.read<LibraryStore>();
    return store.dateFormatPatternFormat(d);
  }
}
